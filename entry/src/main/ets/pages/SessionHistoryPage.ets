import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { PhysicalBookCover } from '../components/PhysicalBookCover';
import { ReadingSession, ReadingSessionService, SessionLocation } from '../service/ReadingSessionService';
import { DataService } from '../service/DataService';
import { Book, Chapter } from '../model/Book';
import { TextReaderRouteParams, TextReadingPosition } from '../model/TextReading';
import { TextReadingProgressService } from '../service/text/TextReadingProgressService';
import { TextToSpeechService } from '../service/text/TextToSpeechService';
import { AppColor } from '../theme/Theme';
import { ReadingPaper } from '../theme/ReadingPaper';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { AppLocale } from '../utils/AppLocale';
import { AudioService } from '../service/AudioService';
import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { WindowUtils } from '../utils/WindowUtils';
import { BookPresentation } from '../model/BookPresentation';
import { PreferenceService, EVT_FAVORITES_CHANGED } from '../service/PreferenceService';
import { emitter } from '@kit.BasicServicesKit';

class SessionJournalItem {
  entry: ReadingSession;
  active: boolean;

  constructor(entry: ReadingSession) {
    this.entry = entry;
    this.active = ReadingSessionService.isVisitActive(entry.id);
  }
}

class SessionJournalDay {
  timestamp: number;
  key: string;
  date: number;
  weekday: number;
  hasVisits: boolean;

  constructor(timestamp: number, hasVisits: boolean) {
    this.timestamp = timestamp;
    this.key = timestamp.toString();
    this.date = new Date(timestamp).getDate();
    this.weekday = new Date(timestamp).getDay();
    this.hasVisits = hasVisits;
  }
}

class SessionDataSource implements IDataSource {
  items: SessionJournalItem[] = [];
  private listeners: DataChangeListener[] = [];
  totalCount(): number { return this.items.length; }
  getData(index: number): SessionJournalItem { return this.items[index]; }
  registerDataChangeListener(listener: DataChangeListener): void { this.listeners.push(listener); }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners = this.listeners.filter((value: DataChangeListener): boolean => value !== listener);
  }
  update(items: SessionJournalItem[]): void {
    this.items = items;
    this.listeners.forEach((listener: DataChangeListener): void => listener.onDataReloaded());
  }
}

