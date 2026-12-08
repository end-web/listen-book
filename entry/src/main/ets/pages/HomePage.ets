import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { ImmersiveMenu } from '../utils/ImmersiveMenu';
import { HdsCompat } from '../utils/HdsCompat';
import { GeneralSettings } from '../model/GeneralSettings';
import { curves, FrameCallback, LengthMetrics } from '@kit.ArkUI';
import { ImmersiveTabComponent } from '../components/ImmersiveTabComponent';
import { HomeSearchEntry } from '../components/HomeSearchEntry';
import { ImmersiveCircleButton } from '../components/ImmersiveCircleButton';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  HdsNavigation, HdsNavigationTitleMode, HideMode, BottomBuilderParams, BuilderOptions, TitleBarContentOptions
} from '@kit.UIDesignKit';
import { AppColor, AppRadius, AppSpace, AppFont, AppMaterial, AppCurve, HomeTheme, AppTheme } from '../theme/Theme';
import { ThemeIconRole } from '../theme/ThemeIcons';
import { ThemeIconComponent } from '../components/ThemeIconComponent';
import { ThemeBackgroundComponent } from '../components/ThemeBackgroundComponent';
import { AppBackgroundScene } from '../model/AppBackground';
import { AppBackgroundService } from '../service/AppBackgroundService';
import { AppAppearance } from '../model/AppAppearance';
import { WindowUtils } from '../utils/WindowUtils';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { PlatformCompat } from '../utils/PlatformCompat';
import { PlayerDragTransition } from '../utils/PlayerDragTransition';
import { Book } from '../model/Book';
import { SearchResult, HomeBlockSection } from '../model/BookSource';
import { SearchCache } from '../utils/SearchCache';
import { BookCard } from '../components/BookCard';
import { BrowseBookRow } from '../components/BrowseBookRow';
import { HomeBookRow, FEATURED_ROW_HEIGHT, FEATURED_COVER_WIDTH, FEATURED_COVER_HEIGHT } from '../components/HomeBookRow';
import { BOOK_COVER_ASPECT_RATIO } from '../utils/CoverAspectRatio';
import { OneShotCoverState, OneShotTransitionCoordinator } from '../utils/OneShotTransition';
import { CoverImage } from '../components/CoverImage';
import { RankingPosterBackground } from '../components/RankingPosterBackground';
import { HomeCoverCarousel, homeCoverCarouselHeight } from '../components/HomeCoverCarousel';
import { BookPosterSkeleton } from '../components/BookPosterCarousel';
import { HomeCategorySheet } from '../components/HomeCategorySheet';
import { LocalRuleControl } from '../model/LocalRulePanel';
import { LocalRulePanelService } from '../service/rulesource/LocalRulePanelService';
import { BookDataSource } from '../utils/BookDataSource';
import { HomeBlockDataSource } from '../utils/HomeBlockDataSource';
import { HomeRecommendationDataSource } from '../utils/HomeRecommendationDataSource';
import { HomeBookMapper } from '../utils/HomeBookMapper';
import { CoverPrefetcher } from '../service/CoverPrefetcher';
import { BookSourceService, ExploreFetchResult } from '../service/BookSourceService';
import { SourceDataService } from '../service/SourceDataService';
import { DataService } from '../service/DataService';
import { emitter } from '@kit.BasicServicesKit';
import { LocalRuleSource } from '../model/LocalRuleSource';
import { EVT_HOME_SOURCE_CHANGED, EVT_FAVORITES_CHANGED, PreferenceService } from '../service/PreferenceService';
import { HomeSourceCategory, HomeSourceContent, HomeSourceService } from '../service/rulesource/HomeSourceService';
import { RankingHomePage } from './RankingHomePage';
import { AggregateHomePage } from './AggregateHomePage';
import { RankingService } from '../service/ranking/RankingService';
import { ReadingSession, SessionLocation } from '../service/ReadingSessionService';

class HomeFilterOptionItem {
  control: LocalRuleControl;
  label: string;
  value: string;
  group: string;
  key: string;

  constructor(control: LocalRuleControl, label: string, value: string, group: string) {
    this.control = control;
    this.label = label;
    this.value = value;
    this.group = group;
    this.key = JSON.stringify([control.id, group, value, label]);
  }
}

class HomeCategoryDataSource implements IDataSource {
  private categories: HomeSourceCategory[] = [];
  private listeners: DataChangeListener[] = [];

  setCategories(categories: HomeSourceCategory[]): void {
    this.categories = categories;
    for (const listener of this.listeners) listener.onDataReloaded();
  }

  totalCount(): number {
    return this.categories.length;
  }

  getData(index: number): HomeSourceCategory {
    return this.categories[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }
}

const DOMAIN = 0x0000;
const TAG = 'HomePage';

/** 等待布局完成后执行轮播动画或菜单滚动定位。 */
class HomeLayoutReadyFrame extends FrameCallback {
  private callback: () => void;

  constructor(callback: () => void) {
    super();
    this.callback = callback;
  }

  onIdle(_timeLeftInNano: number): void {
    this.callback();
  }
}

const SEARCH_FIELD_HEIGHT: number = 40;
const SEARCH_FIELD_ROW_HEIGHT: number = 56;
const HOME_SOURCE_MENU_ITEM_HEIGHT: number = 48;
const CATEGORY_NAV_HEIGHT: number = 34;
const CATEGORY_NAV_FADE_LENGTH: number = 24;
const CATEGORY_NAV_ROW_HEIGHT: number = 48;
const HOME_REFRESH_TRIGGER_DISTANCE: number = 96;
// 内容位移为手指移动的一半：至少下拉约 192vp，再松手才刷新。
const HOME_REFRESH_PULL_DOWN_RATIO: number = 0.5;
// 临界阻尼不回弹；连续反向切换由原生弹簧继承当前速度。
const HOME_CAROUSEL_TRANSITION_CURVE = curves.springMotion(0.32, 1);
const HOME_CONTENT_TRANSITION_DURATION: number = 360;
const HOME_CAROUSEL_SCROLL_FADE_DISTANCE: number = 64;
const COLLAPSED_SEARCH_SIZE: number = 42;
const FEATURED_PAGE_SIZE: number = 3;
const FEATURED_NEXT_PEEK: number = 32;
const HOME_COVER_CARD_SIZE: number = 128;
const HOME_FIRST_BLOCK_TITLE_OFFSET: number = AppSpace.Xxs;
const HOME_BLOCK_TITLE_HEIGHT: number = 28;
const CATEGORY_OVERVIEW_INDEX: number = -2;

@ComponentV2
struct HomeLoadingSkeleton {
  @Param showCarousel: boolean = true;
  @Param showRecommendations: boolean = true;
  @Local pulsing: boolean = false;

  onDidBuild(): void {
    if (!this.pulsing) this.pulsing = true;
  }

