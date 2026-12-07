import { emitter } from '@kit.BasicServicesKit';
import { LengthMetrics } from '@kit.ArkUI';
import { BottomBuilderParams, BuilderOptions, HdsNavigation, HdsNavigationTitleMode, TitleBarContentOptions } from '@kit.UIDesignKit';
import { CoverImage } from '../components/CoverImage';
import { SearchResult, HomeBlockSection } from '../model/BookSource';
import { EVT_HOME_SOURCE_CHANGED } from '../service/PreferenceService';
import { SourceDataService } from '../service/SourceDataService';
import { AggregateChannel, AggregateHomeService, aggregateBookKey, AGGREGATE_RANK_LIMIT } from '../service/rulesource/AggregateHomeService';
import { AppColor, AppTheme, HomeTheme } from '../theme/Theme';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { HdsCompat } from '../utils/HdsCompat';
import { HomeBookMapper } from '../utils/HomeBookMapper';
import { HomeRecommendationDataSource } from '../utils/HomeRecommendationDataSource';
import { OneShotCoverState, OneShotTransitionCoordinator, OneShotTransitionIds } from '../utils/OneShotTransition';
import { WindowUtils } from '../utils/WindowUtils';
import { PlatformCompat } from '../utils/PlatformCompat';

const CHANNELS: AggregateChannel[] = ['all', 'text', 'audio', 'comic'];

const SEARCH_HEIGHT: number = 56;
const CHANNEL_HEIGHT: number = 46;
const RANK_GAP: number = 12;
const RANK_HEADER_HEIGHT: number = 44;
const RANK_CONTENT_HEIGHT: number = 319;

function channelTitle(channel: AggregateChannel): Resource {
  if (channel === 'text') return $r('app.string.aggregate_home_novels');
  if (channel === 'audio') return $r('app.string.rule_source_type_audio');
  if (channel === 'comic') return $r('app.string.comic_type');
  return $r('app.string.aggregate_home_featured');
}

@ComponentV2
export struct AggregateHomePage {
  @Param active: boolean = true;
  @Param bottomInset: number = 0;
  @Param statusBarContentColor: string = '#FF000000';
  @BuilderParam headerBuilder: () => void;
  @Event onSearchTap: () => void = () => {};
  @Event onRankTouch: (touching: boolean) => void = () => {};
  @Event onBookTap: (id: string) => void = () => {};
  @Event onScrollerReady: (scroller: Scroller) => void = () => {};
  @Event onContentScroll: (offset: number, state: ScrollState) => void = () => {};
  @Local channel: AggregateChannel = 'all';
  @Local selectedChannel: AggregateChannel = 'all';
  @Local channelContentOpacity: number = 1;
  @Local loading: boolean = true;
  @Local refreshing: boolean = false;
  @Local preview: SearchResult[] = [];
  @Local viewportWidth: number = 360;
  @Local topInset: number = WindowUtils.getStatusBarHeightVp();
  @Local sideInset: number = 0;
  @Local coverState: OneShotCoverState = OneShotTransitionCoordinator.getInstance().coverState;
  private readonly coverNodePrefix: string = OneShotTransitionIds.nextSourceId('aggregate-home');
  private boards: HomeBlockSection[] = [];
  private posters: HomeRecommendationDataSource<SearchResult> = new HomeRecommendationDataSource<SearchResult>();
  private sections: WaterFlowSections = new WaterFlowSections();
  private scroller: Scroller = new Scroller();
  private readonly searchHeaderBuilder: CustomBuilder = (): void => this.searchHeader();
  private readonly channelHeaderBuilder: CustomBuilder = (): void => this.channels();
  private fadingChannelContent: boolean = false;
  private loadId: number = 0;
  private sourceRevision: number = -1;
  private onSourcesChanged = (): void => {
    this.sourceRevision = -1;
    if (this.active) this.load();
  };
  private onInsetsChanged = (top: number): void => {
    this.topInset = top;
    this.sideInset = Math.max(WindowUtils.getLeftSafeVp(), WindowUtils.getRightSafeVp());
  };

  aboutToAppear(): void {
    this.sections.update(0, { itemsCount: 1, crossCount: 1 });
    WindowUtils.addSafeAreaListener(this.onInsetsChanged);
    emitter.on(EVT_HOME_SOURCE_CHANGED, this.onSourcesChanged);
    this.onScrollerReady(this.scroller);
    this.onActive();
  }

