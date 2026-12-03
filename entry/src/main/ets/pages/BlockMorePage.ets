import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { HdsCompat } from '../utils/HdsCompat';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HdsNavDestination, HdsNavDestinationTitleMode, TitleBarContentOptions, BuilderOptions } from '@kit.UIDesignKit';
import { PlatformCompat } from '../utils/PlatformCompat';
import { ImmersiveCircleButton } from '../components/ImmersiveCircleButton';
import { BrowseBookRow } from '../components/BrowseBookRow';
import { AppRadius, AppSpace, AppFont, AppColor } from '../theme/Theme';
import { Book, Chapter } from '../model/Book';
import { SearchResult } from '../model/BookSource';
import { SourceDataService } from '../service/SourceDataService';
import { BookSourceService, ExploreFetchResult } from '../service/BookSourceService';
import { SearchCache } from '../utils/SearchCache';
import { BookDataSource } from '../utils/BookDataSource';
import { BookCard } from '../components/BookCard';
import { WindowUtils } from '../utils/WindowUtils';
import { PlaybackStore } from '../service/PlaybackStore';
import { BookIdentity } from '../utils/BookIdentity';
import { CoverPrefetcher } from '../service/CoverPrefetcher';

const DOMAIN = 0x0000;
const TAG = 'BlockMorePage';
const MINI_TITLE_BAR_HEIGHT: number = 56;