  @Builder
  skeletonCover() {
    Column({ space: 6 }) {
      Row()
        .width('100%')
        .aspectRatio(BOOK_COVER_ASPECT_RATIO)
        .borderRadius(AppRadius.Sm)
        .backgroundColor(AppColor.Divider)
      Row()
        .width('78%')
        .height(12)
        .borderRadius(AppRadius.Xs)
        .backgroundColor(AppColor.Divider)
      Row()
        .width('54%')
        .height(10)
        .borderRadius(AppRadius.Xs)
        .backgroundColor(HomeTheme.ProgressTrack)
    }
    .width(HOME_COVER_CARD_SIZE)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  skeletonFeaturedRow(showDivider: boolean) {
    Column() {
      Row({ space: AppSpace.Sm }) {
        Row()
          .width(FEATURED_COVER_WIDTH)
          .height(FEATURED_COVER_HEIGHT)
          .borderRadius(AppRadius.Sm)
          .backgroundColor(AppColor.Divider)
        Column({ space: AppSpace.Xs }) {
          Row()
            .width('72%')
            .height(14)
            .borderRadius(AppRadius.Xs)
            .backgroundColor(AppColor.Divider)
          Row()
            .width('44%')
            .height(10)
            .borderRadius(AppRadius.Xs)
            .backgroundColor(HomeTheme.ProgressTrack)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height(FEATURED_ROW_HEIGHT - 1)
      .alignItems(VerticalAlign.Center)

      if (showDivider) {
        Divider()
          .color(AppColor.Divider)
          .margin({ left: FEATURED_COVER_WIDTH + AppSpace.Sm })
      }
    }
    .width('100%')
    .height(FEATURED_ROW_HEIGHT)
  }

  @Builder
  skeletonFeaturedSection() {
    Column({ space: AppSpace.Xs }) {
      Row() {
        Row()
          .width(104)
          .height(18)
          .borderRadius(AppRadius.Xs)
          .backgroundColor(AppColor.Divider)
        Blank()
        Row()
          .width(38)
          .height(12)
          .borderRadius(AppRadius.Xs)
          .backgroundColor(HomeTheme.ProgressTrack)
      }
      .width('100%')
      .height(HOME_BLOCK_TITLE_HEIGHT)
      .padding({ left: AppSpace.Md, right: AppSpace.Md })
      .translate({ y: HOME_FIRST_BLOCK_TITLE_OFFSET })
      Column() {
        this.skeletonFeaturedRow(true)
        this.skeletonFeaturedRow(true)
        this.skeletonFeaturedRow(false)
      }
      .width('100%')
      .padding({ left: AppSpace.Md, right: AppSpace.Md + FEATURED_NEXT_PEEK })
    }
    .width('100%')
  }

  @Builder
  skeletonCoverRow() {
    Row({ space: AppSpace.Sm }) {
      this.skeletonCover()
      this.skeletonCover()
      this.skeletonCover()
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
  }

  @Builder
  skeletonSection() {
    Column({ space: AppSpace.Xs }) {
      Row() {
        Row()
          .width(104)
          .height(18)
          .borderRadius(AppRadius.Xs)
          .backgroundColor(AppColor.Divider)
        Blank()
        Row()
          .width(38)
          .height(12)
          .borderRadius(AppRadius.Xs)
          .backgroundColor(HomeTheme.ProgressTrack)
      }
      .width('100%')
      .height(HOME_BLOCK_TITLE_HEIGHT)
      .padding({ left: AppSpace.Md, right: AppSpace.Md })
      this.skeletonCoverRow()
    }
    .width('100%')
  }

  build() {
    Column() {
      Column({ space: AppSpace.Xs }) {
        if (this.showCarousel) {
          BookPosterSkeleton()
        }
        if (this.showRecommendations) {
          this.skeletonFeaturedSection()
          this.skeletonSection()
        }
      }
      .width('100%')
      .opacity(this.pulsing ? 0.48 : 0.9)
      .animation({
        duration: 900,
        curve: Curve.EaseInOut,
        iterations: -1,
        playMode: PlayMode.Alternate
      })
    }
    .width('100%')
    .backgroundColor(Color.Transparent)
    .clip(true)
  }
}

@ComponentV2
export struct HomePage {
  @Param visible: boolean = true;
  @Param active: boolean = true;
  @Local generalSettings: GeneralSettings = GeneralSettings.current;
  @Event onRankTouch: (touching: boolean) => void = () => {};
  @Event onAggregateBookTap: (id: string) => void = () => {};
  private homeAlive: boolean = false;
  private sourceReloadPending: boolean = false;
  private pendingHomeContent: HomeSourceContent | undefined = undefined;
  private pendingHomePreserve: boolean = false;

  @Computed
  get homeActive(): boolean { return this.visible && this.active; }
  @Local appBackgrounds: AppBackgroundService = AppBackgroundService.instance;
  @Param bottomTabInset: number = 0;
  @Param miniPlayerVisible: boolean = false;
  @Local rankingMode: boolean = false;
  @Local homeResolved: boolean = false;
  private rankingBackHandler: (() => boolean) | undefined = undefined;
  @Event onManageSources: (resume: () => void) => void = () => {};
  @Event onSourceSettings: (sourceUrl: string) => void = () => {};
  @Event onRankingBookTap: (id: string, resume: () => void) => void = () => {};
  @Event onOpenReader: (book: Book, onReturn: () => void, resourceIndex?: number) => void = () => {};
  @Event onOpenHistory: (book: Book) => void = () => {};
  @Event onHistoryJump: (session: ReadingSession, location: SessionLocation) => void = () => {};
  @Local homeBlocks: HomeBlockSection[] = [];
  @Local carouselBooks: SearchResult[] = [];
  @Local carouselCover: string = '';
  @Local loadingHome: boolean = false;
  @Local homeError: ResourceStr = '';
  @Local homeSourceName: string = '';
  @Local homeSources: LocalRuleSource[] = [];
  @Local homeSourceIndex: number = -1;
  @Local savingHomeSource: boolean = false;
  @Local homeSourceMenuVisible: boolean = false;
  @Local loadingHomeSources: boolean = false;
  @Local homeSourceKeyword: string = '';
  @Local homeSourceKind: number = 0;
  @Local homeSourceMatchCount: number = 0;
  @Local homeSourceMenuColumns: number = 1;
  @Local savingHomeSourceMenuColumns: boolean = false;
  @Local homeSourceMenuViewportWidth: number = WindowUtils.getWindowWidthVp();
  @Local homeSourceMenuViewportHeight: number = WindowUtils.getWindowHeightVp();
  @Local homeMenuBottomInset: number = 0;
  private homeSourcesRevision: number = -1;
  private homeSourceMenuSerial: number = 0;
  private homeSourceMenuData: HomeRecommendationDataSource<LocalRuleSource> = new HomeRecommendationDataSource();
  private homeSourceMenuScroller: Scroller = new Scroller();
  @Local favoriteIds: string[] = [];
  @Local savingFavorite: boolean = false;
  private favoritesChangedHandler: () => void = (): void => { this.loadFavorites(); };
  @Local homeCategories: HomeSourceCategory[] = [];
  @Local homeFilters: LocalRuleControl[] = [];
  @Local savingHomeFilter: boolean = false;
  @Local homeFilterMenuVisible: boolean = false;
  @Local homeFilterKeyword: string = '';
  @Local homeFilterGroup: string = '';
  @Local homeFilterGroupMenuVisible: boolean = false;
  @Local homeFilterMatchCount: number = 0;
  private homeFilterMenuData: HomeRecommendationDataSource<HomeFilterOptionItem> = new HomeRecommendationDataSource();
  private homeFilterGroupMenuData: HomeRecommendationDataSource<string> = new HomeRecommendationDataSource();
  private homeFilterMenuScroller: Scroller = new Scroller();
  @Local homeChannels: string[] = [];
  @Local selectedHomeChannel: string = '';
  private channelDataSource: HomeRecommendationDataSource<string> = new HomeRecommendationDataSource();
  private channelSave: Promise<void> = Promise.resolve();
  private currentSource: LocalRuleSource | undefined = undefined;
  private lastSourceRevision: number = -1;
  private sourceChangedHandler: () => void = (): void => { this.reloadSource(); };
  /** 当前入口：-1=推荐，-2=分类总览，非负值对应所选源的分类。 */
  @Local selectedCategoryIndex: number = -1;
  /** 分类书单数据 */
  @Local categoryBooks: Book[] = [];
  @Local categoryListMode: boolean = false;
  @Local categoryLoading: boolean = false;
  @Local categoryError: ResourceStr = '';
  @Local categoryHasMore: boolean = true;
  @Local categoryNextUrl: string = '';
  private categoryNextPage: number = 1;
  private categoryLoadOnReachEnd: boolean = false;
  @Local isRefreshing: boolean = false;
  @Local refreshPullOffset: number = 0;
  @Local contentEntered: boolean = true;
  // 只提交动画终值，不在 ArkTS 帧回调中回写状态。
  @Local carouselExpansion: number = 1;
  @Local carouselLayoutExpansion: number = 1;
  @Local carouselTransitioning: boolean = false;
  private carouselAnimationSerial: number = 0;
  private carouselTargetExpansion: number = 1;
  private contentEntranceTimer: number = -1;

  @Event onBookTap: (id: string) => void = () => {};
  @Event onBlockMore: (block: HomeBlockSection) => void = () => {};
  @Event onScrollerReady: (scroller: Scroller) => void = () => {};
  @Event onContentScroll: (offset: number, state: ScrollState) => void = () => {};
  @Event onSearchTap: () => void = () => {};
  @Event onBackHandlerChange: (handler: (() => boolean) | undefined) => void = () => {};
  /** 分类入口点击:跳到分类书单页(复用 blockMore 路由) */
  @Event onCategoryTap: (sourceUrl: string, sourceName: string, title: string, url: string) => void = () => {};

  private contentScroller: Scroller = new Scroller();
  private recommendationScroller: Scroller = new Scroller();
  private headerScroller: Scroller = new Scroller();
  private categoryNavScroller: Scroller = new Scroller();
  private categoryDS: BookDataSource = new BookDataSource();
  private categoryNavDataSource: HomeCategoryDataSource = new HomeCategoryDataSource();
  @Local categorySheetVisible: boolean = false;
  private homeBlockDataSource: HomeBlockDataSource = new HomeBlockDataSource();
  private homeCoverDataSources: Map<string, HomeRecommendationDataSource<SearchResult>> = new Map();
  private emptyHomeCoverDataSource: HomeRecommendationDataSource<SearchResult> = new HomeRecommendationDataSource();
  private featuredPageDataSource: HomeRecommendationDataSource<SearchResult[]> = new HomeRecommendationDataSource();
  @Local moreRecommendations: SearchResult[] = [];
  @Local moreRecommendationsLoading: boolean = false;
  @Local moreRecommendationsFailed: boolean = false;
  @Local moreRecommendationColumns: number = 1;
  private moreRecommendationDataSource: HomeRecommendationDataSource<SearchResult[]> = new HomeRecommendationDataSource();
  private homeGen: number = 0;
  private refreshInFlight: boolean = false;
  private readonly searchTitleBarBuilder: CustomBuilder = (): void => this.buildSearchTitleBar();
  private readonly homeNavigationBottomBuilder: CustomBuilder = (): void => this.buildHomeNavigationBottom();
  @Local leftSafeVp: number = WindowUtils.getLeftSafeVp();
  @Local rightSafeVp: number = WindowUtils.getRightSafeVp();
  @Local topSafeVp: number = WindowUtils.getStatusBarHeightVp();
  @Local bottomSafeVp: number = WindowUtils.getBottomSafeVp();
  // 封面仅以 22% 叠加在主题底色上，状态栏应跟随主题而非滚动位置。
  @Local statusBarContentColor: string = WindowUtils.isDarkMode() ? '#FFFFFFFF' : '#FF000000';
  private readonly statusBarColorListener = (): void => {
    this.statusBarContentColor = WindowUtils.isDarkMode() ? '#FFFFFFFF' : '#FF000000';
  };
  private readonly safeAreaChangeHandler = (topVp: number, bottomVp: number): void => {
    this.leftSafeVp = WindowUtils.getLeftSafeVp();
    this.rightSafeVp = WindowUtils.getRightSafeVp();
    this.topSafeVp = topVp;
    this.bottomSafeVp = bottomVp;
  };

  aboutToAppear(): void {
    this.homeAlive = true;
    this.statusBarColorListener();
    WindowUtils.addReaderColorListener(this.statusBarColorListener);
    WindowUtils.addSafeAreaListener(this.safeAreaChangeHandler);
    this.onBackHandlerChange((): boolean => {
      if (this.generalSettings.aggregateHome) return false;
      if (this.rankingMode) return this.rankingBackHandler?.() ?? false;
      if (this.selectedCategoryIndex === -1) return false;
      this.switchCategory(-1);
      return true;
    });
    hilog.info(DOMAIN, TAG, 'HomePage aboutToAppear');
    CoverPrefetcher.init();
    this.lastSourceRevision = SourceDataService.getInvalidationCounter();
    emitter.on(EVT_HOME_SOURCE_CHANGED, this.sourceChangedHandler);
    emitter.on(EVT_FAVORITES_CHANGED, this.favoritesChangedHandler);
    this.loadFavorites();
    if (this.homeActive) this.loadHomeBlocks();
    else this.sourceReloadPending = true;
    PreferenceService.getHomeSourceMenuColumns().then((columns: number): void => {
      this.homeSourceMenuColumns = columns;
    }).catch((): void => {
      hilog.warn(DOMAIN, TAG, 'Failed to load home source menu columns');
    });
    // 把滚动控制器交给上层(MainPage)绑定到 HdsTabsController
    this.onScrollerReady(this.headerScroller);
  }

  aboutToDisappear(): void {
    this.homeAlive = false;
    this.pendingHomeContent = undefined;
    WindowUtils.removeReaderColorListener(this.statusBarColorListener);
    WindowUtils.removeSafeAreaListener(this.safeAreaChangeHandler);
    this.onBackHandlerChange(undefined);
    this.cancelContentEntrance();
    this.cancelCarouselAnimation();
    emitter.off(EVT_HOME_SOURCE_CHANGED, this.sourceChangedHandler);
    emitter.off(EVT_FAVORITES_CHANGED, this.favoritesChangedHandler);
    this.homeGen++;
    this.homeSourceMenuSerial++;
  }

  private async loadFavorites(): Promise<void> {
    try {
      this.favoriteIds = await PreferenceService.getFavorites();
    } catch (_error) {
      hilog.warn(DOMAIN, TAG, 'Failed to load home favorites');
    }
  }

  private isFeaturedFavorite(r: SearchResult): boolean {
    return this.favoriteIds.includes(this.homeBookId(r));
  }

  private async toggleFeaturedFavorite(r: SearchResult): Promise<void> {
    if (this.savingFavorite) return;
    this.savingFavorite = true;
    try {
      const book = this.homeBookFromResult(r);
      if (!(await PreferenceService.isFavorite(book.id))) {
        const context = this.getUIContext().getHostContext();
        if (!context) return;
        const cached = await DataService.getBookById(context, book.id);
        await DataService.upsertCachedBook(cached ?? book);
      }
      await PreferenceService.toggleFavorite(book.id);
      await this.loadFavorites();
    } catch (_error) {
      this.showHomeSourceToast($r('app.string.home_favorite_failed'));
    } finally {
      this.savingFavorite = false;
    }
  }

  private reloadSource(): void {
    if (!this.homeActive) {
      this.sourceReloadPending = true;
      this.pendingHomeContent = undefined;
      this.homeGen++;
      return;
    }
    this.sourceReloadPending = false;
    this.homeFilterMenuVisible = false;
    this.cancelContentEntrance();
    this.cancelCarouselAnimation();
    this.contentEntered = true;
    this.lastSourceRevision = SourceDataService.getInvalidationCounter();
    this.selectedCategoryIndex = -1;
    this.carouselExpansion = 1;
    this.carouselLayoutExpansion = 1;
    this.carouselTargetExpansion = 1;
    this.resetSearchCollapse();
    this.scrollContentToTop();
    this.revealCategoryTab(-1);
    this.loadHomeBlocks();
  }

  @Monitor('visible', 'active')
  private onHomeActivityChanged(): void {
    if (!this.homeAlive || !this.homeActive) return;
    if (this.sourceReloadPending || this.lastSourceRevision !== SourceDataService.getInvalidationCounter()) {
      this.reloadSource();
    } else if (this.pendingHomeContent !== undefined) {
      const content = this.pendingHomeContent;
      this.pendingHomeContent = undefined;
      this.applyHomeContent(content, this.pendingHomePreserve);
    }
  }

  private applyHomeContent(content: HomeSourceContent, preserveContent: boolean): void {
    if (!this.homeActive) {
      // 已在途的有界发现请求可以完成缓存，离屏期间不反复构建推荐书单。
      this.pendingHomeContent = content;
      this.pendingHomePreserve = preserveContent;
      return;
    }
    this.updateHomeChannels(content.channels);
    this.updateHomeFilters(content.filters);
    this.selectedHomeChannel = content.channel;
    this.homeError = HomeSourceService.isSupportedChannel(content.channel) ? '' :
      $r('app.string.home_channel_unsupported');
    if (this.homeCategories !== content.categories) this.updateHomeCategories(content.categories);
    if (content.blocks.length > 0 || !preserveContent) this.updateHomeBlocks(content.blocks);
    this.moreRecommendationsLoading = content.moreLoading;
    this.moreRecommendationsFailed = content.moreFailed;
    if (content.moreRecommendations.length > 0 || !preserveContent) {
      this.updateMoreRecommendations(content.moreRecommendations);
    }
  }

  private async selectHomeSource(index: number): Promise<void> {
    const source: LocalRuleSource | undefined = this.homeSources[index];
    if (this.savingHomeSource || source === undefined) return;
    this.homeSourceIndex = index;
    this.homeSourceName = source.bookSourceName;
    this.savingHomeSource = true;
    try {
      await PreferenceService.setAggregateHome(false);
      if (source.bookSourceUrl === this.currentSource?.bookSourceUrl) {
        this.onScrollerReady(this.headerScroller);
        return;
      }
      // 与书源管理共用保存入口，由现有源变更事件刷新推荐和分类。
      await HomeSourceService.setSelectedSource(source.bookSourceUrl);
      this.showHomeSourceToast($r('app.string.home_source_saved'));
    } catch (_error) {
      this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
      this.homeSourceIndex = this.homeSources.findIndex((item: LocalRuleSource): boolean =>
        item.bookSourceUrl === this.currentSource?.bookSourceUrl);
      this.homeSourceName = this.currentSource?.bookSourceName ?? '';
    } finally {
      this.savingHomeSource = false;
    }
  }

  private showHomeSourceToast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_error) {
      hilog.warn(DOMAIN, TAG, 'Home source toast unavailable');
    }
  }

  /** 刷新推荐板块或当前分类，保留旧内容直到新数据返回。 */
  private async refreshHomeData(): Promise<void> {
    if (this.lastSourceRevision !== SourceDataService.getInvalidationCounter()) {
      this.lastSourceRevision = SourceDataService.getInvalidationCounter();
      this.selectedCategoryIndex = -1;
      this.cancelCarouselAnimation();
      this.carouselExpansion = 1;
      this.carouselLayoutExpansion = 1;
      this.carouselTargetExpansion = 1;
      await this.loadHomeBlocks(false, true);
    } else if (this.selectedCategoryIndex < 0) {
      await this.loadHomeBlocks(true, true);
    } else {
      await this.switchCategory(this.selectedCategoryIndex, true);
    }
  }

  private async handleHomeRefresh(): Promise<void> {
    if (this.refreshInFlight) return;
    // 自定义指示器与实际请求共用阈值，短拉回弹不发出刷新请求。
    if (this.refreshPullOffset < HOME_REFRESH_TRIGGER_DISTANCE - 0.5) {
      this.isRefreshing = false;
      return;
    }
    this.refreshInFlight = true;
    this.isRefreshing = true;
    hilog.debug(DOMAIN, TAG, 'Home refresh started at offset %{public}.1fvp', this.refreshPullOffset);
    try {
      await this.refreshHomeData();
    } finally {
      this.refreshInFlight = false;
      this.isRefreshing = false;
    }
  }

  private async loadHomeBlocks(preserveContent: boolean = false, forceRefresh: boolean = false,
    channelOverride?: string): Promise<void> {
    const generation = ++this.homeGen;
    this.pendingHomeContent = undefined;
    this.loadingHome = true;
    this.categoryLoading = false;
    this.homeError = '';
    this.moreRecommendationsFailed = false;
    this.moreRecommendationsLoading = false;
    if (!preserveContent) {
      this.updateHomeBlocks([]);
      this.updateMoreRecommendations([]);
      this.updateHomeCategories([]);
      this.updateHomeFilters([]);
      this.updateHomeChannels([]);
      this.selectedHomeChannel = '';
      this.currentSource = undefined;
      this.homeSourceName = '';
      this.homeSourceIndex = -1;
    }
    this.categoryBooks = [];
    this.categoryDS.setBooks([]);
    try {
      const source = await HomeSourceService.getSelectedSource();
      if (generation !== this.homeGen) return;
      this.rankingMode = source === undefined;
      this.homeResolved = true;
      if (!this.rankingMode) this.onScrollerReady(this.headerScroller);
      this.homeSourceIndex = this.homeSources.findIndex((item: LocalRuleSource): boolean =>
        item.bookSourceUrl === source?.bookSourceUrl);
      if (source === undefined || source.bookSourceUrl !== this.currentSource?.bookSourceUrl) {
        this.updateHomeBlocks([]);
        this.updateMoreRecommendations([]);
        this.updateHomeCategories([]);
        this.updateHomeFilters([]);
        this.updateHomeChannels([]);
        this.selectedHomeChannel = '';
      }
      this.currentSource = source;
      this.homeSourceName = source?.bookSourceName ?? '';
      if (source === undefined) {
        this.homeError = $r('app.string.home_source_no_audio');
        return;
      }
      if (!HomeSourceService.hasHomeContent(source)) {
        this.homeError = $r('app.string.home_source_no_discovery');
        return;
      }
      const channel = channelOverride ?? (preserveContent ? this.selectedHomeChannel :
        await PreferenceService.getHomeSourceChannel(source.bookSourceUrl));
      if (generation !== this.homeGen) return;
      const content = await HomeSourceService.loadHome(source, forceRefresh,
        (partial: HomeSourceContent): void => {
          if (generation !== this.homeGen) return;
          // 刷新时保留现有书单；首次加载则哪个分类先完成就先展示。
          this.applyHomeContent(partial, preserveContent);
        }, channel);
      if (generation !== this.homeGen) return;
      const blocks = content.blocks;
      this.applyHomeContent(content, false);
      const covers: string[] = [];
      for (const block of blocks) {
        for (const book of block.books) {
          if (book.coverUrl.startsWith('http')) covers.push(book.coverUrl);
        }
      }
      if (this.homeActive) CoverPrefetcher.prefetchMany(covers, 12);
    } catch (error) {
      if (generation !== this.homeGen) return;
      // 已选源的频道请求失败时留在当前页，保留频道切换与重试入口。
      this.rankingMode = this.currentSource === undefined;
      this.homeResolved = true;
      this.homeError = $r('app.string.home_source_load_failed');
      hilog.error(DOMAIN, TAG, 'loadHomeBlocks failed: %{public}s', String(error));
    } finally {
      if (generation === this.homeGen) {
        this.loadingHome = false;
        this.moreRecommendationsLoading = false;
      }
    }
  }

  private scrollContentToTop(): void {
    try {
      this.recommendationScroller.scrollEdge(Edge.Top);
      this.contentScroller.scrollEdge(Edge.Top);
      this.headerScroller.scrollEdge(Edge.Top);
    } catch (_e) { /* ignore */ }
  }

  private updateHomeCategories(categories: HomeSourceCategory[]): void {
    this.homeCategories = categories;
    this.categoryNavDataSource.setCategories(categories);

  }

  private updateHomeChannels(channels: string[]): void {
    if (channels.length === this.homeChannels.length &&
      channels.every((channel: string, index: number): boolean => channel === this.homeChannels[index])) return;
    this.homeChannels = channels;
    this.channelDataSource.setItems(channels);
  }

  private async switchHomeChannel(channel: string): Promise<void> {
    const source = this.currentSource;
    if (source === undefined || this.selectedHomeChannel === channel ||
      (channel && !this.homeChannels.includes(channel))) return;
    this.homeGen++;
    this.selectedHomeChannel = channel;
    this.selectCategoryTab(-1);
    this.updateHomeBlocks([]);
    this.updateHomeCategories([]);
    this.categoryLoadOnReachEnd = false;
    this.channelSave = this.channelSave.then((): Promise<void> =>
      PreferenceService.setHomeSourceChannel(source.bookSourceUrl, channel)).catch((): void => {
        this.showHomeSourceToast($r('app.string.home_channel_save_failed'));
      });
    await this.loadHomeBlocks(true, false, channel);
  }

  private revealCategoryTab(index: number, animated: boolean = false): void {
    try {
      // 滚动列表首项是精品推荐，源分类的列表索引顺延一位。
      this.categoryNavScroller.scrollToIndex(index < 0 ? 0 : index + 1, animated,
        index < 0 ? ScrollAlign.START : ScrollAlign.CENTER);
    } catch (_error) { /* 分类标签尚未布局时保留当前位置。 */ }
  }

  private cancelContentEntrance(): void {
    if (this.contentEntranceTimer !== -1) {
      clearTimeout(this.contentEntranceTimer);
      this.contentEntranceTimer = -1;
    }
  }

  private animateContentEntrance(): void {
    this.cancelContentEntrance();
    if (this.carouselTransitioning) {
      // 头部和书单已经整体移动，不再叠加一次书单入场。
      this.contentEntered = true;
      return;
    }
    this.contentEntered = false;
    // 先提交新内容的起始帧；快速连续切换只保留最后一次入场。
    this.contentEntranceTimer = setTimeout(() => {
      this.contentEntranceTimer = -1;
      this.getUIContext().animateTo({ duration: HOME_CONTENT_TRANSITION_DURATION, curve: AppCurve.Decelerate }, () => {
        this.contentEntered = true;
      });
    }, 16);
  }

  private selectCategoryTab(index: number): void {
    this.selectedCategoryIndex = index;
    this.resetSearchCollapse();
    this.scrollContentToTop();
    this.revealCategoryTab(index, true);
    this.animateCarouselExpansion(index === -1 ? 1 : 0);
    this.animateContentEntrance();
  }

  private cancelCarouselAnimation(): void {
    this.carouselAnimationSerial++;
    this.carouselTransitioning = false;
    this.carouselLayoutExpansion = this.carouselExpansion;
    this.carouselTargetExpansion = this.carouselExpansion;
  }

  private animateCarouselExpansion(target: number): void {
    // 分类之间切换时保留正在进行的收起动画及其完成回调。
    if (this.carouselTargetExpansion === target) return;
    const prepareExpansion: boolean = target === 1 && this.carouselLayoutExpansion === 0 &&
      !this.carouselTransitioning;
    this.carouselTargetExpansion = target;
    const serial: number = ++this.carouselAnimationSerial;
    if (this.carouselFullHeight <= 0 || this.carouselExpansion === target) {
      // 准备帧尚未启动便被反向点击取消时，直接恢复收起状态。
      this.carouselExpansion = target;
      this.carouselLayoutExpansion = target;
      this.carouselTransitioning = false;
      return;
    }
    // 动画期间保留完整滚动占位，HDS 标题栏和内部布局始终使用完整轮播高度。
    // 仅 translate / opacity 参与动画；收起完成后一次性回收外层滚动占位。
    this.carouselLayoutExpansion = 1;
    this.carouselTransitioning = true;
    if (prepareExpansion) {
      // 展开比收起多了推荐节点创建、隐藏封面恢复和滚动占位扩展。
      // 这些工作先提交到准备帧；反向切换直接续接当前弹簧，不等待空闲帧。
      this.getUIContext().postFrameCallback(new HomeLayoutReadyFrame((): void => {
        if (serial === this.carouselAnimationSerial) this.startCarouselAnimation(target, serial);
      }));
      return;
    }
    this.startCarouselAnimation(target, serial);
  }

  private startCarouselAnimation(target: number, serial: number): void {
    this.getUIContext().animateTo({
      curve: HOME_CAROUSEL_TRANSITION_CURVE,
      onFinish: (): void => {
        if (serial !== this.carouselAnimationSerial) return;
        this.carouselLayoutExpansion = target;
        this.carouselTransitioning = false;
      }
    }, (): void => {
      this.carouselExpansion = target;
    });
  }

  private handleCategorySwipe(event: GestureEvent): void {
    if (GeneralSettings.current.swipeSwitchTabs) return;
    if (!this.visible || !this.homeResolved || this.rankingMode || this.categorySheetVisible || this.homeSourceMenuVisible || this.homeFilterMenuVisible ||
      this.isRefreshing || this.openingCarouselBook) return;
    if (Math.abs(event.offsetX) < 48 || Math.abs(event.offsetX) <= Math.abs(event.offsetY) * 1.2) return;
    const next: number = this.selectedCategoryIndex + (event.offsetX < 0 ? 1 : -1);
    if (next < CATEGORY_OVERVIEW_INDEX || next >= this.homeCategories.length) return;
    if (next === CATEGORY_OVERVIEW_INDEX) this.showCategoryOverview();
    else this.switchCategory(next);
  }

  private showCategoryOverview(): void {
    this.homeSourceMenuVisible = false;
    this.homeFilterMenuVisible = false;
    this.updateHomeMenuBottomInset();
    this.categorySheetVisible = true;
  }

  private updateHomeMenuBottomInset(): void {
    let bottom: number = this.bottomTabInset + (this.miniPlayerVisible ? 56 : 0);
    if (this.miniPlayerVisible) {
      try {
        const context = this.getUIContext();
        const viewport = PlayerDragTransition.measure(context, 'home-page-layout');
        const mini = PlayerDragTransition.measure(context, 'mini-player-bar');
        if (viewport.isValid() && mini.isValid() && mini.topPx >= viewport.topPx &&
          mini.leftPx < viewport.leftPx + viewport.widthPx &&
          mini.leftPx + mini.widthPx > viewport.leftPx) {
          bottom = Math.max(this.bottomTabInset, context.px2vp(viewport.topPx + viewport.heightPx - mini.topPx));
        }
      } catch (_error) {
        // 首帧未挂载播放栏时，先按底部导航栏和播放栏高度预留空间。
      }
    }
    this.homeMenuBottomInset = bottom;
  }

  @Monitor('bottomTabInset', 'miniPlayerVisible')
  private onHomeMenuBottomChanged(): void {
    this.updateHomeMenuBottomInset();
  }

  @Computed
  get homeCategoryMenuTopInset(): number {
    return this.topSafeVp + SEARCH_FIELD_ROW_HEIGHT + this.homeChannelHeight + AppSpace.Xs;
  }

  @Computed
  get homeCategoryMenuHeight(): number {
    const available: number = this.homeSourceMenuViewportHeight - this.homeCategoryMenuTopInset -
      Math.max(this.bottomTabInset, this.homeMenuBottomInset) - AppSpace.Xs * 3;
    return Math.max(1, Math.min(ImmersiveMenu.height(this.homeSourceMenuViewportHeight), available));
  }

  private async selectHomeFilter(control: LocalRuleControl, value: string): Promise<void> {
    const source = this.currentSource;
    const active = this.homeFilters.find((item: LocalRuleControl): boolean => item.id === control.id);
    // 分类选项已就绪即可切换；推荐书单仍在加载时不锁入口。
    if (source === undefined || this.savingHomeFilter ||
      active === undefined || active.value === value || !active.optionValues.includes(value)) return;
    this.savingHomeFilter = true;
    const previous = active.value;
    active.value = value;
    try {
      // 复用书源设置保存动作；其变更事件负责清空旧分类并重新加载首页。
      await LocalRulePanelService.act(source, active, this.homeFilters, false);
    } catch (error) {
      active.value = previous;
      this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
      hilog.error(DOMAIN, TAG, 'selectHomeFilter failed: %{public}s', String(error));
    } finally {
      this.savingHomeFilter = false;
    }
  }

  @LocalBuilder
  private buildCategorySheet(): void {
    Column() {
      HomeCategorySheet({
        categories: this.homeCategories, loading: this.loadingHome,
        selectedUrl: this.homeCategories[this.selectedCategoryIndex]?.url ?? '',
        selectedGroup: this.homeCategories[this.selectedCategoryIndex]?.group ?? '',
        onClose: (): void => { this.categorySheetVisible = false; },
        onSelect: (category: HomeSourceCategory): void => {
          this.categorySheetVisible = false;
          this.switchCategoryByUrl(category.url, category.group);
        }
      })
    }.width(ImmersiveMenu.width(this.homeSourceMenuViewportWidth - this.leftSafeVp - this.rightSafeVp, 560))
      .height(this.homeCategoryMenuHeight)
      .constraintSize({ maxWidth: '100%' }).onTouch(ImmersiveMenu.keepOpen)
  }

  /** 切换首页入口（-1=推荐，其他值为榜单或具体分类）。 */
  private async switchCategory(index: number, forceReload: boolean = false): Promise<void> {
    if (this.selectedCategoryIndex === index && !forceReload) return;
    this.homeGen++;
    if (!forceReload) this.selectCategoryTab(index);
    this.categoryLoadOnReachEnd = false;
    this.loadingHome = false;
    this.categoryLoading = false;
    if (index === -1) {
      this.categoryBooks = [];
      this.categoryDS.setBooks([]);
      if (this.homeBlocks.length === 0) await this.loadHomeBlocks();
      return;
    }
    const category = this.homeCategories[index];
    const source = this.currentSource;
    if (category === undefined || source === undefined) return;
    if (!forceReload) {
      this.categoryBooks = [];
      this.categoryDS.setBooks([]);
    }
    this.categoryError = '';
    this.categoryHasMore = true;
    this.categoryNextUrl = category.url;
    this.categoryNextPage = 1;
    await this.loadCategoryPage(false, !forceReload);
  }

  private async loadCategoryPage(append: boolean, animateEntrance: boolean = false): Promise<void> {
    const source = this.currentSource;
    if (source === undefined || this.selectedCategoryIndex < 0 || this.categoryLoading ||
      !this.categoryHasMore || !this.categoryNextUrl) return;
    const generation = this.homeGen;
    const pageNumber = this.categoryNextPage;
    this.categoryLoadOnReachEnd = false;
    this.categoryLoading = true;
    this.categoryError = '';
    try {
      const page: ExploreFetchResult = await BookSourceService.getExploreBooksByUrl(
        source, this.categoryNextUrl, pageNumber);
      if (generation !== this.homeGen) return;
      const newBooks: Book[] = [];
      const seen = new Set<string>(append ? this.categoryBooks.map((book: Book): string => book.bookUrl) : []);
      for (const item of page.books) {
        if (seen.has(item.bookUrl)) continue;
        seen.add(item.bookUrl);
        newBooks.push(this.homeBookFromResult(item));
      }
      this.categoryBooks = append ? this.categoryBooks.concat(newBooks) : newBooks;
      if (append) {
        this.categoryDS.appendBooks(newBooks);
      } else {
        this.categoryDS.setBooks(newBooks.slice());
      }
      if (animateEntrance) this.animateContentEntrance();
      this.categoryNextUrl = page.nextUrl;
      this.categoryNextPage = page.nextPage ?? (pageNumber + 1);
      this.categoryHasMore = page.nextUrl.length > 0 && newBooks.length > 0;
      if (this.categoryBooks.length === 0) this.categoryError = $r('app.string.home_source_empty');
      CoverPrefetcher.prefetchMany(newBooks.map((book: Book): string => book.cover)
        .filter((cover: string): boolean => cover.startsWith('http')), 16);
    } catch (error) {
      if (generation !== this.homeGen) return;
      this.categoryError = append ? $r('app.string.home_category_more_failed') :
        $r('app.string.home_source_category_failed');
      hilog.error(DOMAIN, TAG, 'loadCategoryPage failed: %{public}s', String(error));
    } finally {
      if (generation === this.homeGen) this.categoryLoading = false;
    }
  }

  /** 通过 URL 切换分类 */
  private async switchCategoryByUrl(url: string, group?: string): Promise<void> {
    const index = this.homeCategories.findIndex(cat => cat.url === url && (group === undefined || cat.group === group));
    if (index !== -1) {
      await this.switchCategory(index);
    }
  }

  private isCategorySelected(cat: HomeSourceCategory): boolean {
    if (this.selectedCategoryIndex < 0) return false;
    const selected = this.homeCategories[this.selectedCategoryIndex];
    return selected && selected.url === cat.url && selected.group === cat.group;
  }

  private toggleCategoryLayout(): void {
    this.categoryLoadOnReachEnd = false;
    this.contentScroller.scrollEdge(Edge.Top);
    this.categoryListMode = !this.categoryListMode;
  }

  @Local coverState: OneShotCoverState = OneShotTransitionCoordinator.getInstance().coverState;
  @Local openingCarouselBook: boolean = false;

  private async openCoverBook(r: SearchResult, nodeId: string, radius: number): Promise<void> {
    if (this.openingCarouselBook) return;
    this.openingCarouselBook = true;
    const categoryIndex = this.selectedCategoryIndex;
    const coordinator = OneShotTransitionCoordinator.getInstance();
    try {
      const book = this.homeBookFromResult(r);
      await coordinator.captureAsync(this.getUIContext(), book.id, nodeId, radius);
      if (!this.visible || this.selectedCategoryIndex !== categoryIndex) {
        coordinator.discardPending();
        return;
      }
      this.openBook(book);
    } finally {
      this.openingCarouselBook = false;
    }
  }

  private async openCarouselBook(r: SearchResult, nodeId: string, radius: number): Promise<void> {
    if (this.openingCarouselBook) return;
    this.openingCarouselBook = true;
    const coordinator = OneShotTransitionCoordinator.getInstance();
    try {
      const book = this.homeBookFromResult(r);
      // 同步截图会等待 GPU 回读，轮播封面较大时会堵住点击所在的 UI 帧。
      await coordinator.captureAsync(this.getUIContext(), book.id, nodeId, radius);
      if (!this.visible || this.selectedCategoryIndex !== -1) {
        coordinator.discardPending();
        return;
      }
      this.openBook(book);
    } finally {
      this.openingCarouselBook = false;
    }
  }

  private homeBookId(r: SearchResult): string {
    return HomeBookMapper.id(r);
  }

  private homeBookFromResult(r: SearchResult): Book {
    return HomeBookMapper.toCachedBook(r);
  }

  private openBook(book: Book): void {
    SearchCache.put(book);
    OneShotTransitionCoordinator.getInstance().expandHomeDetail(book.id);
    this.onBookTap(book.id);
  }

  private collectCarouselBooks(blocks: HomeBlockSection[]): SearchResult[] {
    const books: SearchResult[] = [];
    const seen = new Set<string>();
    // 优先使用封面推荐板块，其余板块补足；内容始终来自当前首页源。
    const ordered = blocks.filter((block: HomeBlockSection): boolean => block.layout === 'horizontal')
      .concat(blocks.filter((block: HomeBlockSection): boolean => block.layout !== 'horizontal'));
    for (const block of ordered) {
      for (const book of block.books) {
        const key = `${book.sourceUrl}#${book.bookUrl}`;
        if (!book.bookUrl || !book.coverUrl.startsWith('http') || seen.has(key)) continue;
        seen.add(key);
        books.push(book);
        if (books.length === 6) return books;
      }
    }
    return books;
  }

  private isFeaturedBlock(block: HomeBlockSection): boolean {
    // 分批插入会改变顺序，LazyForEach 已挂载项的旧 index 不能决定首板块。
    return this.homeBlocks.length > 0 && this.homeBlockKey(block) === this.homeBlockKey(this.homeBlocks[0]);
  }

  private homeBlockKey(block: HomeBlockSection): string {
    return `${block.sourceUrl}#${block.moreUrl}#${block.title}`;
  }

  private homeCoverDataSource(block: HomeBlockSection): HomeRecommendationDataSource<SearchResult> {
    return this.homeCoverDataSources.get(this.homeBlockKey(block)) ?? this.emptyHomeCoverDataSource;
  }

  private updateHomeBlocks(blocks: HomeBlockSection[]): void {
    if (blocks.length === this.homeBlocks.length &&
      blocks.every((block: HomeBlockSection, index: number): boolean => block === this.homeBlocks[index])) return;
    const sources: Map<string, HomeRecommendationDataSource<SearchResult>> = new Map();
    for (const block of blocks) {
      const key = this.homeBlockKey(block);
      const source = this.homeCoverDataSources.get(key) ?? new HomeRecommendationDataSource<SearchResult>();
      const previous = this.homeBlocks.find((item: HomeBlockSection): boolean => this.homeBlockKey(item) === key);
      if (previous?.books !== block.books) source.setItems(block.books);
      sources.set(key, source);
    }
    this.homeCoverDataSources = sources;
    // 分页只在数据更新时计算，返回精品推荐时复用同一个数据源。
    if (this.homeBlocks[0]?.books !== blocks[0]?.books) {
      this.featuredPageDataSource.setItems(this.featuredPages(blocks.length > 0 ? blocks[0].books : []));
    }
    this.homeBlocks = blocks;
    const carousel = this.collectCarouselBooks(blocks);
    if (carousel.length !== this.carouselBooks.length ||
      carousel.some((book: SearchResult, index: number): boolean => book !== this.carouselBooks[index])) {
      this.carouselBooks = carousel;
      this.carouselCover = carousel[0]?.coverUrl ?? '';
    }
    this.homeBlockDataSource.setBlocks(blocks);
  }

  private updateMoreRecommendations(books: SearchResult[]): void {
    if (this.moreRecommendations === books || (books.length === this.moreRecommendations.length &&
      books.every((book: SearchResult, index: number): boolean => book === this.moreRecommendations[index]))) return;
    this.moreRecommendations = books;
    this.rebuildMoreRecommendationRows();
  }

  @Monitor('viewportWidth', 'leftSafeVp', 'rightSafeVp')
  private onMoreRecommendationWidthChanged(): void {
    const columns: number = this.contentWidth >= AdaptiveLayout.MEDIUM_WIDTH ? 2 : 1;
    if (columns === this.moreRecommendationColumns) return;
    this.moreRecommendationColumns = columns;
    this.rebuildMoreRecommendationRows(true);
  }

  private rebuildMoreRecommendationRows(regroup: boolean = false): void {
    const rows: SearchResult[][] = [];
    for (let index: number = 0; index < this.moreRecommendations.length; index += this.moreRecommendationColumns) {
      const row = this.moreRecommendations.slice(index, index + this.moreRecommendationColumns);
      const previous = this.moreRecommendationDataSource.getData(rows.length);
      rows.push(previous !== undefined && row.length === previous.length &&
        row.every((book: SearchResult, column: number): boolean => book === previous[column]) ? previous : row);
    }
    if (regroup) this.moreRecommendationDataSource.setItems(rows);
    else this.moreRecommendationDataSource.updateItems(rows);
  }

  private moreRecommendationRowKey(books: SearchResult[]): string {
    return JSON.stringify(books.map((book: SearchResult): string => `${book.sourceUrl}#${book.bookUrl}`));
  }

  /** 首板块按每页三条分组，横向切换时保留稳定的书籍顺序。 */
  private featuredPages(books: SearchResult[]): SearchResult[][] {
    const pages: SearchResult[][] = [];
    let page: SearchResult[] = [];
    for (const book of books) {
      page.push(book);
      if (page.length === FEATURED_PAGE_SIZE) {
        pages.push(page);
        page = [];
      }
    }
    if (page.length > 0) {
      pages.push(page);
    }
    return pages;
  }

  private featuredPageKey(pageBooks: SearchResult[]): string {
    if (pageBooks.length === 0) return 'featured-empty';
    const firstBook = pageBooks[0];
    return `${firstBook.sourceUrl}#${firstBook.bookUrl}`;
  }

  /** 外层移动整个头部，Tab 吸顶后才把滚动交给内容列表。 */
  @Local isAtContentTop: boolean = true;
  @Local isSearchCollapsed: boolean = false;
  @Local viewportWidth: number = 360;
  @Local contentHeight: number = 800;
  @Local headerScrollOffset: number = 0;

  @Computed
  get contentWidth(): number {
    return Math.max(1, this.viewportWidth - this.leftSafeVp - this.rightSafeVp);
  }

  @Computed
  get homeCategoryNavHeight(): number {
    return CATEGORY_NAV_ROW_HEIGHT + ((this.homeFilters.length > 0 || this.homeChannels.length > 1) ? CATEGORY_NAV_ROW_HEIGHT : 0);
  }

  @Computed
  get homeChannelHeight(): number {
    return this.homeCategoryNavHeight - CATEGORY_NAV_ROW_HEIGHT;
  }

  @Computed
  get carouselFullHeight(): number {
    if (this.loadingHome && this.homeBlocks.length === 0) {
      return homeCoverCarouselHeight();
    }
    if (this.carouselBooks.length === 0) return 0;
    return homeCoverCarouselHeight();
  }

  @Computed
  get carouselPanelHeight(): number {
    return this.carouselLayoutExpansion * this.carouselFullHeight;
  }

  @Computed
  get carouselViewportOpacity(): number {
    // Tab 吸顶时封面底部仍位于透明状态栏内，最后 64vp 淡出，连阴影一起退出。
    if (this.isSearchCollapsed) return 0;
    const remaining: number = SEARCH_FIELD_ROW_HEIGHT + this.homeChannelHeight +
      this.carouselFullHeight - this.headerScrollOffset;
    return Math.max(0, Math.min(1, remaining / HOME_CAROUSEL_SCROLL_FADE_DISTANCE));
  }

  @Computed
  get headerScrollRange(): number {
    return SEARCH_FIELD_ROW_HEIGHT + this.homeChannelHeight + this.carouselPanelHeight;
  }

  @Computed
  get carouselScrollEffectEnabled(): boolean {
    // 外层只模糊经过顶部的轮播；无轮播或 Tab 已吸顶时，模糊由内层导航接管。
    return this.carouselPanelHeight > 0.5 && !this.isSearchCollapsed;
  }

  @Computed
  get topBlurExtraHeight(): number {
    // 模糊尾部止于尚未吸顶的 Tab 上方；吸顶后的内容模糊由 Tab 所在标题栏接管。
    if (!this.carouselScrollEffectEnabled) return 0;
    return Math.min(32, Math.max(0, this.headerScrollRange - this.headerScrollOffset));
  }

  @Computed
  get searchTitleBarContent(): TitleBarContentOptions {
    const content: TitleBarContentOptions = {
      title: { mainTitle: '' },
      stackBuilder: this.searchTitleBarBuilder
    };
    if (PlatformCompat.supports(26)) {
      const searchBuilder: BuilderOptions = { builder: this.searchTitleBarBuilder, updated: false };
      content.stackBuilderContent = searchBuilder;
    }
    return content;
  }

  @Computed
  get homeTitleBarContent(): TitleBarContentOptions {
    const bottom: BottomBuilderParams = {
      builder: this.homeNavigationBottomBuilder,
      height: this.carouselFullHeight + this.homeCategoryNavHeight
    };
    const content: TitleBarContentOptions = {
      title: { mainTitle: '' },
      bottomBuilder: bottom
    };
    if (PlatformCompat.supports(26)) {
      // 数据或尺寸变化时保留搜索和标签节点；滚动不改变标题栏高度或构建函数。
      const bottomBuilder: BuilderOptions = { builder: this.homeNavigationBottomBuilder, updated: false };
      bottom.builderContent = bottomBuilder;
    }
    return content;
  }

  private syncHeaderScrollState(): void {
    try {
      const y: number = this.headerScroller.currentOffset().yOffset;
      this.headerScrollOffset = Math.max(0, Math.min(this.headerScrollRange, y));
      const nextAtTop: boolean = y <= 0.5;
      // 主导航双击使外层回顶时，也归零内层列表；手势下滑由 SELF_FIRST 保证先回内容顶部。
      const scroller = this.selectedCategoryIndex === -1 ? this.recommendationScroller : this.contentScroller;
      if (nextAtTop && scroller.currentOffset().yOffset > 0.5) {
        scroller.scrollEdge(Edge.Top);
      }
      const nextCollapsed: boolean = y >= this.headerScrollRange - 0.5;
      if (nextAtTop !== this.isAtContentTop) {
        this.isAtContentTop = nextAtTop;
      }
      if (nextCollapsed !== this.isSearchCollapsed) {
        this.isSearchCollapsed = nextCollapsed;
      }
    } catch (_e) {
      this.isAtContentTop = true;
      this.isSearchCollapsed = false;
      this.headerScrollOffset = 0;
    }
  }

  private resetSearchCollapse(): void {
    this.isAtContentTop = true;
    this.isSearchCollapsed = false;
    this.headerScrollOffset = 0;
  }

  private isHomeSourceSelected(source: LocalRuleSource): boolean {
    return !this.generalSettings.aggregateHome && !this.rankingMode && source.bookSourceUrl === this.currentSource?.bookSourceUrl;
  }

  private openHomeSourceSettings(sourceUrl: string): void {
    if (!sourceUrl || this.savingHomeSource) return;
    this.homeSourceMenuVisible = false;
    this.onSourceSettings(sourceUrl);
  }

  @Computed
  get homeSourceMenuWidth(): number {
    return ImmersiveMenu.width(this.homeSourceMenuViewportWidth - this.leftSafeVp - this.rightSafeVp,
      this.homeSourceMenuColumns === 2 ? 640 : 248);
  }

  @Computed
  get homeSourcePopupWidth(): number {
    const sideMargin: number = AppSpace.Md + Math.max(this.leftSafeVp, this.rightSafeVp);
    return Math.max(1, Math.min(720, this.homeSourceMenuViewportWidth - sideMargin * 2));
  }

  @Computed
  get homeSourceMenuHeight(): number {
    return ImmersiveMenu.height(this.homeSourceMenuViewportHeight, 620);
  }

  @Computed
  get homeSourceMenuListMaxHeight(): number {
    const rows = Math.ceil(this.homeSourceMatchCount / this.homeSourceMenuColumns);
    const contentHeight = rows * HOME_SOURCE_MENU_ITEM_HEIGHT + Math.max(0, rows - 1) * AppSpace.Sm;
    return Math.min(contentHeight, Math.max(HOME_SOURCE_MENU_ITEM_HEIGHT,
      this.homeSourceMenuHeight - HOME_SOURCE_MENU_ITEM_HEIGHT - SEARCH_FIELD_HEIGHT - AppSpace.Xs * 4));
  }

  private async changeHomeSourceMenuColumns(columns: number): Promise<void> {
    if (this.homeSourceMenuColumns === columns || this.savingHomeSourceMenuColumns) return;
    const previous: number = this.homeSourceMenuColumns;
    this.homeSourceMenuColumns = columns;
    this.savingHomeSourceMenuColumns = true;
    this.scrollHomeSourceMenuToSelection();
    try {
      await PreferenceService.setHomeSourceMenuColumns(columns);
    } catch (_error) {
      this.homeSourceMenuColumns = previous;
      this.scrollHomeSourceMenuToSelection();
      this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
    } finally {
      this.savingHomeSourceMenuColumns = false;
    }
  }

  private homeSourceKindLabel(index: number): Resource {
    if (index === 1) return $r('app.string.home_source_kind_audio');
    if (index === 2) return $r('app.string.home_source_kind_text');
    if (index === 3) return $r('app.string.home_source_kind_comic');
    return $r('app.string.home_source_kind_all');
  }

  @Local homeSourceKindMenuVisible: boolean = false;

  @LocalBuilder
  buildHomeSourceKindMenu() {
    Column({ space: AppSpace.Xs }) {
      ForEach([0, 1, 2, 3], (index: number) => {
        Row({ space: AppSpace.Xs }) {
          Text(this.homeSourceKindLabel(index)).fontSize(AppFont.Body)
            .fontColor($r('sys.color.font_primary')).layoutWeight(1)
          if (index === this.homeSourceKind) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
              .flexShrink(0)
          }
        }.width('100%').height(48).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
          .borderRadius(AppRadius.Xl - AppSpace.Xs)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .accessibilitySelected(index === this.homeSourceKind)
          .onClick((): void => {
            this.homeSourceKind = index;
            this.homeSourceKindMenuVisible = false;
            this.filterHomeSources(this.homeSourceKeyword);
          })
      }, (index: number): string => index.toString())
    }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
  }

  private filterHomeSources(value: string, resetPosition: boolean = true): void {
    this.homeSourceKeyword = value;
    const keyword = value.trim().toLowerCase();
    const matches = this.homeSources.filter((source: LocalRuleSource): boolean =>
      (this.homeSourceKind === 0 || (this.homeSourceKind === 1 && source.isAudio()) ||
        (this.homeSourceKind === 2 && source.isText() && !source.isComic()) ||
        (this.homeSourceKind === 3 && source.isComic())) &&
      (source.bookSourceName.toLowerCase().includes(keyword) ||
      source.bookSourceUrl.toLowerCase().includes(keyword) ||
      source.bookSourceGroup.toLowerCase().includes(keyword)));
    this.homeSourceMenuData.setItems(matches);
    this.homeSourceMatchCount = matches.length;
    if (resetPosition) this.homeSourceMenuScroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  /** 完整来源列表只用于切源菜单，不进入首页初始化或底栏切换路径。 */
  private async loadHomeSourceMenu(): Promise<void> {
    this.filterHomeSources('', false);
    const revision = SourceDataService.getInvalidationCounter();
    if (this.homeSourcesRevision === revision || this.loadingHomeSources) return;
    const serial = ++this.homeSourceMenuSerial;
    this.loadingHomeSources = true;
    try {
      const sources = await HomeSourceService.getSources();
      if (serial !== this.homeSourceMenuSerial) return;
      // 查询期间发生导入或删除时，不把过期列表记录为当前版本。
      if (revision !== SourceDataService.getInvalidationCounter()) {
        this.homeSources = [];
        this.filterHomeSources(this.homeSourceKeyword, false);
        return;
      }
      this.homeSources = sources;
      this.homeSourcesRevision = revision;
      this.homeSourceIndex = sources.findIndex((source: LocalRuleSource): boolean =>
        source.bookSourceUrl === this.currentSource?.bookSourceUrl);
      this.filterHomeSources(this.homeSourceKeyword, false);
    } catch (_error) {
      this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
    } finally {
      if (serial === this.homeSourceMenuSerial) {
        this.loadingHomeSources = false;
        this.scrollHomeSourceMenuToSelection();
      }
    }
  }

  private scrollHomeSourceMenuToSelection(): void {
    this.getUIContext().postFrameCallback(new HomeLayoutReadyFrame((): void => {
      if (!this.homeSourceMenuVisible || this.loadingHomeSources ||
        this.homeSourceKeyword.length > 0 || this.homeSourceKind !== 0 || this.homeSourceMatchCount === 0) return;
      this.homeSourceMenuScroller.scrollToIndex(this.rankingMode ? 0 : Math.max(0, this.homeSourceIndex),
        false, this.rankingMode ? ScrollAlign.START : ScrollAlign.CENTER);
    }));
  }

  private homeSourceMenuOptions(): CustomPopupOptions {
    const options: CustomPopupOptions = {
      builder: (): void => { this.buildHomeSourceMenu(); },
      placement: Placement.Bottom,
      width: this.homeSourcePopupWidth,
      radius: AppRadius.Xl,
      enableArrow: false,
      targetSpace: AppSpace.Xs,
      autoCancel: true,
      focusable: true,
      showInSubWindow: false,
      popupColor: AppMaterial.SheetBackground,
      onStateChange: (event): void => {
        this.homeSourceMenuVisible = event.isVisible;
        if (event.isVisible) this.scrollHomeSourceMenuToSelection();
        else this.homeSourceKindMenuVisible = false;
      }
    };
    if (PlatformCompat.immersiveMaterial) {
      options.backgroundBlurStyle = BlurStyle.NONE;
      options.systemMaterial = AppMaterial.Sheet;
    } else {
      options.backgroundBlurStyle = AppMaterial.SheetBlur;
    }
    return options;
  }

  @LocalBuilder
  buildHomeSourceMenu() {
    Column({ space: AppSpace.Xs }) {
      Row({ space: AppSpace.Xs }) {
        Row({ space: AppSpace.Xs }) {
          Text($r('app.string.ranking_home')).fontSize(AppFont.Body)
            .fontColor($r('sys.color.font_primary')).layoutWeight(1)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.rankingMode && !this.generalSettings.aggregateHome) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
              .width(20).flexShrink(0)
          }
        }.layoutWeight(1).height(HOME_SOURCE_MENU_ITEM_HEIGHT).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
          .borderRadius(AppRadius.Xl - AppSpace.Xs)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .accessibilitySelected(this.rankingMode && !this.generalSettings.aggregateHome)
          .onClick(async (): Promise<void> => {
            this.homeSourceMenuVisible = false;
            try {
              await PreferenceService.setAggregateHome(false);
              await PreferenceService.setHomeSourceUrl(RankingService.HOME_URL);
            } catch (_error) {
              this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
            }
          })
        Row({ space: AppSpace.Xxs }) {
          Text($r('app.string.settings_aggregate_home')).fontSize(AppFont.Body)
            .fontColor($r('sys.color.font_primary')).layoutWeight(1)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.generalSettings.aggregateHome) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
              .width(20).flexShrink(0)
          }
        }.layoutWeight(1).height(HOME_SOURCE_MENU_ITEM_HEIGHT).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
          .borderRadius(AppRadius.Xl - AppSpace.Xs)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .accessibilitySelected(this.generalSettings.aggregateHome)
          .onClick((): void => {
            this.homeSourceMenuVisible = false;
            PreferenceService.setAggregateHome(true).catch((): void => {
              this.showHomeSourceToast($r('app.string.rule_source_operation_failed'));
            });
          })
        Button({ type: ButtonType.Circle }) {
          ThemeIconComponent({ role: this.homeSourceMenuColumns === 1 ? ThemeIconRole.Grid : ThemeIconRole.List,
            symbol: this.homeSourceMenuColumns === 1 ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.list_bullet'),
            iconSize: 22, tint: AppTheme.IconPrimary })
        }
          .width(40).height(40).flexShrink(0)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
          .enabled(!this.savingHomeSourceMenuColumns)
          .id('home-source-menu-layout')
          .accessibilityText(this.homeSourceMenuColumns === 1 ?
            $r('app.string.home_source_menu_switch_two_columns') : $r('app.string.home_source_menu_switch_one_column'))
          .onClick((): void => {
            this.changeHomeSourceMenuColumns(this.homeSourceMenuColumns === 1 ? 2 : 1);
          })
        Button({ type: ButtonType.Circle }) {
          ThemeIconComponent({ role: ThemeIconRole.Filter, symbol: $r('sys.symbol.funnel'), iconSize: 22,
            tint: this.homeSourceKind > 0 ? AppColor.Brand : AppTheme.IconPrimary })
        }.width(40).height(40).flexShrink(0).backgroundColor($r('sys.color.comp_background_tertiary'))
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
          .accessibilityText($r('app.string.record_content_filter'))
          .accessibilityDescription(this.homeSourceKindLabel(this.homeSourceKind))
          .onClick((): void => { this.homeSourceKindMenuVisible = !this.homeSourceKindMenuVisible; })
          .id('home-source-menu-kind')
      }.width('100%').height(HOME_SOURCE_MENU_ITEM_HEIGHT)
      Search({ value: this.homeSourceKeyword, placeholder: $r('app.string.rule_source_search_placeholder') })
        .width('100%').height(40).margin(0)
        .borderRadius(AppRadius.Xl - AppSpace.Xs)
        .fontColor($r('sys.color.font_primary'))
        .placeholderColor(AppTheme.TextTertiary)
        .onChange((value: string): void => this.filterHomeSources(value))
      if (this.homeSourceKindMenuVisible) {
        this.buildHomeSourceKindMenu()
      } else if (this.loadingHomeSources) {
        Row() {
          InfinityLoadingIndicator({ indicatorSize: 24 })
        }.width('100%').height(64).justifyContent(FlexAlign.Center)
      } else if (this.homeSourceMatchCount === 0) {
        Text($r('app.string.rule_source_no_match'))
          .fontSize(14).fontColor($r('sys.color.font_secondary'))
          .width('100%').height(64).textAlign(TextAlign.Center)
      } else {
        List({ space: AppSpace.Sm, scroller: this.homeSourceMenuScroller,
          initialIndex: this.rankingMode || this.homeSourceKeyword.length > 0 || this.homeSourceKind !== 0 ? 0 : Math.max(0, this.homeSourceIndex) }) {
          LazyForEach(this.homeSourceMenuData, (source: LocalRuleSource) => {
            ListItem() {
              Row() {
                Row({ space: AppSpace.Xxs }) {
                  Text(source.bookSourceName)
                    .fontSize(AppFont.Body).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor($r('sys.color.font_primary')).layoutWeight(1)
                  if (this.isHomeSourceSelected(source)) {
                    SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
                      .width(20).flexShrink(0)
                  }
                }.layoutWeight(1).height(HOME_SOURCE_MENU_ITEM_HEIGHT).padding({ left: AppSpace.Sm, right: 0 })
                  .enabled(!this.savingHomeSource)
                  .onClick((): void => {
                    this.homeSourceMenuVisible = false;
                    this.selectHomeSource(this.homeSources.findIndex((item: LocalRuleSource): boolean =>
                      item.bookSourceUrl === source.bookSourceUrl));
                  })
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(24).fontColor([AppColor.Brand])
                    .width(24).height(24)
                    .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
                }
                .width(28).height(HOME_SOURCE_MENU_ITEM_HEIGHT).flexShrink(0)
                .backgroundColor(Color.Transparent)
                .enabled(!this.savingHomeSource)
                .accessibilityText($r('app.string.home_source_open_settings'))
                .accessibilityDescription(source.bookSourceName)
                .onClick((): void => this.openHomeSourceSettings(source.bookSourceUrl))
              }
                .width('100%').height(HOME_SOURCE_MENU_ITEM_HEIGHT)
                .borderRadius(AppRadius.Xl - AppSpace.Xs)
                .backgroundColor($r('sys.color.comp_background_tertiary'))
                .accessibilitySelected(this.isHomeSourceSelected(source))
            }
          }, (source: LocalRuleSource): string => source.bookSourceUrl)
        }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
          .constraintSize({ maxHeight: this.homeSourceMenuListMaxHeight })
          .lanes(this.homeSourceMenuColumns, AppSpace.Sm).scrollBar(BarState.Off)
      }
    }.width('100%')
      .constraintSize({ maxWidth: '100%', maxHeight: this.homeSourceMenuHeight }).padding(AppSpace.Xs)
      .onTouch(ImmersiveMenu.keepOpen)
      .id('home-source-menu')
  }

  /** 标题栏主区域：放入 Navigation 生效范围，启用原生沉浸光感。 */
  @LocalBuilder
  buildSearchTitleBar() {
    Row({ space: AppSpace.Sm }) {
      HomeSearchEntry({ onSearchTap: (): void => this.onSearchTap() }).layoutWeight(1)

      Text(this.generalSettings.aggregateHome ? $r('app.string.settings_aggregate_home') :
        this.rankingMode ? $r('app.string.ranking_home') : this.homeSourceName || $r('app.string.home_source_setting'))
        .fontSize(13).fontWeight(FontWeight.Medium)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(AppColor.Brand)
        .width(LayoutPolicy.wrapContent)
        .constraintSize({ maxWidth: '45%' })
        .height(SEARCH_FIELD_HEIGHT)
        .padding({ left: AppSpace.Sm, right: AppSpace.Sm })
        .borderRadius(AppRadius.Pill)
        .backgroundColor(Color.Transparent)
        .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
        .enabled(!this.savingHomeSource)
        .accessibilityDescription($r('app.string.home_source_setting'))
        .onClick((): void => {
          this.homeSourceMenuVisible = !this.homeSourceMenuVisible;
          if (this.homeSourceMenuVisible) this.loadHomeSourceMenu();
        })

    }
    .width('100%')
    .height(SEARCH_FIELD_ROW_HEIGHT)
    // 全宽标题栏作为锚点：单列、双列均与底部导航栏对齐。
    .bindPopup(this.homeSourceMenuVisible, this.homeSourceMenuOptions())
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
    .alignItems(VerticalAlign.Center)
    .backgroundColor(Color.Transparent)
    // 原生显隐只负责收起标题区域；自定义搜索内容同步移动，避免到阈值才原地消失。
    // 全网榜单由 RankingHomePage 的滚动容器统一控制搜索前景。
    .translate({ y: this.rankingMode || this.generalSettings.aggregateHome ? 0 : -Math.min(SEARCH_FIELD_ROW_HEIGHT, this.headerScrollOffset) })
    .opacity(this.rankingMode || this.generalSettings.aggregateHome ? 1 : Math.max(0, Math.min(1, (SEARCH_FIELD_ROW_HEIGHT - this.headerScrollOffset) / 24)))
    .visibility(!this.generalSettings.aggregateHome && !this.rankingMode && this.headerScrollOffset >= SEARCH_FIELD_ROW_HEIGHT - 0.5
      ? Visibility.Hidden : Visibility.Visible)
  }

  /** 位于分类 Tab 下方、推荐内容上方的下拉刷新指示器。 */
  @Builder
  pullRefreshIndicator() {
    Row() {
      if (this.isRefreshing) {
        InfinityLoadingIndicator({ indicatorSize: 24 })
      } else {
        Progress({
          value: Math.min(100, this.refreshPullOffset / HOME_REFRESH_TRIGGER_DISTANCE * 100),
          total: 100,
          type: ProgressType.Ring
        })
          .width(24)
          .height(24)
          .color(AppColor.Brand)
          .backgroundColor(Color.Transparent)
          .style({ strokeWidth: 2, enableSmoothEffect: false })
      }
    }
    .width('100%')
    .height(this.refreshPullOffset)
    .justifyContent(FlexAlign.Center)
    .opacity(Math.min(1, this.refreshPullOffset / 24))
    .clip(true)
  }

  @Builder
  emptyRefreshIndicator() {
    Column().width(0).height(0)
  }

  private hasAppBackground(): boolean {
    if (AppTheme.resolve().custom) return AppTheme.pageBackground('home').mode !== 'theme';
    if (!AppAppearance.current.useLegacyThemeOverrides) return false;
    return this.appBackgrounds.revision >= 0 &&
      this.appBackgrounds.resolve(AppBackgroundScene.Home).preset !== 'theme';
  }

  build() {
    Stack() {
      if (this.generalSettings.aggregateHome || !AppTheme.ShowCoverBackdrop || this.hasAppBackground()) {
        ThemeBackgroundComponent({ appScene: AppBackgroundScene.Home })
      }
      if (this.generalSettings.aggregateHome) {
        AggregateHomePage({
          active: this.homeActive,
          statusBarContentColor: this.statusBarContentColor,
          bottomInset: this.bottomTabInset + (this.miniPlayerVisible ? 64 : 0),
          headerBuilder: (): void => this.buildSearchTitleBar(),
          onRankTouch: this.onRankTouch,
          onSearchTap: this.onSearchTap,
          onBookTap: this.onAggregateBookTap,
          onScrollerReady: this.onScrollerReady,
          onContentScroll: this.onContentScroll
        })
      } else if (!this.homeResolved) {
        InfinityLoadingIndicator({ indicatorSize: 28 })
      } else if (this.rankingMode) {
        RankingHomePage({ visible: this.visible, active: this.homeActive, bottomTabInset: this.bottomTabInset,
          customBackground: this.hasAppBackground(),
          headerBuilder: (): void => this.buildSearchTitleBar(), onBookTap: this.onRankingBookTap,
          onOpenReader: this.onOpenReader, onOpenHistory: this.onOpenHistory, onHistoryJump: this.onHistoryJump,
          onSearchTap: this.onSearchTap, onManageSources: this.onManageSources,
          onScrollerReady: this.onScrollerReady, onContentScroll: this.onContentScroll,
          onBackHandlerChange: (handler: (() => boolean) | undefined): void => { this.rankingBackHandler = handler; }
        })
      } else {
        this.buildSourceHome()
      }
    }.width('100%').height('100%').id('home-page-layout')
      .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions): void => {
        const width: number = Number(newSize.width);
        const height: number = Number(newSize.height);
        if (Number.isFinite(width) && width > 0) this.homeSourceMenuViewportWidth = width;
        if (Number.isFinite(height) && height > 0) {
          const windowHeight: number = WindowUtils.getWindowHeightVp();
          this.homeSourceMenuViewportHeight = windowHeight > 0 ? windowHeight : height;
        }
        this.updateHomeMenuBottomInset();
      })
      .onVisibleAreaChange([0, 1], (visible: boolean): void => {
        if (visible && this.lastSourceRevision !== SourceDataService.getInvalidationCounter()) this.reloadSource();
      })
  }

  @Builder
  buildSourceHome() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack({ alignContent: Alignment.TopStart }) {
        if (AppTheme.ShowCoverBackdrop && !this.hasAppBackground()) {
          RankingPosterBackground({ cover: this.carouselCover,
            suspended: !this.homeActive || this.openingCarouselBook || this.coverState.detailBookId.length > 0,
            imageHeight: this.contentHeight + this.topSafeVp + this.bottomSafeVp })
        }
      }
        .width('100%')
        .height('100%')
        .backgroundColor(!AppTheme.ShowCoverBackdrop || this.hasAppBackground() ? Color.Transparent : HomeTheme.BgNeutral)
        .clip(true)
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no')
        .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
          [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])

      // 固定视口的原生渐变模糊，搜索和轮播整体从其后方经过。
      HdsNavigation() {
        Refresh({ refreshing: $$this.isRefreshing, builder: this.emptyRefreshIndicator() }) {
          Scroll(this.headerScroller) {
            Column() {
              this.buildHomeNavigation()
            }
            .width('100%')
            .height(this.contentHeight + this.headerScrollRange)
            .clip(false)
            // 刷新位移独立于展开动画，避免覆盖原生弹簧的 translate。
            .translate({ y: -this.refreshPullOffset })
          }
          .width('100%')
          .height('100%')
          .scrollBar(BarState.Off)
          .enableScrollInteraction(!this.carouselTransitioning)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
          .clip(false)
          .onDidScroll((_x: number, y: number, state: ScrollState): void => {
              this.syncHeaderScrollState(); this.onContentScroll(y, state);
            })
        }
        .onRefreshing(() => this.handleHomeRefresh())
        .onOffsetChange((offset: number) => { this.refreshPullOffset = Math.max(0, offset); })
        .refreshOffset(HOME_REFRESH_TRIGGER_DISTANCE)
        .pullDownRatio(HOME_REFRESH_PULL_DOWN_RATIO)
        .pullToRefresh(this.isAtContentTop && !this.carouselTransitioning)
        .width('100%')
        .height('100%')
        .clip(false)
        .backgroundColor(Color.Transparent)
      }
      .titleBar({
        avoidLayoutSafeArea: true,
        content: this.searchTitleBarContent,
        style: {
          scrollEffectOpts: {
            enableScrollEffect: this.carouselScrollEffectEnabled,
            scrollEffectType: HdsCompat.scrollEffect
          },
          originalStyle: {
            backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: this.topBlurExtraHeight }
          },
          scrollEffectStyle: {
            backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: this.topBlurExtraHeight }
          },
          thermoCtrl: true,
          systemMaterialEffect: this.carouselScrollEffectEnabled ? HdsCompat.material : undefined
        }
      })
      .titleMode(HdsNavigationTitleMode.MINI)
      .mode(NavigationMode.Stack)
      .hideBackButton(true)
      .bindToScrollable([this.headerScroller])
      .dynamicHideTitleBar({
        hideTitleArea: true,
        hideBottomBuilder: true,
        hideStatusBar: false,
        mode: HideMode.SCROLL_UP_TO,
        hideRatio: 1.0
      })
      .systemBarStyle(
        { statusBarContentColor: this.statusBarContentColor },
        { statusBarContentColor: this.statusBarContentColor }
      )
      .backgroundColor(Color.Transparent)
      // 内容统一避让两侧挖孔；背景独立铺满，子组件只保留原有页面边距。
      .padding({ left: this.leftSafeVp, right: this.rightSafeVp })
    }
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions) => {
      const width: number = Number(newSize.width);
      if (Number.isFinite(width) && width > 0 && Math.abs(width - this.viewportWidth) > 1) {
        this.viewportWidth = width;
      }
      const height: number = Number(newSize.height);
      if (Number.isFinite(height) && height > 0 && Math.abs(height - this.contentHeight) > 1) {
        this.contentHeight = height;
      }
    })
    .onVisibleAreaChange([0, 1], (visible: boolean): void => {
      if (visible && this.lastSourceRevision !== SourceDataService.getInvalidationCounter()) this.reloadSource();
    })
    .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 24 }).tag('page-type-swipe')
      .onActionEnd((event: GestureEvent): void => this.handleCategorySwipe(event)))
    .onGestureJudgeBegin((info: GestureInfo): GestureJudgeResult =>
      info.tag === 'page-type-swipe' && GeneralSettings.current.swipeSwitchTabs ?
        GestureJudgeResult.REJECT : GestureJudgeResult.CONTINUE)
  }

  @Builder
  buildHomeNavigation() {
    HdsNavigation() {
      Column() {
        Column()
          .width('100%')
          .height(this.topSafeVp + SEARCH_FIELD_ROW_HEIGHT +
            this.carouselFullHeight + this.homeCategoryNavHeight)

        Stack({ alignContent: Alignment.Top }) {
          if (this.refreshPullOffset > 0) {
            this.pullRefreshIndicator()
          }
          // 推荐节点跨入口切换保留，避免恢复轮播时重新创建首屏书单、解码封面。
          this.buildHomeContent(true)
          this.buildHomeContent(false)
        }
        .width('100%')
        .height(Math.max(1, this.contentHeight - this.topSafeVp - CATEGORY_NAV_ROW_HEIGHT))
        .clip(false)
        .backgroundColor(Color.Transparent)
      }
      .width('100%')
    }
    .titleBar({
      avoidLayoutSafeArea: true,
      content: this.homeTitleBarContent,
      style: {
        scrollEffectOpts: {
          scrollEffectType: HdsCompat.scrollEffect
        },
        originalStyle: {
          backgroundStyle: { backgroundColor: Color.Transparent }
        },
        scrollEffectStyle: {
          backgroundStyle: { backgroundColor: Color.Transparent }
        },
        thermoCtrl: true,
        systemMaterialEffect: HdsCompat.material
      }
    })
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .hideBackButton(true)
    .systemBarStyle(
      { statusBarContentColor: this.statusBarContentColor },
      { statusBarContentColor: this.statusBarContentColor }
    )
    // 标题栏只响应吸顶后的内层滚动；外层原生移动整个 HDS，避免每帧裁剪、重建轮播。
    .bindToScrollable([this.recommendationScroller, this.contentScroller])
    .width('100%')
    .height(this.contentHeight + SEARCH_FIELD_ROW_HEIGHT + this.homeChannelHeight + this.carouselFullHeight)
    .flexShrink(0)
    // 整个 HDS（轮播、Tab、书单）等距移动，内部高度和标题栏配置不参与动画。
    .translate({ y: (this.carouselExpansion - 1) * this.carouselFullHeight })
    .backgroundColor(Color.Transparent)
  }

  @Builder
  buildHomeContent(recommendations: boolean) {
    if (!recommendations && !this.categoryListMode && this.categoryBooks.length > 0) {
      this.buildCategoryWaterFlow()
    } else {
      this.buildHomeList(recommendations)
    }
  }

  @Builder
  buildCategoryPagination() {
    Row({ space: AppSpace.Xs }) {
      if (this.categoryLoading) {
        InfinityLoadingIndicator({ indicatorSize: 24 })
      }
      Text(this.categoryError || (this.categoryLoading ?
        $r('app.string.home_category_loading_more') : (this.categoryHasMore ?
          $r('app.string.home_category_load_more') : $r('app.string.home_category_load_complete'))))
        .fontSize(AppFont.Caption)
        .fontColor(AppTheme.TextSecondary)
    }
    .width('100%').height(48).justifyContent(FlexAlign.Center)
    .onClick(() => this.loadCategoryPage(this.categoryNextPage !== 1))
  }

  @Builder
  buildCategoryWaterFlowFooter() {
    Column() {
      this.buildCategoryPagination()
      Column().height(WindowUtils.getFloatingTabBottomVp(this.bottomSafeVp) + AppSpace.Lg)
    }.width('100%')
  }

  @Builder
  buildCategoryWaterFlow() {
    // 每本书独立测量高度；封面原始比例更新后，由 WaterFlow 向最短列继续排放。
    WaterFlow({ scroller: this.contentScroller, footer: this.buildCategoryWaterFlowFooter() }) {
      LazyForEach(this.categoryDS, (book: Book, index: number) => {
        FlowItem() {
          BookCard({
            book: book,
            indexHint: index,
            useOriginalCoverRatio: true,
            coverImageFit: ImageFit.Contain,
            coverRadius: AppRadius.Sm,
            showSourceBadge: false,
            showRating: true,
            onTap: () => this.openBook(book)
          })
        }.width('100%')
      }, (book: Book) => book.id)
    }
    .columnsTemplate(`repeat(${AdaptiveLayout.bookColumns(this.viewportWidth - this.leftSafeVp - this.rightSafeVp)}, 1fr)`)
    .columnsGap(AppSpace.Sm)
    .rowsGap(AppSpace.Md)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
    .width('100%')
    .height(Math.max(1, this.contentHeight - this.topSafeVp - CATEGORY_NAV_ROW_HEIGHT))
    .enableScrollInteraction(!this.carouselTransitioning)
    .nestedScroll({
      scrollForward: NestedScrollMode.PARENT_FIRST,
      scrollBackward: NestedScrollMode.SELF_FIRST
    })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    .cachedCount(6)
    .onDidScroll((offset: number, state: ScrollState): void => this.onContentScroll(offset, state))
    .onScrollFrameBegin((offset: number, state: ScrollState) => {
      if (this.selectedCategoryIndex >= 0 && !this.categoryLoading && state === ScrollState.Scroll && offset > 0) {
        this.categoryLoadOnReachEnd = true;
      }
      return { offsetRemain: offset };
    })
    .onReachEnd(() => {
      if (this.selectedCategoryIndex >= 0 && this.categoryLoadOnReachEnd && !this.categoryError && !this.isRefreshing) {
        this.loadCategoryPage(true);
      }
    })
    .translate({ y: this.refreshPullOffset + (this.contentEntered ? 0 : 12) })
    .opacity(this.contentEntered ? 1 : 0)
    .clip(false)
    .backgroundColor(Color.Transparent)
    .visibility(this.selectedCategoryIndex >= 0 ? Visibility.Visible : Visibility.Hidden)
    .enabled(this.selectedCategoryIndex >= 0)
  }

  @Builder
  buildHomeList(recommendations: boolean) {
    List({ scroller: recommendations ? this.recommendationScroller : this.contentScroller }) {
      ListItemGroup() {
        // 第2~N项：分类总览、推荐板块或分类书单。
        if (recommendations) {
          if (this.loadingHome && this.homeBlocks.length === 0) {
            ListItem() {
              HomeLoadingSkeleton({ showCarousel: false })
            }
          } else if (this.homeBlocks.length > 0) {
            LazyForEach(this.homeBlockDataSource, (block: HomeBlockSection, idx: number) => {
              ListItem() {
                this.buildHomeBlock(block, idx)
              }
              .margin({ bottom: AppSpace.Sm })
            }, (block: HomeBlockSection) => `${block.sourceUrl}#${block.moreUrl}#${block.title}`)
            if (this.moreRecommendations.length > 0 || this.moreRecommendationsLoading || this.moreRecommendationsFailed) {
              ListItem() {
                Text($r('app.string.home_more_recommendations'))
                  .fontSize(AppFont.Title)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppTheme.TextPrimary)
                  .width('100%')
                  .padding({ left: AppSpace.Md, right: AppSpace.Md, top: AppSpace.Md, bottom: AppSpace.Sm })
              }
              LazyForEach(this.moreRecommendationDataSource, (rowBooks: SearchResult[]) => {
                ListItem() {
                  Row({ space: AppSpace.Md }) {
                    ForEach(rowBooks, (book: SearchResult) => {
                      Column() {
                        HomeBookRow({
                          result: book,
                          detailed: true,
                          onOpen: (result: SearchResult, nodeId: string, radius: number): void => {
                            this.openCoverBook(result, nodeId, radius);
                          }
                        })
                      }.layoutWeight(1)
                    }, (book: SearchResult) => `${book.sourceUrl}#${book.bookUrl}`)
                    if (rowBooks.length < this.moreRecommendationColumns) {
                      Blank().layoutWeight(1)
                    }
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Top)
                  .padding({ left: AppSpace.Md, right: AppSpace.Md })
                }.margin({ bottom: AppSpace.Sm })
              }, (rowBooks: SearchResult[]) => this.moreRecommendationRowKey(rowBooks))
              if (this.moreRecommendationsLoading || this.moreRecommendationsFailed) {
                ListItem() {
                  Row({ space: AppSpace.Xs }) {
                    if (this.moreRecommendationsLoading) {
                      InfinityLoadingIndicator({ indicatorSize: 24 })
                    }
                    Text(this.moreRecommendationsLoading ? $r('app.string.common_content_loading') :
                      $r('app.string.home_more_recommendations_failed'))
                      .fontSize(AppFont.Caption)
                      .fontColor(AppTheme.TextSecondary)
                  }
                  .width('100%').height(48).justifyContent(FlexAlign.Center)
                  .onClick((): void => {
                    if (!this.loadingHome && this.moreRecommendationsFailed) this.loadHomeBlocks(true, true);
                  })
                }
              }
            }
          } else {
            ListItem() {
              Column() {
                ThemeIconComponent({ role: ThemeIconRole.Search, symbol: $r('sys.symbol.magnifyingglass'),
                  iconSize: 48, tint: AppTheme.TextTertiary })
                Text(HomeSourceService.isSupportedChannel(this.selectedHomeChannel) ?
                  $r('app.string.search_placeholder') : this.selectedHomeChannel)
                  .fontSize(AppFont.Body)
                  .fontColor(AppTheme.TextTertiary)
                  .margin({ top: AppSpace.Md })
                Text(this.homeError || $r('app.string.home_source_empty'))
                  .fontSize(AppFont.Caption)
                  .fontColor(AppTheme.TextTertiary)
                  .margin({ top: AppSpace.Xs })
              }
              .width('100%')
              .height(300)
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                if (HomeSourceService.isSupportedChannel(this.selectedHomeChannel)) this.onSearchTap();
              })
            }
          }
        } else if (this.categoryLoading && this.categoryBooks.length === 0) {
          ListItem() {
            Column() {
              InfinityLoadingIndicator({ indicatorSize: 40 })
              Text($r('app.string.common_content_loading'))
                .fontSize(AppFont.Body)
                .fontColor(AppTheme.TextTertiary)
                .margin({ top: AppSpace.Sm })
            }
            .width('100%')
            .height(300)
            .justifyContent(FlexAlign.Center)
          }
        } else if (this.categoryError && this.categoryBooks.length === 0) {
          ListItem() {
            Column() {
              SymbolGlyph($r('sys.symbol.exclamationmark_circle'))
                .fontSize(48)
                .fontColor([AppTheme.TextTertiary])
              Text(this.categoryError)
                .fontSize(AppFont.Body)
                .fontColor(AppTheme.TextTertiary)
                .margin({ top: AppSpace.Md })
            }
            .width('100%')
            .height(300)
            .justifyContent(FlexAlign.Center)
          }
        } else if (this.categoryBooks.length > 0) {
          LazyForEach(this.categoryDS, (book: Book) => {
            ListItem() {
              Column() {
                BrowseBookRow({ book: book, onTap: () => this.openBook(book) })
              }
              .width('100%')
              .padding({ left: AppSpace.Md, right: AppSpace.Md })
            }
            .margin({ bottom: AppSpace.Md })
          }, (book: Book) => book.id)
          if (this.categoryBooks.length > 0 || this.categoryLoading || this.categoryHasMore || this.categoryError) {
            ListItem() {
              this.buildCategoryPagination()
            }
          }
        }

        // 底部留白避开浮动 Tab + MiniPlayer。
        ListItem() {
          Column().height(WindowUtils.getFloatingTabBottomVp(this.bottomSafeVp) + AppSpace.Lg)
        }
      }
    }
    .width('100%')
    .height(Math.max(1, this.contentHeight - this.topSafeVp - CATEGORY_NAV_ROW_HEIGHT))
    .listDirection(Axis.Vertical)
    .enableScrollInteraction(!this.carouselTransitioning)
    .nestedScroll({
      scrollForward: NestedScrollMode.PARENT_FIRST,
      scrollBackward: NestedScrollMode.SELF_FIRST
    })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    .cachedCount(recommendations ? 1 : 5)
    .onDidScroll((offset: number, state: ScrollState): void => this.onContentScroll(offset, state))
    .onScrollFrameBegin((offset: number, state: ScrollState) => {
      if (!recommendations && this.selectedCategoryIndex >= 0 && !this.categoryLoading &&
        state === ScrollState.Scroll && offset > 0) {
        this.categoryLoadOnReachEnd = true;
      }
      return { offsetRemain: offset };
    })
    .onReachEnd(() => {
      if (!recommendations && this.selectedCategoryIndex >= 0 && this.categoryBooks.length > 0 &&
        this.categoryLoadOnReachEnd && !this.categoryError && !this.isRefreshing) {
        this.loadCategoryPage(true);
      }
    })
    .translate({ y: this.refreshPullOffset + (this.contentEntered ? 0 : 12) })
    .opacity(this.contentEntered ? 1 : 0)
    .clip(false)
    .backgroundColor(Color.Transparent)
    .visibility(recommendations === (this.selectedCategoryIndex === -1) ? Visibility.Visible : Visibility.Hidden)
    .enabled(recommendations === (this.selectedCategoryIndex === -1))
  }

  @Builder
  buildHomeBlock(block: HomeBlockSection, blockIdx: number) {
    Column({ space: AppSpace.Xs }) {
      // 板块标题行
      Row() {
        Text(block.title)
          .fontSize(AppFont.Title)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.TextPrimary)
        Blank()
        if (block.moreUrl && block.moreUrl.length > 0) {
          Row({ space: AppSpace.Xxs }) {
            Text(AppLocale.text($r('app.string.localized_home_page_001')))
              .fontSize(AppFont.Caption)
              .fontColor(AppTheme.TextSecondary)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(12).fontColor([AppTheme.TextSecondary])
              .width(12).height(12)
              .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          }
          .padding({ left: AppSpace.Xs, right: AppSpace.Xs, top: 6, bottom: 6 })
          .onClick(() => this.onBlockMore(block))
        }
      }
      .width('100%')
      .height(HOME_BLOCK_TITLE_HEIGHT)
      .padding({ left: AppSpace.Md, right: AppSpace.Md })
      .alignItems(VerticalAlign.Center)
      .translate({ y: this.isFeaturedBlock(block) ? HOME_FIRST_BLOCK_TITLE_OFFSET : 0 })

      // 首板块采用每屏三条的横向轮播，形成参考图中的紧凑私享列表。
      if (this.isFeaturedBlock(block)) {
        this.buildFeaturedCarousel(block)
      } else if (block.layout === 'grid') {
        // 大卡片 + 简介：竖向 List
        Column({ space: AppSpace.Sm }) {
          ForEach(block.books, (r: SearchResult) => {
            HomeBookRow({
              result: r,
              onOpen: (result: SearchResult, nodeId: string, radius: number): void => {
                this.openCoverBook(result, nodeId, radius);
              }
            })
          }, (r: SearchResult) => `${block.sourceUrl}#${r.bookUrl}`)
        }
        .width('100%')
        .padding({ left: AppSpace.Md, right: AppSpace.Md })
      } else {
        // 按横向视口创建书卡；Scroll + Row 会在展开首帧创建整组封面。
        List({ space: AppSpace.Sm }) {
          LazyForEach(this.homeCoverDataSource(block), (r: SearchResult, i: number) => {
            ListItem() {
              this.buildHomeCoverCard(r, blockIdx * 1000 + i)
            }
          }, (r: SearchResult) => `${block.sourceUrl}#${r.bookUrl}`)
        }
        .listDirection(Axis.Horizontal)
        .height(LayoutPolicy.wrapContent)
        .padding({ left: AppSpace.Md, right: AppSpace.Md })
        .cachedCount(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .clip(false)
        .width('100%')
      }
    }
    .width('100%')
  }

  @Builder
  buildFeaturedCarousel(block: HomeBlockSection) {
    Swiper() {
      LazyForEach(this.featuredPageDataSource, (pageBooks: SearchResult[]) => {
        Column() {
          ForEach(pageBooks, (rowBook: SearchResult, rowIndex?: number) => {
            HomeBookRow({
              result: rowBook, featured: true,
              showDivider: (rowIndex ?? 0) < pageBooks.length - 1,
              favorite: this.isFeaturedFavorite(rowBook), savingFavorite: this.savingFavorite,
              onOpen: (result: SearchResult, nodeId: string, radius: number): void => {
                this.openCoverBook(result, nodeId, radius);
              },
              onFavorite: (result: SearchResult): void => { this.toggleFeaturedFavorite(result); }
            })
          }, (rowBook: SearchResult) => `${block.sourceUrl}#featured#${rowBook.bookUrl}`)
        }
        .width('100%')
        .padding({ left: AppSpace.Md, right: AppSpace.Md })
      }, (pageBooks: SearchResult[]) => this.featuredPageKey(pageBooks))
    }
    .width('100%')
    .height(FEATURED_ROW_HEIGHT * FEATURED_PAGE_SIZE)
    .nextMargin(FEATURED_NEXT_PEEK, true)
    .indicator(false)
    .loop(false)
    .cachedCount(1)
    .effectMode(EdgeEffect.Spring)
  }

  @Builder
  buildHomeCoverCard(r: SearchResult, indexHint: number) {
    Column({ space: 4 }) {
      BookCard({
        book: this.homeBookFromResult(r),
        cardWidth: HOME_COVER_CARD_SIZE,
        indexHint: indexHint,
        useOriginalCoverRatio: true,
        coverImageFit: ImageFit.Contain,
        coverRadius: AppRadius.Sm,
        showSourceBadge: false,
        showRating: true,
        onTap: () => {
          const book = this.homeBookFromResult(r);
          this.openBook(book);
        }
      })
    }
    .width(HOME_COVER_CARD_SIZE)
  }

  @LocalBuilder
  buildHomeNavigationBottom() {
    Column() {
      if (this.homeFilters.length > 0 || this.homeChannels.length > 1) {
        Column() {
          this.buildChannelTags()
        }
        .width('100%')
        .height(this.homeChannelHeight)
        // 分类切换仅折叠轮播；抵消外层位移，让频道继续留在搜索栏下方。
        .translate({ y: (1 - this.carouselExpansion) * this.carouselFullHeight })
        .zIndex(1)
      }
      // 固定尺寸节点随整个导航移动，避免 HDS 在展开途中重新布局、裁掉封面。
      if (this.carouselFullHeight > 0) {
        Column() {
          Column() {
            if (this.loadingHome && this.homeBlocks.length === 0) {
              HomeLoadingSkeleton({
                showRecommendations: false
              })
            } else {
              HomeCoverCarousel({
                books: this.carouselBooks,
                active: this.homeActive && this.selectedCategoryIndex === -1 && !this.carouselTransitioning &&
                  !this.isSearchCollapsed && !this.openingCarouselBook,
                onCoverChange: (cover: string): void => { this.carouselCover = cover; },
                onBookTap: (book: SearchResult, nodeId: string, radius: number): void => {
                  this.openCarouselBook(book, nodeId, radius).catch((_error: Error): void => {});
                }
              })
            }
          }
          .width('100%').height(this.carouselFullHeight)
          .flexShrink(0)
          .opacity(this.carouselExpansion)
        }
        .width('100%')
        .height(this.carouselFullHeight)
        .clip(true)
        .opacity(this.carouselViewportOpacity)
        .visibility(!this.carouselTransitioning && this.carouselExpansion === 0 ? Visibility.Hidden : Visibility.Visible)
        .enabled(this.selectedCategoryIndex === -1 && !this.carouselTransitioning && !this.isSearchCollapsed)
      }
      this.buildCategoryTags()
    }
    .width('100%')
    .height(this.carouselFullHeight + this.homeCategoryNavHeight)
  }

  private updateHomeFilters(filters: LocalRuleControl[]): void {
    if (this.homeFilters === filters) return;
    this.homeFilters = filters;
    if (filters.length === 0) {
      this.homeFilterMenuVisible = false;
      this.homeFilterGroupMenuVisible = false;
      this.homeFilterKeyword = '';
      this.homeFilterGroup = '';
      this.homeFilterMatchCount = 0;
      this.homeFilterMenuData.setItems([]);
      this.homeFilterGroupMenuData.setItems([]);
    } else if (this.homeFilterMenuVisible) {
      this.filterHomeOptions(this.homeFilterKeyword, false);
    }
  }

  private toggleHomeFilterMenu(): void {
    this.homeFilterGroupMenuVisible = false;
    if (this.homeFilterMenuVisible) {
      this.homeFilterMenuVisible = false;
      return;
    }
    this.homeFilterGroup = '';
    this.filterHomeOptions('', false);
    this.homeFilterMenuVisible = true;
  }

  private filterHomeOptions(value: string, resetPosition: boolean = true): void {
    this.homeFilterKeyword = value;
    const keyword: string = value.trim().toLowerCase();
    const groups: string[] = [''];
    for (const control of this.homeFilters) {
      const group: string = control.group.trim() || control.title.trim();
      if (control.options.length > 0 && !groups.includes(group)) groups.push(group);
    }
    if (!groups.includes(this.homeFilterGroup)) this.homeFilterGroup = '';
    this.homeFilterGroupMenuData.setItems(groups);
    const matches: HomeFilterOptionItem[] = [];
    const keys: Set<string> = new Set();
    for (const control of this.homeFilters) {
      const group: string = control.group.trim() || control.title.trim();
      if (this.homeFilterGroup.length > 0 && group !== this.homeFilterGroup) continue;
      const matchesControl: boolean = control.title.toLowerCase().includes(keyword) ||
        group.toLowerCase().includes(keyword);
      for (let index: number = 0; index < control.options.length; index++) {
        const label: string = control.options[index];
        const optionValue: string | undefined = control.optionValues[index];
        if (optionValue === undefined || (!matchesControl && !label.toLowerCase().includes(keyword))) continue;
        const item: HomeFilterOptionItem = new HomeFilterOptionItem(control, label, optionValue, group);
        if (keys.has(item.key)) continue;
        keys.add(item.key);
        matches.push(item);
      }
    }
    this.homeFilterMenuData.setItems(matches);
    this.homeFilterMatchCount = matches.length;
    if (resetPosition) this.homeFilterMenuScroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  @Computed
  get homeFilterMenuListMaxHeight(): number {
    const rows: number = Math.ceil(this.homeFilterMatchCount / this.homeSourceMenuColumns);
    const contentHeight: number = rows * 56 + Math.max(0, rows - 1) * AppSpace.Xs;
    return Math.min(contentHeight, Math.max(56, this.homeSourceMenuHeight - 88 - AppSpace.Xs * 4));
  }

  @LocalBuilder
  private buildHomeFilterGroupMenu() {
    List({ space: AppSpace.Xs }) {
      LazyForEach(this.homeFilterGroupMenuData, (group: string) => {
        ListItem() {
          Row({ space: AppSpace.Xs }) {
            Text(group || $r('app.string.home_filter_group_all')).fontSize(AppFont.Body)
              .fontColor($r('sys.color.font_primary')).layoutWeight(1)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (group === this.homeFilterGroup) {
              SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
                .flexShrink(0)
            }
          }.width('100%').height(48).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
            .borderRadius(AppRadius.Xl - AppSpace.Xs)
            .backgroundColor(ImmersiveMenu.selection(group === this.homeFilterGroup))
            .accessibilitySelected(group === this.homeFilterGroup)
            .onClick((): void => {
              this.homeFilterGroup = group;
              this.homeFilterGroupMenuVisible = false;
              this.filterHomeOptions(this.homeFilterKeyword);
            })
        }
      }, (group: string): string => group)
    }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
      .constraintSize({ maxHeight: Math.min(320, this.homeSourceMenuHeight) })
      .scrollBar(BarState.Off).id('home-filter-group-menu')
  }

  private homeFilterMenuOptions(): MenuOptions {
    return ImmersiveMenu.options((): void => {
      this.homeFilterMenuVisible = false;
      this.homeFilterGroupMenuVisible = false;
    }, this.homeSourceMenuColumns === 2 ? Placement.Bottom : Placement.BottomLeft);
  }

  private homeCategoryMenuOptions(): MenuOptions {
    const options = ImmersiveMenu.options((): void => { this.categorySheetVisible = false; }, Placement.Bottom);
    options.layoutRegionMargin = { top: this.homeCategoryMenuTopInset,
      bottom: Math.max(this.bottomTabInset, this.homeMenuBottomInset) + AppSpace.Xs,
      left: AppSpace.Md + this.leftSafeVp, right: AppSpace.Md + this.rightSafeVp };
    return options;
  }

  @LocalBuilder
  private buildHomeFilterMenu() {
    Column({ space: AppSpace.Xs }) {
      Row() {
        Text(this.homeFilterGroup || $r('app.string.home_filter_menu_title')).fontSize(AppFont.Body)
          .fontColor($r('sys.color.font_primary')).layoutWeight(1).height(48)
          .padding({ left: AppSpace.Sm, right: AppSpace.Xs })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Button({ type: ButtonType.Circle }) {
          ThemeIconComponent({ role: this.homeSourceMenuColumns === 1 ? ThemeIconRole.Grid : ThemeIconRole.List,
            symbol: this.homeSourceMenuColumns === 1 ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.list_bullet'),
            iconSize: 22, tint: AppTheme.IconPrimary })
        }.width(40).height(48).flexShrink(0).backgroundColor(Color.Transparent)
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
          .enabled(!this.savingHomeSourceMenuColumns).id('home-filter-menu-layout')
          .accessibilityText(this.homeSourceMenuColumns === 1 ?
            $r('app.string.home_source_menu_switch_two_columns') : $r('app.string.home_source_menu_switch_one_column'))
          .onClick((): void => {
            this.homeFilterGroupMenuVisible = false;
            this.changeHomeSourceMenuColumns(this.homeSourceMenuColumns === 1 ? 2 : 1);
          })
        Button({ type: ButtonType.Circle }) {
          ThemeIconComponent({ role: ThemeIconRole.Filter, symbol: $r('sys.symbol.funnel'), iconSize: 22,
            tint: this.homeFilterGroup.length > 0 ? AppColor.Brand : AppTheme.IconPrimary })
        }.width(40).height(48).flexShrink(0).backgroundColor(Color.Transparent)
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
          .id('home-filter-menu-group')
          .accessibilityText($r('app.string.home_filter_group_filter'))
          .onClick((): void => { this.homeFilterGroupMenuVisible = !this.homeFilterGroupMenuVisible; })
      }.width('100%').height(48).flexShrink(0)
      Search({ value: this.homeFilterKeyword, placeholder: $r('app.string.home_categories_search') })
        .width('100%').height(40).margin(0).flexShrink(0)
        .borderRadius(AppRadius.Xl - AppSpace.Xs)
        .fontColor($r('sys.color.font_primary')).placeholderColor(AppTheme.TextTertiary)
        .id('home-filter-menu-search')
        .onChange((value: string): void => this.filterHomeOptions(value))
      if (this.homeFilterGroupMenuVisible) {
        this.buildHomeFilterGroupMenu()
      } else if (this.homeFilterMatchCount === 0) {
        Text($r('app.string.home_categories_no_match'))
          .fontSize(14).fontColor($r('sys.color.font_secondary'))
          .width('100%').height(64).textAlign(TextAlign.Center)
      } else {
        List({ space: AppSpace.Xs, scroller: this.homeFilterMenuScroller }) {
          LazyForEach(this.homeFilterMenuData, (item: HomeFilterOptionItem) => {
            ListItem() {
              Row({ space: AppSpace.Xs }) {
                Column({ space: 2 }) {
                  Text(item.label).fontSize(AppFont.Body)
                    .fontColor($r('sys.color.font_primary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.control.title || item.group).fontSize(12).fontColor($r('sys.color.font_secondary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
                  .visibility(item.control.value === item.value ? Visibility.Visible : Visibility.Hidden)
              }.width('100%').height(56)
                .padding({ left: AppSpace.Sm, right: AppSpace.Sm })
                .borderRadius(AppRadius.Xl - AppSpace.Xs)
                .backgroundColor(ImmersiveMenu.selection(item.control.value === item.value))
                .enabled(!this.savingHomeFilter)
                .accessibilityGroup(true)
                .accessibilitySelected(item.control.value === item.value)
                .onClick((): void => {
                  this.homeFilterGroupMenuVisible = false;
                  this.homeFilterMenuVisible = false;
                  this.selectHomeFilter(item.control, item.value);
                })
            }
          }, (item: HomeFilterOptionItem): string => item.key)
        }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
          .constraintSize({ maxHeight: this.homeFilterMenuListMaxHeight })
          .lanes(this.homeSourceMenuColumns, AppSpace.Xs).scrollBar(BarState.Off)
      }
    }.width(this.homeSourceMenuWidth)
      .constraintSize({ maxWidth: '100%', maxHeight: this.homeSourceMenuHeight }).padding(AppSpace.Xs)
      .onTouch(ImmersiveMenu.keepOpen)
      .id('home-filter-menu')
  }

  @Builder
  buildChannelTags() {
    Row({ space: AppSpace.Xs }) {
      if (this.homeFilters.length > 0) {
        Row({ space: AppSpace.Xxs }) {
          // 清空筛选后，旧 Text 节点仍可能先于条件分支移除而刷新。
          Text(this.homeFilters[0]?.value || this.homeFilters[0]?.title || '')
            .fontSize(13).fontColor(AppColor.Brand).fontWeight(FontWeight.Medium)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 112 })
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(12).fontColor([AppColor.Brand])
        }.padding({ left: AppSpace.Sm, right: AppSpace.Sm })
          .height(34).flexShrink(0).borderRadius(AppRadius.Pill)
          .backgroundColor(Color.Transparent)
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
          .enabled(!this.savingHomeFilter)
          .id('home-discovery-filter-button')
          .onClick((): void => this.toggleHomeFilterMenu())
      }
      List({ space: AppSpace.Xs }) {
        ListItem() {
          ImmersiveTabComponent({
            label: $r('app.string.home_channel_all'), fitContent: true,
            selected: this.selectedHomeChannel === '',
            onTap: () => this.switchHomeChannel('')
          })
        }
        LazyForEach(this.channelDataSource, (channel: string) => {
          ListItem() {
            ImmersiveTabComponent({
              label: channel, fitContent: true,
              selected: this.selectedHomeChannel === channel,
              onTap: () => this.switchHomeChannel(channel)
            })
          }
        }, (channel: string) => `${this.currentSource?.bookSourceUrl}#channel#${channel}`)
      }
      .layoutWeight(1)
      .height(CATEGORY_NAV_ROW_HEIGHT)
      .padding({ top: 7, bottom: 7 })
      .listDirection(Axis.Horizontal)
      .scrollBar(BarState.Off)
      .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(CATEGORY_NAV_FADE_LENGTH) })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .cachedCount(1)
      .accessibilityDescription($r('app.string.home_channel_accessibility'))
    }.width('100%').height(CATEGORY_NAV_ROW_HEIGHT)
      .bindMenu(this.homeFilterMenuVisible, this.buildHomeFilterMenu, this.homeFilterMenuOptions())
      .padding({ left: AppSpace.Md, right: AppSpace.Md })
  }

  @Builder
  buildCategoryTags() {
    Row({ space: AppSpace.Xs }) {
      Row() {
        ImmersiveTabComponent({
          label: $r('app.string.home_categories'),
          fitContent: true,
          selected: this.categorySheetVisible,
          onTap: () => this.showCategoryOverview()
        })
      }.id('home-category-button')
      List({ space: AppSpace.Xs, scroller: this.categoryNavScroller }) {
        ListItem() {
          ImmersiveTabComponent({
            label: $r('app.string.home_recommendations'),
            fitContent: true,
            selected: this.selectedCategoryIndex === -1,
            onTap: () => this.switchCategory(-1)
          })
        }
        LazyForEach(this.categoryNavDataSource, (cat: HomeSourceCategory) => {
          ListItem() {
            ImmersiveTabComponent({
              label: !this.selectedHomeChannel && this.homeChannels.length > 1 && cat.group ?
                `${cat.group} · ${cat.name}` : cat.name,
              fitContent: true,
              selected: this.isCategorySelected(cat),
              onTap: () => this.switchCategoryByUrl(cat.url, cat.group)
            })
          }
        }, (cat: HomeSourceCategory) => `${this.currentSource?.bookSourceUrl}#${cat.group}#${cat.url}#${cat.name}`)
      }
      .layoutWeight(1)
      .height(CATEGORY_NAV_HEIGHT)
      .listDirection(Axis.Horizontal)
      .scrollBar(BarState.Off)
      // 保留两侧渐隐；滚动中的材质实时绘制，不缓存整条分类栏。
      .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(CATEGORY_NAV_FADE_LENGTH) })
      .renderGroup(false)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .cachedCount(1)

      if (this.selectedCategoryIndex >= 0) {
        ImmersiveCircleButton({
          icon: this.categoryListMode ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.list_bullet'),
          label: this.categoryListMode ? $r('app.string.shelf_view_grid') : $r('app.string.shelf_view_list'),
          diameter: 40,
          iconSize: 21,
          onPress: (): void => this.toggleCategoryLayout()
        }).id('home-category-layout-button')
      }
      if (this.isSearchCollapsed) {
        Stack() {
          Stack({ alignContent: Alignment.Center }) {
            SymbolGlyph($r('sys.symbol.magnifyingglass'))
              .fontSize(21)
              .fontColor([AppTheme.IconPrimary])
              .width(21)
              .height(21)
              .hitTestBehavior(HitTestMode.None)
              .accessibilityLevel('no')
          }
          .width(COLLAPSED_SEARCH_SIZE)
          .height(COLLAPSED_SEARCH_SIZE)
          .borderRadius(AppRadius.Pill)
          .backgroundColor(Color.Transparent)
          .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveThin))
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => this.onSearchTap())
        }
        .width(COLLAPSED_SEARCH_SIZE)
        .height(COLLAPSED_SEARCH_SIZE)
      }
    }
    .height(CATEGORY_NAV_ROW_HEIGHT)
    .width('100%')
    .bindMenu(this.categorySheetVisible, this.buildCategorySheet, this.homeCategoryMenuOptions())
    .padding({ left: AppSpace.Md, right: AppSpace.Md, top: 3, bottom: 3 })
    .alignItems(VerticalAlign.Center)
  }

}
