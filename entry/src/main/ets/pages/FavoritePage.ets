import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { ContentTypeColor } from '../theme/ContentTypeColor';
import { ShelfCollectionView } from '../components/ShelfCollectionView';
import { ReadingJourneyService, ReadingJourneySummary } from '../service/ReadingJourneyService';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { ShelfCollectionBookPicker } from '../components/ShelfCollectionBookPicker';
import { ShelfCollectionData, ShelfCollectionGroup, ShelfCollectionInitialData, ShelfCollectionRoute, ShelfRecentBook } from '../model/ShelfCollection';
import { ShelfSearchEntry } from '../model/ShelfSearchEntry';
import { GeneralSettings } from '../model/GeneralSettings';
import { HiddenShelfLockMode, HiddenShelfSecurityService, HiddenShelfSecurityState } from '../service/HiddenShelfSecurityService';
import { HiddenShelfPasswordDialog, HiddenShelfPasswordFormState, hiddenShelfPasswordDialogOptions } from '../components/HiddenShelfPasswordDialog';
import { SettingsHintButton } from '../components/SettingsHintButton';
import { userAuth } from '@kit.UserAuthenticationKit';
import { BookGroupSheet } from '../components/BookGroupSheet';
import { RecordDissolveEffect } from '../components/RecordDissolveEffect';
import { ShelfGroupManager } from '../components/ShelfGroupManager';
import { BookPresentation } from '../model/BookPresentation';
import { BookEditSheet } from '../components/BookEditSheet';
import { WidgetUpdater } from '../service/WidgetUpdater';
import { AVSessionService } from '../service/AVSessionService';
import { ImmersiveCircleButton } from '../components/ImmersiveCircleButton';
import { BookCoverPolicy } from '../utils/BookCoverPolicy';
import { BookMetadataPolicy } from '../utils/BookMetadataPolicy';
import { BookMetadataText } from '../utils/BookMetadataText';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { PlatformCompat } from '../utils/PlatformCompat';
import { HdsCompat } from '../utils/HdsCompat';
import { ImmersiveMenu } from '../utils/ImmersiveMenu';
import { CapsuleSegmentButtonV2, ColorMetrics, LengthMetrics, SegmentButtonV2Items, SymbolGlyphModifier } from '@kit.ArkUI';
import { common, ApplicationStateChangeCallback } from '@kit.AbilityKit';
import { emitter } from '@kit.BasicServicesKit';
import {
  HdsNavigation, HdsNavigationTitleMode, BottomBuilderParams, BuilderOptions, TitleBarContentOptions
} from '@kit.UIDesignKit';
import {
  AppColor,
  AppTheme,
  AppRadius,
  AppSpace,
  AppFont,
  AppMotion,
  AppCurve,
  AppMaterial,
  HomeTheme
} from '../theme/Theme';
import { ThemeBackgroundComponent } from '../components/ThemeBackgroundComponent';
import { AppBackgroundScene } from '../model/AppBackground';
import { ThemeBackgroundScene, ThemeButtonRole } from '../model/AppThemeVisual';
import { Book, Chapter } from '../model/Book';
import { TocItem } from '../model/BookSource';
import { BookSourceService } from '../service/BookSourceService';
import { DataService } from '../service/DataService';
import { ChapterCacheService } from '../service/ChapterCacheService';
import { OnlineTextContentCache } from '../service/text/OnlineTextContentCache';
import { PreferenceService, PlayHistoryItem, EVT_FAVORITES_CHANGED, EVT_SHELF_SOURCE_VISIBILITY_CHANGED } from '../service/PreferenceService';
import { SourceDataService } from '../service/SourceDataService';
import { AudioService, EVT_HISTORY_UPDATED } from '../service/AudioService';
import { StatsService } from '../service/StatsService';
import { TextToSpeechService } from '../service/text/TextToSpeechService';
import { PlaybackStore } from '../service/PlaybackStore';
import { SearchCache } from '../utils/SearchCache';
import { OneShotCoverState, OneShotLayoutCallback, OneShotTransitionCoordinator, OneShotTransitionIds } from '../utils/OneShotTransition';
import { PlayerDragState, PlayerDragTransition } from '../utils/PlayerDragTransition';
import { WindowUtils } from '../utils/WindowUtils';
import { BookDataSource } from '../utils/BookDataSource';
import { ShelfReaderOpenState, ShelfReaderRouteParams } from '../utils/ShelfReaderTransition';
import { ShelfBatchActions, SHELF_BATCH_ACTIONS_HEIGHT } from '../components/ShelfBatchActions';
import { PhysicalBookCover, PHYSICAL_BOOK_COVER_RATIO, PHYSICAL_BOOK_COVER_RADIUS } from '../components/PhysicalBookCover';
import { HomeRecommendationDataSource } from '../utils/HomeRecommendationDataSource';
import { ShelfUpdateService, ShelfUpdateReport, BookUpdateInfo } from '../service/ShelfUpdateService';
import { DownloadService } from '../service/DownloadService';
import { TextReadingPosition } from '../model/TextReading';
import { TextReadingProgressService, EVT_TEXT_READING_PROGRESS_CHANGED } from '../service/text/TextReadingProgressService';

const BOOKSHELF_COVER_RATIO: number = PHYSICAL_BOOK_COVER_RATIO;
const MINI_TITLE_BAR_HEIGHT: number = 56;
const SHELF_FILTER_TOP_OFFSET: number = MINI_TITLE_BAR_HEIGHT;
const SHELF_FILTER_ROW_HEIGHT: number = 48;
const SHELF_SEARCH_ROW_HEIGHT: number = 50;
const SHELF_SEARCH_DELAY_MS: number = 150;
const SHELF_PROGRESS_BATCH_SIZE: number = 16;
const COLLECTION_FIRST_ROWS: number = 1;
const COLLECTION_BOOK_BATCH_SIZE: number = 24;
const SHELF_CONTENT_GAP: number = 12;
const SHELF_SEARCH_GEOMETRY_ID: string = 'shelf-search-morph';
const SHELF_BATCH_ACTIONS_GAP: number = 8;
const SHELF_LAYOUT_ID: string = 'shelf-page-layout';

class ShelfPlayerRoute {
  bookId: string = '';
  chapterId: string = '';
  progressMs: number = 0;
}

function cloneChapter(ch: Chapter): Chapter {
  return {
    id: ch.id,
    index: ch.index,
    title: ch.title,
    duration: ch.duration,
    source: {
      type: ch.source.type,
      value: ch.source.value
    },
    originSourceValue: ch.originSourceValue,
    variables: ch.variables
  };
}

function cloneBook(book: Book): Book {
  const variables: Record<string, string> | undefined = book.variables ? {} : undefined;
  if (book.variables && variables) {
    for (const k of Object.keys(book.variables)) {
      variables[k] = book.variables[k];
    }
  }
  return {
    id: book.id,
    contentType: book.contentType,
    title: book.title,
    author: book.author,
    narrator: book.narrator,
    cover: book.cover,
      coverFromDetail: book.coverFromDetail,
      coverFallback: book.coverFallback,
    category: book.category,
    intro: book.intro,
    wordCount: book.wordCount,
    latestChapterTitle: book.latestChapterTitle,
    updateTime: book.updateTime,
    totalDuration: book.totalDuration,
    chapterCount: book.chapterCount,
    rating: book.rating,
    tags: book.tags ? book.tags.slice() : [],
    chapters: book.chapters ? book.chapters.map((ch: Chapter): Chapter => cloneChapter(ch)) : [],
    bookUrl: book.bookUrl,
    sourceUrl: book.sourceUrl,
    variables,
    skipIntro: book.skipIntro,
    skipOutro: book.skipOutro,
    completed: book.completed
  };
}

function chaptersChanged(oldChapters: Chapter[], newChapters: Chapter[]): boolean {
  if (oldChapters.length !== newChapters.length) return true;
  for (let i = 0; i < newChapters.length; i++) {
    const oldChapter = oldChapters[i];
    const newChapter = newChapters[i];
    if (!oldChapter || oldChapter.title !== newChapter.title ||
      oldChapter.originSourceValue !== newChapter.originSourceValue ||
      oldChapter.source.value !== newChapter.source.value ||
      JSON.stringify(oldChapter.variables) !== JSON.stringify(newChapter.variables)) {
      return true;
    }
  }
  return false;
}

@ComponentV2
export struct FavoritePage {
  @Local pressedShelfBookId: string = '';
  private shelfTouchX: number = 0;
  private shelfTouchY: number = 0;
  @Local playerTransition: PlayerDragState = PlayerDragTransition.getInstance().state;
  @Local sourceCoverState: OneShotCoverState = OneShotTransitionCoordinator.getInstance().coverState;
  @Local readerOpening: ShelfReaderOpenState = new ShelfReaderOpenState();
  @Local bookColumns: number = 3;
  @Local favoriteBooks: Book[] = [];
  @Local showShelfSource: boolean = GeneralSettings.current.showShelfSource;
  @Local sourceNames: Map<string, string> = new Map();
  @Local historyMap: Record<string, PlayHistoryItem> = {};
  @Local chapterIdxMap: Record<string, number> = {};
  @Local loading: boolean = true;
  @Local shelfResultCount: number = 0;
  @Local resolvingTocId: string = '';
  @Local checkingUpdates: boolean = false;
  @Local showUpdates: boolean = false;
  @Local updateReport: ShelfUpdateReport = new ShelfUpdateReport();
  private updateData: HomeRecommendationDataSource<BookUpdateInfo> = new HomeRecommendationDataSource<BookUpdateInfo>();
  private alive: boolean = false;
  @Local foreground: boolean = true;
  private pendingUpdateBookId: string = '';
  private applicationState: ApplicationStateChangeCallback = {
    onApplicationForeground: (): void => {
      this.foreground = true;
      if (this.visible && !this.loading) { this.scheduleAutoUpdate(); this.finishShelfScroll(); }
    },
    onApplicationBackground: (): void => { this.foreground = false; this.cancelAutoUpdate(); this.lockHiddenShelf(); }
  };
  @Local missingFavoriteCount: number = 0;
  @Local viewMode: number = 3; // 0=网格，1=列表，3=书房
  @Param collectionGroup: string | undefined = undefined;
  @Param collectionQuery: string = '';
  @Param collectionInitialData: ShelfCollectionInitialData | undefined = undefined;
  @Param hiddenShelf: boolean = false;
  @Local hiddenShelfUnlocked: boolean = false;
  @Local hiddenShelfSecurity: HiddenShelfSecurityState = HiddenShelfSecurityService.instance.state;
  @Local hiddenShelfReady: boolean = false;
  @Local hiddenShelfLoadFailed: boolean = false;
  @Local hiddenShelfPasswordForm: HiddenShelfPasswordFormState = new HiddenShelfPasswordFormState();
  private hiddenShelfPasswordDialogId: number = -1;
  private hiddenShelfPasswordDialogOpen: boolean = false;
  @Local hiddenShelfAuthBusy: boolean = false;
  @Local hiddenShelfAuthError: ResourceStr = '';
  @Local savingHidden: boolean = false;
  @Param collectionExpanded: boolean = false;
  @Param historyEnabled: boolean = true;
  @Event onRecords: () => void = () => {};
  @Event onRecentTouch: (active: boolean) => void = () => {};
  @Event onCollectionContentReady: () => void = () => {};
  @Event onCollectionClose: () => void = () => {};
  @Event onCollectionExpand: () => void = () => {};
  @Event onCollectionDragEnd: (offsetY: number) => void = (_offsetY: number): void => {};
  @Local collectionRecent: ShelfRecentBook[] = [];
  @Local collectionRecentReady: boolean = false;
  @Local readingJourney: ReadingJourneySummary = new ReadingJourneySummary();
  @Local collectionHeaderHeight: number = 122;
  @Local showCollectionPicker: boolean = false;
  @Local addingCollectionBooks: boolean = false;
  @Local collectionPickerBooks: Book[] = [];
  private collectionBooks: Book[] = [];
  private collectionRecentSerial: number = 0;
  private shelfScrolling: boolean = false;
  private historyRefreshPending: boolean = false;
  private textRefreshPending: boolean = false;
  private recentRefreshPending: boolean = false;
  private favoritesRefreshPending: boolean = false;
  private viewModeRevision: number = 0;
  private viewModeSaveTask: Promise<void> = Promise.resolve();
  @Local shelfFilter: number = 0; // 0=全部, 1=有声书, 2=电子书, 3=漫画
  @Local shelfStatusFilter: number = 0; // 0=全部, 1=连载中, 2=已完结
  @Local statusFilterMenuVisible: boolean = false;
  @Local shelfKeyword: string = '';
  @Local shelfQuery: string = '';
  private shelfSearchTimer: number = -1;
  @Local showShelfSearch: boolean = false;
  @Local shelfSearchAnimating: boolean = false;
  private shelfSearchController: SearchController = new SearchController();
  private statusFilterRevision: number = 0;
  private statusSaveTask: Promise<void> = Promise.resolve();
  @Local topSafeVp: number = WindowUtils.getStatusBarHeightVp();
  @Local textProgressMap: Map<string, TextReadingPosition> = new Map();
  @Param visible: boolean = false;
  @Param active: boolean = true;
  @Computed
  private get shelfActive(): boolean {
    return this.visible && this.active && this.foreground && !this.readerOpening.waitingForShelfReturn;
  }
  @Param bottomTabInset: number = 0;
  @Param miniPlayerVisible: boolean = false;
  @Local batchActionsBottom: number = -1;
  private batchLayoutObserved: boolean = false;
  private readonly batchLayoutHandler: () => void = (): void => this.updateBatchActionsPosition();
  @Local showBookActions: boolean = false;
  @Local pinnedBookIds: Set<string> = new Set();
  @Local pinningBook: boolean = false;
  private pendingPinBookId: string = '';
  @Local removingBook: boolean = false;
  private shelfRemovalTask: Promise<void> = Promise.resolve();
  private committingShelfRemoval: boolean = false;
  @Local dissolvingBookIds: Set<string> = new Set();
  @Local pendingShelfRemovalIds: Set<string> = new Set();
  @Local dissolveParticleBudget: number = 3000;
  @Local lightweightShelfDelete: boolean = false;
  private visibleShelfBookIds: Set<string> = new Set();
  private pendingDissolveIds: Set<string> = new Set();
  private finishShelfDissolve: (() => void) | undefined = undefined;
  private finishDeleteSheetDismiss: (() => void) | undefined = undefined;
  @Local isManaging: boolean = false;
  @Local selectedBookIds: Set<string> = new Set();
  @Local showBatchDelete: boolean = false;
  @Local deleteLocalFiles: boolean = false;
  @Local deleteGroupOnly: boolean = false;
  @Local showBatchGroup: boolean = false;
  private pendingGroupRemoval: string = '';
  private pendingSelection: string = '';
  private pendingDetailBookId: string = '';
  private pendingHiddenBookId: string = '';
  private pendingManagementExit: boolean = false;
  private favoriteIdsByBookId: Map<string, string[]> = new Map();
  private favoritesLoadSerial: number = 0;
  private initialLoadTimer: number = -1;
  private initialLoadRunning: boolean = false;
  private autoUpdateTimer: number = -1;
  private pendingRemoval: Book | null = null;
  @Local showBookEditor: boolean = false;
  @Local editingBook: Book | null = null;
  @Local groupTarget: Book | undefined = undefined;
  @Local shelfDisplaySettings: GeneralSettings = GeneralSettings.current;
  @Local shelfGroup: string = '';
  @Local shelfGroups: string[] = [];
  @Local groupMenuVisible: boolean = false;
  private groupMenuData: HomeRecommendationDataSource<string> = new HomeRecommendationDataSource<string>();
  @Local groupManagerVisible: boolean = false;
  @Local savingGroups: boolean = false;
  @Local pendingShelfOrder: string | undefined = undefined;
  @Local pendingVisibleGroups: string[] | undefined = undefined;
  private groupSelectionRevision: number = 0;
  private groupSaveTask: Promise<void> = Promise.resolve();
  private pendingDeleteFiles: boolean = false;

  @Param navStack: NavPathStack = new NavPathStack();
  @Event onBookTap: (id: string) => void = () => {};
  @Event onScrollerReady: (scroller: Scroller) => void = () => {};
  @Event onContentScroll: (offset: number, state: ScrollState) => void = () => {};
  @Event onBackHandlerChange: (handler: (() => boolean) | undefined) => void = () => {};

  private context: common.UIAbilityContext | null = null;
  private listScroller: Scroller = new Scroller();
  private bookDataSource: BookDataSource = new BookDataSource();
  private collectionBooksToPublish: Book[] | undefined = undefined;
  private collectionPublishTimer: number = -1;
  private collectionContentReported: boolean = false;
  private readonly shelfTitleBarBuilder: CustomBuilder = (): void => this.buildShelfTitleBar();
  private readonly shelfFilterBuilder: CustomBuilder = (): void => this.buildShelfFilter();
  private historyUpdatedHandler: (e: emitter.EventData) => void = (e) => this.onHistoryUpdated(e);
  /** 加入/移出书架后重新拉书清单。 */
  private favoritesChangedHandler: () => void = () => {
    if (!this.removingBook && !this.committingShelfRemoval && !this.addingCollectionBooks) this.loadFavorites();
  };
  private shelfSourceVisibilityHandler: () => void = () => this.syncShelfSourceVisibility();
  private textProgressLoadSerial: number = 0;
  private textProgressChangedHandler: () => void = () => { this.refreshTextProgress(); };
  private safeAreaChangedHandler: (topVp: number, bottomVp: number) => void =
    (topVp: number, _bottomVp: number): void => { if (this.collectionGroup === undefined) this.topSafeVp = topVp; };

  @Computed
  get shelfSearchEntries(): ShelfSearchEntry[] {
    return ShelfSearchEntry.fromBooks(this.favoriteBooks, BookPresentation.edits);
  }

  @Computed
  get visibleShelfEntries(): ShelfSearchEntry[] {
    return this.entriesForShelf(this.shelfSearchEntries);
  }

  private entriesForShelf(entries: ShelfSearchEntry[]): ShelfSearchEntry[] {
    return entries.filter((entry: ShelfSearchEntry): boolean =>
      entry.hidden === this.hiddenShelf && (!this.hiddenShelf || this.hiddenShelfUnlocked) &&
      (this.collectionGroup === undefined || this.collectionQuery.length === 0 ||
        this.collectionGroup.toLowerCase().includes(this.collectionQuery) ||
        entry.matchesKeyword(this.collectionQuery)));
  }

  @Computed
  get shelfBooks(): Book[] {
    return this.visibleShelfEntries.map((entry: ShelfSearchEntry): Book => entry.book);
  }

  private lockHiddenShelf(): void {
    if (!this.hiddenShelf) return;
    this.closeHiddenShelfPasswordDialog();
    this.hiddenShelfAuthError = '';
    HiddenShelfSecurityService.instance.cancelFace();
    if (!this.hiddenShelfUnlocked) return;
    this.hiddenShelfUnlocked = false;
    this.exitManagement();
    this.showBookEditor = false;
    this.editingBook = null;
    this.showUpdates = false;
    this.showBatchGroup = false;
    this.showBatchDelete = false;
    this.updateShelfData([]);
  }

  private openHiddenShelf(): void {
    if (!this.alive || this.loading || this.removingBook || this.savingHidden || this.isManaging || this.navStack.size() > 0) return;
    this.navStack.pushPathByName('shelfCollection', new ShelfCollectionRoute('', true), (): void => {
      if (this.alive) this.loadFavorites();
    }, false);
  }

  private revealHiddenShelf(): void {
    if (!this.alive || !this.hiddenShelf || !this.visible || !this.foreground) return;
    this.closeHiddenShelfPasswordDialog();
    this.hiddenShelfAuthError = '';
    this.hiddenShelfUnlocked = true;
    this.updateShelfData(this.filteredShelfBooks);
  }

  private async prepareHiddenShelf(): Promise<void> {
    this.hiddenShelfReady = false;
    this.hiddenShelfLoadFailed = false;
    this.hiddenShelfAuthError = '';
    try {
      await HiddenShelfSecurityService.instance.initialize();
      if (!this.alive) return;
      this.hiddenShelfReady = true;
      this.unlockHiddenShelf();
    } catch (_error) {
      if (this.alive) {
        this.hiddenShelfLoadFailed = true;
        this.hiddenShelfAuthError = $r('app.string.settings_load_failed');
      }
    }
  }

  private async unlockHiddenShelf(): Promise<void> {
    if (!this.alive || !this.hiddenShelf || !this.visible || !this.foreground || !this.hiddenShelfReady ||
      this.hiddenShelfAuthBusy || this.hiddenShelfPasswordDialogOpen || this.hiddenShelfUnlocked) return;
    if (this.hiddenShelfSecurity.mode === HiddenShelfLockMode.Off) {
      this.revealHiddenShelf();
    } else if (this.hiddenShelfSecurity.mode === HiddenShelfLockMode.Password) {
      this.openHiddenShelfPasswordDialog();
    } else if (this.hiddenShelfSecurity.mode === HiddenShelfLockMode.Face) {
      this.hiddenShelfAuthBusy = true;
      this.hiddenShelfAuthError = '';
      let usePassword: boolean = false;
      try {
        const result = await HiddenShelfSecurityService.instance.authenticateFace(
          AppLocale.text($r('app.string.shelf_security_unlock_title')),
          AppLocale.text($r('app.string.shelf_security_use_password')));
        if (!this.alive || !this.visible || !this.foreground) return;
        if (result === userAuth.UserAuthResultCode.SUCCESS) this.revealHiddenShelf();
        else usePassword = true;
      } finally {
        if (this.alive) this.hiddenShelfAuthBusy = false;
      }
      if (usePassword) this.openHiddenShelfPasswordDialog();
    }
  }