  aboutToDisappear(): void {
    this.onRankTouch(false);
    this.loadId++;
    emitter.off(EVT_HOME_SOURCE_CHANGED, this.onSourcesChanged);
    WindowUtils.removeSafeAreaListener(this.onInsetsChanged);
  }

  @Monitor('active')
  private onActive(): void {
    if (this.active && this.sourceRevision !== SourceDataService.getInvalidationCounter()) this.load();
  }

  private async load(): Promise<void> {
    const owner = ++this.loadId;
    this.sourceRevision = SourceDataService.getInvalidationCounter();
    this.loading = true;
    let fresh: HomeBlockSection[] = [];
    try {
      await AggregateHomeService.load((batch: HomeBlockSection[]): void => {
        if (batch.length === 0) return;
        fresh = batch;
        this.boards = fresh;
        this.applyChannel();
        this.loading = false;
        this.refreshing = false;
      }, (): boolean => owner === this.loadId);
    } finally {
      if (owner === this.loadId) {
        this.boards = fresh;
        this.loading = false;
        this.applyChannel();
        this.refreshing = false;
      }
    }
  }

  private applyChannel(reset: boolean = false): void {
    const books = AggregateHomeService.books(this.boards, this.channel);
    this.preview = books.slice(0, AGGREGATE_RANK_LIMIT);
    if (reset) this.posters.setItems(books);
    else this.posters.updateItems(books);
    this.layoutPosters();
  }

  @Computed
  get gutter(): number {
    return AdaptiveLayout.aggregateGutter(this.viewportWidth);
  }

  @Computed
  get posterColumns(): number {
    return AdaptiveLayout.aggregateColumns(this.viewportWidth);
  }

  @Computed
  get rankColumnWidth(): number {
    const columns = Math.min(5, this.posterColumns);
    const innerWidth = this.viewportWidth - 2 * this.gutter - 26;
    return (innerWidth - (columns - 1) * RANK_GAP) / Math.max(1, columns - 0.35);
  }

  @Computed
  get posterGap(): number {
    if (this.viewportWidth < AdaptiveLayout.MEDIUM_WIDTH) return 12;
    return this.viewportWidth < AdaptiveLayout.LARGE_WIDTH ? 12 : 16;
  }

  @Monitor('posterColumns', 'posterGap', 'bottomInset')
  private layoutPosters(): void {
    const count = this.posters.totalCount();
    if (count > 0) {
      const section: SectionOptions = { itemsCount: count, crossCount: this.posterColumns,
        columnsGap: this.posterGap, rowsGap: this.posterGap,
        margin: { top: this.posterGap, bottom: this.bottomInset + this.posterGap } };
      this.sections.update(1, section);
    } else if (this.sections.length() > 1) {
      this.sections.splice(1, 1);
    }
  }

  private selectChannel(next: AggregateChannel): void {
    if (this.selectedChannel === next) return;
    this.getUIContext().animateTo({ duration: 240, curve: Curve.Friction }, (): void => {
      this.selectedChannel = next;
    });
    if (this.fadingChannelContent) return;
    this.fadingChannelContent = true;
    this.getUIContext().animateTo({ duration: 80, curve: Curve.EaseOut, onFinish: (): void => {
      this.channel = this.selectedChannel;
      this.applyChannel(true);
      this.scroller.scrollEdge(Edge.Top);
      this.fadingChannelContent = false;
      this.getUIContext().animateTo({ duration: 160, curve: Curve.EaseOut }, (): void => {
        this.channelContentOpacity = 1;
      });
    } }, (): void => {
      this.channelContentOpacity = 0;
    });
  }

  private coverNodeId(book: SearchResult, ranked: boolean): string {
    return this.coverNodePrefix + (ranked ? '-rank-' : '-poster-') + aggregateBookKey(book);
  }

  private async openBook(book: SearchResult, ranked: boolean): Promise<void> {
    const detail = HomeBookMapper.toCachedBook(book);
    const coordinator = OneShotTransitionCoordinator.getInstance();
    await coordinator.captureAsync(this.getUIContext(), detail.id, this.coverNodeId(book, ranked), ranked ? 4 : 0);
    coordinator.expandHomeDetail(detail.id);
    this.onBookTap(detail.id);
  }

