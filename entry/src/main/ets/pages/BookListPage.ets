import { BookListDataSource, BookListItem } from '../model/BookList';
import { BookPresentation } from '../model/BookPresentation';
import { BookListService } from '../service/BookListService';
import { PreferenceService } from '../service/PreferenceService';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppLocale } from '../utils/AppLocale';
import { WindowUtils } from '../utils/WindowUtils';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { PhysicalBookCover } from '../components/PhysicalBookCover';

@ComponentV2
export struct BookListPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param exporting: boolean = false;
  @Local busy: boolean = false;
  @Local selectedIds: Set<string> = new Set<string>();
  @Local visibleCount: number = 0;
  @Local groups: string[] = [];
  @Local groupIndex: number = 0;
  @Local targetGroup: string = '';
  @Local feedback: ResourceStr = '';
  @Local headerHeight: number = 0;
  private items: BookListItem[] = [];
  private visibleItems: BookListItem[] = [];
  private source: BookListDataSource = new BookListDataSource();

  aboutToAppear(): void { this.load(); }

  private async load(): Promise<void> {
    this.busy = true;
    try {
      await PreferenceService.getFavorites();
      this.groups = BookPresentation.groups.slice();
      const context = this.getUIContext().getHostContext();
      if (this.exporting && context) {
        this.items = await BookListService.shelf(context);
        this.applyGroup();
      }
    } catch (_error) {
      this.feedback = $r('app.string.booklist_load_failed');
    } finally { this.busy = false; }
  }

  private async pick(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    this.busy = true;
    this.feedback = '';
    try {
      const picked = await BookListService.pick(context);
      if (picked !== null) {
        this.items = picked;
        this.applyGroup();
      }
    } catch (_error) {
      this.feedback = $r('app.string.booklist_file_failed');
    } finally { this.busy = false; }
  }

  private get groupOptions(): SelectOption[] {
    const first = AppLocale.text(this.exporting ? $r('app.string.booklist_all_groups') :
      $r('app.string.booklist_keep_groups'));
    const names = [first].concat(this.groups);
    if (this.exporting) names.push(AppLocale.text($r('app.string.booklist_ungrouped')));
    return names.map((name: string): SelectOption => {
      const option: SelectOption = { value: name };
      return option;
    });
  }

  private applyGroup(): void {
    const group = this.groups[this.groupIndex - 1] ?? '';
    this.visibleItems = this.exporting && this.groupIndex > 0 ?
      this.items.filter((item: BookListItem): boolean => item.group === group) : this.items;
    this.visibleCount = this.visibleItems.length;
    this.selectedIds = new Set<string>(this.visibleItems.map((item: BookListItem): string => item.book.id));
    this.source.setItems(this.visibleItems);
  }

  private toggle(id: string, selected: boolean): void {
    const ids = new Set<string>(this.selectedIds);
    if (selected) ids.add(id);
    else ids.delete(id);
    this.selectedIds = ids;
  }

  private toggleAll(): void {
    this.selectedIds = this.selectedIds.size === this.visibleCount ? new Set<string>() :
      new Set<string>(this.visibleItems.map((item: BookListItem): string => item.book.id));
  }

  private async submit(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    const selected = this.visibleItems.filter((item: BookListItem): boolean => this.selectedIds.has(item.book.id));
    this.busy = true;
    this.feedback = '';
    try {
      if (this.exporting) {
        if (await BookListService.save(context, selected)) {
          this.feedback = $r('app.string.booklist_export_done', selected.length);
        }
      } else {
        const count = await BookListService.importItems(context, selected, this.targetGroup);
        this.feedback = $r('app.string.booklist_import_done', count);
      }
    } catch (_error) {
      this.feedback = this.exporting ? $r('app.string.booklist_export_failed') :
        $r('app.string.booklist_import_failed');
    } finally { this.busy = false; }
  }

  @Builder
  controls() {
    Column({ space: AppSpace.Md }) {
      Text(this.exporting ? $r('app.string.booklist_export_hint') : $r('app.string.booklist_import_hint'))
        .fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary).width('100%')
      if (!this.exporting) {
        Button($r('app.string.booklist_choose_file')).width('100%')
          .backgroundColor(AppColor.Brand).fontColor(AppColor.OnBrand)
          .enabled(!this.busy).onClick((): void => { this.pick(); })
          .id('booklist-choose-file')
      }
      Text(this.exporting ? $r('app.string.booklist_filter_group') : $r('app.string.booklist_target_group'))
        .fontSize(AppFont.Body).fontColor(AppTheme.TextPrimary).width('100%')
      Select(this.groupOptions).selected(this.groupIndex)
        .value(this.groupOptions[this.groupIndex]?.value ?? '')
        .fontColor(AppTheme.TextPrimary).selectedOptionFontColor(AppColor.Brand)
        .backgroundColor(SecondaryPageTheme.surface()).width('100%').enabled(!this.busy)
        .onSelect((index: number): void => {
          this.groupIndex = index;
          if (this.exporting) this.applyGroup();
          else this.targetGroup = this.groups[index - 1] ?? '';
        })
        .id('booklist-group')
      if (!this.exporting) {
        TextInput({ text: this.targetGroup, placeholder: $r('app.string.booklist_new_group') })
          .fontColor(AppTheme.TextPrimary).backgroundColor(SecondaryPageTheme.surface()).maxLength(40)
          .enabled(!this.busy).onChange((group: string): void => { this.targetGroup = group; })
          .id('booklist-new-group')
      }
      Row({ space: AppSpace.Sm }) {
        Text($r('app.string.booklist_selected_count', this.selectedIds.size, this.visibleCount))
          .fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).layoutWeight(1)
        Button(this.selectedIds.size === this.visibleCount && this.visibleCount > 0 ?
          $r('app.string.shelf_deselect_all') : $r('app.string.shelf_select_all'))
          .backgroundColor(Color.Transparent).fontColor(AppColor.Brand)
          .enabled(!this.busy && this.visibleCount > 0).onClick((): void => this.toggleAll())
          .id('booklist-select-all')
      }.width('100%')
      Button(this.exporting ? $r('app.string.booklist_export_selected') : $r('app.string.booklist_import_selected'))
        .width('100%').backgroundColor(AppColor.Brand).fontColor(AppColor.OnBrand)
        .enabled(!this.busy && this.selectedIds.size > 0).onClick((): void => { this.submit(); })
        .id('booklist-submit')
      if (this.busy) { InfinityLoadingIndicator({ indicatorSize: 28 }) }
      if (this.feedback !== '') {
        Text(this.feedback).fontSize(AppFont.Body).fontColor(AppTheme.TextPrimary).width('100%')
          .id('booklist-feedback')
      }
      if (this.visibleCount === 0 && !this.busy) {
        Text(this.exporting ? $r('app.string.booklist_shelf_empty') : $r('app.string.booklist_preview_empty'))
          .fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary).width('100%')
          .textAlign(TextAlign.Center).padding(AppSpace.Xl)
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: AppSpace.Md })
  }

  @Builder
  bookRow(item: BookListItem) {
    Row({ space: AppSpace.Sm }) {
      Checkbox({ name: item.book.id }).select(this.selectedIds.has(item.book.id))
        .selectedColor(AppColor.Brand).enabled(!this.busy)
        .accessibilityText(item.book.title)
        .onChange((selected: boolean): void => this.toggle(item.book.id, selected))
      PhysicalBookCover({ url: item.book.cover, title: item.book.title, author: item.book.author,
        imgWidth: 64 })
        .flexShrink(0)
      Column({ space: AppSpace.Xs }) {
        Text(item.book.title).fontSize(AppFont.Body).fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.TextPrimary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (item.book.author) {
          Text(item.book.author).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(item.sourceName || $r('app.string.booklist_source_pending'))
          .fontSize(AppFont.Caption).fontColor(AppTheme.TextTertiary)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (item.group) {
          Text(item.group).fontSize(AppFont.Caption).fontColor(AppColor.Brand)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        .onClick((): void => { if (!this.busy) this.toggle(item.book.id, !this.selectedIds.has(item.book.id)); })
    }.width('100%').padding(AppSpace.Md).borderRadius(AppRadius.Md)
      .backgroundColor(SecondaryPageTheme.surface())
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      List({ space: AppSpace.Sm }) {
        ListItem() { this.controls() }
        LazyForEach(this.source, (item: BookListItem) => {
          ListItem() { this.bookRow(item) }
        }, (item: BookListItem): string => item.book.id)
      }.width('100%').height('100%').padding({ left: AppSpace.Md, right: AppSpace.Md })
        .contentStartOffset(this.headerHeight + AppSpace.Md)
        .contentEndOffset(WindowUtils.getBottomSafeVp() + AppSpace.Md)
        .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
        Row({ space: AppSpace.Sm }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor([AppTheme.TextPrimary])
            .onClick((): void => { this.navStack.pop(); })
          Text(this.exporting ? $r('app.string.booklist_export') : $r('app.string.booklist_import'))
            .fontSize(AppFont.Title).fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary).layoutWeight(1)
        }.width('100%').padding({ left: AppSpace.Md, right: AppSpace.Md,
          top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm, bottom: AppSpace.Sm })
      }
    }.width('100%').height('100%')
      .backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