  private async openHiddenShelfPasswordDialog(): Promise<void> {
    if (!this.alive || !this.visible || !this.foreground || this.hiddenShelfAuthBusy ||
      this.hiddenShelfPasswordDialogOpen) return;
    this.hiddenShelfPasswordForm.clear();
    this.hiddenShelfAuthError = '';
    this.hiddenShelfPasswordDialogOpen = true;
    const prompt = this.getUIContext().getPromptAction();
    try {
      const dialogId: number = await prompt.openCustomDialog(hiddenShelfPasswordDialogOptions(
        (): void => { this.buildHiddenShelfPasswordDialog(); },
        (): boolean => !this.hiddenShelfPasswordForm.busy,
        (): void => {
          this.hiddenShelfPasswordDialogId = -1;
          this.hiddenShelfPasswordDialogOpen = false;
          this.hiddenShelfPasswordForm.clear();
        }));
      if (this.alive && this.hiddenShelfPasswordDialogOpen) this.hiddenShelfPasswordDialogId = dialogId;
      else prompt.closeCustomDialog(dialogId);
    } catch (_error) {
      this.hiddenShelfPasswordDialogOpen = false;
      this.hiddenShelfAuthError = $r('app.string.shelf_security_unlock_failed');
    }
  }

  private closeHiddenShelfPasswordDialog(): void {
    const dialogId: number = this.hiddenShelfPasswordDialogId;
    this.hiddenShelfPasswordDialogId = -1;
    this.hiddenShelfPasswordDialogOpen = false;
    this.hiddenShelfPasswordForm.clear();
    if (dialogId >= 0) this.getUIContext().getPromptAction().closeCustomDialog(dialogId);
  }

  private async verifyHiddenShelfPassword(): Promise<void> {
    if (!this.alive || !this.visible || !this.foreground || !this.hiddenShelfReady || this.hiddenShelfAuthBusy ||
      this.hiddenShelfPasswordForm.currentPassword.length === 0) return;
    this.hiddenShelfAuthBusy = true;
    this.hiddenShelfPasswordForm.busy = true;
    this.hiddenShelfPasswordForm.errorMessage = '';
    try {
      const verified = await HiddenShelfSecurityService.instance.verifyPassword(this.hiddenShelfPasswordForm.currentPassword);
      if (!this.alive || !this.visible || !this.foreground || this.hiddenShelfPasswordForm.currentPassword.length === 0) return;
      if (verified) this.revealHiddenShelf();
      else this.hiddenShelfPasswordForm.errorMessage = $r('app.string.shelf_security_password_error');
    } catch (_error) {
      if (this.alive && this.visible && this.foreground) {
        this.hiddenShelfPasswordForm.errorMessage = $r('app.string.shelf_security_unlock_failed');
      }
    } finally {
      if (this.alive) {
        this.hiddenShelfAuthBusy = false;
        this.hiddenShelfPasswordForm.busy = false;
      }
    }
  }

  private async setBooksHidden(bookIds: string[]): Promise<void> {
    if (!this.alive || !this.visible || !this.foreground || this.savingHidden || this.removingBook ||
      (this.hiddenShelf && !this.hiddenShelfUnlocked)) return;
    const selected = new Set<string>(bookIds);
    const books = this.shelfBooks.filter((book: Book): boolean => selected.has(book.id));
    if (books.length === 0) return;
    const ids = new Set<string>();
    books.forEach((book: Book): void => {
      ids.add(book.id);
      (this.favoriteIdsByBookId.get(book.id) ?? []).forEach((id: string): void => { ids.add(id); });
    });
    this.savingHidden = true;
    try {
      if (!this.hiddenShelf) {
        const result = await this.getUIContext().getPromptAction().showDialog({
          title: $r('app.string.shelf_hide_book'),
          message: $r('app.string.shelf_hide_confirm_message'),
          buttons: [
            { text: $r('app.string.common_cancel'), color: $r('sys.color.font_primary') },
            { text: $r('app.string.shelf_hide_confirm_action'), color: AppColor.Brand }
          ]
        }).catch(() => undefined);
        if (result?.index !== 1 || !this.alive || !this.visible || !this.foreground || this.removingBook) return;
      }
      await PreferenceService.setBookHidden(Array.from(ids), !this.hiddenShelf);
      this.favoriteBooks = this.favoriteBooks.slice();
      this.updateShelfData(this.filteredShelfBooks);
      this.collectionRecent = this.collectionRecent.filter((item: ShelfRecentBook): boolean => !BookPresentation.isHidden(item.book.id));
      this.applyUpdateReport(this.updateReport);
      this.exitManagement();
      if (this.alive && this.visible) this.getUIContext().getPromptAction().showToast({
        message: this.hiddenShelf ? $r('app.string.shelf_unhide_done') : $r('app.string.shelf_hide_done') });
    } catch (_error) {
      if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally { this.savingHidden = false; }
  }

  @Computed
  get shelfGroupBooks(): Book[] {
    return this.visibleShelfEntries.filter((entry: ShelfSearchEntry): boolean =>
      !this.pendingShelfRemovalIds.has(entry.book.id) && entry.matchesGroup(this.shelfGroup))
      .map((entry: ShelfSearchEntry): Book => entry.book);
  }

  @Computed
  get shelfAudioCount(): number {
    return this.shelfGroupBooks.filter((book: Book): boolean => book.contentType !== 'text' && book.contentType !== 'comic').length;
  }

  @Computed
  get shelfTextCount(): number {
    return this.shelfGroupBooks.filter((book: Book): boolean => book.contentType === 'text').length;
  }

  @Computed
  get shelfFilterItems(): SegmentButtonV2Items {
    return new SegmentButtonV2Items([
      { text: this.shelfFilterText($r('app.string.shelf_filter_all_count'), this.shelfGroupBooks.length) },
      { text: this.shelfFilterText($r('app.string.shelf_filter_audio_count'), this.shelfAudioCount) },
      { text: this.shelfFilterText($r('app.string.shelf_filter_text_count'), this.shelfTextCount) },
      { text: this.shelfFilterText($r('app.string.shelf_filter_comic_count'), this.shelfGroupBooks.filter((book: Book): boolean => book.contentType === 'comic').length) }
    ]);
  }

  private shelfFilterText(label: Resource, count: number): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(label.id, count) ?? count.toString();
  }

  @Computed
  get shelfGroupOrder(): string[] {
    return BookPresentation.shelfGroupOrder(this.shelfGroups,
      this.pendingShelfOrder ?? this.shelfDisplaySettings.shelfCollectionOrder);
  }

  @Computed
  get collectionGroups(): ShelfCollectionGroup[] {
    const order = BookPresentation.shelfGroupOrder(this.shelfGroups,
      this.pendingShelfOrder ?? this.shelfDisplaySettings.shelfCollectionOrder);
    const visibleGroups = this.pendingVisibleGroups ?? this.visibleGroupOptions(order);
    const groups = ShelfCollectionData.groups(this.visibleShelfEntries, this.shelfGroups,
      this.pendingShelfRemovalIds, this.shelfQuery, visibleGroups.includes('')).filter((group: ShelfCollectionGroup): boolean =>
        visibleGroups.includes(group.id));
    return ShelfCollectionData.ordered(groups, JSON.stringify(visibleGroups));
  }

  private async saveCollectionOrder(groups: string[]): Promise<void> {
    const current = this.collectionGroups.filter((group: ShelfCollectionGroup): boolean => group.id !== '')
      .map((group: ShelfCollectionGroup): string => group.id);
    if (groups.length !== current.length || new Set(groups).size !== current.length ||
      groups.some((id: string): boolean => !current.includes(id))) throw new Error('Invalid collection order');
    const visible = new Set(groups);
    let index: number = 0;
    // Only replace slots that the bookroom can drag; disabled groups retain their positions.
    await this.saveShelfGroupOrder(this.shelfGroupOrder.map((id: string): string =>
      visible.has(id) ? groups[index++] : id));
  }

  private async saveShelfGroupOrder(groups: string[]): Promise<void> {
    const current = this.shelfGroupOrder;
    if (this.pendingShelfOrder !== undefined || groups[0] !== '' || groups.length !== current.length ||
      new Set(groups).size !== current.length ||
      groups.some((id: string): boolean => !current.includes(id))) throw new Error('Invalid shelf group order');
    // Both views render the pending order; the service publishes the saved order only after flush.
    this.pendingShelfOrder = JSON.stringify(groups);
    try { await PreferenceService.setShelfCollectionOrder(groups); }
    finally { this.pendingShelfOrder = undefined; }
  }

  private openCollectionGroup(group: string): void {
    if (this.loading || this.navStack.size() > 0) return;
    const initial = new ShelfCollectionInitialData();
    initial.pickerBooks = this.shelfBooks;
    initial.aliases = new Map<string, string[]>(this.favoriteIdsByBookId);
    initial.pinnedIds = new Set<string>(this.pinnedBookIds);
    initial.history = this.historyMap;
    initial.sourceNames = new Map<string, string>(this.sourceNames);
    initial.books = this.collectionGroups.find((item: ShelfCollectionGroup): boolean => item.id === group)?.books ?? [];
    for (const book of initial.books) {
      const bookId = book.id;
      const chapterIndex = this.chapterIdxMap[bookId];
      if (chapterIndex !== undefined) initial.chapterIndexes[bookId] = chapterIndex;
      const position = this.textProgressMap.get(bookId);
      if (position) initial.textProgress.set(bookId, position);
    }
    this.navStack.pushPathByName('shelfCollection', new ShelfCollectionRoute(group, false, initial, this.shelfQuery), false);
  }

  private applyCollectionInitialData(initial: ShelfCollectionInitialData): void {
    this.favoriteBooks = initial.books;
    this.collectionBooks = initial.pickerBooks;
    this.favoriteIdsByBookId = initial.aliases;
    this.pinnedBookIds = initial.pinnedIds;
    this.historyMap = initial.history;
    this.chapterIdxMap = initial.chapterIndexes;
    this.textProgressMap = initial.textProgress;
    this.sourceNames = initial.sourceNames;
    this.shelfGroups = BookPresentation.groups.slice();
    this.missingFavoriteCount = initial.books.filter((book: Book): boolean => this.isMissingCachedBook(book)).length;
    this.updateShelfData(initial.books);
    this.loading = false;
    this.historyRefreshPending = true;
    this.textRefreshPending = true;
  }

  @Monitor('historyEnabled')
  private onCollectionHistoryChanged(): void {
    if (!this.historyEnabled) {
      this.collectionRecent = [];
      this.collectionRecentReady = false;
    }
    else this.refreshCollectionRecent();
  }

  private async refreshCollectionRecent(history?: PlayHistoryItem[]): Promise<void> {
    if (!this.context || this.loading || !this.historyEnabled || this.collectionGroup !== undefined || this.hiddenShelf) return;
    if (this.shelfScrolling || !this.shelfActive) { this.recentRefreshPending = true; return; }
    this.recentRefreshPending = false;
    const serial = ++this.collectionRecentSerial;
    try {
      const records = history ?? await PreferenceService.getHistory();
      const positions = await TextReadingProgressService.getAll(this.context, true);
      if (!this.alive || serial !== this.collectionRecentSerial || !this.historyEnabled) return;
      if (this.shelfScrolling || !this.shelfActive) { this.recentRefreshPending = true; return; }
      const books = this.favoriteBooks.concat(this.collectionBooks)
        .filter((book: Book): boolean => !this.pendingShelfRemovalIds.has(book.id) && !this.isMissingCachedBook(book) && !BookPresentation.isHidden(book.id))
        .map((book: Book): Book => BookPresentation.apply(book));
      const recent = ShelfCollectionData.recent(books, records, positions);
      if (!ShelfCollectionData.sameRecent(this.collectionRecent, recent)) this.collectionRecent = recent;
      const stats = StatsService.getCachedStatsBundle(7, ReadingJourneyService.hiddenBooks());
      if (stats) this.readingJourney = ReadingJourneyService.summarize(stats);
    } catch (_error) { /* 临时读取失败保留上次卡片。 */ }
    finally {
      if (this.alive && serial === this.collectionRecentSerial && this.historyEnabled && !this.recentRefreshPending) {
        this.collectionRecentReady = true;
      }
    }
  }

  @LocalBuilder
  private buildCollectionDragHandle() {
    Row() {
      Row().width(32).height(4).borderRadius(2).backgroundColor(AppTheme.TextTertiary).opacity(0.3)
    }.height(18).width('100%').justifyContent(FlexAlign.Center)
      .id('shelf-collection-drag-handle')
      .gesture(PanGesture({ direction: PanDirection.Vertical, distance: 12 })
        .onActionEnd((event: GestureEvent): void => this.onCollectionDragEnd(event.offsetY)))
  }

  @LocalBuilder
  private buildCollectionTitleBar() {
    Row({ space: 8 }) {
      Column({ space: 3 }) {
        Text(this.isManaging ? $r('app.string.shelf_selected_count', this.selectedBookIds.size) :
          this.hiddenShelf ? $r('app.string.shelf_hidden_title') :
          this.shelfGroup === BookPresentation.UNGROUPED ? $r('app.string.shelf_group_none') :
            this.shelfGroup || $r('app.string.collection_all_books'))
          .fontSize(22).fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .id('shelf-hidden-title')
          .gesture(LongPressGesture({ repeat: false, duration: 800 }).onAction((): void => { this.unlockHiddenShelf(); }))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.canAddCollectionBooks()) {
        ImmersiveCircleButton({ icon: $r('sys.symbol.plus'), label: $r('app.string.collection_add_books'),
          themeButtonRole: ThemeButtonRole.ShelfAdd,
          diameter: 30, iconSize: 16, useMaterial: false,
          onPress: (): void => this.openCollectionPicker() })
          .enabled(!this.isManaging && !this.removingBook && !this.loading)
          .id('shelf-collection-add-books')
      }
      ImmersiveCircleButton({ icon: this.collectionExpanded ? $r('sys.symbol.arrow_down_right_and_arrow_up_left') :
        $r('sys.symbol.arrow_up_left_and_arrow_down_right'),
        label: this.collectionExpanded ? $r('app.string.collection_collapse') : $r('app.string.collection_expand'),
        themeButtonRole: this.collectionExpanded ? ThemeButtonRole.ShelfCollapse : ThemeButtonRole.ShelfExpand,
        diameter: 30, iconSize: 16, useMaterial: false,
        onPress: (): void => this.onCollectionExpand() }).id('shelf-collection-expand')
      ImmersiveCircleButton({ icon: $r('sys.symbol.xmark'), label: $r('app.string.common_close'),
        themeButtonRole: ThemeButtonRole.ShelfClose,
        diameter: 30, iconSize: 16, useMaterial: false,
        onPress: (): void => this.onCollectionClose() }).id('shelf-collection-close')
    }.height(56).width('100%').padding({ left: 20, right: 20, top: 4, bottom: 4 })
  }

  private canAddCollectionBooks(): boolean {
    return this.collectionGroup !== undefined && this.shelfGroup.length > 0 &&
      this.shelfGroup !== BookPresentation.UNGROUPED && this.shelfGroups.includes(this.shelfGroup);
  }

  private openCollectionPicker(): void {
    if (!this.canAddCollectionBooks() || this.loading || this.removingBook || this.isManaging || this.addingCollectionBooks) return;
    this.collectionPickerBooks = this.collectionBooks.filter((book: Book): boolean =>
      !BookPresentation.isHidden(book.id) && !this.pendingShelfRemovalIds.has(book.id) &&
      BookPresentation.matchesGroup(book.id, BookPresentation.UNGROUPED));
    this.showCollectionPicker = true;
  }

  private async addCollectionBooks(bookIds: string[]): Promise<void> {
    if (this.addingCollectionBooks || this.removingBook) return;
    this.addingCollectionBooks = true;
    try {
      const group = this.shelfGroup;
      const favorites = new Set(await PreferenceService.getShelfFavorites());
      if (!group || group === BookPresentation.UNGROUPED || !BookPresentation.groups.includes(group)) {
        throw new Error('Collection group is no longer available');
      }
      const selected = new Set(bookIds);
      const ids = this.collectionBooks.filter((book: Book): boolean => selected.has(book.id) && !BookPresentation.isHidden(book.id) &&
        !this.pendingShelfRemovalIds.has(book.id) && BookPresentation.matchesGroup(book.id, BookPresentation.UNGROUPED) &&
        (this.favoriteIdsByBookId.get(book.id) ?? [book.id]).some((id: string): boolean => favorites.has(id)))
        .map((book: Book): string => book.id);
      if (ids.length === 0) throw new Error('Selected books are no longer ungrouped favorites');
      await PreferenceService.setBookGroup(ids, group);
      this.showCollectionPicker = false;
      this.shelfFilter = 0;
      await this.loadFavorites();
    } finally { this.addingCollectionBooks = false; }
  }

  @LocalBuilder
  private buildCollectionPicker() {
    ShelfCollectionBookPicker({ group: this.shelfGroup, books: this.collectionPickerBooks,
      onConfirm: async (ids: string[]): Promise<void> => { await this.addCollectionBooks(ids); },
      onClose: (): void => { if (!this.addingCollectionBooks) this.showCollectionPicker = false; } })
  }

  private collectionFilterLabel(index: number): Resource {
    if (index === 1) return $r('app.string.shelf_filter_audio_count', this.shelfAudioCount);
    if (index === 2) return $r('app.string.shelf_filter_text_count', this.shelfTextCount);
    if (index === 3) return $r('app.string.shelf_filter_comic_count',
      this.shelfGroupBooks.filter((book: Book): boolean => book.contentType === 'comic').length);
    return $r('app.string.shelf_filter_all_count', this.shelfGroupBooks.length);
  }