@ComponentV2
export struct BlockMorePage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param sourceUrl: string = '';
  @Param sourceName: string = '';
  @Param title: string = '';
  @Param moreUrl: string = '';
  @Param keyword: string = '';

  @Local books: Book[] = [];
  @Local bookColumns: number = 3;
  @Local listMode: boolean = false;
  @Local loading: boolean = true;
  @Local loadingMore: boolean = false;
  @Local hasMore: boolean = true;
  @Local errorMsg: ResourceStr = '';
  @Local topSafe: number = WindowUtils.getStatusBarHeightVp();
  @Local bottomSafe: number = WindowUtils.getBottomSafeVp();

  private dataSource: BookDataSource = new BookDataSource();
  private waterFlowSections: WaterFlowSections = new WaterFlowSections();
  private nextUrl: string = '';
  private nextPage: number = 2;
  private scroller: Scroller = new Scroller();
  private readonly titleBuilder: CustomBuilder = (): void => this.buildBrowseTitle();
  private readonly safeAreaListener = (topVp: number, bottomVp: number): void => {
    this.topSafe = topVp;
    this.bottomSafe = bottomVp;
    this.syncWaterFlowSections();
  };

  private syncWaterFlowSections(): void {
    if (this.books.length === 0) {
      this.waterFlowSections.splice(0, this.waterFlowSections.length());
      return;
    }
    // 分组边距随书单滚动；容器 padding 会截断顶栏采样并在底部留下固定白带。
    const booksSection: SectionOptions = {
      itemsCount: this.books.length,
      crossCount: this.bookColumns,
      margin: { top: this.topSafe + MINI_TITLE_BAR_HEIGHT + AppSpace.Sm }
    };
    const footerSection: SectionOptions = {
      itemsCount: 1,
      crossCount: 1,
      margin: { top: AppSpace.Md, bottom: this.bottomSafe + AppSpace.Lg }
    };
    if (this.waterFlowSections.length() === 0) {
      this.waterFlowSections.splice(0, 0, [booksSection, footerSection]);
    } else {
      this.waterFlowSections.update(0, booksSection);
      this.waterFlowSections.update(1, footerSection);
    }
  }

  @Computed
  get titleContent(): TitleBarContentOptions {
    const content: TitleBarContentOptions = { stackBuilder: this.titleBuilder };
    if (PlatformCompat.supports(26)) {
      const builder: BuilderOptions = { builder: this.titleBuilder, updated: false };
      content.stackBuilderContent = builder;
    }
    return content;
  }

  private toggleLayout(): void {
    if (this.books.length > 0) this.scroller.scrollEdge(Edge.Top);
    this.listMode = !this.listMode;
  }

  @Builder
  buildBrowseTitle() {
    Row({ space: AppSpace.Sm }) {
      ImmersiveCircleButton({
        icon: $r('sys.symbol.chevron_left'), label: $r('app.string.common_back'),
        onPress: (): void => { this.navStack.pop(); }
      })
      Text(this.title).fontSize(AppFont.TitleL).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary')).layoutWeight(1).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      ImmersiveCircleButton({
        icon: this.listMode ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.list_bullet'),
        label: this.listMode ? $r('app.string.shelf_view_grid') : $r('app.string.shelf_view_list'),
        onPress: (): void => this.toggleLayout()
      }).id('browse-layout-button')
    }.width('100%').height(MINI_TITLE_BAR_HEIGHT)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
  }

  aboutToAppear(): void {
    WindowUtils.addSafeAreaListener(this.safeAreaListener);
    this.nextUrl = this.moreUrl;
    this.nextPage = 2;
    this.loading = true;
    this.loadFirstPage();
  }

  aboutToDisappear(): void {
    WindowUtils.removeSafeAreaListener(this.safeAreaListener);
  }

  private async loadFirstPage(): Promise<void> {
    if ((!this.moreUrl && !this.keyword) || !this.sourceUrl) {
      this.errorMsg = $r('app.string.common_page_invalid');
      this.loading = false;
      return;
    }
    this.loading = true;
    this.errorMsg = '';
    this.books = [];
    this.dataSource.clear();
    this.syncWaterFlowSections();
    BookCard.resetAnimations();
    this.nextPage = 2;
    await this.fetchPage(this.moreUrl, false);
    this.loading = false;
  }

  private async loadNextPage(): Promise<void> {
    if (this.loadingMore || this.loading || !this.hasMore || (!this.nextUrl && !this.keyword)) return;
    this.loadingMore = true;
    await this.fetchPage(this.nextUrl, true);
    this.loadingMore = false;
  }

  private async fetchPage(url: string, append: boolean): Promise<void> {
    try {
      const source = await SourceDataService.getSourceByUrl(this.sourceUrl);
      if (!source) {
        this.errorMsg = this.getUIContext().getHostContext()?.resourceManager
          .getStringSync($r('app.string.imported_source_unavailable').id) ?? '';
        this.hasMore = false;
        return;
      }

      const newBooks: Book[] = [];
      const page = append ? this.nextPage : 1;
      const result: ExploreFetchResult = this.keyword.length > 0
        ? { books: await BookSourceService.searchBooks(source, this.keyword, page), nextUrl: this.keyword }
        : await BookSourceService.getExploreBooksByUrl(source, url, page);
      const seen = new Set<string>(append ? this.books.map((book: Book): string => book.bookUrl ?? '') : []);
      for (const item of result.books) {
        if (seen.has(item.bookUrl)) continue;
        seen.add(item.bookUrl);
        newBooks.push(this.searchResultToBook(item));
      }
      const nextUrl = result.nextUrl || '';
      this.nextPage = result.nextPage ?? (page + 1);

      if (append) {
        this.books = this.books.concat(newBooks);
        this.dataSource.appendBooks(newBooks);
      } else {
        this.books = newBooks;
        this.dataSource.setBooks(newBooks);
      }
      this.syncWaterFlowSections();
      this.nextUrl = nextUrl;
      this.hasMore = this.nextUrl.length > 0 && newBooks.length > 0;
      const covers: string[] = [];
      for (const b of newBooks) {
        if (b.cover && b.cover.startsWith('http')) covers.push(b.cover);
      }
      CoverPrefetcher.prefetchMany(covers, 16);
    } catch (e) {
      const msg = e instanceof Error ? e.message : String(e);
      hilog.error(DOMAIN, TAG, 'fetchPage failed: %{public}s', msg);
      if (!append) this.errorMsg = $r('app.string.common_load_error_detail', msg);
      this.hasMore = false;
    }
  }

  private searchResultToBook(r: SearchResult): Book {
    const emptyChapters: Chapter[] = [];
    const book: Book = {
      id: r.contentType === 'comic' ? BookIdentity.onlineComicBookId(r.sourceUrl, r.bookUrl) :
      r.contentType === 'text' ? BookIdentity.onlineTextBookId(r.sourceUrl, r.bookUrl) :
        BookIdentity.onlineAudioBookId(r.sourceUrl || '', r.bookUrl || r.name),
      title: r.name,
      author: r.author || AppLocale.text($r('app.string.localized_block_more_page_001')),
      narrator: r.sourceName,
      cover: r.coverUrl || '',
      category: r.kind || '',
      contentType: r.contentType ?? 'audio',
      intro: r.intro || '',
      wordCount: r.wordCount,
      latestChapterTitle: r.lastChapter,
      updateTime: r.updateTime,
      totalDuration: 0,
      chapterCount: 0,
      rating: r.rating ?? 0,
      tags: [r.sourceName],
      chapters: emptyChapters,
      bookUrl: r.bookUrl,
      sourceUrl: r.sourceUrl,
      variables: r.variables,
      completed: r.completed,
    };
    SearchCache.put(book);
    return book;
  }

  private handleBookTap(bookId: string): void {
    if (PlaybackStore.getInstance().isCurrentBook(bookId)) {
      this.navStack.pushPathByName('player', bookId);
      return;
    }
    this.navStack.pushPathByName('detail', bookId);
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (this.loading && this.books.length === 0) {
          this.buildLoading()
        } else if (this.errorMsg && this.books.length === 0) {
          this.buildError()
        } else if (this.books.length === 0) {
          this.buildEmpty()
        } else if (this.listMode) {
          this.buildList()
        } else {
          this.buildWaterFlow()
        }
      }
      .width('100%')
      .height('100%')
      .clip(false)
      .backgroundColor(Color.Transparent)
    }
    .titleBar({
      avoidLayoutSafeArea: true,
      content: this.titleContent,
      style: {
        scrollEffectOpts: {
          scrollEffectType: HdsCompat.scrollEffect
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.icon_primary')
            }
          }
        },
        scrollEffectStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.icon_primary')
            }
          }
        },
        systemMaterialEffect: HdsCompat.material
      }
    })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .hideBackButton(true)
    .bindToScrollable([this.scroller])
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.BOTTOM])
    .width('100%')
    .height('100%')
    .backgroundColor($r('sys.color.background_primary'))
    .renderGroup(false)
    .systemTransition(NavigationSystemTransitionType.SLIDE_RIGHT)
  }

  @Builder
  buildEmpty() {
    Column({ space: AppSpace.Md }) {
      SymbolGlyph($r('sys.symbol.exclamationmark_circle'))
        .fontSize(48)
        .fontColor([$r('sys.color.font_tertiary')])
      Text($r('app.string.common_content_empty'))
        .fontSize(AppFont.Body)
        .fontColor($r('sys.color.font_tertiary'))
      Text(this.moreUrl)
        .fontSize(AppFont.Caption)
        .fontColor($r('sys.color.font_tertiary'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: AppSpace.Lg, right: AppSpace.Lg })
        .textAlign(TextAlign.Center)
      Text($r('app.string.common_tap_retry'))
        .fontSize(AppFont.Body)
        .fontColor(AppColor.Brand)
        .padding({ left: AppSpace.Md, right: AppSpace.Md, top: AppSpace.Xs, bottom: AppSpace.Xs })
        .borderRadius(AppRadius.Md)
        .onClick(() => this.loadFirstPage())
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildLoading() {
    Column() {
      InfinityLoadingIndicator({ indicatorSize: 40 })
      Text($r('app.string.common_content_loading'))
        .fontSize(AppFont.Body)
        .fontColor($r('sys.color.font_tertiary'))
        .margin({ top: AppSpace.Sm })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildError() {
    Column({ space: AppSpace.Md }) {
      SymbolGlyph($r('sys.symbol.exclamationmark_circle'))
        .fontSize(48)
        .fontColor([$r('sys.color.font_tertiary')])
      Text(this.errorMsg)
        .fontSize(AppFont.Body)
        .fontColor($r('sys.color.font_tertiary'))
        .textAlign(TextAlign.Center)
        .padding({ left: AppSpace.Lg, right: AppSpace.Lg })
      Text($r('app.string.common_tap_retry'))
        .fontSize(AppFont.Body)
        .fontColor(AppColor.Brand)
        .padding({ left: AppSpace.Md, right: AppSpace.Md, top: AppSpace.Xs, bottom: AppSpace.Xs })
        .borderRadius(AppRadius.Md)
        .onClick(() => this.loadFirstPage())
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildList() {
    List({ scroller: this.scroller, space: AppSpace.Sm }) {
      LazyForEach(this.dataSource, (book: Book) => {
        ListItem() {
          BrowseBookRow({ book: book, onTap: (id: string): void => this.handleBookTap(id) })
        }
      }, (book: Book) => book.id)
      if (this.loadingMore || !this.hasMore) {
        ListItem() {
          Row({ space: AppSpace.Xs }) {
            if (this.loadingMore) {
              InfinityLoadingIndicator({ indicatorSize: 20 })
            }
            Text(this.loadingMore ? $r('app.string.home_category_loading_more') :
              $r('app.string.home_category_load_complete'))
              .fontSize(AppFont.Caption).fontColor($r('sys.color.font_tertiary'))
          }.height(48).width('100%').justifyContent(FlexAlign.Center)
        }
      }
    }
    .width('100%').layoutWeight(1).cachedCount(6)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    .contentStartOffset(this.topSafe + MINI_TITLE_BAR_HEIGHT + AppSpace.Sm)
    .contentEndOffset(this.bottomSafe + AppSpace.Lg)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
    .clip(false)
    .backgroundColor(Color.Transparent)
    .onReachEnd(() => this.loadNextPage())
  }

  @Builder
  buildWaterFlowFooter() {
    Row({ space: AppSpace.Xs }) {
      if (this.loadingMore) {
        InfinityLoadingIndicator({ indicatorSize: 20 })
      }
      if (this.loadingMore || !this.hasMore) {
        Text(this.loadingMore ? $r('app.string.home_category_loading_more') :
          $r('app.string.home_category_load_complete'))
          .fontSize(AppFont.Caption)
          .fontColor($r('sys.color.font_tertiary'))
      }
    }
    .height(this.loadingMore || !this.hasMore ? 48 : 0)
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  buildWaterFlow() {
    WaterFlow({ scroller: this.scroller, sections: this.waterFlowSections }) {
      LazyForEach(this.dataSource, (book: Book, idx: number) => {
        FlowItem() {
          BookCard({
            book: book,
            indexHint: idx,
            useOriginalCoverRatio: true,
            coverImageFit: ImageFit.Contain,
            coverRadius: AppRadius.Sm,
            showRating: true,
            onTap: () => this.handleBookTap(book.id)
          })
        }.width('100%')
      }, (book: Book) => book.id)
      FlowItem() {
        this.buildWaterFlowFooter()
      }.width('100%')
    }
    .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => {
      if (typeof size.width === 'number' && size.width > 0) {
        const columns: number = AdaptiveLayout.bookColumns(size.width);
        if (columns !== this.bookColumns) {
          this.bookColumns = columns;
          this.syncWaterFlowSections();
        }
      }
    })
    .columnsGap(AppSpace.Sm)
    .rowsGap(AppSpace.Md)
    .cachedCount(6)
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
    .clip(false)
    .backgroundColor(Color.Transparent)
    .onReachEnd(() => this.loadNextPage())
  }
}