  private onRankAreaTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) this.onRankTouch(true);
    if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.onRankTouch(false);
  }

  @LocalBuilder
  private channels() {
    Row({ space: this.viewportWidth < 320 ? 10 : 20 }) {
      ForEach(CHANNELS, (item: AggregateChannel) => {
        Stack() {
          if (this.selectedChannel === item) {
            Row().width(30).height(6).borderRadius(0).translate({ y: 7 })
              .linearGradient({ direction: GradientDirection.Right,
                colors: [[HomeTheme.Accent, 0], [HomeTheme.Accent, 0.4], [Color.Transparent, 1]] })
              .geometryTransition(this.coverNodePrefix + '-channel-underline')
              .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          }
          Text(channelTitle(item)).fontSize(this.selectedChannel === item ? 19 : 17)
            .fontWeight(this.selectedChannel === item ? FontWeight.Bold : FontWeight.Regular)
            .fontColor(this.selectedChannel === item ? AppTheme.TextPrimary : AppTheme.TextSecondary)
            .height(36).translate({ y: -2 }).zIndex(1)
        }.height(CHANNEL_HEIGHT)
          .onClick((): void => this.selectChannel(item))
      }, (item: AggregateChannel): string => item)
    }.width('100%').height(CHANNEL_HEIGHT).padding({ left: this.gutter + 4, right: this.gutter })
  }

  private rankBadgeColor(rank: number): Resource {
    if (rank === 1) return $r('app.color.aggregate_rank_gold');
    if (rank === 2) return $r('app.color.aggregate_rank_silver');
    return $r('app.color.aggregate_rank_bronze');
  }

  private rankBadgeSurface(rank: number): Resource {
    if (rank === 1) return $r('app.color.aggregate_rank_gold_soft');
    if (rank === 2) return $r('app.color.aggregate_rank_silver_soft');
    return $r('app.color.aggregate_rank_bronze_soft');
  }

  @Builder
  private rankNumber(rank: number) {
    if (rank <= 3) {
      Text(rank.toString()).fontSize(12).fontWeight(FontWeight.Bold)
        .fontColor(this.rankBadgeColor(rank)).width(18).height(20).textAlign(TextAlign.Center)
        .linearGradient({ angle: 135, colors: [[this.rankBadgeSurface(rank), 0], [HomeTheme.CardSurface, 1]] })
        .border({ width: 0.5, color: this.rankBadgeSurface(rank) }).borderRadius(6)
    } else {
      Text(rank.toString()).fontSize(13).fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.TextSecondary).width(18).height(20).textAlign(TextAlign.Center)
    }
  }

  @Builder
  private rankedBook(book: SearchResult, rank: number) {
    Row({ space: 5 }) {
      Stack() {
        CoverImage({ url: book.coverUrl, title: book.name, imgWidth: 42, imgHeight: 61,
          useFixedHeight: true, radius: 4, themedDecoration: false })
      }.width(42).height(61).id(this.coverNodeId(book, true))
        .opacity(this.coverState.hiddenSourceId === this.coverNodeId(book, true) ? 0 : 1)
      this.rankNumber(rank)
      Column({ space: 5 }) {
        Text(book.name).fontSize(14).fontWeight(FontWeight.Medium).lineHeight(19)
          .fontColor(AppTheme.TextPrimary).maxLines(2).textOverflow({ overflow: TextOverflow.Clip })
        Text(book.author || book.sourceName).fontSize(11).fontColor(AppTheme.TextSecondary)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Clip })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').height(70).alignItems(VerticalAlign.Top)
      .onClick((): void => { this.openBook(book, true); })
  }

  @Builder
  private rankSlot(slot: number) {
    if (this.preview.length > slot) {
      this.rankedBook(this.preview[slot], slot + 1)
    }
  }

  @Builder
  private rankColumn(start: number) {
    Column({ space: 5 }) {
      this.rankSlot(start)
      this.rankSlot(start + 1)
      this.rankSlot(start + 2)
      this.rankSlot(start + 3)
    }.width(this.rankColumnWidth).renderGroup(true)
  }

  @Builder
  private rankingHeader() {
    Row({ space: 8 }) {
      Text($r('app.string.aggregate_home_rank_title')).fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(AppTheme.TextPrimary).layoutWeight(1).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text($r('app.string.aggregate_home_rank_count', this.preview.length)).fontSize(10)
        .fontWeight(FontWeight.Medium).fontColor(HomeTheme.Accent)
        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
        .backgroundColor(HomeTheme.AccentSoft).borderRadius(6)
      Text($r('app.string.aggregate_home_rank_swipe')).fontSize(11).fontColor(AppTheme.TextSecondary)
        .maxLines(1)
    }.width('100%').height(RANK_HEADER_HEIGHT).padding({ left: 12, right: 12, top: 8 })
  }

  @Builder
  private rankingContent() {
    Stack({ alignContent: Alignment.TopStart }) {
      Scroll() {
        Row({ space: RANK_GAP }) {
          ForEach([0, 4, 8, 12, 16], (start: number) => {
            if (start < this.preview.length) {
              this.rankColumn(start)
            }
          }, (start: number): string => 'rank-column-' + start)
        }.alignItems(VerticalAlign.Top).padding({ left: 36, right: 12 })
      }.constraintSize({ minWidth: this.viewportWidth - this.gutter * 2 + 36,
        maxWidth: this.viewportWidth - this.gutter * 2 + 36 })
        .width(this.viewportWidth - this.gutter * 2 + 36).height(RANK_CONTENT_HEIGHT)
        .margin({ left: -36 }).scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
        .padding({ left: 12, right: 0, top: 12, bottom: 12 })
        // 负左边距参与视口宽度计算，额外视口承接左侧渐隐，右侧贴齐卡片边缘。
        .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(24) })
        .onTouch((event: TouchEvent): void => this.onRankAreaTouch(event))
    }.width('100%').height(RANK_CONTENT_HEIGHT).clip(true)
  }

  @Builder
  private rankingCard() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height(RANK_HEADER_HEIGHT + RANK_CONTENT_HEIGHT)
        .linearGradient({ angle: 150, colors: [[HomeTheme.AccentSoft, 0], [Color.Transparent, 0.65]] })
        .opacity(0.7).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Column().width('100%').height(180)
        .radialGradient({ center: ['100%', '0%'], radius: 200,
          colors: [[HomeTheme.Accent, 0], [Color.Transparent, 1]] })
        .opacity(0.08).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Column() {
        this.rankingHeader()
        this.rankingContent()
      }.width('100%')
    }.width('100%').height(RANK_HEADER_HEIGHT + RANK_CONTENT_HEIGHT)
      .backgroundColor(HomeTheme.CardSurface).borderRadius(16).clip(true)
      .shadow({ radius: 14, color: HomeTheme.CardShadow, offsetY: 4 })
  }

  @Builder
  private poster(book: SearchResult) {
    Column() {
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          Stack() {
            CoverImage({ url: book.coverUrl, title: book.name, author: book.author, imgWidth: '100%',
              aspectRatioValue: 0.75, radius: 0, themedDecoration: false })
          }.width('100%').aspectRatio(0.75).id(this.coverNodeId(book, false))
            .opacity(this.coverState.hiddenSourceId === this.coverNodeId(book, false) ? 0 : 1)
          Text(channelTitle(book.contentType ?? 'text')).fontColor(Color.White).fontSize(11)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 }).borderRadius(4).margin(8)
            .backgroundColor(book.contentType === 'comic' ? '#946747' : book.contentType === 'audio' ? '#287C6B' : '#AE4D35')
        }.width('100%')
        Column({ space: 4 }) {
          Text(book.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(AppTheme.TextPrimary)
            .lineHeight(20).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (book.author.trim()) {
            Text(book.author).fontSize(12).fontColor(AppTheme.TextSecondary)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (book.intro.trim()) {
            Text(book.intro.trim()).fontSize(12).fontColor(AppTheme.TextSecondary)
              .lineHeight(18).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding(10)
      }.width('100%').backgroundColor(HomeTheme.CardSurface).borderRadius(10).clip(true)
    }.width('100%').backgroundColor(HomeTheme.CardSurface).borderRadius(10)
      .shadow({ radius: 12, color: HomeTheme.CardShadow, offsetY: 3 })
      .renderGroup(true)
      .onClick((): void => { this.openBook(book, false); })
  }

  @Builder
  private loadingLayout() {
    Column({ space: 12 }) {
      LoadingProgress().width(28).height(28).color(AppColor.Brand)
      Row({ space: 12 }) {
        Column().layoutWeight(1).height(150).borderRadius(9).backgroundColor(HomeTheme.CardSurface)
        Column().layoutWeight(1).height(150).borderRadius(9).backgroundColor(HomeTheme.CardSurface)
      }
    }.width('100%').padding({ top: 14 })
  }

  @Builder
  private pullIndicator() {
    Row() {
      LoadingProgress().width(24).height(24).color(AppColor.Brand)
    }.width('100%').justifyContent(FlexAlign.Center)
      .translate({ y: this.topInset + SEARCH_HEIGHT + CHANNEL_HEIGHT }).clip(true)
  }

  @LocalBuilder
  private searchHeader() {
    this.headerBuilder()
  }

  @Computed
  get titleContent(): TitleBarContentOptions {
    const bottom: BottomBuilderParams = { builder: this.channelHeaderBuilder, height: CHANNEL_HEIGHT };
    const content: TitleBarContentOptions = { title: { mainTitle: '' }, stackBuilder: this.searchHeaderBuilder,
      bottomBuilder: bottom };
    if (PlatformCompat.supports(26)) {
      const search: BuilderOptions = { builder: this.searchHeaderBuilder, updated: false };
      const channels: BuilderOptions = { builder: this.channelHeaderBuilder, updated: false };
      content.stackBuilderContent = search;
      bottom.builderContent = channels;
    }
    return content;
  }

  @Builder
  private homeContent() {
    Column() {
      Refresh({ refreshing: $$this.refreshing, builder: this.pullIndicator() }) {
        WaterFlow({ scroller: this.scroller, sections: this.sections,
          layoutMode: WaterFlowLayoutMode.SLIDING_WINDOW }) {
          FlowItem() {
            Column() {
              if (this.preview.length > 0) {
                ForEach([this.channel], () => {
                  this.rankingCard()
                }, (channel: AggregateChannel): string => channel)
              } else if (this.loading) {
                this.loadingLayout()
              } else {
                Text($r('app.string.aggregate_home_empty')).fontSize(14).fontColor(AppTheme.TextSecondary)
                  .width('100%').textAlign(TextAlign.Center).padding({ left: 20, right: 20, top: 56, bottom: 56 })
              }
            }.width('100%').padding({ top: this.topInset + SEARCH_HEIGHT + CHANNEL_HEIGHT + 4 })
          }
          LazyForEach(this.posters, (book: SearchResult) => {
            FlowItem() { this.poster(book) }.width('100%')
          }, aggregateBookKey)
        }.width('100%').height('100%').padding({ left: this.gutter, right: this.gutter })
          .opacity(this.channelContentOpacity)
          .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
          .cachedCount(this.posterColumns * 2).clip(false)
          .onDidScroll((offset: number, state: ScrollState): void => this.onContentScroll(offset, state))
      }.width('100%').layoutWeight(1).onRefreshing((): void => { this.load(); })
        .onSizeChange((_before: SizeOptions, after: SizeOptions): void => { this.viewportWidth = Number(after.width); })
    }.width('100%').height('100%').clip(false).backgroundColor(Color.Transparent)
  }

  build() {
    HdsNavigation() {
      this.homeContent()
    }
      .titleBar({
        avoidLayoutSafeArea: true,
        content: this.titleContent,
        style: {
          scrollEffectOpts: { enableScrollEffect: true, scrollEffectType: HdsCompat.scrollEffect },
          originalStyle: { backgroundStyle: { backgroundColor: Color.Transparent } },
          scrollEffectStyle: { backgroundStyle: { backgroundColor: Color.Transparent } },
          thermoCtrl: true, systemMaterialEffect: HdsCompat.material
        }
      })
      .titleMode(HdsNavigationTitleMode.MINI).mode(NavigationMode.Stack).hideBackButton(true)
      .bindToScrollable([this.scroller])
      .systemBarStyle({ statusBarContentColor: this.statusBarContentColor },
        { statusBarContentColor: this.statusBarContentColor })
      .width('100%').height('100%').padding({ left: this.sideInset, right: this.sideInset })
      .backgroundColor(Color.Transparent)
  }
}