@ComponentV2
export struct SessionHistoryPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param bookIds: string = '[]';
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  @Local count: number = 0;
  @Local book: Book | undefined = undefined;
  @Local selectedDay: number = 0;
  @Local weekStart: number = 0;
  @Local calendarDays: SessionJournalDay[] = [];
  @Local dayCount: number = 0;
  @Local dayDuration: number = 0;
  @Local firstRecordedDay: number = 0;
  @Local lastRecordedDay: number = 0;
  @Local jumping: boolean = false;
  @Local transitionOffset: number = 0;
  @Local containerWidth: number = WindowUtils.getWindowWidthVp();
  private transitioning: boolean = false;
  private records: SessionDataSource = new SessionDataSource();
  private scroller: Scroller = new Scroller();
  private visible: boolean = false;
  private loaded: boolean = false;
  private loadGeneration: number = 0;
  private entryTimer: number = -1;
  private allEntries: ReadingSession[] = [];
  private requestedBookIds: string[] = [];
  private favoritesHandler: (event: emitter.EventData) => void = (_event: emitter.EventData): void => {
    this.applySessionVisibility();
  };

  aboutToAppear(): void { emitter.on(EVT_FAVORITES_CHANGED, this.favoritesHandler); }

  aboutToDisappear(): void {
    emitter.off(EVT_FAVORITES_CHANGED, this.favoritesHandler);
    this.stopLoading();
  }

  private onPageShown(): void {
    this.visible = true;
    if (this.loaded || this.entryTimer !== -1) return;
    // 等当前导航事务提交；有转场时由结束回调接续，不猜测动画耗时。
    this.entryTimer = setTimeout((): void => {
      this.entryTimer = -1;
      if (this.visible && !this.transitioning) this.load();
    }, 0);
  }

  private historyTransition(operation: NavigationOperation, isEnter: boolean): NavDestinationTransition[] | undefined {
    if (operation !== NavigationOperation.PUSH && operation !== NavigationOperation.POP) return undefined;
    this.transitioning = true;
    const entering = operation === NavigationOperation.PUSH && isEnter;
    const leaving = operation === NavigationOperation.POP && !isEnter;
    this.transitionOffset = entering ? WindowUtils.getWindowWidthVp() : 0;
    return [{
      duration: 280,
      curve: Curve.FastOutSlowIn,
      event: (): void => {
        this.transitionOffset = leaving ? WindowUtils.getWindowWidthVp() : 0;
      },
      onTransitionEnd: (): void => {
        this.transitioning = false;
        if (isEnter && this.visible) this.onPageShown();
      }
    }];
  }

  private stopLoading(): void {
    this.visible = false;
    this.loaded = false;
    this.loadGeneration++;
    if (this.entryTimer !== -1) clearTimeout(this.entryTimer);
    this.entryTimer = -1;
  }

  private async load(): Promise<void> {
    const generation = ++this.loadGeneration;
    this.loading = true;
    this.failed = false;
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) throw new Error('Missing context');
      await PreferenceService.ensureReady(context);
      const ids: string[] = JSON.parse(this.bookIds);
      this.requestedBookIds = ids;
      const entries = await ReadingSessionService.visits(ids,
        (): boolean => this.visible && generation === this.loadGeneration);
      let book: Book | undefined = undefined;
      for (const id of ids) {
        book = await DataService.getBookById(context, id);
        if (book) break;
      }
      if (!this.visible || generation !== this.loadGeneration) return;
      this.book = book;
      this.allEntries = entries;
      this.applySessionVisibility();
      this.loaded = true;
    } catch (_error) {
      if (this.visible && generation === this.loadGeneration) this.failed = true;
    } finally {
      if (this.visible && generation === this.loadGeneration) this.loading = false;
    }
  }

  private isSessionHidden(entry: ReadingSession): boolean {
    // 此路由的多个 ID 属于同一本书的 canonical/alias；任一隐藏即隐藏整组会话。
    return this.requestedBookIds.some((id: string): boolean => BookPresentation.isHidden(id)) ||
      BookPresentation.isHidden(entry.start.bookId) || BookPresentation.isHidden(entry.end.bookId);
  }

  private applySessionVisibility(): void {
    const entries = this.allEntries.filter((entry: ReadingSession): boolean => !this.isSessionHidden(entry));
    this.count = entries.length;
    if (entries.length > 0) {
      this.firstRecordedDay = this.dayOf(entries[entries.length - 1].startedAt);
      this.lastRecordedDay = this.dayOf(entries[0].startedAt);
      if (this.selectedDay === 0) {
        this.selectedDay = this.lastRecordedDay;
        this.weekStart = this.weekOf(this.selectedDay);
      }
    }
    this.updateCalendar(entries);
    this.updateDay(entries);
  }

  private dayOf(timestamp: number): number {
    const date = new Date(timestamp);
    return new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
  }

  private offsetDay(timestamp: number, days: number): number {
    const date = new Date(timestamp);
    date.setDate(date.getDate() + days);
    return date.getTime();
  }

  private weekOf(timestamp: number): number {
    const day = this.dayOf(timestamp);
    return this.offsetDay(day, -((new Date(day).getDay() + 6) % 7));
  }

  private updateCalendar(entries: ReadingSession[]): void {
    const recordedDays = new Set<number>(entries.map((entry: ReadingSession): number => this.dayOf(entry.startedAt)));
    const days: SessionJournalDay[] = [];
    for (let index = 0; index < 7; index++) {
      const day = this.offsetDay(this.weekStart, index);
      days.push(new SessionJournalDay(day, recordedDays.has(day)));
    }
    this.calendarDays = days;
  }

  private updateDay(entries: ReadingSession[]): void {
    const selected = entries.filter((entry: ReadingSession): boolean => this.dayOf(entry.startedAt) === this.selectedDay);
    this.dayCount = selected.length;
    this.dayDuration = selected.reduce((total: number, entry: ReadingSession): number =>
      total + Math.max(0, entry.endedAt - entry.startedAt), 0);
    this.records.update(selected.map((entry: ReadingSession): SessionJournalItem => new SessionJournalItem(entry)));
  }

  private selectDay(timestamp: number): void {
    this.selectedDay = timestamp;
    this.updateDay(this.allEntries.filter((entry: ReadingSession): boolean => !this.isSessionHidden(entry)));
  }

  private shiftWeek(direction: number): void {
    this.weekStart = this.offsetDay(this.weekStart, direction * 7);
    const weekEnd = this.offsetDay(this.weekStart, 7);
    const entries = this.allEntries.filter((entry: ReadingSession): boolean => !this.isSessionHidden(entry));
    const latest = entries.find((entry: ReadingSession): boolean =>
      entry.startedAt >= this.weekStart && entry.startedAt < weekEnd);
    this.selectedDay = latest ? this.dayOf(latest.startedAt) : this.weekStart;
    this.updateCalendar(entries);
    this.updateDay(entries);
  }

  private pageInset(): number {
    return Math.max(20, AdaptiveLayout.aggregateGutter(this.containerWidth), (this.containerWidth - 680) / 2);
  }

  private durationLabel(entry: ReadingSession): Resource {
    return this.durationText(Math.max(0, entry.endedAt - entry.startedAt));
  }

  private durationText(milliseconds: number): Resource {
    const seconds = Math.floor(milliseconds / 1000);
    if (seconds < 60) return $r('app.string.session_duration_seconds', seconds);
    const minutes = Math.floor(seconds / 60);
    return minutes < 60 ? $r('app.string.session_duration_minutes', minutes) :
      $r('app.string.session_duration_hours', Math.floor(minutes / 60), minutes % 60);
  }

  private durationNumber(milliseconds: number): string {
    return Math.floor(milliseconds / (milliseconds < 60000 ? 1000 : 60000)).toString();
  }

  private durationUnit(milliseconds: number): Resource {
    return milliseconds < 60000 ? $r('app.string.session_journal_seconds') : $r('app.string.session_journal_minutes');
  }

  private weekdayLabel(day: number): Resource {
    const labels: Resource[] = [$r('app.string.session_journal_sun'), $r('app.string.session_journal_mon'),
      $r('app.string.session_journal_tue'), $r('app.string.session_journal_wed'),
      $r('app.string.session_journal_thu'), $r('app.string.session_journal_fri'), $r('app.string.session_journal_sat')];
    return labels[day];
  }

  private seasonLabel(): Resource {
    const month = new Date(this.selectedDay).getMonth() + 1;
    if (month >= 3 && month <= 5) return $r('app.string.session_journal_spring');
    if (month >= 6 && month <= 8) return $r('app.string.session_journal_summer');
    if (month >= 9 && month <= 11) return $r('app.string.session_journal_autumn');
    return $r('app.string.session_journal_winter');
  }

  private periodLabel(timestamp: number): Resource {
    const hour = new Date(timestamp).getHours();
    if (hour >= 5 && hour < 11) return $r('app.string.session_journal_morning');
    if (hour >= 11 && hour < 18) return $r('app.string.session_journal_afternoon');
    return $r('app.string.session_journal_night');
  }

  private visitNote(item: SessionJournalItem): Resource {
    if (item.active) return $r('app.string.session_journal_active_note');
    const hour = new Date(item.entry.startedAt).getHours();
    if (hour >= 5 && hour < 11) return $r('app.string.session_journal_morning_note');
    if (hour >= 11 && hour < 18) return $r('app.string.session_journal_afternoon_note');
    return $r('app.string.session_journal_night_note');
  }

  private kindLabel(entry: ReadingSession): Resource {
    if (entry.kind === 'audio') return $r('app.string.session_kind_audio');
    if (entry.kind === 'tts') return $r('app.string.session_kind_tts');
    return entry.start.domPos.startsWith('comic:') ? $r('app.string.session_kind_comic') :
      $r('app.string.session_kind_reading');
  }

  private positionLabel(entry: ReadingSession, location: SessionLocation): string {
    if (entry.kind === 'audio') return `${this.time(location.position)} / ${this.time(location.total)}`;
    if (location.domPos.startsWith('comic:')) {
      return AppLocale.text($r('app.string.session_page'), location.pageOffset + 1);
    }
    const position = AppLocale.text($r('app.string.session_character'), Math.floor(location.position));
    return location.total > 0 ? `${position} · ${Math.min(100, Math.floor(location.position / location.total * 100))}%` : position;
  }

  private time(ms: number): string {
    const seconds = Math.floor(Math.max(0, ms) / 1000);
    return `${Math.floor(seconds / 60)}:${(seconds % 60).toString().padStart(2, '0')}`;
  }

  private dateLabel(ms: number): string {
    const date = new Date(ms);
    return `${date.getFullYear()}.${(date.getMonth() + 1).toString().padStart(2, '0')}.${date.getDate().toString().padStart(2, '0')}`;
  }

  private clockLabel(ms: number): string {
    const date = new Date(ms);
    return `${date.getHours().toString().padStart(2, '0')}:${date.getMinutes().toString().padStart(2, '0')}:${date.getSeconds().toString().padStart(2, '0')}`;
  }

  private async jump(entry: ReadingSession, location: SessionLocation): Promise<void> {
    if (this.jumping || this.isSessionHidden(entry) || BookPresentation.isHidden(location.bookId)) return;
    this.jumping = true;
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) throw new Error('Missing context');
      const book = await DataService.getBookById(context, location.bookId);
      if (this.isSessionHidden(entry) || BookPresentation.isHidden(location.bookId)) return;
      if (!book) throw new Error('Book unavailable');
      const index = book.chapters.findIndex((chapter: Chapter): boolean =>
        chapter.id === location.chapterId || (!!location.chapterUrl &&
          (chapter.originSourceValue || chapter.source.value) === location.chapterUrl));
      if (index < 0 && !location.domPos) throw new Error('Chapter unavailable');
      if (entry.kind === 'audio') {
        await AudioService.getInstance().playChapterAndSeek(book, book.chapters[index], location.position);
        const params: Record<string, Object> = { 'bookId': book.id,
          'chapterId': book.chapters[index].id, 'progressMs': location.position };
        this.navStack.pushPathByName('player', params);
      } else {
        TextToSpeechService.getInstance().stop();
        await TextReadingProgressService.save(context, TextReadingPosition.atChar(book.id,
          index >= 0 ? index : location.chapterIndex, location.domPos, location.position,
          location.pageOffset, location.chapterTitle));
        if (entry.kind === 'tts') {
          await TextToSpeechService.getInstance().start(book, index, location.position, false);
        }
        this.navStack.pushPathByName(book.contentType === 'comic' ? 'comicReader' : 'reader', TextReaderRouteParams.of(book.id));
      }
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.session_jump_failed') });
    } finally { this.jumping = false; }
  }

  @Builder
  buildPosition(entry: ReadingSession, location: SessionLocation, start: boolean) {
    Button() {
      Row({ space: 10 }) {
        Text(start ? $r('app.string.session_position_from') : $r('app.string.session_position_to'))
          .fontSize(11).fontColor($r('app.color.session_journal_accent'))
        Column({ space: 3 }) {
          Text(location.chapterTitle).fontSize(13).fontColor($r('app.color.session_journal_ink'))
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          Text(this.positionLabel(entry, location)).fontSize(10).fontColor($r('app.color.session_journal_muted'))
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(10)
          .fontColor([$r('app.color.session_journal_accent')])
      }.width('100%').padding({ top: 10, bottom: 10 })
    }.type(ButtonType.Normal).backgroundColor(Color.Transparent).borderRadius(4)
      .width('100%').padding(0).enabled(!this.jumping)
      .accessibilityText(start ? $r('app.string.session_jump_start') : $r('app.string.session_jump_end'))
      .onClick((): void => { this.jump(entry, location); })
  }

  @Builder
  buildVisit(item: SessionJournalItem) {
    Column() {
      Column() {
        Row({ space: 6 }) {
          Row().width(5).height(5).borderRadius(3)
            .backgroundColor(item.active ? $r('app.color.session_journal_active_ink') :
              $r('app.color.session_journal_accent'))
          Text(this.periodLabel(item.entry.startedAt)).fontSize(11).fontFamily(ReadingPaper.fontFamily)
            .letterSpacing(1).fontColor($r('app.color.session_journal_accent'))
          Blank()
          Text(this.clockLabel(item.entry.startedAt)).fontSize(12).fontColor($r('app.color.session_journal_muted'))
          Text('—').fontSize(11).fontColor($r('app.color.session_journal_muted'))
          Text(item.active ? $r('app.string.session_ongoing') : this.clockLabel(item.entry.endedAt))
            .fontSize(12).fontColor(item.active ? $r('app.color.session_journal_active_ink') :
              $r('app.color.session_journal_muted'))
        }.width('100%').padding({ bottom: 13 })
          .border({ width: { bottom: 0.5 }, color: $r('app.color.session_journal_rule'), style: BorderStyle.Dashed })
        Row({ space: 12 }) {
          PhysicalBookCover({
            url: this.book?.cover ?? '', title: this.book?.title ?? '', author: this.book?.author ?? '',
            localPlaceholder: this.book?.id.startsWith('import_') ?? false, eagerLoad: true, imgWidth: 40
          })
          Column({ space: 6 }) {
            Text(this.book?.title ?? $r('app.string.session_timeline_heading'))
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.session_journal_ink'))
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
            if (this.book?.author) {
              Text(this.book?.author ?? '').fontSize(10).fontColor($r('app.color.session_journal_muted'))
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            Text(this.kindLabel(item.entry)).fontSize(10).fontColor($r('app.color.session_journal_accent'))
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Column({ space: 4 }) {
            Text(this.durationNumber(Math.max(0, item.entry.endedAt - item.entry.startedAt)))
              .fontSize(28).minFontSize(18).maxFontSize(28).maxLines(1).fontFamily(ReadingPaper.fontFamily)
              .fontColor($r('app.color.session_journal_accent'))
            Text(this.durationUnit(Math.max(0, item.entry.endedAt - item.entry.startedAt)))
              .fontSize(10).fontColor($r('app.color.session_journal_accent'))
          }.width(64).accessibilityText(this.durationLabel(item.entry))
        }.width('100%').padding({ top: 16, bottom: 12 })
        this.buildPosition(item.entry, item.entry.start, true)
        Divider().color($r('app.color.session_journal_rule')).strokeWidth(0.5)
        this.buildPosition(item.entry, item.entry.end, false)
        Divider().color($r('app.color.session_journal_rule')).strokeWidth(0.5)
        if (this.dateLabel(item.entry.startedAt) !== this.dateLabel(item.entry.endedAt)) {
          Text($r('app.string.session_end_date', this.dateLabel(item.entry.endedAt)))
            .fontSize(10).fontColor($r('app.color.session_journal_muted')).margin({ top: 10 })
        }
        Text(this.visitNote(item)).fontSize(11).lineHeight(19).fontFamily(ReadingPaper.fontFamily)
          .fontColor(item.active ? $r('app.color.session_journal_active_ink') :
            $r('app.color.session_journal_accent')).margin({ top: 13 })
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 14, top: 16, bottom: 16 })
        .border({ width: { left: 0.5 }, color: $r('app.color.session_journal_rule') })
    }.width('100%').padding({ left: 9, right: 16 }).margin({ bottom: 16 })
      .backgroundColor(item.active ? $r('app.color.session_journal_active_paper') :
        $r('app.color.session_journal_sheet'))
      .border({ width: 0.7, color: item.active ? $r('app.color.session_journal_active_rule') :
        $r('app.color.session_journal_rule') })
      .borderRadius({ topLeft: 4, bottomLeft: 4, topRight: 20, bottomRight: 20 })
      .shadow({ radius: 10, color: $r('app.color.session_journal_shadow'), offsetX: 1, offsetY: 3 })
      .clip(true)
  }

  @Builder
  buildCalendarDay(day: SessionJournalDay) {
    Button() {
      Column({ space: 7 }) {
        Text(this.weekdayLabel(day.weekday)).fontSize(10)
          .fontColor(this.selectedDay === day.timestamp ? $r('app.color.session_journal_selected_ink') :
            $r('app.color.session_journal_muted'))
        Text(day.date.toString()).fontSize(18)
          .fontColor(this.selectedDay === day.timestamp ? $r('app.color.session_journal_selected_ink') :
            $r('app.color.session_journal_ink'))
        Row().width(3).height(3).borderRadius(2)
          .backgroundColor(this.selectedDay === day.timestamp ? $r('app.color.session_journal_selected_ink') :
            $r('app.color.session_journal_accent')).opacity(day.hasVisits ? 1 : 0)
      }.width('100%').height(72).justifyContent(FlexAlign.Center)
    }.type(ButtonType.Normal).layoutWeight(1).padding(0).borderRadius(14)
      .backgroundColor(this.selectedDay === day.timestamp ? $r('app.color.session_journal_selected') : Color.Transparent)
      .accessibilityText(this.dateLabel(day.timestamp)).accessibilitySelected(this.selectedDay === day.timestamp)
      .onClick((): void => { this.selectDay(day.timestamp); })
  }

  @Builder
  buildJournalHeader() {
    Column({ space: 0 }) {
      Row({ space: 8 }) {
        Text((new Date(this.selectedDay).getMonth() + 1).toString().padStart(2, '0'))
          .fontSize(52).fontWeight(300).fontColor($r('app.color.session_journal_ink'))
        Text(this.seasonLabel()).fontSize(14).fontFamily(ReadingPaper.fontFamily)
          .fontColor($r('app.color.session_journal_ink')).layoutWeight(1)
        Column({ space: 6 }) {
          Text($r('app.string.session_journal_stamp')).fontSize(9).letterSpacing(2)
            .fontColor($r('app.color.session_journal_muted'))
          Text(new Date(this.selectedDay).getFullYear().toString()).fontSize(11).letterSpacing(2)
            .fontColor($r('app.color.session_journal_accent'))
        }.alignItems(HorizontalAlign.End)
      }.width('100%').alignItems(VerticalAlign.Center)
      Text($r('app.string.session_journal_book', this.book?.title ?? AppLocale.text($r('app.string.session_history'))))
        .fontSize(14).fontFamily(ReadingPaper.fontFamily).fontColor($r('app.color.session_journal_ink'))
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 5 })
      Text($r('app.string.session_journal_caption')).fontSize(12).lineHeight(21)
        .fontFamily(ReadingPaper.fontFamily).fontColor($r('app.color.session_journal_accent')).margin({ top: 8 })
      Row({ space: 8 }) {
        Text($r('app.string.session_journal_week_range', this.dateLabel(this.weekStart),
          this.dateLabel(this.offsetDay(this.weekStart, 6))))
          .fontSize(10).fontColor($r('app.color.session_journal_muted')).layoutWeight(1)
        Button() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(11)
            .fontColor([$r('app.color.session_journal_accent')])
        }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
          .border({ width: 0.5, color: $r('app.color.session_journal_rule') }).borderRadius(16)
          .enabled(this.weekStart > this.weekOf(this.firstRecordedDay))
          .accessibilityText($r('app.string.session_journal_previous_week'))
          .onClick((): void => { this.shiftWeek(-1); })
        Button() {
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(11)
            .fontColor([$r('app.color.session_journal_accent')])
        }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
          .border({ width: 0.5, color: $r('app.color.session_journal_rule') }).borderRadius(16)
          .enabled(this.weekStart < this.weekOf(this.lastRecordedDay))
          .accessibilityText($r('app.string.session_journal_next_week'))
          .onClick((): void => { this.shiftWeek(1); })
      }.width('100%').margin({ top: 16, bottom: 10 })
      Row({ space: 4 }) {
        ForEach(this.calendarDays, (day: SessionJournalDay): void => {
          this.buildCalendarDay(day)
        }, (day: SessionJournalDay): string => day.key)
      }.width('100%').padding({ bottom: 20 })
        .border({ width: { bottom: 0.7 }, color: $r('app.color.session_journal_rule') })
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 4, left: 6, right: 6 })
  }

  @Builder
  buildDaySummary() {
    Row({ space: 12 }) {
      Column({ space: 9 }) {
        Text($r('app.string.session_journal_date', new Date(this.selectedDay).getMonth() + 1,
          new Date(this.selectedDay).getDate())).fontSize(23).fontFamily(ReadingPaper.fontFamily)
          .fontColor($r('app.color.session_journal_ink'))
        Text() {
          Span($r('app.string.session_visit_count', this.dayCount))
          Span(' · ')
          Span(this.durationText(this.dayDuration))
        }.fontSize(11).lineHeight(18).fontColor($r('app.color.session_journal_muted'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Stack() {
        Column({ space: 3 }) {
          Text($r('app.string.session_journal_for_self')).fontSize(9).fontColor($r('app.color.session_journal_accent'))
          Text(this.durationNumber(this.dayDuration)).fontSize(17).fontFamily(ReadingPaper.fontFamily)
            .fontColor($r('app.color.session_journal_accent'))
          Text(this.durationUnit(this.dayDuration)).fontSize(9).fontColor($r('app.color.session_journal_accent'))
        }
        Row().width(54).height(54).borderRadius(27)
          .border({ width: 0.5, color: $r('app.color.session_journal_accent') }).accessibilityLevel('no')
      }.width(62).height(62).borderRadius(31)
        .border({ width: 0.7, color: $r('app.color.session_journal_accent') }).rotate({ angle: 8 })
    }.width('100%').padding({ left: 8, right: 8, top: 24, bottom: 22 })
  }

  @Builder
  buildJournalEnding() {
    Column({ space: 18 }) {
      Row({ space: 12 }) {
        Divider().layoutWeight(1).color($r('app.color.session_journal_rule'))
        Text($r('app.string.session_journal_ending')).fontSize(11).fontFamily(ReadingPaper.fontFamily)
          .fontColor($r('app.color.session_journal_accent'))
        Divider().layoutWeight(1).color($r('app.color.session_journal_rule'))
      }.width('100%')
      Text($r('app.string.session_journal_calendar_hint')).fontSize(10).textAlign(TextAlign.Center)
        .fontColor($r('app.color.session_journal_muted'))
      Text($r('app.string.session_retention')).fontSize(10).lineHeight(18).textAlign(TextAlign.Center)
        .fontColor($r('app.color.session_journal_muted'))
    }.width('100%').padding({ top: 12, bottom: 16, left: 8, right: 8 })
  }

  @Builder
  buildDayEmpty() {
    Column() {
      SymbolGlyph($r('sys.symbol.book')).fontSize(26).fontColor([$r('app.color.session_journal_accent')])
      Text($r('app.string.session_journal_empty_day')).fontSize(14).fontFamily(ReadingPaper.fontFamily)
        .fontColor($r('app.color.session_journal_ink')).margin({ top: 16 })
      Text($r('app.string.session_journal_empty_hint')).fontSize(11).lineHeight(20)
        .fontColor($r('app.color.session_journal_muted')).textAlign(TextAlign.Center).margin({ top: 8 })
    }.width('100%').padding({ top: 30, bottom: 40, left: 20, right: 20 })
  }

  @Builder
  buildStatus() {
    Column({ space: 16 }) {
      if (this.loading) {
        InfinityLoadingIndicator({ indicatorSize: 36 })
      } else {
        SymbolGlyph($r('sys.symbol.book')).fontSize(32).fontColor([AppColor.Brand])
        Text(this.failed ? $r('app.string.session_load_failed') : $r('app.string.session_empty'))
          .fontSize(14).lineHeight(23).textAlign(TextAlign.Center).fontColor($r('app.color.session_journal_muted'))
        if (this.failed) {
          Button($r('app.string.session_retry')).fontColor(AppColor.Brand).backgroundColor(AppColor.BrandSoft)
            .onClick((): void => { this.load(); })
        }
      }
    }.width('100%').padding({ left: 28, right: 28, top: 64, bottom: 64 })
  }

  build() {
    HdsNavDestination() {
        List({ scroller: this.scroller, space: 0 }) {
          if (this.loading || this.failed || this.count === 0) {
            ListItem() { this.buildStatus() }
          } else {
            ListItem() { this.buildJournalHeader() }
            ListItem() { this.buildDaySummary() }
            if (this.dayCount === 0) {
              ListItem() { this.buildDayEmpty() }
            }
            LazyForEach(this.records, (item: SessionJournalItem): void => {
              ListItem() { this.buildVisit(item) }
            }, (item: SessionJournalItem): string => item.entry.id)
            ListItem() { this.buildJournalEnding() }
          }
        }.width('100%').height('100%').padding({ left: this.pageInset(), right: this.pageInset() })
        .scrollBar(BarState.Off)
        .contentStartOffset(WindowUtils.getStatusBarHeightVp() + 56 + 16)
        .contentEndOffset(WindowUtils.getBottomSafeVp() + 24)
    }
    .titleBar({
      avoidLayoutSafeArea: true,
      content: {
        title: { mainTitle: $r('app.string.session_history') },
        backIcon: { icon: $r('sys.symbol.chevron_left'), action: (): void => { this.navStack.pop(); } }
      },
      style: {
        originalStyle: {
          backgroundStyle: { backgroundColor: $r('app.color.session_journal_paper') },
          contentStyle: {
            titleStyle: { mainTitleColor: $r('app.color.session_journal_ink') },
            backIconStyle: { iconColor: $r('app.color.session_journal_ink') }
          }
        }
      }
    })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .width('100%').height('100%')
    .backgroundColor($r('app.color.session_journal_paper'))
    .onAreaChange((_old: Area, area: Area): void => { this.containerWidth = Number(area.width); })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .translate({ x: this.transitionOffset })
    .customTransition((operation: NavigationOperation, isEnter: boolean): NavDestinationTransition[] | undefined =>
      this.historyTransition(operation, isEnter))
    .onShown((): void => this.onPageShown())
    .onWillHide((): void => this.stopLoading())
  }
}