  @LocalBuilder
  private buildCollectionFilter() {
    Row({ space: 6 }) {
      ForEach([0, 1, 2, 3], (index: number) => {
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Text(this.collectionFilterLabel(index)).fontSize(11)
            .fontWeight(this.shelfFilter === index ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(this.shelfFilter === index ? AppColor.Brand : AppTheme.TextSecondary)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.height(32).layoutWeight(1).padding({ left: 6, right: 6 })
          .backgroundColor(this.shelfFilter === index ? AppColor.BrandSoft : Color.Transparent)
          .enabled(!this.removingBook && !this.showBatchDelete)
          .onClick((): void => this.selectShelfFilter(index))
          .accessibilitySelected(this.shelfFilter === index)
      }, (index: number): string => index.toString())
    }.width('100%').height(48).padding({ left: 20, right: 20, top: 4, bottom: 12 })
      .id('shelf-collection-filters')
  }

  private getChapterCount(book: Book): number {
    return book.chapters && book.chapters.length > 0 ? book.chapters.length : (book.chapterCount || 0);
  }

  /** 汇总每本书的最新集数：优先章节匹配，失败时使用独立进度中已落盘的章节序号。 */
  private async buildChapterIndexMap(books: Book[], historyMap: Record<string, PlayHistoryItem>):
    Promise<Record<string, number>> {
    const idxMap: Record<string, number> = {};
    for (const book of books) {
      if (book.contentType === 'text' || book.contentType === 'comic') continue;
      const idx = await this.readShelfChapterIndex(book, historyMap[book.id]);
      if (idx >= 0) idxMap[book.id] = idx;
    }
    return idxMap;
  }

  private async readShelfChapterIndex(book: Book, history: PlayHistoryItem | undefined): Promise<number> {
    const chapterCount = this.getChapterCount(book);
    if (chapterCount <= 0) return -1;
    const progress = await PreferenceService.getProgress(book.id);
    let idx = progress ? DataService.resolveChapterIndex(book, progress.chapterId, progress.chapterTitle) : -1;
    if (idx < 0 && progress && progress.chapterIndex >= 0 && progress.chapterIndex < chapterCount) {
      idx = progress.chapterIndex;
    }
    if (idx < 0 && history) idx = DataService.resolveChapterIndex(book, history.chapterId, history.chapterTitle);
    return idx >= 0 && idx < chapterCount ? idx : -1;
  }

  private syncFavoriteBook(updatedBook: Book): void {
    const books = this.favoriteBooks.map((book: Book): Book => book.id === updatedBook.id ? updatedBook : book);
    this.favoriteBooks = books;
    this.updateShelfData(this.filteredShelfBooks);
  }

  aboutToAppear(): void {
    this.alive = true;
    if (this.hiddenShelf) this.prepareHiddenShelf();
    WindowUtils.addSafeAreaListener(this.safeAreaChangedHandler);
    this.onBackHandlerChange((): boolean => this.handleManageBack());
    this.context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try { this.context.getApplicationContext().on('applicationStateChange', this.applicationState); } catch (_error) {}
    ShelfUpdateService.lastReport(this.context).then((report: ShelfUpdateReport): void => {
      if (this.alive && this.updateReport.checkedAt < report.checkedAt) this.applyUpdateReport(report);
    });
    if (this.collectionGroup !== undefined) {
      this.topSafeVp = 0;
      this.viewMode = 0;
      this.shelfGroup = this.collectionGroup;
      if (this.collectionInitialData !== undefined) this.applyCollectionInitialData(this.collectionInitialData);
    } else {
      const viewRevision: number = this.viewModeRevision;
      PreferenceService.getShelfViewMode().then((mode: number): void => {
        if (this.alive && viewRevision === this.viewModeRevision) {
          this.viewMode = mode;
          if (mode === 3 && !this.loading) this.refreshCollectionRecent();
        }
      }).catch((): void => {});
      const groupRevision: number = this.groupSelectionRevision;
      PreferenceService.getShelfGroup().then((group: string): void => {
        if (!this.alive || groupRevision !== this.groupSelectionRevision) return;
        // 偏好通常早于首屏书单返回；先同步已加载的分组，不能用初始空数组校验保存值。
        this.shelfGroups = BookPresentation.groups.slice();
        this.shelfGroup = group === BookPresentation.UNGROUPED || this.shelfGroups.includes(group) ? group : '';
        const visibleGroups = this.visibleGroupOptions();
        if (!visibleGroups.includes(this.shelfGroup)) this.shelfGroup = visibleGroups[0] ?? '';
        this.updateShelfData(this.filteredShelfBooks);
      }).catch((): void => {});
      const revision = this.statusFilterRevision;
      PreferenceService.getShelfStatusFilter().then((value: number): void => {
        if (!this.alive || revision !== this.statusFilterRevision) return;
        this.shelfStatusFilter = value;
        this.updateShelfData(this.filteredShelfBooks);
      }).catch((): void => {});
    }
    emitter.on(EVT_HISTORY_UPDATED, this.historyUpdatedHandler);
    emitter.on(EVT_FAVORITES_CHANGED, this.favoritesChangedHandler);
    emitter.on(EVT_SHELF_SOURCE_VISIBILITY_CHANGED, this.shelfSourceVisibilityHandler);
    this.syncShelfSourceVisibility();
    emitter.on(EVT_TEXT_READING_PROGRESS_CHANGED, this.textProgressChangedHandler);
    this.onScrollerReady(this.listScroller);
    if (this.loading) this.scheduleInitialLoad();
    else this.finishShelfScroll();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.cancelShelfSearch();
    this.cancelCollectionBookBatch();
    if (this.hiddenShelf) this.lockHiddenShelf();
    this.stopBatchLayoutObserver();
    this.cancelShelfDissolve();
    if (this.initialLoadTimer !== -1) clearTimeout(this.initialLoadTimer);
    this.initialLoadTimer = -1;
    this.cancelAutoUpdate();
    try { this.context?.getApplicationContext().off('applicationStateChange', this.applicationState); } catch (_error) {}
    WindowUtils.removeSafeAreaListener(this.safeAreaChangedHandler);
    this.onBackHandlerChange(undefined);
    this.favoritesLoadSerial++;
    emitter.off(EVT_HISTORY_UPDATED, this.historyUpdatedHandler);
    emitter.off(EVT_FAVORITES_CHANGED, this.favoritesChangedHandler);
    emitter.off(EVT_SHELF_SOURCE_VISIBILITY_CHANGED, this.shelfSourceVisibilityHandler);
    emitter.off(EVT_TEXT_READING_PROGRESS_CHANGED, this.textProgressChangedHandler);
    this.textProgressLoadSerial++;
  }

  @Monitor('visible', 'active', 'foreground', 'readerOpening.waitingForShelfReturn')
  onVisibleChange(): void {
    if (!this.visible) {
      if (this.hiddenShelf && !this.hiddenShelfUnlocked) this.lockHiddenShelf();
      // A book destination covers this shelf without ending its session; app backgrounding still locks it.
      this.shelfScrolling = false;
      this.cancelShelfDissolve();
      this.pressedShelfBookId = '';
      this.statusFilterMenuVisible = false;
      this.groupMenuVisible = false;
    }
    if (this.shelfActive) {
      if (this.hiddenShelf) this.unlockHiddenShelf();
      this.syncShelfSourceVisibility();
      this.scheduleCollectionBookBatch();
      if (this.loading || this.favoritesRefreshPending) this.scheduleInitialLoad();
      else { this.scheduleAutoUpdate(); this.finishShelfScroll(); }
    } else if (!this.visible && !this.removingBook) {
      this.exitManagement();
    }
    if (!this.shelfActive) {
      this.cancelAutoUpdate();
      this.cancelCollectionBookBatch();
      if (this.initialLoadTimer !== -1) clearTimeout(this.initialLoadTimer);
      this.initialLoadTimer = -1;
    }
  }

  @Monitor('isManaging', 'visible', 'bottomTabInset', 'miniPlayerVisible')
  private onBatchLayoutChanged(): void {
    if (!this.alive || !this.visible || !this.isManaging) {
      this.stopBatchLayoutObserver();
      this.batchActionsBottom = -1;
      return;
    }
    if (!this.batchLayoutObserved) {
      this.getUIContext().getUIObserver().on('willDraw', this.batchLayoutHandler);
      this.batchLayoutObserved = true;
    }
    this.updateBatchActionsPosition();
  }

  private stopBatchLayoutObserver(): void {
    if (!this.batchLayoutObserved) return;
    this.getUIContext().getUIObserver().off('willDraw', this.batchLayoutHandler);
    this.batchLayoutObserved = false;
  }

  private batchActionsBottomInset(): number {
    return this.batchActionsBottom >= 0 ? this.batchActionsBottom : this.bottomTabInset + SHELF_BATCH_ACTIONS_GAP;
  }

  private shelfContentEndOffset(): number {
    if (this.collectionGroup !== undefined && !this.isManaging) return WindowUtils.getBottomSafeVp() + 24;
    return this.isManaging
      ? this.batchActionsBottomInset() + SHELF_BATCH_ACTIONS_HEIGHT + SHELF_BATCH_ACTIONS_GAP
      : WindowUtils.getFloatingTabBottomVp();
  }

  private updateBatchActionsPosition(): void {
    if (!this.alive || !this.visible || !this.isManaging) return;
    let bottom = this.bottomTabInset + SHELF_BATCH_ACTIONS_GAP;
    if (this.miniPlayerVisible) {
      try {
        const uiContext = this.getUIContext();
        const shelf = PlayerDragTransition.measure(uiContext, this.collectionGroup === undefined ? SHELF_LAYOUT_ID : 'shelf-collection-layout');
        const mini = PlayerDragTransition.measure(uiContext, 'mini-player-bar');
        if (!shelf.isValid() || !mini.isValid()) return;
        // HDS 收展使用祖先绘制位移，读取包含 transform 的实际位置，不能只依赖布局回调。
        const overlaps = mini.leftPx < shelf.leftPx + shelf.widthPx &&
          mini.leftPx + mini.widthPx > shelf.leftPx;
        if (overlaps && mini.topPx >= shelf.topPx && mini.topPx < shelf.topPx + shelf.heightPx) {
          bottom = Math.max(bottom,
            uiContext.px2vp(shelf.topPx + shelf.heightPx - mini.topPx) + SHELF_BATCH_ACTIONS_GAP);
        }
      } catch (_error) {
        // 原生底栏挂载或重建期间沿用上次位置，下次绘制再读取。
        return;
      }
    }
    if (Math.abs(bottom - this.batchActionsBottom) > 0.5) this.batchActionsBottom = bottom;
  }

  /** 预加载只准备页面节点；主 Tab 原生转场完成后才读取、整理书单。 */
  private scheduleInitialLoad(): void {
    if (!this.alive || !this.shelfActive || this.initialLoadTimer !== -1 || this.initialLoadRunning) return;
    this.initialLoadTimer = setTimeout((): void => {
      this.initialLoadTimer = -1;
      if (!this.alive || !this.shelfActive || (!this.loading && !this.favoritesRefreshPending)) return;
      this.initialLoadRunning = true;
      this.loadFavorites().catch((): void => {
        // 保留 loading，下一次进入书架可重试，不提交空书单。
      }).finally((): void => {
        this.initialLoadRunning = false;
        if (this.favoritesRefreshPending) this.scheduleInitialLoad();
      });
    }, 0);
  }

  private cancelAutoUpdate(): void {
    if (this.autoUpdateTimer !== -1) clearTimeout(this.autoUpdateTimer);
    this.autoUpdateTimer = -1;
  }

  private scheduleAutoUpdate(): void {
    this.cancelAutoUpdate();
    if (this.collectionGroup !== undefined) return;
    if (!this.alive || !this.shelfActive || this.loading || this.checkingUpdates ||
      this.removingBook || this.pendingShelfRemovalIds.size > 0 ||
      !ShelfUpdateService.shouldAutoCheck()) return;
    this.autoUpdateTimer = setTimeout((): void => {
      this.autoUpdateTimer = -1;
      if (this.alive && this.shelfActive) this.refreshOnlineBooks(true);
    }, 400);
  }

  private syncShelfSourceVisibility(): void {
    const enabled: boolean = GeneralSettings.current.showShelfSource;
    if (this.showShelfSource === enabled) return;
    this.showShelfSource = enabled;
    this.updateShelfData(this.filteredShelfBooks, true);
  }

  private handleShelfScroll(offset: number, state: ScrollState): void {
    if (state !== ScrollState.Idle) this.shelfScrolling = true;
    this.onContentScroll(offset, state);
  }

  private finishShelfScroll(): void {
    this.shelfScrolling = false;
    if (!this.alive || !this.shelfActive) return;
    if (this.collectionGroup !== undefined && !this.collectionContentReported) return;
    if (this.textRefreshPending) this.refreshTextProgress();
    if (this.historyRefreshPending) this.onHistoryUpdated({});
    else if (this.recentRefreshPending) this.refreshCollectionRecent();
  }

  /** 收到播放进度更新事件:只重算历史相关 map,不重拉书清单,避免列表抖动 */
  private async onHistoryUpdated(_e: emitter.EventData): Promise<void> {
    if (!this.context) return;
    if (this.shelfScrolling || !this.shelfActive) { this.historyRefreshPending = true; return; }
    this.historyRefreshPending = false;
    const history = await PreferenceService.getHistory();
    const map: Record<string, PlayHistoryItem> = {};
    for (const item of history) {
      if (!map[item.bookId]) {
        map[item.bookId] = item;
      }
    }
    if (!this.alive) return;
    if (this.shelfScrolling || !this.shelfActive) { this.historyRefreshPending = true; return; }
    // 总览只需要最近卡片，点击时复用章节解析，不逐本读取收藏进度。
    if (this.viewMode === 3) {
      this.historyMap = map;
      await this.refreshCollectionRecent(history);
      return;
    }
    const progressBooks = this.collectionGroup === undefined ? this.favoriteBooks : this.shelfGroupBooks;
    if (this.collectionGroup !== undefined) this.loadSourceNames(progressBooks, this.favoritesLoadSerial);
    const idxMap = await this.buildChapterIndexMap(progressBooks, map);
    if (!this.alive) return;
    if (this.shelfScrolling || !this.shelfActive) { this.historyRefreshPending = true; return; }
    this.historyMap = map;
    this.chapterIdxMap = idxMap;
    await this.refreshCollectionRecent(history);
  }

  async loadFavorites(): Promise<void> {
    if (!this.context || !this.alive) return;
    if (!this.shelfActive) { this.favoritesRefreshPending = true; return; }
    this.favoritesRefreshPending = false;
    if (this.initialLoadTimer !== -1) clearTimeout(this.initialLoadTimer);
    this.initialLoadTimer = -1;
    const serial = ++this.favoritesLoadSerial;
    const ids = await PreferenceService.getShelfFavorites();
    if (!this.canContinueFavoritesLoad(serial)) return;
    this.shelfGroups = BookPresentation.groups.slice();
    if (this.shelfGroup && this.shelfGroup !== BookPresentation.UNGROUPED && !this.shelfGroups.includes(this.shelfGroup)) this.selectShelfGroup(this.visibleGroupOptions()[0] ?? '');
    const pinnedIds = new Set(await PreferenceService.getPinnedFavorites());
    if (!this.canContinueFavoritesLoad(serial)) return;
    const allBooks = await DataService.getBooks(this.context);
    if (!this.canContinueFavoritesLoad(serial)) return;
    this.collectionBooks = allBooks;
    const byId = new Map<string, Book>();
    for (const book of allBooks) {
      if (book && book.id) {
        byId.set(book.id, book);
      }
    }

    const history = await PreferenceService.getHistory();
    if (!this.canContinueFavoritesLoad(serial)) return;
    const map: Record<string, PlayHistoryItem> = {};
    for (const item of history) {
      if (!map[item.bookId]) {
        map[item.bookId] = item;
      }
    }

    const lastPlayed = ids.some((id: string): boolean => !byId.has(id)) ? await PreferenceService.getLastPlayed() : null;
    if (!this.canContinueFavoritesLoad(serial)) return;
    const books: Book[] = [];
    const aliases: Map<string, string[]> = new Map();
    let missingCount = 0;
    for (const id of ids) {
      const book = byId.get(id);
      if (book) {
        if (!aliases.has(book.id)) books.push(book);
        aliases.set(book.id, (aliases.get(book.id) ?? []).concat(id));
        continue;
      }
      const progress = await PreferenceService.getProgress(id);
      if (!this.canContinueFavoritesLoad(serial)) return;
      const chapterTitle = map[id]?.chapterTitle ?? progress?.chapterTitle ??
        (lastPlayed?.bookId === id ? (lastPlayed.chapterTitle ?? '') : '');
      const chapterId = map[id]?.chapterId ?? progress?.chapterId ??
        (lastPlayed?.bookId === id ? lastPlayed.chapterId : '');
      const chapterIndex = progress?.chapterIndex ?? this.parseLegacyChapterIndex(chapterId);
      const alias = this.findFavoriteAlias(id, chapterTitle, chapterIndex, allBooks);
      if (alias) {
        if (!aliases.has(alias.id)) books.push(alias);
        aliases.set(alias.id, (aliases.get(alias.id) ?? []).concat(id));
        continue;
      }
      books.push(this.createMissingFavoriteBook(id, chapterTitle));
      aliases.set(id, [id]);
      missingCount++;
    }
    const entries = ShelfSearchEntry.fromBooks(books, BookPresentation.edits);
    const groupEntries = this.collectionGroup === undefined ? entries :
      this.entriesForShelf(entries).filter((entry: ShelfSearchEntry): boolean =>
        entry.hidden === this.hiddenShelf && entry.matchesGroup(this.shelfGroup));
    const workBooks = this.collectionGroup === undefined ? books :
      groupEntries.map((entry: ShelfSearchEntry): Book => entry.book);
    this.missingFavoriteCount = this.collectionGroup === undefined ? missingCount :
      workBooks.filter((book: Book): boolean => this.isMissingCachedBook(book)).length;
    this.pinnedBookIds = new Set(books.filter((book: Book): boolean =>
      (aliases.get(book.id) ?? [book.id]).some((id: string): boolean => pinnedIds.has(id)))
      .map((book: Book): string => book.id));
    this.favoriteIdsByBookId = aliases;
    if (this.collectionGroup !== undefined) this.collectionBooks = books;
    this.favoriteBooks = workBooks;
    this.historyMap = map;
    const filtered = this.filterShelfBooks(this.entriesForShelf(groupEntries));
    this.updateShelfData(filtered);
    const visibleIds = new Set(filtered.map((book: Book): string => book.id));
    this.selectedBookIds = new Set(Array.from(this.selectedBookIds).filter((id: string): boolean => visibleIds.has(id)));
    this.loading = false;
    // 书卡完成布局后再安排进度和目录整理。
    this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
      if (!this.canContinueFavoritesLoad(serial)) return;
      this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
        if (this.canContinueFavoritesLoad(serial)) {
          this.completeFavoritesLoad(workBooks, history, serial).catch((): void => {});
        }
      }));
    }));
  }

  private prioritizeShelfBooks(books: Book[]): Book[] {
    const visible: Book[] = [];
    const remaining: Book[] = [];
    for (const book of books) {
      if (this.visibleShelfBookIds.has(book.id)) visible.push(book);
      else remaining.push(book);
    }
    return visible.concat(remaining);
  }

  private async completeFavoritesLoad(books: Book[], history: PlayHistoryItem[], serial: number): Promise<void> {
    const ordered = this.prioritizeShelfBooks(books);
    this.loadSourceNames(ordered, serial);
    this.refreshTextProgress(ordered);
    this.refreshCollectionRecent(history);
    this.scheduleAutoUpdate();
    const chapterIndexes: Record<string, number> = {};
    for (let offset = 0; offset < ordered.length; offset += SHELF_PROGRESS_BATCH_SIZE) {
      const batch = ordered.slice(offset, offset + SHELF_PROGRESS_BATCH_SIZE);
      const changed = await this.repairShelfChapters(batch, serial);
      if (!this.canContinueFavoritesLoad(serial)) return;
      if (changed) this.updateShelfData(this.filteredShelfBooks, true);
      const indexes = await this.buildChapterIndexMap(batch, this.historyMap);
      if (!this.canContinueFavoritesLoad(serial)) return;
      for (const id of Object.keys(indexes)) chapterIndexes[id] = indexes[id];
      if (offset === 0 && ordered.length > SHELF_PROGRESS_BATCH_SIZE) {
        const first: Record<string, number> = {};
        for (const id of Object.keys(this.chapterIdxMap)) first[id] = this.chapterIdxMap[id];
        for (const id of Object.keys(indexes)) first[id] = indexes[id];
        this.chapterIdxMap = first;
      }
      if (offset + SHELF_PROGRESS_BATCH_SIZE < ordered.length) {
        await this.waitForShelfBatch();
        if (!this.canContinueFavoritesLoad(serial)) return;
      }
    }
    this.chapterIdxMap = chapterIndexes;
  }

  private waitForShelfBatch(): Promise<void> {
    return new Promise<void>((resolve): void => { setTimeout(resolve, 16); });
  }

  private async repairShelfChapters(books: Book[], serial: number): Promise<boolean> {
    let scanStartedAt: number = Date.now();
    let scannedChapters: number = 0;
    let changed = false;
    for (const b of books) {
      if (!this.canContinueFavoritesLoad(serial)) return changed;
      if (this.isMissingCachedBook(b)) continue;
      if (b.chapters && b.chapters.length > 0) {
        const seen = new Set<string>();
        const unique: Chapter[] = [];
        for (const ch of b.chapters) {
          // 大目录按时间预算分段扫描，每段之间留出绘制时间。
          if (++scannedChapters % 256 === 0 && Date.now() - scanStartedAt >= 8) {
            await this.waitForShelfBatch();
            if (!this.canContinueFavoritesLoad(serial)) return changed;
            scanStartedAt = Date.now();
          }
          // 优先用原始章节页 URL 去重，保留同名章节。
          const key = ch.originSourceValue || ch.source.value || ch.title;
          if (seen.has(key)) continue;
          seen.add(key);
          unique.push(ch);
        }
        if (unique.length !== b.chapters.length) {
          b.chapters = unique;
          b.chapterCount = unique.length;
          changed = true;
          // 持久化修正后的数据
          await DataService.upsertCachedBook(b);
        } else if (b.chapterCount !== b.chapters.length) {
          b.chapterCount = b.chapters.length;
          await DataService.upsertCachedBook(b);
        }
      }
    }

    return changed;
  }

  private canContinueFavoritesLoad(serial: number): boolean {
    if (!this.alive || serial !== this.favoritesLoadSerial) return false;
    if (this.shelfActive) return true;
    this.favoritesRefreshPending = true;
    return false;
  }

  /** 阅读器覆盖书架时 Tab 不变；由保存事件更新进度，避免重新加载书单。 */
  private sourceNamesRevision: number = -1;

  private async loadSourceNames(books: Book[], serial: number): Promise<void> {
    const revision = SourceDataService.getInvalidationCounter();
    const names: Map<string, string> = revision === this.sourceNamesRevision ? new Map(this.sourceNames) : new Map();
    const urls = Array.from(new Set(books.map((book: Book): string => book.sourceUrl).filter((url: string): boolean => !!url)));
    for (const url of urls) {
      if (!this.canContinueFavoritesLoad(serial)) return;
      if (names.has(url)) continue;
      try {
        const source = await SourceDataService.getSourceByUrl(url);
        if (source) names.set(url, source.bookSourceName);
      } catch (_error) {}
      await new Promise<void>((resolve): void => { setTimeout(resolve, 0); });
    }
    if (this.canContinueFavoritesLoad(serial) && revision === SourceDataService.getInvalidationCounter()) {
      this.sourceNames = names;
      this.sourceNamesRevision = revision;
    }
  }

  private async refreshTextProgress(ordered?: Book[]): Promise<void> {
    const context = this.context;
    if (context === null) return;
    if (!this.loading && (this.shelfScrolling || !this.shelfActive)) {
      this.textRefreshPending = true; return;
    }
    this.textRefreshPending = false;
    const serial = ++this.textProgressLoadSerial;
    const textProgress = new Map<string, TextReadingPosition>();
    try {
      const books = ordered ?? this.prioritizeShelfBooks(
        this.collectionGroup === undefined ? this.favoriteBooks : this.shelfGroupBooks);
      const progressBooks = books.filter((book: Book): boolean => book.contentType === 'text' || book.contentType === 'comic');
      for (let offset = 0; offset < progressBooks.length; offset += SHELF_PROGRESS_BATCH_SIZE) {
        for (const book of progressBooks.slice(offset, offset + SHELF_PROGRESS_BATCH_SIZE)) {
          const position = await TextReadingProgressService.get(context, book.id);
          if (position) textProgress.set(book.id, position);
        }
        if (!this.alive || serial !== this.textProgressLoadSerial) return;
        if (this.shelfScrolling || !this.shelfActive) { this.textRefreshPending = true; return; }
        if (offset === 0 && progressBooks.length > SHELF_PROGRESS_BATCH_SIZE) {
          const first = new Map<string, TextReadingPosition>(this.textProgressMap);
          textProgress.forEach((position: TextReadingPosition, id: string): void => { first.set(id, position); });
          this.textProgressMap = first;
        }
        if (offset + SHELF_PROGRESS_BATCH_SIZE < progressBooks.length) await this.waitForShelfBatch();
      }
      if (!this.alive) return;
      if (this.shelfScrolling || !this.shelfActive) { this.textRefreshPending = true; return; }
      if (serial === this.textProgressLoadSerial) {
        this.textProgressMap = textProgress;
        if (!this.loading && ordered === undefined) await this.refreshCollectionRecent();
      }
    } catch (_e) {
      // 读取失败保留已有展示，后续保存或刷新时重试。
    }
  }

  private createMissingFavoriteBook(id: string, chapterTitle: string): Book {
    const inferredTitle = this.legacyBookNameFromChapterTitle(chapterTitle);
    const isText = id.startsWith('search_text_') || id.startsWith('home_text_');
    return {
      id,
      contentType: isText ? 'text' : 'audio',
      title: inferredTitle || (isText ? AppLocale.text($r('app.string.localized_favorite_page_004')) : AppLocale.text($r('app.string.localized_favorite_page_005'))),
      author: AppLocale.text($r('app.string.localized_favorite_page_006')),
      narrator: '',
      cover: '',
      category: isText ? AppLocale.text($r('app.string.import_epub_text')) : AppLocale.text($r('app.string.search_type_audio')),
      intro: '',
      totalDuration: 0,
      chapterCount: 0,
      rating: 0,
      tags: ['cache_missing'],
      chapters: [],
      bookUrl: '',
      sourceUrl: ''
    };
  }

  private createFavoriteAliasBook(id: string, source: Book): Book {
    const book = cloneBook(source);
    book.id = id;
    const tags = book.tags ? book.tags.filter((tag: string): boolean =>
      tag !== 'cache_missing' && tag !== 'cache_alias') : [];
    tags.push('cache_alias');
    book.tags = tags;
    book.chapters = book.chapters ? book.chapters.map((ch: Chapter, idx: number): Chapter => {
      const next = cloneChapter(ch);
      next.id = `${id}-c${idx}`;
      next.index = idx + 1;
      return next;
    }) : [];
    book.chapterCount = book.chapters.length > 0 ? book.chapters.length : book.chapterCount;
    return book;
  }

  private isMissingCachedBook(book: Book): boolean {
    return book.tags ? book.tags.includes('cache_missing') : false;
  }

  private isFavoriteAliasBook(book: Book): boolean {
    return book.tags ? book.tags.includes('cache_alias') : false;
  }

  private legacyBookNameFromChapterTitle(title: string): string {
    const t = title.trim();
    if (!t || t.startsWith('第') || /^[0-9０-９]/.test(t)) return '';
    const space = t.search(/[\s　]/);
    if (space <= 0) return '';
    const name = t.substring(0, space).trim();
    if (!name || name.startsWith('第') || /^[0-9０-９]/.test(name)) return '';
    return name;
  }

  private normalizeRecoverName(name: string): string {
    return name
      .replace(/[《》【】\[\]（）()：:，,。.\s　]/g, '')
      .trim();
  }

  private parseLegacyChapterIndex(chapterId: string): number {
    const m = chapterId.match(/-c(\d+)$/);
    if (!m) return -1;
    const idx = parseInt(m[1], 10);
    return isNaN(idx) ? -1 : idx;
  }

  /**
   * 只做运行期别名,不写 favorite_book_ids。
   * 规则故意保守:旧标题里能取到书名,且缓存池里只有一本完整标题精确匹配的有声书,才用于展示和打开。
   */
  private findFavoriteAlias(oldId: string, chapterTitle: string, chapterIndex: number, books: Book[]): Book | null {
    const oldIsAudio = oldId.startsWith('search_audio_') || oldId.startsWith('home_audio_');
    if (!oldIsAudio) return null;

    const name = this.normalizeRecoverName(this.legacyBookNameFromChapterTitle(chapterTitle));
    if (!name) return null;
    const candidates: Book[] = [];
    for (const book of books) {
      if (this.normalizeRecoverName(book.title) !== name) continue;
      if (chapterIndex >= 0 && book.chapters && chapterIndex >= book.chapters.length) continue;
      candidates.push(book);
    }
    if (candidates.length !== 1) return null;
    return this.createFavoriteAliasBook(oldId, candidates[0]);
  }

  /** 每日自动检查静默执行；按钮刷新与自动检查共用任务，避免重复请求。 */
  private async refreshOnlineBooks(silent: boolean = false): Promise<void> {
    if (!this.context || !this.alive || this.checkingUpdates) return;
    if (silent && !ShelfUpdateService.shouldAutoCheck()) return;
    if (silent && (!this.visible || !this.foreground || this.isManaging || this.removingBook)) return;
    const onlineBooks = this.favoriteBooks.filter((book: Book): boolean =>
      !this.isMissingCachedBook(book) && !this.isFavoriteAliasBook(book) &&
      !book.id.startsWith('import_') && !!book.bookUrl && !!book.sourceUrl);
    if (onlineBooks.length === 0) {
      if (!silent) this.showUpdates = true;
      return;
    }
    this.checkingUpdates = true;
    try {
      const report = await ShelfUpdateService.run(this.context, silent,
        (): Promise<ShelfUpdateReport> => this.checkOnlineBooks(onlineBooks));
      if (report !== undefined && this.alive) {
        this.applyUpdateReport(report);
        // checkOnlineBooks 已逐本提交变化；无变化不重载，有变化只校正进度映射。
        if (report.updatedCount > 0) await this.onHistoryUpdated({});
        if (!silent && this.visible && this.foreground) this.showUpdates = true;
      }
    } catch (error) {
      console.warn(`[FavoritePage] update failed: ${error}`);
      if (!silent && this.alive) {
        try {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_update_error') });
        } catch (_error) {}
      }
    } finally {
      if (this.alive) {
        this.checkingUpdates = false;
      }
    }
  }

  private applyUpdateReport(report: ShelfUpdateReport): void {
    const visible = new ShelfUpdateReport();
    visible.checkedAt = report.checkedAt;
    visible.checkedCount = report.checkedCount;
    visible.failedCount = report.failedCount;
    visible.entries = report.entries.filter((item: BookUpdateInfo): boolean =>
      BookPresentation.isHidden(item.bookId) === this.hiddenShelf && (!this.hiddenShelf || this.hiddenShelfUnlocked));
    visible.updatedCount = visible.entries.length;
    this.updateReport = visible;
    this.updateData.setItems(visible.entries);
  }

  private async checkOnlineBooks(onlineBooks: Book[]): Promise<ShelfUpdateReport> {
    let updated = 0;
    let failed = 0;
    const updatedBooks: BookUpdateInfo[] = [];
    const refreshBook = async (book: Book): Promise<void> => {
      try {
        const source = await SourceDataService.getSourceByUrl(book.sourceUrl);
        if (!source) {
          failed++;
          return;
        }
        const nextBook = cloneBook(book);
        // 1. 获取最新书籍信息
        const bookInfo = await BookSourceService.getBookInfo(source, nextBook.bookUrl, nextBook.variables);
        let hasChange = false;
        let chapterChanged = false;
        const oldCount = this.getChapterCount(book);
        let newCount = oldCount;
        if (bookInfo) {
          // 封面仅补缺失；检查更新不能换图或把相同封面误报为数据变化。
          if (!nextBook.cover.trim() && bookInfo.coverUrl.trim()) {
            BookCoverPolicy.setDetail(nextBook, bookInfo.coverUrl);
            hasChange = true;
          }
          if (bookInfo.intro && bookInfo.intro !== nextBook.intro) {
            nextBook.intro = bookInfo.intro;
            hasChange = true;
          }
          if (bookInfo.author && bookInfo.author !== nextBook.author) {
            nextBook.author = bookInfo.author;
            hasChange = true;
          }
          if (bookInfo.kind && bookInfo.kind !== nextBook.category) {
            nextBook.category = bookInfo.kind;
            hasChange = true;
          }
          if (bookInfo.rating !== undefined && bookInfo.rating > 0 && bookInfo.rating !== nextBook.rating) {
            nextBook.rating = bookInfo.rating;
            hasChange = true;
          }
          if (bookInfo.completed !== undefined && bookInfo.completed !== nextBook.completed) {
            nextBook.completed = bookInfo.completed;
            hasChange = true;
          }
          // 合并变量
          if (bookInfo.wordCount && bookInfo.wordCount !== nextBook.wordCount) {
            nextBook.wordCount = bookInfo.wordCount;
            hasChange = true;
          }
          if (bookInfo.lastChapter && bookInfo.lastChapter !== nextBook.latestChapterTitle) {
            nextBook.latestChapterTitle = bookInfo.lastChapter;
            hasChange = true;
          }
          if (bookInfo.updateTime && bookInfo.updateTime !== nextBook.updateTime) {
            nextBook.updateTime = bookInfo.updateTime;
            hasChange = true;
          }
          if (bookInfo.variables) {
            if (!nextBook.variables) nextBook.variables = {};
            for (const k of Object.keys(bookInfo.variables)) {
              nextBook.variables[k] = bookInfo.variables[k];
            }
          }
        }
        // 2. 获取最新章节列表
        const mergedVars: Record<string, string> = {};
        if (nextBook.variables) {
          for (const k of Object.keys(nextBook.variables)) mergedVars[k] = nextBook.variables[k];
        }
        if (bookInfo?.variables) {
          for (const k of Object.keys(bookInfo.variables)) mergedVars[k] = bookInfo.variables[k];
        }
        const tocUrl = bookInfo?.tocUrl || nextBook.bookUrl;
        const tocItems = await BookSourceService.getBookToc(source, tocUrl, mergedVars, nextBook.title);
        if (tocItems.length > 0) {
          const chapters = tocItems.map((item: TocItem, i: number): Chapter => ({
            id: `${nextBook.id}-c${i}`,
            index: i + 1,
            title: item.name,
            duration: item.duration || 0,
            source: { type: 'url', value: item.url },
            originSourceValue: item.url,
            variables: item.variables
          }));
          if (chaptersChanged(nextBook.chapters || [], chapters)) {
            hasChange = true;
          }
          nextBook.chapters = chapters;
          nextBook.chapterCount = chapters.length;
          newCount = nextBook.chapterCount;
          chapterChanged = newCount > oldCount;
        } else if (nextBook.chapters && nextBook.chapters.length > 0 && nextBook.chapterCount !== nextBook.chapters.length) {
          nextBook.chapterCount = nextBook.chapters.length;
          newCount = nextBook.chapterCount;
          hasChange = true;
        }
        if (hasChange) {
          await DataService.upsertCachedBook(nextBook);
          SearchCache.put(nextBook);
          if (this.alive) this.syncFavoriteBook(nextBook);
          updated++;
          if (chapterChanged) {
            const updateInfo = new BookUpdateInfo();
            updateInfo.bookId = nextBook.id;
            updateInfo.title = nextBook.title;
            updateInfo.cover = nextBook.cover;
            updateInfo.oldCount = oldCount;
            updateInfo.newCount = newCount;
            updateInfo.isText = nextBook.contentType === 'text' || nextBook.contentType === 'comic';
            updateInfo.latestChapter = nextBook.latestChapterTitle || nextBook.chapters?.[newCount - 1]?.title || '';
            updatedBooks.push(updateInfo);
          }
        }
      } catch (_e) {
        failed++;
      }
    };
    let cursor = 0;
    const worker = async (): Promise<void> => {
      while (cursor < onlineBooks.length) await refreshBook(onlineBooks[cursor++]);
    };
    await Promise.all([worker(), worker(), worker()]);
    const report = new ShelfUpdateReport();
    report.checkedAt = Date.now();
    report.checkedCount = onlineBooks.length;
    report.updatedCount = updated;
    report.failedCount = failed;
    report.entries = updatedBooks.sort((a: BookUpdateInfo, b: BookUpdateInfo): number =>
      (b.newCount - b.oldCount) - (a.newCount - a.oldCount));
    return report;
  }

  private getProgressText(book: Book): string {
    if (this.isMissingCachedBook(book)) {
      return AppLocale.text($r('app.string.localized_favorite_page_007'));
    }
    if (book.contentType === 'text' || book.contentType === 'comic') {
      const position = this.textProgressMap.get(book.id);
      const chapterCount = this.getChapterCount(book);
      if (position && chapterCount > 0) {
        return AppLocale.text($r('app.string.localized_favorite_page_001'), String(Math.min(position.resourceIndex + 1, chapterCount)), String(chapterCount));
      }
      return chapterCount > 0 ? AppLocale.text($r('app.string.localized_favorite_page_002'), String(chapterCount)) : AppLocale.text($r('app.string.shelf_read_not_started'));
    }
    const unit = AppLocale.text($r('app.string.localized_chapter_sheet_003'));
    const chapterCount = this.getChapterCount(book);
    if (chapterCount > 0) {
      const idx = this.chapterIdxMap[book.id];
      if (idx !== undefined && idx >= 0) {
        return `${idx + 1}/${chapterCount} ${unit}`;
      }
      return AppLocale.text($r('app.string.localized_favorite_page_003'), String(chapterCount), String(unit));
    }
    return book.author || '';
  }

  private shelfMetadataText(value: string | undefined): string {
    return BookMetadataPolicy.text(BookMetadataText.intro(value ?? '').replace(/\s+/g, ' '));
  }

  private shelfLatestText(book: Book): string {
    const update = this.shelfMetadataText(book.updateTime);
    const latest = this.shelfMetadataText(book.latestChapterTitle);
    return [update, latest].filter((value: string): boolean => value.length > 0).join(' · ');
  }

  private shelfCategories(book: Book): string[] {
    return BookMetadataPolicy.categories(this.shelfMetadataText(book.category)).slice(0, 3);
  }

  private shelfRating(book: Book): number {
    return BookMetadataPolicy.rating(book.rating, book.category);
  }

  private hasShelfMetadata(book: Book): boolean {
    return this.shelfRating(book) > 0 || this.shelfCategories(book).length > 0 ||
      book.completed !== undefined || this.shelfMetadataText(book.wordCount).length > 0;
  }

  private shelfProgressText(book: Book): ResourceStr {
    if (this.isMissingCachedBook(book)) return this.getProgressText(book);
    const count = this.getChapterCount(book);
    const isReading = book.contentType === 'text' || book.contentType === 'comic';
    const position = this.textProgressMap.get(book.id);
    const index = isReading ? position?.resourceIndex : this.chapterIdxMap[book.id];
    if (count > 0 && index !== undefined && index >= 0) {
      return isReading ? $r('app.string.shelf_read_chapter', Math.min(index + 1, count), count) :
        $r('app.string.shelf_listen_chapter', Math.min(index + 1, count), count);
    }
    if (count > 0) return this.getProgressText(book);
    return isReading ? $r('app.string.shelf_read_not_started') : $r('app.string.shelf_listen_not_started');
  }

  private toggleViewMode(): void {
    this.viewModeRevision++;
    const mode: number = this.viewMode === 0 ? 1 : (this.viewMode === 1 ? 3 : 0);
    this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
      this.viewMode = mode;
    });
    if (mode === 3) this.refreshCollectionRecent();
    else this.onHistoryUpdated({});
    this.viewModeSaveTask = this.viewModeSaveTask.then((): Promise<void> =>
      PreferenceService.setShelfViewMode(mode)).catch((): void => {});
  }

  private toggleCollectionOverview(): void {
    this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, (): void => {
      PreferenceService.setShelfCollectionOverviewVisible(!this.shelfDisplaySettings.shelfCollectionOverviewVisible)
        .catch((): void => {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
        });
    });
  }

  private shelfHeaderHeight(): number {
    return (this.viewMode === 3 ? 0 : SHELF_FILTER_ROW_HEIGHT) + (this.showShelfSearch ? SHELF_SEARCH_ROW_HEIGHT : 0);
  }

  @Computed
  get shelfTitleBarContent(): TitleBarContentOptions {
    const bottom: BottomBuilderParams = {
      builder: this.shelfFilterBuilder,
      height: this.shelfHeaderHeight()
    };
    const content: TitleBarContentOptions = {
      stackBuilder: this.shelfTitleBarBuilder,
      bottomBuilder: bottom
    };
    if (PlatformCompat.supports(26)) {
      // 标题按钮保留实例；底部 Builder 必须随高度更新，才能从书房的零高度重新挂载类型 Tab。
      const titleBuilder: BuilderOptions = { builder: this.shelfTitleBarBuilder, updated: false };
      const filterBuilder: BuilderOptions = { builder: this.shelfFilterBuilder, updated: true };
      content.stackBuilderContent = titleBuilder;
      bottom.builderContent = filterBuilder;
    }
    return content;
  }

  private toggleShelfSearch(): void {
    if (this.isManaging || this.removingBook || this.showBatchDelete || this.shelfSearchAnimating) return;
    if (this.showShelfSearch) this.shelfSearchController.stopEditing();
    this.shelfSearchAnimating = true;
    this.listScroller.scrollTo({ xOffset: 0, yOffset: 0 });
    // 回到组头起点；scrollToIndex 会按列表项定位，可能跳过导航占位。
    this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
      if (!this.alive) return;
      if (!this.visible) {
        this.shelfSearchAnimating = false;
        return;
      }
      this.getUIContext().animateTo({
        duration: 320,
        curve: Curve.FastOutSlowIn,
        onFinish: (): void => {
          if (!this.alive) return;
          this.shelfSearchAnimating = false;
          if (this.visible) this.listScroller.scrollTo({ xOffset: 0, yOffset: 0 });
        }
      }, (): void => { this.showShelfSearch = !this.showShelfSearch; });
      // 组头变高后取消 List 为保留旧可见项施加的滚动补偿，让书卡随筛选栏一起下移。
      this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
        if (this.alive && this.visible) this.listScroller.scrollTo({ xOffset: 0, yOffset: 0 });
      }));
    }));
  }

  private cancelShelfSearch(): void {
    if (this.shelfSearchTimer !== -1) clearTimeout(this.shelfSearchTimer);
    this.shelfSearchTimer = -1;
  }

  private scheduleShelfSearch(value: string): void {
    this.shelfKeyword = value;
    this.cancelShelfSearch();
    const query = value.trim().toLowerCase();
    if (query.length === 0) {
      this.applyShelfSearch(value);
      return;
    }
    if (query === this.shelfQuery) return;
    this.shelfSearchTimer = setTimeout((): void => {
      this.applyShelfSearch(this.shelfKeyword);
    }, SHELF_SEARCH_DELAY_MS);
  }

  private applyShelfSearch(value: string): void {
    this.cancelShelfSearch();
    this.shelfKeyword = value;
    const query = value.trim().toLowerCase();
    if (query === this.shelfQuery) return;
    this.shelfQuery = query;
    this.selectedBookIds = new Set<string>();
    this.updateShelfData(this.filteredShelfBooks);
    this.listScroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  @Computed
  get filteredShelfBooks(): Book[] {
    return this.filterShelfBooks(this.visibleShelfEntries);
  }

  private filterShelfBooks(entries: ShelfSearchEntry[]): Book[] {
    const keyword = this.shelfQuery;
    return entries.filter((entry: ShelfSearchEntry): boolean => {
      const book = entry.book;
      if (this.pendingShelfRemovalIds.has(book.id) || !entry.matchesGroup(this.shelfGroup)) return false;
      if (this.shelfFilter === 1 && (book.contentType === 'text' || book.contentType === 'comic')) return false;
      if (this.shelfFilter === 2 && book.contentType !== 'text') return false;
      if (this.shelfFilter === 3 && book.contentType !== 'comic') return false;
      // 与详情页一致：只有明确的 false 表示连载，缺失状态默认完结。
      if (this.shelfStatusFilter === 1 && book.completed !== false) return false;
      if (this.shelfStatusFilter === 2 && book.completed === false) return false;
      return entry.matchesKeyword(keyword);
    }).map((entry: ShelfSearchEntry): Book => entry.book);
  }

  @Monitor('filteredShelfBooks')
  private onFilteredShelfBooksChanged(): void {
    this.updateShelfData(this.filteredShelfBooks);
  }

  private statusFilterLabel(index: number): Resource {
    if (index === 1) return $r('app.string.shelf_status_ongoing');
    if (index === 2) return $r('app.string.shelf_status_completed');
    return $r('app.string.shelf_status_all');
  }

  private showStatusFilter(): void {
    if (this.removingBook || this.showBatchDelete) return;
    this.groupMenuVisible = false;
    this.statusFilterMenuVisible = !this.statusFilterMenuVisible;
  }

  private visibleGroupOptions(order: string[] = this.shelfGroupOrder): string[] {
    return order.filter((group: string): boolean => group === '' ?
      this.shelfDisplaySettings.showAllShelfGroup : group === BookPresentation.UNGROUPED ?
        this.shelfDisplaySettings.showUngroupedShelfGroup : this.shelfDisplaySettings.isShelfGroupVisible(group));
  }

  private async setGroupVisibility(group: string, visible: boolean): Promise<void> {
    if (this.pendingVisibleGroups !== undefined) return;
    const current = this.visibleGroupOptions();
    if (current.includes(group) === visible) return;
    if (!visible && current.length <= 1) throw new Error('Last visible shelf group');
    const next = this.shelfGroupOrder.filter((name: string): boolean => name === group ? visible : current.includes(name));
    this.pendingVisibleGroups = next;
    this.groupMenuData.setItems(next);
    const previousSelection = this.shelfGroup;
    if (!next.includes(previousSelection)) this.selectShelfGroup(next[0], false);
    const revision = this.groupSelectionRevision;
    try {
      await PreferenceService.setShelfGroupVisible(group, visible);
      if (this.groupSelectionRevision === revision && this.shelfGroup !== previousSelection) {
        this.persistShelfGroup(this.shelfGroup);
      }
    } catch (error) {
      if (this.groupSelectionRevision === revision && this.shelfGroup !== previousSelection) {
        this.selectShelfGroup(previousSelection, false);
      }
      throw new Error(String(error));
    } finally {
      this.pendingVisibleGroups = undefined;
      this.syncDefaultGroupVisibility();
    }
  }

  @Monitor('shelfDisplaySettings.showAllShelfGroup', 'shelfDisplaySettings.showUngroupedShelfGroup',
    'shelfDisplaySettings.hiddenShelfGroups')
  private syncDefaultGroupVisibility(): void {
    if (this.collectionGroup !== undefined) return;
    const groups = this.pendingVisibleGroups ?? this.visibleGroupOptions();
    this.groupMenuData.setItems(groups);
    if (!groups.includes(this.shelfGroup)) this.selectShelfGroup(groups[0] ?? '');
  }

  private selectShelfGroup(group: string, persist: boolean = true): void {
    this.groupMenuVisible = false;
    if (!this.alive || this.removingBook || this.showBatchDelete) return;
    this.groupSelectionRevision++;
    this.shelfGroup = group;
    this.selectedBookIds = new Set();
    this.updateShelfData(this.filteredShelfBooks);
    this.listScroller.scrollToIndex(0);
    if (persist && this.collectionGroup === undefined) this.persistShelfGroup(group);
  }

  private persistShelfGroup(group: string): void {
    this.groupSaveTask = this.groupSaveTask.then((): Promise<void> =>
      PreferenceService.setShelfGroup(group)).catch((): void => {
        if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_filter_save_failed') });
      });
  }

  private groupMenuOptions(): MenuOptions {
    const options: MenuOptions = {
      placement: Placement.BottomRight,
      backgroundColor: AppMaterial.SheetBackground,
      onDisappear: (): void => { this.groupMenuVisible = false; }
    };
    if (PlatformCompat.immersiveMaterial) options.systemMaterial = AppMaterial.Sheet;
    else options.backgroundBlurStyle = AppMaterial.SheetBlur;
    return options;
  }

  private openGroupManager(book?: Book): void {
    if (!this.alive || this.removingBook || this.showBatchDelete || this.pendingShelfOrder !== undefined) return;
    this.groupMenuVisible = false;
    this.statusFilterMenuVisible = false;
    this.shelfGroups = BookPresentation.groups.slice();
    this.groupTarget = book;
    this.groupManagerVisible = true;
  }

  @LocalBuilder
  buildGroupManager() {
    ShelfGroupManager({ groups: this.shelfGroupOrder,
      initialAssignment: this.groupTarget ? BookPresentation.get(this.groupTarget.id)?.group || BookPresentation.UNGROUPED : undefined,
      onAssign: async (group: string): Promise<void> => {
        const book = this.groupTarget;
        if (!book || (group !== BookPresentation.UNGROUPED && !BookPresentation.groups.includes(group))) {
          throw new Error('Invalid book group');
        }
        await PreferenceService.setBookGroup([book.id], group === BookPresentation.UNGROUPED ? '' : group);
        await this.loadFavorites();
      },
      visibleGroups: this.pendingVisibleGroups ?? this.visibleGroupOptions(),
      changingVisibility: this.pendingVisibleGroups !== undefined,
      onClose: (): void => { this.groupManagerVisible = false; },
      onVisibility: async (group: string, visible: boolean): Promise<void> => {
        await this.setGroupVisibility(group, visible);
      },
      onBusy: (busy: boolean): void => { this.savingGroups = busy; },
      onDelete: async (group: string): Promise<void> => { await this.deleteShelfGroup(group); },
      onReorder: async (groups: string[]): Promise<void> => {
        await this.saveShelfGroupOrder(groups);
      },
      onSave: async (previous: string, name: string): Promise<void> => {
        if (!name || name === BookPresentation.UNGROUPED || BookPresentation.groups.includes(name) ||
          (previous && !BookPresentation.groups.includes(previous))) throw new Error('Invalid group name');
        const selected = previous.length > 0 && this.shelfGroup === previous;
        const groups = previous ? BookPresentation.groups.map((group: string): string => group === previous ? name : group)
          : BookPresentation.groups.concat(name);
        const ids = previous ? BookPresentation.edits.filter((edit): boolean => edit.group === previous)
          .map((edit): string => edit.bookId) : [];
        await PreferenceService.saveBookPresentation(BookPresentation.assignGroup(ids, name), groups);
        this.shelfGroups = BookPresentation.groups.slice();
        if (selected) this.selectShelfGroup(name);
      }
    })
  }

  private async deleteShelfGroup(group: string): Promise<void> {
    if (!group || group === BookPresentation.UNGROUPED || !BookPresentation.groups.includes(group)) return;
    const selected = this.shelfGroup === group;
    const ids = BookPresentation.edits.filter((edit): boolean => edit.group === group)
      .map((edit): string => edit.bookId);
    const groups = BookPresentation.groups.filter((name: string): boolean => name !== group);
    await PreferenceService.saveBookPresentation(BookPresentation.assignGroup(ids, ''), groups);
    this.shelfGroups = BookPresentation.groups.slice();
    if (selected) this.selectShelfGroup(this.shelfDisplaySettings.showUngroupedShelfGroup ?
      BookPresentation.UNGROUPED : this.shelfDisplaySettings.showAllShelfGroup ? '' : this.visibleGroupOptions()[0] ?? '');
  }

  @LocalBuilder
  buildGroupMenu() {
    Column() {
      List() {
        LazyForEach(this.groupMenuData, (group: string) => {
          ListItem() {
            Text(group === BookPresentation.UNGROUPED ? $r('app.string.shelf_group_none') :
              group || $r('app.string.shelf_group_all'))
              .fontSize(AppFont.Body).fontColor($r('sys.color.font_primary'))
              .width('100%').height(48).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .borderRadius(AppRadius.Sm)
              .backgroundColor(ImmersiveMenu.selection(group === this.shelfGroup))
              .accessibilitySelected(group === this.shelfGroup)
              .onClick((): void => this.selectShelfGroup(group))
          }
        }, (group: string): string => group)
      }.width('100%').layoutWeight(1).scrollBar(BarState.Off).clip(true)
        .id('shelf-group-list')
      Divider().color(AppColor.Divider)
      Text($r('app.string.shelf_group_manage'))
        .fontSize(AppFont.Body).fontColor($r('sys.color.font_primary'))
        .width('100%').height(48).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
        .onClick((): void => this.openGroupManager())
    }.width(200).height(Math.min(320, ((this.pendingVisibleGroups ?? this.visibleGroupOptions()).length + 1) * 48 + 1))
      .onTouch(ImmersiveMenu.keepOpen)
  }

  private selectStatusFilter(value: number): void {
    this.statusFilterMenuVisible = false;
    if (!this.alive || this.removingBook || this.showBatchDelete) return;
    if (value < 0 || value > 2) return;
    this.statusFilterRevision++;
    this.shelfStatusFilter = value;
    this.selectedBookIds = new Set();
    this.updateShelfData(this.filteredShelfBooks);
    this.listScroller.scrollToIndex(0);
    this.statusSaveTask = this.statusSaveTask.then((): Promise<void> =>
      PreferenceService.setShelfStatusFilter(value)).catch((): void => {
      if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_filter_save_failed') });
    });
  }

  private statusFilterMenuOptions(): MenuOptions {
    const options: MenuOptions = {
      placement: Placement.BottomRight,
      backgroundColor: AppMaterial.SheetBackground,
      onDisappear: (): void => { this.statusFilterMenuVisible = false; }
    };
    if (PlatformCompat.immersiveMaterial) options.systemMaterial = AppMaterial.Sheet;
    else options.backgroundBlurStyle = AppMaterial.SheetBlur;
    return options;
  }

  @LocalBuilder
  buildStatusFilterMenu() {
    Menu() {
      ForEach([0, 1, 2], (index: number) => {
        MenuItem({ content: this.statusFilterLabel(index) })
          .contentFont({ size: AppFont.Body }).contentFontColor($r('sys.color.font_primary'))
          .selected(index === this.shelfStatusFilter)
          .backgroundColor(index === this.shelfStatusFilter ? $r('sys.color.comp_background_tertiary') : Color.Transparent)
          .onClick((): void => this.selectStatusFilter(index))
      }, (index: number): string => index.toString())
    }.width(180)
  }

  private handleShelfTypeSwipe(event: GestureEvent): void {
    if (this.viewMode === 3 || GeneralSettings.current.swipeSwitchTabs) return;
    if (!this.visible || this.loading || this.isManaging || this.removingBook) return;
    if (Math.abs(event.offsetX) < 48 || Math.abs(event.offsetX) <= Math.abs(event.offsetY) * 1.2) return;
    this.selectShelfFilter(this.shelfFilter + (event.offsetX < 0 ? 1 : -1));
  }

  private selectShelfFilter(index: number): void {
    if (this.removingBook || this.showBatchDelete) return;
    if (index < 0 || index > 3 || this.shelfFilter === index) return;
    this.shelfFilter = index;
    this.selectedBookIds = new Set();
    this.updateShelfData(this.filteredShelfBooks);
  }

  private shelfCoverId(book: Book, list: boolean): string {
    if (this.collectionGroup !== undefined) return 'shelf-collection-' + OneShotTransitionIds.sourceCover(book.id);
    return (list ? 'shelf-list-' : 'shelf-grid-') + OneShotTransitionIds.sourceCover(book.id);
  }

  private updateShelfData(books: Book[], refreshVisible: boolean = false): void {
    this.shelfResultCount = books.length;
    const publishedCount = this.bookDataSource.totalCount();
    const pending = this.collectionBooksToPublish;
    if (pending !== undefined && pending.length === books.length &&
      pending.every((book: Book, index: number): boolean => book === books[index])) {
      if (refreshVisible) this.bookDataSource.setBooks(books.slice(0, publishedCount));
      return;
    }

    this.cancelCollectionBookBatch();
    const firstCount = this.bookColumns * COLLECTION_FIRST_ROWS;
    if (this.collectionGroup !== undefined && books.length > firstCount &&
      (publishedCount === 0 || pending !== undefined)) {
      this.collectionBooksToPublish = books;
      this.bookDataSource.setBooks(books.slice(0, firstCount));
      this.scheduleCollectionBookBatch();
    } else {
      this.collectionBooksToPublish = undefined;
      this.bookDataSource.setBooks(books);
    }
  }

  private cancelCollectionBookBatch(): void {
    if (this.collectionPublishTimer !== -1) clearTimeout(this.collectionPublishTimer);
    this.collectionPublishTimer = -1;
  }

  private scheduleCollectionBookBatch(): void {
    if (!this.alive || !this.shelfActive || this.collectionBooksToPublish === undefined ||
      !this.collectionContentReported || this.collectionPublishTimer !== -1) return;
    this.collectionPublishTimer = setTimeout((): void => {
      this.collectionPublishTimer = -1;
      const books = this.collectionBooksToPublish;
      if (books === undefined || !this.shelfActive) return;
      const start = this.bookDataSource.totalCount();
      const visibleCount = this.bookColumns * 4;
      const end = start + (start < visibleCount ? this.bookColumns : COLLECTION_BOOK_BATCH_SIZE);
      this.bookDataSource.appendBooks(books.slice(start, end));
      if (end >= books.length) this.collectionBooksToPublish = undefined;
      else this.scheduleCollectionBookBatch();
      if (start < visibleCount && (end >= visibleCount || end >= books.length)) {
        this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => this.finishShelfScroll()));
      }
    }, 32);
  }

  private reportCollectionContentLayout(size: SizeOptions): void {
    if (this.collectionGroup === undefined || this.collectionContentReported ||
      typeof size.height !== 'number' || size.height <= 0) return;
    this.collectionContentReported = true;
    // 首批布局完成后交接可见内容，追加与进度刷新留给后续帧。
    this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
      if (!this.alive) return;
      this.onCollectionContentReady();
      this.getUIContext().postFrameCallback(new OneShotLayoutCallback((): void => {
        if (!this.alive) return;
        if (this.collectionBooksToPublish !== undefined) this.scheduleCollectionBookBatch();
        else this.finishShelfScroll();
      }));
    }));
  }

  private handleShelfTouch(bookId: string, event: TouchEvent): void {
    if (event.type === TouchType.Down && !this.showBookActions && !this.resolvingTocId) {
      const touch = event.touches[0];
      if (touch === undefined) return;
      this.shelfTouchX = touch.screenX;
      this.shelfTouchY = touch.screenY;
      this.pressedShelfBookId = bookId;
    } else if (this.pressedShelfBookId === bookId) {
      const touch = event.touches[0];
      if (event.type === TouchType.Up || event.type === TouchType.Cancel ||
        (event.type === TouchType.Move && touch !== undefined &&
          (Math.abs(touch.screenX - this.shelfTouchX) > 8 || Math.abs(touch.screenY - this.shelfTouchY) > 8))) {
        this.pressedShelfBookId = '';
      }
    }
  }

  // 只改变封面明暗，保持截图坐标和命中区域稳定，滚动/长按菜单仍由原生手势处理。
  @Builder
  buildBookPressFeedback(book: Book) {
    Row().width('100%').height('100%').backgroundColor(Color.Black)
      .opacity(this.pressedShelfBookId === book.id ? 0.12 : 0)
      .animation({ duration: AppMotion.Fast, curve: AppCurve.Standard })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }

  private openShelfPlayer(bookId: string, coverNodeId: string, onPop: () => void,
    chapterId: string = '', progressMs: number = 0): void {
    if (!this.isShelfBookRouteVisible()) return;
    const transition = PlayerDragTransition.getInstance();
    if (transition.state.active) return;
    // 在真正跳转时测量，异步目录加载期间封面可能已滚动或重排。
    const origin = transition.captureCover(this.getUIContext(), coverNodeId, PHYSICAL_BOOK_COVER_RADIUS);
    if (origin !== undefined) transition.beginTap(origin, this.collectionGroup === undefined ? '' : 'shelfCollection');
    const params = new ShelfPlayerRoute();
    params.bookId = bookId;
    params.chapterId = chapterId;
    params.progressMs = progressMs;
    this.navStack.pushPathByName('player', params, onPop);
  }

  private isShelfBookRouteVisible(): boolean {
    const paths = this.navStack.getAllPathName();
    return this.visible && (this.collectionGroup === undefined ? paths.length === 0 :
      paths[paths.length - 1] === 'shelfCollection');
  }

  private handleBookTap(book: Book, coverNodeId: string): void {
    if (this.removingBook) return;
    if (this.isManaging) {
      this.toggleBookSelection(book.id);
      return;
    }
    const onPop = (): void => { this.loadFavorites(); };
    if (this.isMissingCachedBook(book)) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_snapshot_missing') });
      } catch (_e) { /* ignore */ }
      return;
    }
    SearchCache.put(book);
    if (book.contentType === 'text' || book.contentType === 'comic') {
      const params = ShelfReaderRouteParams.fromShelf(book.id, book.cover, book.title,
        coverNodeId, this.getUIContext(), book.author);
      this.readerOpening = params.opening;
      this.navStack.pushPathByName(book.contentType === 'comic' ? 'comicReader' : 'reader', params, onPop);
      return;
    }
    this.openShelfAudioBook(book, coverNodeId, onPop);
  }

  private async openShelfAudioBook(book: Book, coverNodeId: string, onPop: () => void): Promise<void> {
    if (PlaybackStore.getInstance().isCurrentBook(book.id)) {
      this.openShelfPlayer(book.id, coverNodeId, onPop);
      return;
    }
    if (book.sourceUrl && !this.sourceNames.has(book.sourceUrl)) {
      const source = await SourceDataService.getSourceByUrl(book.sourceUrl);
      if (!this.isShelfBookRouteVisible()) return;
      if (!source) {
        this.openShelfPlayer(book.id, coverNodeId, onPop);
        return;
      }
    }
    const history = this.historyMap[book.id];
    // 没有进度 → 详情页让用户选章节
    if (!history) {
      this.navStack.pushPathByName('detail', book.id, onPop);
      return;
    }
    // 章节列表尚未加载 → 在线书源主动拉 toc 后恢复进度;否则交给详情页
    if (!book.chapters || book.chapters.length === 0) {
      if (book.bookUrl && book.sourceUrl && !book.id.startsWith('import_')) {
        this.resumeOnlineWithToc(book, history, onPop, coverNodeId);
      } else {
        this.navStack.pushPathByName('detail', book.id, onPop);
      }
      return;
    }
    // 首屏补齐进度前，单独读取点中书籍的进度。
    const idx = this.chapterIdxMap[book.id] ?? await this.readShelfChapterIndex(book, history);
    if (!this.isShelfBookRouteVisible()) return;
    if (idx < 0) {
      this.navStack.pushPathByName('detail', book.id, onPop);
      return;
    }
    SearchCache.put(book);
    // 用校正后的章节 id(idx 可能因 TOC 重排已被标题校正过),
    // 直接传 history.chapterId 会让播放器再按旧 id 找回错位置
    const resolved = book.chapters[idx];
    this.openShelfPlayer(book.id, coverNodeId, onPop, resolved.id, history.progressMs);
  }

  /** 老收藏的在线书没缓存章节时,先拉 toc 再恢复进度;期间禁用重复点击 */
  private async resumeOnlineWithToc(book: Book, history: PlayHistoryItem, onPop: () => void,
    coverNodeId: string): Promise<void> {
    if (this.resolvingTocId) return;
    this.resolvingTocId = book.id;
    try {
      // 1) 先用本地缓存的章节目录(sidecar):瞬时、无网络、不弹"加载章节"
      const localToc = await DataService.getChaptersForBook(book.id);
      if (localToc.length > 0) {
        book.chapters = localToc;
        book.chapterCount = localToc.length;
        const localIdx = DataService.resolveChapterIndex(book, history.chapterId, history.chapterTitle);
        if (localIdx >= 0) {
          this.chapterIdxMap[book.id] = localIdx;
          SearchCache.put(book);
          const resolvedLocal = book.chapters[localIdx];
          this.openShelfPlayer(book.id, coverNodeId, onPop, resolvedLocal.id, history.progressMs);
          return;
        }
        // 本地目录命中但定位不到章节(可能已下架/重排)→ 落到下面联网重拉刷新
      }
      // 2) 本地没有 → 联网拉取(此时才提示"加载章节")
      try {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.book_detail_loading_chapters') });
      } catch (_e) { /* ignore */ }
      const source = await SourceDataService.getSourceByUrl(book.sourceUrl);
      if (!source) {
        this.openShelfPlayer(book.id, coverNodeId, onPop);
        return;
      }
      let tocUrl = book.bookUrl;
      const bookInfo = await BookSourceService.getBookInfo(source, book.bookUrl, book.variables);
      const mergedVars: Record<string, string> = {};
      if (book.variables) {
        for (const k of Object.keys(book.variables)) mergedVars[k] = book.variables[k];
      }
      if (bookInfo?.variables) {
        for (const k of Object.keys(bookInfo.variables)) mergedVars[k] = bookInfo.variables[k];
      }
      if (bookInfo?.tocUrl) tocUrl = bookInfo.tocUrl;
      const tocItems = await BookSourceService.getBookToc(source, tocUrl, mergedVars, book.title);
      if (tocItems.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reader_chapter_load_failed') });
        this.navStack.pushPathByName('detail', book.id, onPop);
        return;
      }
      book.chapters = tocItems.map((item: TocItem, idx: number): Chapter => ({
        id: `${book.id}-c${idx}`,
        index: idx + 1,
        title: item.name,
        duration: item.duration || 0,
        source: { type: 'url', value: item.url },
        originSourceValue: item.url,
        variables: item.variables
      }));
      book.chapterCount = book.chapters.length;
      // 持久化新 toc,下次点击不用再拉
      await DataService.upsertCachedBook(book);
      SearchCache.put(book);
      const idx = DataService.resolveChapterIndex(book, history.chapterId, history.chapterTitle);
      if (idx < 0) {
        // 标题和 id 都定位不回去(章节可能已下架) → 交给详情页让用户选
        this.navStack.pushPathByName('detail', book.id, onPop);
        return;
      }
      this.chapterIdxMap[book.id] = idx;
      // 传校正后章节的 id:连载在头部插新章后,旧 -c{idx} 已指向别的章节,
      // 标题校正拿到正确 idx,再取它的当前 id 给播放器
      const resolved = book.chapters[idx];
      this.openShelfPlayer(book.id, coverNodeId, onPop, resolved.id, history.progressMs);
    } catch (_e) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reader_chapter_load_failed') });
      } catch (_e2) { /* ignore */ }
      this.navStack.pushPathByName('detail', book.id, onPop);
    } finally {
      this.resolvingTocId = '';
    }
  }

  private async removeActionBook(book: Book, deleteFiles: boolean): Promise<void> {
    if (this.removingBook || this.pendingShelfRemovalIds.has(book.id)) return;
    if (this.showBookActions) {
      // 先让原生菜单完成退场，避免删除宿主节点后菜单遮罩和点击锁残留。
      this.pendingRemoval = book;
      this.pendingDeleteFiles = deleteFiles;
      return;
    }
    await this.removeShelfBooks([book.id], deleteFiles, false);
  }

  private markShelfBookVisible(bookId: string, ratio: number): void {
    if (ratio > 0) this.visibleShelfBookIds.add(bookId);
    else {
      this.visibleShelfBookIds.delete(bookId);
      // 离屏的懒加载节点可能被冻结，不再等待它发出动画完成事件。
      this.completeShelfDissolve(bookId);
    }
  }

  private completeShelfDissolve(bookId: string): void {
    if (!this.pendingDissolveIds.delete(bookId)) return;
    if (this.pendingDissolveIds.size === 0) {
      const finish = this.finishShelfDissolve;
      this.finishShelfDissolve = undefined;
      finish?.();
    }
  }

  private cancelShelfDissolve(): void {
    const finish = this.finishShelfDissolve;
    this.finishShelfDissolve = undefined;
    finish?.();
    this.pendingDissolveIds.clear();
    this.dissolvingBookIds = new Set();
    const dismiss = this.finishDeleteSheetDismiss;
    this.finishDeleteSheetDismiss = undefined;
    dismiss?.();
  }

  private async dismissDeleteSheet(): Promise<void> {
    if (!this.showBatchDelete) return;
    await new Promise<void>((resolve: () => void): void => {
      const timer = setTimeout((): void => {
        this.finishDeleteSheetDismiss = undefined;
        resolve();
      }, 600);
      this.finishDeleteSheetDismiss = (): void => { clearTimeout(timer); resolve(); };
      this.showBatchDelete = false;
    });
  }

  private async animateShelfDelete(bookIds: string[]): Promise<void> {
    if (!this.alive || !this.visible) return;
    // 只为屏内书卡创建截图；批量删除共享总颗粒预算，离屏数据沿用原删除语义。
    const ids = bookIds.filter((id: string): boolean => this.visibleShelfBookIds.has(id));
    if (ids.length === 0) return;
    // 多选使用短淡出，避免并行截图和 GPU 准备把页面重排拖到数秒后。
    this.lightweightShelfDelete = bookIds.length > 1;
    this.dissolveParticleBudget = Math.max(300, Math.min(3000, Math.floor(6000 / ids.length)));
    this.pendingDissolveIds = new Set(ids);
    await new Promise<void>((resolve: () => void): void => {
      const timer = setTimeout((): void => {
        this.finishShelfDissolve = undefined;
        resolve();
      }, this.lightweightShelfDelete ? 320 : 4050);
      this.finishShelfDissolve = (): void => { clearTimeout(timer); resolve(); };
      this.dissolvingBookIds = new Set(ids);
    });
  }

  private async deleteBookFilesAndRecords(bookId: string, favoriteIds: string[]): Promise<void> {
    if (!this.context) return;
    const ids = new Set<string>(favoriteIds);
    ids.add(bookId);
    // 兼容同一有声书由首页/搜索产生的旧 id，避免未收藏页残留重复记录。
    for (const id of Array.from(ids)) {
      if (id.startsWith('search_audio_')) ids.add(id.replace('search_audio_', 'home_audio_'));
      if (id.startsWith('home_audio_')) ids.add(id.replace('home_audio_', 'search_audio_'));
    }
    const audio = AudioService.getInstance();
    const stopAudio = ids.has(PlaybackStore.getInstance().getCurrentBookId());
    const speech = TextToSpeechService.getInstance();
    if (ids.has(speech.state.bookId)) speech.stop(false, true);
    try {
      if (stopAudio) await audio.stopForClear();
      await DownloadService.getInstance().deleteBookDownload(bookId);
      if (bookId.startsWith('import_')) await DataService.removeImportedBook(bookId);
      for (const id of ids) {
        const storedBook = await DataService.getBookById(this.context, id);
        if (storedBook !== undefined && !id.startsWith('import_')) {
          await ChapterCacheService.getInstance().clearBookInBackground(id, storedBook.chapters);
          await OnlineTextContentCache.removeBook(this.context, storedBook.sourceUrl ?? '', storedBook.bookUrl || id);
        }
        await PreferenceService.removeHistory(id);
        await PreferenceService.removeProgress(id);
        await TextReadingProgressService.remove(this.context, id);
      }
      await speech.removeSavedPositions(this.context, Array.from(ids));
      await StatsService.removeBookStats(Array.from(ids));
    } finally {
      if (stopAudio) audio.unfreezePersist();
    }
  }

  private enterManagement(bookId: string = ''): void {
    if (this.removingBook || this.resolvingTocId.length > 0 ||
      this.filteredShelfBooks.length === 0) return;
    if (this.showBookActions) {
      this.pendingSelection = bookId;
      return;
    }
    this.isManaging = true;
    if (bookId.length > 0) {
      const selected = new Set(this.selectedBookIds);
      selected.add(bookId);
      this.selectedBookIds = selected;
    }
  }

  private exitManagement(): void {
    if (this.removingBook) return;
    if (!this.isManaging && !this.showBatchDelete && this.selectedBookIds.size === 0) return;
    this.showBatchDelete = false;
    this.isManaging = false;
    this.selectedBookIds = new Set();
  }

  private handleManageBack(): boolean {
    if (this.removingBook || this.addingCollectionBooks) return true;
    if (this.showCollectionPicker) { this.showCollectionPicker = false; return true; }
    if (this.showBatchGroup) { this.showBatchGroup = false; return true; }
    if (this.groupManagerVisible) {
      if (!this.savingGroups) this.groupManagerVisible = false;
      return true;
    }
    if (this.showBatchDelete) {
      this.showBatchDelete = false;
      return true;
    }
    if (!this.isManaging) return false;
    this.exitManagement();
    return true;
  }

  private toggleBookSelection(bookId: string): void {
    if (this.removingBook || this.showBatchDelete) return;
    const selected = new Set(this.selectedBookIds);
    if (selected.has(bookId)) selected.delete(bookId);
    else selected.add(bookId);
    this.selectedBookIds = selected;
  }

  private allVisibleBooksSelected(): boolean {
    const books = this.filteredShelfBooks;
    return books.length > 0 && books.every((book: Book): boolean => this.selectedBookIds.has(book.id));
  }

  private toggleSelectAllBooks(): void {
    if (this.removingBook || this.showBatchDelete) return;
    this.selectedBookIds = this.allVisibleBooksSelected() ? new Set() :
      new Set(this.filteredShelfBooks.map((book: Book): string => book.id));
  }

  private confirmBatchDelete(): void {
    if (this.selectedBookIds.size === 0 || this.removingBook) return;
    this.deleteLocalFiles = false;
    this.deleteGroupOnly = false;
    this.showBatchDelete = true;
  }

  private async removeFromGroup(bookIds: string[]): Promise<void> {
    if (this.removingBook) return;
    this.removingBook = true;
    try {
      await PreferenceService.setBookGroup(bookIds, '');
      this.showBatchDelete = false;
      this.selectedBookIds = new Set();
      this.isManaging = false;
      await this.loadFavorites();
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.rule_source_operation_failed') });
    } finally { this.removingBook = false; }
  }

  @Builder
  buildBatchGroupSheet() {
    BookGroupSheet({ onConfirm: async (group: string, groups: string[]): Promise<void> => {
      const ids = this.filteredShelfBooks.filter((book: Book): boolean =>
        this.selectedBookIds.has(book.id)).map((book: Book): string => book.id);
      if (ids.length === 0 || this.removingBook) return;
      this.removingBook = true;
      try {
        await PreferenceService.setBookGroup(ids, group, groups);
        this.showBatchGroup = false;
        this.selectedBookIds = new Set();
        this.isManaging = false;
        await this.loadFavorites();
      } finally { this.removingBook = false; }
    } })
  }

  private updatePendingShelfRemoval(bookIds: string[]): void {
    // 仅影响展示，持久化成功前保留原书单及别名，失败时可原位恢复。
    this.pendingShelfRemovalIds = new Set([...Array.from(this.pendingShelfRemovalIds), ...bookIds]);
    if (this.alive) this.updateShelfData(this.filteredShelfBooks);
  }

  private async refreshShelfAfterRemoval(bookIds: string[], finishedIds: string[]): Promise<void> {
    const finished = new Set<string>(finishedIds);
    this.pendingShelfRemovalIds = new Set(Array.from(this.pendingShelfRemovalIds)
      .filter((id: string): boolean => !finished.has(id)));
    if (!this.alive) return;
    this.favoritesLoadSerial++;
    const removed = new Set<string>(bookIds);
    // 复用已加载的书籍和进度；无需为删除重读整份目录、扫描章节并重新分页。
    this.favoriteBooks = this.favoriteBooks.filter((book: Book): boolean => !removed.has(book.id));
    this.pinnedBookIds = new Set(Array.from(this.pinnedBookIds).filter((id: string): boolean => !removed.has(id)));
    for (const id of removed) this.favoriteIdsByBookId.delete(id);
    this.missingFavoriteCount = this.favoriteBooks.filter((book: Book): boolean => this.isMissingCachedBook(book)).length;
    this.updateShelfData(this.filteredShelfBooks);
    if (this.removingBook || this.pendingShelfRemovalIds.size > 0) return;
    // 删除期间云同步/其他页面可能增删收藏，仅在集合确实变化时补充加载。
    const expected = new Set<string>();
    for (const book of this.favoriteBooks) {
      for (const id of this.favoriteIdsByBookId.get(book.id) ?? [book.id]) expected.add(id);
    }
    const stored = await PreferenceService.getShelfFavorites();
    if (stored.length !== expected.size || stored.some((id: string): boolean => !expected.has(id))) {
      await this.loadFavorites();
    }
  }

  private async deleteSelectedBooks(): Promise<void> {
    if (this.removingBook || !this.showBatchDelete || !this.context) return;
    const books = this.filteredShelfBooks.filter((book: Book): boolean =>
      this.selectedBookIds.has(book.id));
    if (books.length === 0) { this.showBatchDelete = false; return; }
    if (this.deleteGroupOnly && this.shelfGroup && this.shelfGroup !== BookPresentation.UNGROUPED) {
      await this.removeFromGroup(books.map((book: Book): string => book.id));
      return;
    }
    await this.removeShelfBooks(books.map((book: Book): string => book.id), this.deleteLocalFiles, true);
  }

  private async removeShelfBooks(bookIds: string[], deleteFiles: boolean, batch: boolean): Promise<void> {
    // 固定本批身份，后台执行期间切换筛选、重载或提交下一批都不会改变删除目标。
    const aliases: Map<string, string[]> = new Map();
    for (const id of bookIds) aliases.set(id, (this.favoriteIdsByBookId.get(id) ?? [id]).slice());
    this.removingBook = true;
    this.favoritesLoadSerial++;
    this.cancelAutoUpdate();
    try {
      if (batch) await this.dismissDeleteSheet();
      await this.animateShelfDelete(bookIds);
    } catch (_error) {
      // 动画失败不取消用户已确认的删除。
    } finally {
      this.updatePendingShelfRemoval(bookIds);
      this.cancelShelfDissolve();
      // 交互锁只保护弹框退场和动画，文件清理及落盘不占用页面。
      this.removingBook = false;
      this.exitManagement();
    }
    const task = this.shelfRemovalTask.then(async (): Promise<void> => {
      const removedBooks: string[] = [];
      const removedFavoriteIds: string[] = [];
      let failure: Resource | undefined = undefined;
      try {
        // 连续提交的批次共用队列，避免同时改写导入索引；逐本让出 UI 事件循环。
        for (const id of bookIds) {
          await new Promise<void>((resolve): void => { setTimeout(resolve, 0); });
          const favoriteIds = aliases.get(id) ?? [id];
          try {
            if (deleteFiles) await this.deleteBookFilesAndRecords(id, favoriteIds);
            removedBooks.push(id);
            removedFavoriteIds.push(...favoriteIds);
          } catch (_error) {
            // 失败项保留收藏，其他项继续。
          }
        }
        this.committingShelfRemoval = true;
        try { await PreferenceService.removeFavorites(removedFavoriteIds); }
        finally { this.committingShelfRemoval = false; }
      } catch (_error) {
        removedBooks.length = 0;
        failure = deleteFiles ? $r('app.string.shelf_batch_files_failed') : $r('app.string.shelf_batch_failed');
      }
      // 只收尾本批书籍，不关闭后来打开的弹框、不重置新的选择或动画。
      try { await this.refreshShelfAfterRemoval(removedBooks, bookIds); } catch (_refreshError) {}
      if (!this.alive) return;
      this.scheduleAutoUpdate();
      const paths = this.navStack.getAllPathName();
      if (!this.visible || (this.collectionGroup === undefined ? paths.length > 0 :
        paths[paths.length - 1] !== 'shelfCollection')) return;
      const failedCount = bookIds.length - removedBooks.length;
      if (failure !== undefined || batch || failedCount > 0) {
        this.getUIContext().getPromptAction().showToast({ message: failure ?? (failedCount > 0 ?
          $r('app.string.shelf_batch_partial', removedBooks.length, failedCount) :
          $r('app.string.shelf_batch_removed', removedBooks.length)) });
      }
    });
    this.shelfRemovalTask = task.catch((): void => {});
    await this.shelfRemovalTask;
  }

  private async toggleBookPinned(bookId: string): Promise<void> {
    if (this.pinningBook || this.removingBook) return;
    this.pinningBook = true;
    try {
      await PreferenceService.setFavoritesPinned(this.favoriteIdsByBookId.get(bookId) ?? [bookId],
        !this.pinnedBookIds.has(bookId));
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_pin_failed') });
    } finally {
      this.pinningBook = false;
    }
  }

  private bookMenuOptions(): ContextMenuOptions {
    const options: ContextMenuOptions = {
      preview: MenuPreviewMode.NONE,
      backgroundColor: AppMaterial.SheetBackground,
      backgroundBlurStyle: AppMaterial.SheetBlur,
      onAppear: (): void => { this.pressedShelfBookId = ''; this.showBookActions = true; },
      onDisappear: (): void => {
        this.showBookActions = false;
        const detailBookId = this.pendingDetailBookId;
        this.pendingDetailBookId = '';
        if (detailBookId.length > 0 && this.alive) {
          this.navStack.pushPathByName('detail', detailBookId, (): void => { this.loadFavorites(); });
        }
        const pinBookId = this.pendingPinBookId;
        this.pendingPinBookId = '';
        if (pinBookId.length > 0) this.toggleBookPinned(pinBookId);
        const hiddenBookId = this.pendingHiddenBookId;
        this.pendingHiddenBookId = '';
        if (hiddenBookId.length > 0) this.setBooksHidden([hiddenBookId]);
        const selectedId = this.pendingSelection;
        this.pendingSelection = '';
        if (selectedId.length > 0) this.enterManagement(selectedId);
        if (this.pendingManagementExit) {
          this.pendingManagementExit = false;
          this.exitManagement();
        }
        const groupRemoval = this.pendingGroupRemoval;
        this.pendingGroupRemoval = '';
        if (groupRemoval) this.removeFromGroup([groupRemoval]);
        const book = this.pendingRemoval;
        this.pendingRemoval = null;
        if (book !== null) this.removeActionBook(book, this.pendingDeleteFiles);
      }
    };
    if (PlatformCompat.immersiveMaterial) options.systemMaterial = AppMaterial.Sheet;
    return options;
  }

  private bookActionIcon(icon: Resource, color: ResourceColor = $r('sys.color.font_primary')): SymbolGlyphModifier {
    const modifier: SymbolGlyphModifier = new SymbolGlyphModifier(icon);
    modifier.fontSize('18vp').fontColor([color]);
    return modifier;
  }

  @Builder
  bookActions(book: Book) {
    Menu() {
      MenuItem({ content: this.isManaging ? $r('app.string.common_done') : $r('app.string.shelf_manage'),
        symbolStartIcon: this.bookActionIcon(this.isManaging ?
          $r('sys.symbol.checkmark') : $r('sys.symbol.checkmark_square')) })
        .enabled(!this.removingBook)
        .onClick((): void => {
          if (this.isManaging) this.pendingManagementExit = true;
          else this.enterManagement(book.id);
        })
      MenuItem({ content: this.hiddenShelf ? $r('app.string.shelf_unhide_book') : $r('app.string.shelf_hide_book'),
        symbolStartIcon: this.bookActionIcon(this.hiddenShelf ? $r('sys.symbol.eye') : $r('sys.symbol.eye_slash')) })
        .enabled(!this.removingBook && !this.savingHidden)
        .onClick((): void => { this.pendingHiddenBookId = book.id; })
      MenuItem({ content: $r('app.string.shelf_view_detail'),
        symbolStartIcon: this.bookActionIcon($r('sys.symbol.info_circle')) })
        .enabled(!this.removingBook)
        .onClick((): void => { this.pendingDetailBookId = book.id; })
      MenuItem({ content: $r('app.string.shelf_group_settings'),
        symbolStartIcon: this.bookActionIcon($r('sys.symbol.folder')) })
        .enabled(!this.removingBook)
        .onClick((): void => this.openGroupManager(book))
      MenuItem({ content: $r('app.string.shelf_edit_title'),
        symbolStartIcon: this.bookActionIcon($r('sys.symbol.square_and_pencil')) })
        .enabled(!this.removingBook)
        .onClick((): void => { this.editingBook = book; this.showBookEditor = true; })
      if (!this.isManaging) {
      MenuItem({ content: this.pinnedBookIds.has(book.id) ?
        $r('app.string.shelf_unpin') : $r('app.string.shelf_pin'),
        symbolStartIcon: this.bookActionIcon(this.pinnedBookIds.has(book.id) ?
          $r('sys.symbol.pin_slash') : $r('sys.symbol.pin')) })
        .enabled(!this.pinningBook && !this.removingBook)
        .onClick((): void => { this.pendingPinBookId = book.id; })
      if (this.shelfGroup && this.shelfGroup !== BookPresentation.UNGROUPED) {
        MenuItem({ content: $r('app.string.shelf_remove_from_group'),
          symbolStartIcon: this.bookActionIcon($r('sys.symbol.minus_circle')) })
          .enabled(!this.removingBook)
          .onClick((): void => { this.pendingGroupRemoval = book.id; })
      }
      MenuItem({ content: $r('app.string.shelf_delete_only'),
        symbolStartIcon: this.bookActionIcon($r('sys.symbol.minus_circle'), AppColor.Brand) })
        .contentFontColor(AppColor.Brand)
        .onClick((): void => { this.removeActionBook(book, false); })
      MenuItem({ content: $r('app.string.shelf_delete_local'),
        symbolStartIcon: this.bookActionIcon($r('sys.symbol.trash'), $r('sys.color.ohos_id_color_warning')) })
        .contentFontColor($r('sys.color.ohos_id_color_warning'))
        .onClick((): void => { this.removeActionBook(book, true); })
      }
    }
  }

  @LocalBuilder
  private buildHiddenShelfPasswordDialog() {
    HiddenShelfPasswordDialog({ form: this.hiddenShelfPasswordForm,
      onConfirm: (): void => { this.verifyHiddenShelfPassword(); },
      onCancel: (): void => this.closeHiddenShelfPasswordDialog()
    })
  }

  @LocalBuilder
  private buildHiddenShelfUnlock() {
    Scroll() {
      Column({ space: AppSpace.Md }) {
        SymbolGlyph($r('sys.symbol.lock')).fontSize(36).fontColor([AppColor.Brand])
        Row({ space: 4 }) {
          Text($r('app.string.shelf_hidden_title')).fontSize(AppFont.Title)
            .fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary)
          SettingsHintButton({ title: $r('app.string.shelf_security_title'),
            message: this.hiddenShelfSecurity.mode === HiddenShelfLockMode.Face && !this.hiddenShelfSecurity.faceAvailable ?
              $r('app.string.shelf_security_face_unavailable') : $r('app.string.shelf_security_password_hint') })
        }
        if (!this.hiddenShelfReady) {
          if (this.hiddenShelfLoadFailed) {
            Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL })
              .fontColor(AppColor.Brand).onClick((): void => { this.prepareHiddenShelf(); })
          } else {
            InfinityLoadingIndicator({ indicatorSize: 28 })
          }
        } else if (this.hiddenShelfAuthBusy) {
          InfinityLoadingIndicator({ indicatorSize: 28 })
        } else {
          Button($r('app.string.shelf_security_unlock')).backgroundColor(AppColor.Brand).fontColor(AppColor.OnBrand)
            .onClick((): void => { this.unlockHiddenShelf(); }).id('hidden-shelf-unlock')
        }
        if (this.hiddenShelfAuthError !== '') {
          Text(this.hiddenShelfAuthError).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary)
            .textAlign(TextAlign.Center)
        }
      }.width('100%').constraintSize({ maxWidth: 440 }).padding({ left: AppSpace.Lg, right: AppSpace.Lg,
        top: MINI_TITLE_BAR_HEIGHT + this.shelfHeaderHeight() + AppSpace.Xl, bottom: this.shelfContentEndOffset() })
    }.width('100%').height('100%').scrollBar(BarState.Off).id('hidden-shelf-locked')
      .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => this.reportCollectionContentLayout(size))
  }

  @LocalBuilder
  private buildShelfBody() {
    Column() {
      if (this.hiddenShelf && !this.hiddenShelfUnlocked) {
        this.buildHiddenShelfUnlock()
      } else if (this.loading && (this.collectionGroup === undefined || this.collectionContentReported)) {
        Column() {
          InfinityLoadingIndicator({ indicatorSize: 28 })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          .padding({ top: this.collectionGroup !== undefined ? this.collectionHeaderHeight + 8 :
            this.topSafeVp + MINI_TITLE_BAR_HEIGHT + this.shelfHeaderHeight(), bottom: this.shelfContentEndOffset() })
          .id(this.collectionGroup !== undefined ? 'shelf-collection-loading' : 'shelf-loading')
      } else if (this.loading) {
        Blank().width('100%').height('100%')
      } else if (this.viewMode === 3) {
        ShelfCollectionView({ groups: this.collectionGroups, recent: this.collectionRecent,
          recentReady: this.collectionRecentReady, journey: this.readingJourney,
          historyEnabled: this.historyEnabled, visible: this.shelfActive,
          overviewVisible: this.shelfDisplaySettings.shelfCollectionOverviewVisible,
          reorderEnabled: this.shelfQuery.length === 0,
          onReorder: async (groups: string[]): Promise<void> => {
            await this.saveCollectionOrder(groups);
          },
          topInset: this.topSafeVp + MINI_TITLE_BAR_HEIGHT + this.shelfHeaderHeight() + 6,
          bottomInset: this.shelfContentEndOffset(), scroller: this.listScroller,
          onGroup: (group: string): void => this.openCollectionGroup(group),
          onBook: (book: Book, coverId: string): void => this.handleBookTap(book, coverId),
          onRecords: (): void => this.onRecords(),
          onRecentTouch: (active: boolean): void => this.onRecentTouch(active),
          onContentScroll: (offset: number, state: ScrollState): void => this.handleShelfScroll(offset, state),
          onScrollStopped: (): void => this.finishShelfScroll() })
      } else if (this.shelfResultCount === 0) {
        List({ scroller: this.listScroller }) {
          ListItemGroup({ header: this.buildShelfContentInset() }) {
            ListItem() {
              Column({ space: AppSpace.Md }) {
                if (this.shelfBooks.length === this.pendingShelfRemovalIds.size) {
                  Text(this.hiddenShelf ? (this.hiddenShelfUnlocked ? $r('app.string.shelf_hidden_empty') :
                    $r('app.string.shelf_hidden_locked_hint')) : $r('app.string.shelf_empty_hint')).fontSize(AppFont.Body)
                    .fontColor($r('sys.color.font_secondary'))
                    .textAlign(TextAlign.Center)
                } else {
                  Text($r('app.string.shelf_filter_empty')).fontSize(AppFont.Body)
                    .fontColor($r('sys.color.font_secondary'))
                  Text($r('app.string.shelf_filter_empty_hint')).fontSize(AppFont.Caption)
                    .fontColor($r('sys.color.font_tertiary'))
                }
              }.width('100%').padding(AppSpace.Lg)
            }.onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => this.reportCollectionContentLayout(size))
          }
        }.width('100%').height('100%').scrollBar(BarState.Off)
        .contentEndOffset(this.shelfContentEndOffset())
         .onDidScroll((offset: number, state: ScrollState): void => this.handleShelfScroll(offset, state))
        .onScrollStop((): void => this.finishShelfScroll())
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      } else if (this.viewMode === 0) {
        // 三列书卡复用 List 的首尾边界，内容不足一屏时回弹后仍停留在安全起点。
        List({ scroller: this.listScroller }) {
          ListItemGroup({ header: this.buildShelfContentInset(), space: AppSpace.Md }) {
            LazyForEach(this.bookDataSource, (book: Book) => {
              ListItem() {
                RecordDissolveEffect({ snapshotId: `${this.shelfCoverId(book, false)}-dissolve`,
                  itemHeight: undefined, particleBudget: this.dissolveParticleBudget,
                  lightweight: this.lightweightShelfDelete,
                  active: this.visible && this.dissolvingBookIds.has(book.id),
                  content: (): void => this.buildBookTile(book),
                  onFinished: (): void => this.completeShelfDissolve(book.id) })
              }
              .clip(false)
              .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => this.reportCollectionContentLayout(size))
              .onVisibleAreaChange([0], (_visible: boolean, ratio: number): void =>
                this.markShelfBookVisible(book.id, ratio))
              // 元数据变化时更新书卡；阅读进度由 @Local 映射驱动文本，不能重建封面。
            }, (book: Book) => JSON.stringify([book.id, book.contentType, book.title, book.cover, this.showShelfSource,
              this.getChapterCount(book)]))
          }
        }
        .lanes(this.bookColumns, AppSpace.Sm)
        .enableScrollInteraction(!this.removingBook)
        .cachedCount(this.collectionGroup === undefined ? 6 : 2)
        .width('100%')
        .height('100%')
        .padding({
          left: AppSpace.Md,
          right: AppSpace.Md
        })
        .contentEndOffset(this.shelfContentEndOffset())
         .onDidScroll((offset: number, state: ScrollState): void => this.handleShelfScroll(offset, state))
        .onScrollStop((): void => this.finishShelfScroll())
        .scrollBar(BarState.Off)
        // 内容不足一屏时也提供原生回弹。
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .backgroundColor(Color.Transparent)
      } else {
        List({ scroller: this.listScroller }) {
          ListItemGroup({ header: this.buildShelfContentInset(), space: AppSpace.Sm }) {
            LazyForEach(this.bookDataSource, (book: Book) => {
              ListItem() {
                RecordDissolveEffect({ snapshotId: `${this.shelfCoverId(book, true)}-dissolve`,
                  itemHeight: undefined, particleBudget: this.dissolveParticleBudget,
                  lightweight: this.lightweightShelfDelete,
                  active: this.visible && this.dissolvingBookIds.has(book.id),
                  content: (): void => this.buildListItem(book),
                  onFinished: (): void => this.completeShelfDissolve(book.id) })
              }
              .clip(false)
              .onVisibleAreaChange([0], (_visible: boolean, ratio: number): void =>
                this.markShelfBookVisible(book.id, ratio))
            }, (book: Book) => JSON.stringify([book.id, book.contentType, book.title, book.cover, this.showShelfSource,
              this.getChapterCount(book), book.author, book.narrator, book.intro, book.category,
              book.rating, book.completed, book.wordCount, book.latestChapterTitle, book.updateTime]))
          }
        }
        .cachedCount(6)
        .enableScrollInteraction(!this.removingBook)
        .width('100%')
        .height('100%')
        .padding({
          left: AppSpace.Md,
          right: AppSpace.Md
        })
        .contentEndOffset(this.shelfContentEndOffset())
         .onDidScroll((offset: number, state: ScrollState): void => this.handleShelfScroll(offset, state))
        .onScrollStop((): void => this.finishShelfScroll())
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .backgroundColor(Color.Transparent)
      }
    }
    .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 24 }).tag('page-type-swipe')
      .onActionEnd((event: GestureEvent): void => this.handleShelfTypeSwipe(event)))
    .onGestureJudgeBegin((info: GestureInfo): GestureJudgeResult =>
      info.tag === 'page-type-swipe' && (this.viewMode === 3 || GeneralSettings.current.swipeSwitchTabs) ?
        GestureJudgeResult.REJECT : GestureJudgeResult.CONTINUE)
    .width('100%')
    .height('100%')
    .layoutWeight(1)
    .backgroundColor(Color.Transparent)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.collectionGroup === undefined) {
        ThemeBackgroundComponent({ scene: ThemeBackgroundScene.Shelf, appScene: AppBackgroundScene.Shelf })
      }

      if (this.collectionGroup !== undefined) {
        Stack({ alignContent: Alignment.Top }) {
          this.buildShelfBody()
          FrostedPageHeader({ onHeightChange: (height: number): void => { this.collectionHeaderHeight = height; } }) {
            this.buildCollectionDragHandle()
            this.buildCollectionTitleBar()
            this.buildCollectionFilter()
          }
        }.width('100%').height('100%')
      } else {
        HdsNavigation() {
          this.buildShelfBody()
        }
        .mode(NavigationMode.Stack)
        .titleBar({
          avoidLayoutSafeArea: true,
          content: this.shelfTitleBarContent,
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
                  mainTitleColor: $r('sys.color.font_primary')
                },
                menuStyle: {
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
                  mainTitleColor: $r('sys.color.font_primary')
                },
                menuStyle: {
                  iconColor: $r('sys.color.icon_primary')
                }
              }
            },
            systemMaterialEffect: HdsCompat.material
          }
        })
        .titleMode(HdsNavigationTitleMode.MINI)
        .hideBackButton(true)
        .bindToScrollable([this.listScroller])
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
      }

      Column().width(0).height(0)
        .bindSheet($$this.showCollectionPicker, this.buildCollectionPicker(), {
          height: '76%', detents: ['76%', SheetSize.LARGE], preferType: SheetType.BOTTOM,
          dragBar: true, showClose: false, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.SheetBlur,
          systemMaterial: PlatformCompat.immersiveMaterial ? AppMaterial.Sheet : undefined,
          onWillDismiss: (action: DismissSheetAction): void => { if (!this.addingCollectionBooks) action.dismiss(); }
        })
      Column().width(0).height(0)
        .bindSheet($$this.showBookEditor, this.buildBookEditor(), {
          height: '85%', detents: ['85%', '45%', SheetSize.LARGE], preferType: SheetType.BOTTOM, dragBar: true, showClose: true, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.SheetBlur, systemMaterial: AppMaterial.Sheet
        })
      Column().width(0).height(0)
        .bindSheet($$this.showBatchGroup, this.buildBatchGroupSheet(), {
          height: '65%', detents: ['65%', '45%', SheetSize.LARGE], preferType: SheetType.BOTTOM, dragBar: true, showClose: true, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.SheetBlur, systemMaterial: AppMaterial.Sheet,
          onWillDismiss: (action: DismissSheetAction): void => { if (!this.removingBook) action.dismiss(); }
        })
      Column().width(0).height(0)
        .bindSheet($$this.groupManagerVisible, this.buildGroupManager(), {
          height: '100%', detents: ['100%'], preferType: SheetType.BOTTOM, dragBar: false, showClose: false, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.SheetBlur,
          systemMaterial: PlatformCompat.immersiveMaterial ? AppMaterial.Sheet : undefined,
          onWillDismiss: (action: DismissSheetAction): void => { if (!this.savingGroups) action.dismiss(); }
        })
      Column().width(0).height(0)
        .bindSheet($$this.showUpdates, this.buildUpdatesSheet(), {
          height: '72%', detents: ['72%', '45%', SheetSize.LARGE], preferType: SheetType.BOTTOM, showClose: true, dragBar: true,
          backgroundColor: AppMaterial.SheetBackground, blurStyle: AppMaterial.SheetBlur,
          systemMaterial: AppMaterial.Sheet,
          onDisappear: (): void => {
            const id = this.pendingUpdateBookId;
            this.pendingUpdateBookId = '';
            if (id.length > 0 && this.alive) this.onBookTap(id);
          }
        })

      if (this.isManaging) {
        Stack({ alignContent: Alignment.Bottom }) {
          this.buildBatchActions()
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent)
      }
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], this.collectionGroup === undefined ? [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM] : [])
    .id(this.collectionGroup === undefined ? SHELF_LAYOUT_ID : 'shelf-collection-layout')
    .bindSheet($$this.showBatchDelete, this.buildBatchDeleteSheet(), {
      height: SheetSize.FIT_CONTENT,
      detents: [SheetSize.FIT_CONTENT, '45%', SheetSize.LARGE], preferType: SheetType.BOTTOM,
      showClose: false,
      dragBar: true,
      backgroundColor: AppMaterial.SheetBackground,
      blurStyle: AppMaterial.SheetBlur,
      systemMaterial: PlatformCompat.immersiveMaterial ? AppMaterial.Sheet : undefined,
      onDisappear: (): void => {
        const finish = this.finishDeleteSheetDismiss;
        this.finishDeleteSheetDismiss = undefined;
        finish?.();
      },
      onWillDismiss: (action: DismissSheetAction): void => {
        if (!this.removingBook) action.dismiss();
      }
    })
    .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => {
      if (typeof size.width === 'number' && size.width > 0) {
        this.bookColumns = AdaptiveLayout.bookColumns(size.width);
      }
    })
  }

  @Builder
  buildBookEditor() {
    if (this.editingBook !== null) {
      BookEditSheet({ book: this.editingBook, onSaved: (book: Book): void => {
        SearchCache.put(book);
        AudioService.getInstance().updateBookPresentation(book);
        TextToSpeechService.getInstance().updateBookPresentation(book);
        WidgetUpdater.updateBookPresentation(book).catch((): void => {});
        this.showBookEditor = false;
        this.shelfGroups = BookPresentation.groups.slice();
        this.syncFavoriteBook(book);
      } })
    }
  }

  @Builder
  buildUpdatesSheet() {
    Column({ space: 0 }) {
      Column({ space: 8 }) {
        Text($r('app.string.shelf_updates_title'))
          .fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        Text($r('app.string.shelf_update_daily_hint'))
          .fontSize(13).fontColor($r('sys.color.font_secondary'))
        if (this.updateReport.checkedAt > 0) {
          Text($r('app.string.shelf_update_time', new Date(this.updateReport.checkedAt).toLocaleString()))
            .fontSize(11).fontColor($r('sys.color.font_tertiary'))
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 24, right: 52, top: 12, bottom: 22 })

      Row({ space: 8 }) {
        Text($r('app.string.shelf_update_book_count', this.updateReport.entries.length))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppColor.Brand)
        Blank()
        Text($r('app.string.shelf_update_checked_count', this.updateReport.checkedCount))
          .fontSize(12).fontColor($r('sys.color.font_secondary'))
      }.width('100%').padding({ left: 24, right: 24, bottom: 12 })

      if (this.updateReport.entries.length > 0) {
        List({ space: 0 }) {
          LazyForEach(this.updateData, (item: BookUpdateInfo) => {
            ListItem() {
              Row({ space: 14 }) {
                PhysicalBookCover({ url: item.cover, title: item.title, imgWidth: 52 })
                Column({ space: 7 }) {
                  Text(item.title).fontSize(16).fontWeight(FontWeight.Medium)
                    .fontColor($r('sys.color.font_primary')).maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.latestChapter || $r('app.string.shelf_update_new_content'))
                    .fontSize(12).fontColor($r('sys.color.font_secondary')).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.isText ? $r('app.string.shelf_update_text_total', item.oldCount, item.newCount) :
                    $r('app.string.shelf_update_audio_total', item.oldCount, item.newCount))
                    .fontSize(11).fontColor($r('sys.color.font_tertiary'))
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                Text(item.isText ? $r('app.string.shelf_update_text_delta', item.newCount - item.oldCount) :
                  $r('app.string.shelf_update_audio_delta', item.newCount - item.oldCount))
                  .fontSize(12).fontWeight(FontWeight.Medium).fontColor(AppColor.Brand)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .backgroundColor(AppColor.BrandSoft).borderRadius(16)
              }.width('100%').padding({ top: 16, bottom: 16 })
              .onClick((): void => {
                this.pendingUpdateBookId = item.bookId;
                this.showUpdates = false;
              })
            }
          }, (item: BookUpdateInfo): string => `${item.bookId}:${item.newCount}:${this.updateReport.checkedAt}`)
        }.layoutWeight(1).width('100%').padding({ left: 24, right: 24 })
        .divider({ strokeWidth: 0.5, color: AppColor.Divider, startMargin: 66 })
        .scrollBar(BarState.Off).cachedCount(3).edgeEffect(EdgeEffect.Spring)
      } else {
        Column({ space: 14 }) {
          if (this.checkingUpdates) {
            InfinityLoadingIndicator({ indicatorSize: 36 })
          } else {
            SymbolGlyph($r('sys.symbol.book')).fontSize(36).fontColor([$r('sys.color.font_tertiary')])
          }
          Text(this.checkingUpdates ? $r('app.string.shelf_update_checking') :
            this.updateReport.checkedAt > 0 ? $r('app.string.shelf_update_no_new') :
              $r('app.string.shelf_update_no_record'))
            .fontSize(16).fontColor($r('sys.color.font_secondary'))
          Text($r('app.string.shelf_update_empty_hint'))
            .fontSize(12).fontColor($r('sys.color.font_tertiary')).textAlign(TextAlign.Center)
        }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center).padding(24)
      }

      Column({ space: 12 }) {
        if (this.updateReport.failedCount > 0) {
          Text($r('app.string.shelf_update_failed_count', this.updateReport.failedCount))
            .fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
        }
        Button(this.checkingUpdates ? $r('app.string.shelf_update_checking') : $r('app.string.shelf_update_check_now'),
          { type: ButtonType.Capsule })
          .height(46).width('100%').fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(AppColor.OnBrand).backgroundColor(AppColor.Brand).enabled(!this.checkingUpdates)
          .onClick((): void => { this.refreshOnlineBooks(false); })
      }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 + WindowUtils.getBottomSafeVp() })
    }.width('100%').height('100%').backgroundColor(Color.Transparent)
  }

  @Builder
  buildSelectionMark(book: Book) {
    Stack() {
      SymbolGlyph($r('sys.symbol.checkmark')).fontSize(14).fontColor([AppColor.OnBrand])
        .opacity(this.selectedBookIds.has(book.id) ? 1 : 0)
        .scale({ x: this.selectedBookIds.has(book.id) ? 1 : 0.5,
          y: this.selectedBookIds.has(book.id) ? 1 : 0.5 })
        .animation({ curve: AppCurve.Spring })
    }
    .width(26).height(26)
    .borderRadius(AppRadius.Pill)
    .backgroundColor(this.selectedBookIds.has(book.id) ? AppColor.Brand : $r('sys.color.comp_background_primary'))
    .border({ width: 1.5, color: this.selectedBookIds.has(book.id) ? AppColor.Brand : $r('sys.color.font_tertiary') })
    .animation({ duration: AppMotion.Fast, curve: AppCurve.Standard })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildBatchActions() {
    ShelfBatchActions({
      selectedCount: this.selectedBookIds.size,
      totalCount: this.filteredShelfBooks.length,
      allSelected: this.allVisibleBooksSelected(),
      busy: this.removingBook || this.savingHidden,
      hiddenShelf: this.hiddenShelf,
      onHide: (): void => { this.setBooksHidden(Array.from(this.selectedBookIds)); },
      onSelectAll: (): void => this.toggleSelectAllBooks(),
      onDelete: (): void => this.confirmBatchDelete(),
      onGroup: (): void => { this.showBatchGroup = true; }
    })
      .width(`calc(100% - ${AppSpace.Md * 2}vp)`)
      .margin({ bottom: this.batchActionsBottomInset() })
  }

  @Builder
  buildBatchDeleteSheet() {
    Column({ space: AppSpace.Md }) {
      Text($r('app.string.shelf_batch_title', this.selectedBookIds.size))
        .fontSize(AppFont.Title).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        .width('100%')
      Text($r('app.string.shelf_batch_description'))
        .fontSize(AppFont.Body).fontColor($r('sys.color.font_secondary')).width('100%')
      if (this.shelfGroup && this.shelfGroup !== BookPresentation.UNGROUPED) {
        Row({ space: AppSpace.Sm }) {
          Checkbox({ name: 'shelfRemoveFromGroup' }).select(this.deleteGroupOnly).selectedColor(AppColor.Brand)
            .enabled(!this.removingBook).onChange((checked: boolean): void => {
              this.deleteGroupOnly = checked;
              if (checked) this.deleteLocalFiles = false;
            })
          Text($r('app.string.shelf_remove_from_group')).layoutWeight(1).fontColor($r('sys.color.font_primary'))
        }.width('100%')
      }
      Row({ space: AppSpace.Sm }) {
        Checkbox({ name: 'shelfDeleteLocalFiles' })
          .select(this.deleteLocalFiles).selectedColor(AppColor.Brand)
          .enabled(!this.removingBook)
          .onChange((checked: boolean): void => { this.deleteLocalFiles = checked; if (checked) this.deleteGroupOnly = false; })
          .accessibilityText($r('app.string.shelf_batch_delete_files'))
        Column({ space: 4 }) {
          Text($r('app.string.shelf_batch_delete_files'))
            .fontSize(AppFont.Body).fontColor($r('sys.color.font_primary')).width('100%')
          Text($r('app.string.shelf_batch_files_hint'))
            .fontSize(AppFont.Caption).fontColor($r('sys.color.font_secondary')).width('100%')
        }.layoutWeight(1)
        .onClick((): void => { if (!this.removingBook) { this.deleteLocalFiles = !this.deleteLocalFiles; if (this.deleteLocalFiles) this.deleteGroupOnly = false; } })
      }.width('100%').padding(AppSpace.Sm)
      .backgroundColor($r('sys.color.comp_background_secondary')).borderRadius(AppRadius.Md)
      Row({ space: AppSpace.Md }) {
        Button($r('app.string.common_cancel'), { type: ButtonType.Capsule })
          .layoutWeight(1).height(48).fontColor(AppColor.Brand).backgroundColor(AppColor.BrandSoft)
          .enabled(!this.removingBook).onClick((): void => { this.showBatchDelete = false; })
        Button({ type: ButtonType.Capsule }) {
          Row({ space: AppSpace.Xs }) {
            if (this.removingBook) {
              InfinityLoadingIndicator({ indicatorSize: 20 })
            }
            Text(this.removingBook ? $r('app.string.shelf_batch_deleting') :
              $r('app.string.shelf_delete_count', this.selectedBookIds.size))
              .fontSize(AppFont.Body).fontColor(Color.White)
          }
        }.layoutWeight(1).height(48).backgroundColor($r('sys.color.ohos_id_color_warning'))
        .enabled(!this.removingBook && this.selectedBookIds.size > 0)
        .onClick((): void => { this.deleteSelectedBooks(); })
      }.width('100%')
    }.width('100%').padding({ left: 24, right: 24, top: 12, bottom: 24 + WindowUtils.getBottomSafeVp() })
  }

  @LocalBuilder
  buildShelfContentInset() {
    // 使用真实的全宽组头预留导航空间，避免沉浸导航绑定后的滚动偏移影响首行位置。
    Column() {
      Row().width('100%')
        .height(this.collectionGroup !== undefined ? this.collectionHeaderHeight + 8 :
          this.topSafeVp + SHELF_FILTER_TOP_OFFSET + this.shelfHeaderHeight() + SHELF_CONTENT_GAP)
        .hitTestBehavior(HitTestMode.None)
    }.width('100%')
  }

  @Builder
  buildShelfTitleBar() {
    if (this.collectionGroup !== undefined) {
      this.buildCollectionTitleBar()
    } else {
    Row({ space: 4 }) {
      Text(this.isManaging ? $r('app.string.shelf_selected_count', this.selectedBookIds.size) :
        $r('app.string.shelf_title'))
        .id('shelf-title')
        .gesture(LongPressGesture({ repeat: false, duration: 800 }).onAction((): void => this.openHiddenShelf()))
        .accessibilityDescription($r('app.string.shelf_hidden_open_hint'))
        .fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
      // 字形的视觉中心略高于行盒，按钮组上移 2vp 与标题对齐。
      Row({ space: 4 }) {
        // 仅收起态按钮与 Search 配对；展开态保留独立收起入口，不占用共享 ID。
        Stack() {
          if (!this.showShelfSearch) {
            ImmersiveCircleButton({
              diameter: 36, iconSize: 22, useMaterial: false,
              icon: $r('sys.symbol.magnifyingglass'),
              label: $r('app.string.shelf_search_expand'),
              themeButtonRole: this.shelfKeyword.trim().length > 0 ?
                ThemeButtonRole.ShelfSearchActive : ThemeButtonRole.ShelfSearch,
              iconColor: this.shelfKeyword.trim().length > 0 ? AppColor.Brand : $r('sys.color.icon_primary'),
              onPress: (): void => this.toggleShelfSearch()
            })
            .geometryTransition(SHELF_SEARCH_GEOMETRY_ID)
            .transition(TransitionEffect.OPACITY)
            .enabled(!this.isManaging && !this.removingBook && !this.showBatchDelete && !this.shelfSearchAnimating)
            .accessibilityText($r('app.string.shelf_search_expand'))
          } else {
            ImmersiveCircleButton({
              diameter: 36, iconSize: 22, useMaterial: false,
              icon: $r('sys.symbol.magnifyingglass'),
              label: $r('app.string.shelf_search_collapse'),
              themeButtonRole: ThemeButtonRole.ShelfSearchActive,
              iconColor: AppColor.Brand,
              onPress: (): void => this.toggleShelfSearch()
            })
            .transition(TransitionEffect.OPACITY)
            .enabled(!this.isManaging && !this.removingBook && !this.showBatchDelete && !this.shelfSearchAnimating)
            .accessibilityText($r('app.string.shelf_search_collapse'))
          }
        }.id('shelf-search-toggle').width(36).height(36).clip(false)
        if (this.viewMode === 3) {
          ImmersiveCircleButton({
            icon: this.shelfDisplaySettings.shelfCollectionOverviewVisible ?
              $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'),
            label: this.shelfDisplaySettings.shelfCollectionOverviewVisible ?
              $r('app.string.collection_overview_hide') : $r('app.string.collection_overview_show'),
            themeButtonRole: this.shelfDisplaySettings.shelfCollectionOverviewVisible ?
              ThemeButtonRole.ShelfOverviewCollapse : ThemeButtonRole.ShelfOverviewExpand,
            diameter: 36, iconSize: 20, useMaterial: false,
            onPress: (): void => this.toggleCollectionOverview()
          }).id('shelf-collection-overview-toggle')
        }
        if (this.viewMode !== 3) {
          ImmersiveCircleButton({ icon: $r('sys.symbol.funnel'), label: $r('app.string.shelf_status_filter'),
            themeButtonRole: ThemeButtonRole.ShelfFilter,
            diameter: 36, iconSize: 22, useMaterial: false,
            onPress: (): void => this.showStatusFilter() })
            .enabled(!this.removingBook && !this.showBatchDelete)
            .bindMenu(this.statusFilterMenuVisible, this.buildStatusFilterMenu, this.statusFilterMenuOptions())
          if (!this.isManaging) {
            ImmersiveCircleButton({ icon: $r('sys.symbol.folder'), label: $r('app.string.shelf_group_filter'),
              themeButtonRole: this.shelfGroup ? ThemeButtonRole.ShelfGroupActive : ThemeButtonRole.ShelfGroup,
              diameter: 36, iconSize: 22, useMaterial: false,
              iconColor: this.shelfGroup ? AppColor.Brand : $r('sys.color.icon_primary'),
              onPress: (): void => {
                this.statusFilterMenuVisible = false;
                this.groupMenuData.setItems(this.pendingVisibleGroups ?? this.visibleGroupOptions());
                this.groupMenuVisible = !this.groupMenuVisible;
              } })
              .id('shelf-group-button')
              .priorityGesture(LongPressGesture({ repeat: false }).onAction((): void => this.openGroupManager()))
              .enabled(!this.removingBook && !this.showBatchDelete)
              .bindMenu(this.groupMenuVisible, this.buildGroupMenu, this.groupMenuOptions())
          }
        } else {
          ImmersiveCircleButton({ icon: $r('sys.symbol.folder'), label: $r('app.string.shelf_group_manage'),
            themeButtonRole: ThemeButtonRole.ShelfGroupManage,
            diameter: 36, iconSize: 22, useMaterial: false, onPress: (): void => this.openGroupManager() })
            .id('shelf-collection-manage').enabled(!this.isManaging && !this.removingBook && !this.showBatchDelete)
        }
        ImmersiveCircleButton({ icon: $r('sys.symbol.doc_text_badge_arrow_up'), label: $r('app.string.profile_local_import'),
          themeButtonRole: ThemeButtonRole.ShelfImport,
          diameter: 36, iconSize: 22, useMaterial: false, onPress: (): void => {
            this.navStack.pushPathByName('import', '');
          } })
          .id('shelf-local-import').enabled(!this.isManaging && !this.removingBook)
        ImmersiveCircleButton({ icon: $r('sys.symbol.arrow_clockwise'), label: $r('app.string.shelf_updates_title'),
          themeButtonRole: ThemeButtonRole.ShelfUpdates,
          diameter: 36, iconSize: 22, useMaterial: false,
          onPress: (): void => { this.showUpdates = true; } })
          .id('shelf-refresh-button').enabled(!this.isManaging && !this.removingBook)
        ImmersiveCircleButton({
          diameter: 36, iconSize: 22, useMaterial: false,
          icon: this.viewMode === 0 ? $r('sys.symbol.list_bullet') :
            (this.viewMode === 1 ? $r('sys.symbol.bookshelf') : $r('sys.symbol.square_grid_2x2')),
          themeButtonRole: this.viewMode === 0 ? ThemeButtonRole.ShelfViewList :
            (this.viewMode === 1 ? ThemeButtonRole.ShelfViewCollection : ThemeButtonRole.ShelfViewGrid),
          label: this.viewMode === 0 ? $r('app.string.shelf_view_list') :
            (this.viewMode === 1 ? $r('app.string.shelf_view_collection') : $r('app.string.shelf_view_grid')),
          onPress: (): void => this.toggleViewMode()
        }).id('shelf-view-toggle').enabled(!this.isManaging && !this.removingBook && !this.showBatchDelete)
      }.alignItems(VerticalAlign.Center).translate({ y: -2 }).flexShrink(0)
    }
    .width('100%').height(MINI_TITLE_BAR_HEIGHT)
    .alignItems(VerticalAlign.Center)
    .padding({ left: AppSpace.Md, right: AppSpace.Md })
    .clip(false)
    .hitTestBehavior(HitTestMode.Transparent)
    }
  }

  @LocalBuilder
  buildShelfFilter() {
    Column({ space: 6 }) {
      if (this.showShelfSearch) {
        Search({ value: this.shelfKeyword, placeholder: $r('app.string.shelf_search_hint'),
          controller: this.shelfSearchController })
          .id('shelf-search-input')
          .height(44).width('100%').enabled(!this.removingBook && !this.showBatchDelete)
          // Search 默认上下各 8vp 外边距会使 98vp 的导航区溢出，间距统一交给父 Column。
          .margin(0)
          .placeholderFont({ size: AppFont.Body, weight: FontWeight.Regular })
          .textFont({ size: AppFont.Body, weight: FontWeight.Regular })
          .borderRadius(22).clip(true)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .geometryTransition(SHELF_SEARCH_GEOMETRY_ID)
          .transition(TransitionEffect.OPACITY)
          .zIndex(2)
          .onChange((value: string): void => this.scheduleShelfSearch(value))
          .onSubmit((value: string): void => this.applyShelfSearch(value))
      }
      if (this.viewMode !== 3) {
      Stack({ alignContent: Alignment.Center }) {
        CapsuleSegmentButtonV2({
          items: this.shelfFilterItems,
          selectedIndex: this.shelfFilter,
          $selectedIndex: (index: number): void => this.selectShelfFilter(index),
          itemFontSize: LengthMetrics.fp(13),
          itemSelectedFontSize: LengthMetrics.fp(13),
          itemFontWeight: FontWeight.Regular,
          itemSelectedFontWeight: FontWeight.Medium,
          itemFontColor: ColorMetrics.resourceColor($r('sys.color.font_secondary')),
          itemSelectedFontColor: ColorMetrics.resourceColor(HomeTheme.Accent),
          itemSelectedBackgroundColor: ColorMetrics.resourceColor($r('app.color.shelf_filter_selected_background')),
          itemBorderRadius: LengthMetrics.vp(17),
          itemMinHeight: LengthMetrics.vp(34),
          itemShadow: { radius: 0, color: Color.Transparent },
          buttonBackgroundColor: ColorMetrics.resourceColor($r('app.color.shelf_filter_background')),
          buttonBackgroundBlurStyle: PlatformCompat.immersiveMaterial ? undefined : BlurStyle.COMPONENT_ULTRA_THIN,
          buttonBorderRadius: LengthMetrics.vp(20),
          buttonMinHeight: LengthMetrics.vp(40),
          buttonPadding: LengthMetrics.vp(3),
          backgroundSystemMaterial: AppMaterial.FloatingControl
        })
        .width('100%')

        // 描边层与原生按钮的等宽选项及 3vp 内边距对齐，整棵装饰子树不参与触摸命中。
        Row() {
          ForEach([0, 1, 2, 3], (index: number) => {
            Row()
              .layoutWeight(1)
              .height(34)
              .borderRadius(17)
              .border({ width: 1, color: $r('app.color.shelf_filter_selected_border') })
              .opacity(this.shelfFilter === index ? 1 : 0)
              .animation({ duration: 180, curve: Curve.EaseInOut })
          }, (index: number) => index.toString())
        }
        .width('100%')
        .height(40)
        .padding(3)
        .hitTestBehavior(HitTestMode.BLOCK_DESCENDANTS)
        .accessibilityLevel('no-hide-descendants')

        Row()
          .width('100%')
          .height(40)
          .borderRadius(20)
          .border({ width: 1, color: $r('app.color.shelf_filter_border') })
          .hitTestBehavior(HitTestMode.BLOCK_DESCENDANTS)
          .accessibilityLevel('no-hide-descendants')
      }
      .width('100%').height(40)
      }

    }
    .width('100%')
    .height(this.shelfHeaderHeight())
    .id('shelf-search-region')
    .clip(false)
    .padding({ left: AppSpace.Md, right: AppSpace.Md, top: 4, bottom: 4 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  buildMissingBookCover() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#FFE8D6D6')
      SymbolGlyph($r('sys.symbol.exclamationmark_circle')).fontSize(34).fontColor(['#B3261E'])
      Text(AppLocale.text($r('app.string.localized_favorite_page_008'))).fontSize(AppFont.Caption).fontColor('#B3261E')
        .fontWeight(FontWeight.Medium).margin({ top: 48 })
    }.width('100%').height('100%')
  }

  @LocalBuilder
  buildTileCoverOverlay(book: Book) {
    if (this.isMissingCachedBook(book)) this.buildMissingBookCover()
    this.buildBookPressFeedback(book)
    this.buildTypeBadge(false, book.contentType ?? 'audio')
    this.buildSourceBadge(book)
    this.buildPinnedBadge(book)
    if (this.isManaging) {
      Row() {
        this.buildSelectionMark(book)
        Blank()
      }.width('100%').padding(6)
    }
  }

  @LocalBuilder
  buildListCoverOverlay(book: Book) {
    this.buildBookPressFeedback(book)
    this.buildTypeBadge(true, book.contentType ?? 'audio')
    this.buildSourceBadge(book)
  }

  @Builder
  buildBookTile(book: Book) {
    Stack() {
    Column({ space: AppSpace.Xs }) {
      Stack({ alignContent: Alignment.TopStart }) {
        PhysicalBookCover({ url: book.cover, title: book.title, author: book.author,
          localPlaceholder: book.id.startsWith('import_'), showImage: !this.isMissingCachedBook(book),
          overlayContent: (): void => this.buildTileCoverOverlay(book) })
      }.width('100%').aspectRatio(BOOKSHELF_COVER_RATIO)
        .border({ width: this.isManaging && this.selectedBookIds.has(book.id) ? 2 : 0,
          color: AppColor.Brand, radius: PHYSICAL_BOOK_COVER_RADIUS })
        .id(this.shelfCoverId(book, false))
        .opacity(this.sourceCoverState.hiddenSourceId === this.shelfCoverId(book, false) ||
          (this.playerTransition.active && this.playerTransition.sourceNodeId === this.shelfCoverId(book, false)) ? 0 : 1)
        // 封面只展示，长按与右键菜单由外层书卡处理。
        .hitTestBehavior(HitTestMode.None)

      Text(book.title)
        .fontSize(AppFont.Body)
        .fontColor($r('sys.color.font_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .copyOption(CopyOptions.None)
      Text(this.getProgressText(book))
        .fontSize(AppFont.Caption)
        .fontColor($r('sys.color.font_tertiary'))
        .maxLines(1)
        .width('100%')
        .copyOption(CopyOptions.None)
    }
    .draggable(false)
    .bindContextMenu(this.bookActions(book), ResponseType.LongPress, this.bookMenuOptions())
      .onTouch((event: TouchEvent): void => this.handleShelfTouch(book.id, event))
    .onClick((): void => {
      if (!this.showBookActions && !this.resolvingTocId) this.handleBookTap(book, this.shelfCoverId(book, false));
    })
    }
    .width('100%')
    // 右键绑定在独立容器，避免同一节点重复设置上下文菜单覆盖长按入口。
    .bindContextMenu(this.bookActions(book), ResponseType.RightClick, this.bookMenuOptions())
  }

  @Builder
  buildSourceBadge(book: Book) {
    if (this.showShelfSource && book.sourceUrl) {
      Column() {
        Blank()
        Text(this.sourceNames.get(book.sourceUrl) || book.sourceUrl)
          .fontSize(10)
          .fontColor(Color.White)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .width('100%')
          .backgroundColor('#99000000')
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  buildPinnedBadge(book: Book) {
    if (this.pinnedBookIds.has(book.id) && !this.isManaging) {
      Row() {
        SymbolGlyph($r('sys.symbol.pin'))
          .fontSize(16)
          .fontColor([AppColor.OnBrand])
          .padding(5)
          .backgroundColor(AppColor.Brand)
          .borderRadius(AppRadius.Pill)
          .accessibilityText($r('app.string.shelf_pin'))
        Blank()
      }
      .width('100%')
      .padding(4)
      .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  buildTypeBadge(small: boolean, contentType: string) {
    Row() {
      Row() {
        Text(contentType === 'comic' ? $r('app.string.shelf_badge_comic') : contentType === 'text' ? $r('app.string.shelf_badge_text') : $r('app.string.shelf_badge_audio'))
          .fontSize(small ? 9 : 10)
          .fontColor(Color.White)
          .fontWeight(FontWeight.Medium)
      }
      .padding({
        left: small ? 5 : 6,
        right: small ? 5 : 6,
        top: small ? 2 : 3,
        bottom: small ? 2 : 3
      })
      .backgroundColor(ContentTypeColor.of(contentType))
      .borderRadius(AppRadius.Sm)
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .padding({ top: small ? 5 : 6, right: small ? 5 : 6 })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildListItem(book: Book) {
    Stack() {
      Column({ space: AppSpace.Sm }) {
        Row({ space: AppSpace.Sm }) {
          PhysicalBookCover({ url: book.cover, title: book.title, author: book.author,
            localPlaceholder: book.id.startsWith('import_'), imgWidth: 80,
            overlayContent: (): void => this.buildListCoverOverlay(book) })
            .flexShrink(0).id(this.shelfCoverId(book, true))
            .opacity(this.sourceCoverState.hiddenSourceId === this.shelfCoverId(book, true) ||
              (this.playerTransition.active && this.playerTransition.sourceNodeId === this.shelfCoverId(book, true)) ? 0 : 1)

          Column({ space: 6 }) {
            Row({ space: 6 }) {
              Text(book.title)
                .fontSize(AppFont.BodyL)
                .fontColor($r('sys.color.font_primary'))
                .fontWeight(FontWeight.Medium)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              if (this.isManaging) {
                this.buildSelectionMark(book)
              } else if (this.pinnedBookIds.has(book.id)) {
                SymbolGlyph($r('sys.symbol.pin')).fontSize(16).fontColor([AppColor.Brand])
                  .accessibilityText($r('app.string.shelf_pin'))
                  .hitTestBehavior(HitTestMode.None)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
            if (this.shelfMetadataText(book.author).length > 0) {
              Text(this.shelfMetadataText(book.author))
                .fontSize(AppFont.Body)
                .fontColor($r('sys.color.font_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            if (book.contentType !== 'text' && book.contentType !== 'comic' &&
              this.shelfMetadataText(book.narrator).length > 0) {
              Text($r('app.string.shelf_narrator', this.shelfMetadataText(book.narrator)))
                .fontSize(AppFont.Caption)
                .fontColor($r('sys.color.font_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            if (this.shelfLatestText(book).length > 0) {
              Text(this.shelfLatestText(book))
                .fontSize(AppFont.Caption)
                .fontColor($r('sys.color.font_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            Text(this.shelfProgressText(book))
              .fontSize(AppFont.Caption)
              .fontColor($r('sys.color.font_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .justifyContent(FlexAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        if (this.shelfMetadataText(book.intro).length > 0) {
          Text(this.shelfMetadataText(book.intro))
            .fontSize(AppFont.Body)
            .fontColor($r('sys.color.font_secondary'))
            .lineSpacing(LengthMetrics.vp(4))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        if (this.hasShelfMetadata(book)) {
          this.buildShelfMetadata(book)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(AppSpace.Md)
      .backgroundColor(this.isManaging && this.selectedBookIds.has(book.id) ? AppColor.BrandSoft : HomeTheme.CardSurface)
      .animation({ duration: AppMotion.Fast, curve: AppCurve.Standard })
      .border({ width: 0.5, color: this.isManaging && this.selectedBookIds.has(book.id) ? AppColor.Brand : AppColor.Divider })
      .borderRadius(AppRadius.Lg)
      .draggable(false)
      .bindContextMenu(this.bookActions(book), ResponseType.LongPress, this.bookMenuOptions())
      .onTouch((event: TouchEvent): void => this.handleShelfTouch(book.id, event))
      .onClick((): void => {
        if (!this.showBookActions && !this.resolvingTocId) this.handleBookTap(book, this.shelfCoverId(book, true));
      })
    }
    .width('100%')
    .bindContextMenu(this.bookActions(book), ResponseType.RightClick, this.bookMenuOptions())
  }

  @Builder
  buildShelfMetadata(book: Book) {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center,
      space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
      if (this.shelfRating(book) > 0) {
        Text($r('app.string.book_detail_score', this.shelfRating(book).toFixed(1)))
          .fontSize(AppFont.Caption)
          .fontColor($r('app.color.shelf_score_text'))
          .maxLines(1)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.shelf_score_background'))
          .borderRadius(AppRadius.Pill)
      }
      ForEach(this.shelfCategories(book), (category: string) => {
        Text(category)
          .fontSize(AppFont.Caption)
          .fontColor($r('app.color.shelf_category_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '100%' })
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.shelf_category_background'))
          .borderRadius(AppRadius.Pill)
      }, (category: string): string => category)
      if (book.completed !== undefined) {
        Text(book.completed ? $r('app.string.shelf_status_completed') : $r('app.string.shelf_status_ongoing'))
          .fontSize(AppFont.Caption)
          .fontColor($r('app.color.shelf_status_text'))
          .maxLines(1)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.shelf_status_background'))
          .borderRadius(AppRadius.Pill)
      }
      if (this.shelfMetadataText(book.wordCount).length > 0) {
        Text(this.shelfMetadataText(book.wordCount))
          .fontSize(AppFont.Caption)
          .fontColor($r('sys.color.font_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '100%' })
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .borderRadius(AppRadius.Pill)
      }
    }
    .width('100%')
  }

}
