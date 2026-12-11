import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { ReaderRegionStyle } from '../model/ReaderRegionStyle';
import { ReaderChapterJumpHint } from '../components/ReaderChapterJumpHint';
import { ReaderCommentChapter, ReaderParagraphComment, ReaderCommentMessages } from '../model/ReaderComment';
import { ReaderCommentLayout } from '../service/text/ReaderCommentLayout';
import { ReaderCommentContent } from '../service/text/ReaderCommentContent';
import { ReaderCommentSheet } from '../components/ReaderCommentSheet';
import { ReaderAiSheet } from '../components/ReaderAiSheet';
import { ReaderAiAction, ReaderAiRequest } from '../model/ReaderAi';
import { SliderGestureModifier } from '../utils/SliderGestureModifier';
import { ReaderBrightnessService } from '../service/text/ReaderBrightnessService';
import { LibrarySyncActivity } from '../service/sync/LibrarySyncModel';
import { ReaderAutoPageService } from '../service/text/ReaderAutoPageService';
import { ComicReaderService } from '../service/ComicReaderService';
import { ReaderBookmark, ReaderTextDocument } from '../model/ReaderTools';
import { ReaderToolsService } from '../service/text/ReaderToolsService';
import { ReadingExcerptService } from '../service/text/ReadingExcerptService';
import { ReadingExcerptRoute } from '../model/ReadingExcerptRoute';
import { ReaderBookmarkSheet } from '../components/ReaderBookmarkSheet';
import { ReaderReplaceSheet } from '../components/ReaderReplaceSheet';
import { LocalTextImage } from '../service/text/LocalTextImage';
import { EpubPageStyle, EpubStyleRun } from '../service/text/EpubPageStyle';
import { EpubStyleStore } from '../service/text/EpubStyleStore';
import { EpubPageBackground } from '../components/EpubPageBackground';
import { EpubOriginalStore, EpubOriginalTheme } from '../service/text/EpubOriginalStore';
import { EpubOriginalReader, EpubOriginalRequest, EpubOriginalController } from '../components/EpubOriginalReader';
import { LocalTextImageSizing } from '../service/text/LocalTextImageSizing';
import { ReaderBrightnessBar } from '../components/ReaderBrightnessBar';
import { GeneralSettings } from '../model/GeneralSettings';
import { ReaderHoldingHandService } from '../service/text/ReaderHoldingHandService';
import { ReaderWidgetService } from '../service/ReaderWidgetService';
import { ChapterSheetActions } from '../components/ChapterSheetActions';
import { ReaderVolumeKeyService } from '../service/text/ReaderVolumeKeyService';
import { ReaderSmartKeyService } from '../service/text/ReaderSmartKeyService';
import { ReadingSessionService, SessionLocation } from '../service/ReadingSessionService';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { KeyCode } from '@kit.InputKit';
import { ReaderTapPolicy, ReaderTouchTracker } from '../utils/ReaderTapPolicy';
import { ImmersiveCircleButton } from '../components/ImmersiveCircleButton';
import { ReaderBookTitle } from '../components/ReaderBookTitle';
import { ReaderAutoPageControls } from '../components/ReaderAutoPageControls';
import { ChapterCacheIndicator } from '../components/ChapterCacheIndicator';
import { BookSourceSwitchSheet } from '../components/BookSourceSwitchSheet';
import { TextReaderRouteParams } from '../model/TextReading';
import { ReaderSpeechFloating } from '../components/ReaderSpeechFloating';
import { CoverImage } from '../components/CoverImage';
import { ReaderFontService, ReaderImportedFont } from '../service/text/ReaderFontService';
import { ReaderScreenOnService } from '../service/text/ReaderScreenOnService';
import { ReaderHapticService } from '../service/text/ReaderHapticService';
import { HdsTabs, HdsTabsFloatingStyle } from '@kit.UIDesignKit';
import { HdsCompat, CompatibleTabsModifier } from '../utils/HdsCompat';
import { PreferenceService } from '../service/PreferenceService';
import { TextChapterPreloader } from '../service/text/TextChapterPreloader';
import { ReaderSpeechText } from '../components/ReaderSpeechText';
import { ReaderDialogueRules } from '../model/ReaderDialogueRules';
import { ReaderSpeechSheet } from '../components/ReaderSpeechSheet';
import { RoleSpeechPanel } from '../components/RoleSpeechPanel';
import { ImmersiveActionButton } from '../components/ImmersiveActionButton';
import { ReadingTimeTracker } from '../service/text/ReadingTimeTracker';
import { TextToSpeechService } from '../service/text/TextToSpeechService';
import { AuthService } from '../service/AuthService';
import { TextToSpeechState } from '../model/TextToSpeechState';
import { PlatformCompat } from '../utils/PlatformCompat';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { ReaderBackgroundImageService } from '../service/text/ReaderBackgroundImageService';
import { MembershipState } from '../model/MembershipState';
import { MembershipService } from '../service/MembershipService';
import { curves, SymbolGlyphModifier } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Book, Chapter } from '../model/Book';
import {
  TextReadingPosition,
  PageTurnMode,
  TextReadingSettings,
  ReaderCornerLayout,
  ReaderCornerContent,
  EVT_READER_JUMP_CHAPTER,
  EVT_READER_TYPOGRAPHY_CHANGED,
  ReaderJumpChapterEvent
} from '../model/TextReading';
import { emitter } from '@kit.BasicServicesKit';
import { ReaderPalette, ReaderPattern, ReaderImageMode, ReaderThemeId, ReaderCustomTheme, resolvePalette, resolveEffectiveThemeId, hexLuminance } from '../model/ReaderTheme';
import { resolveReaderAccent } from '../theme/ReaderAccentColor';
import { AppAppearance } from '../model/AppAppearance';
import { ThemeBundles } from '../theme/ThemeBundles';
import { ReaderBackground } from '../components/ReaderBackground';
import { ReaderContinuousComponent } from '../components/ReaderContinuousComponent';
import { ReaderPageTurnComponent } from '../components/ReaderPageTurnComponent';
import { ReaderSettingsSheet } from '../components/ReaderSettingsSheet';
import { ReaderSettingsPopup } from '../components/ReaderSettingsPopup';
import { ChapterSegmentGrid } from '../components/ChapterSegmentGrid';
import { ReaderStatusIndicator } from '../components/ReaderStatusIndicator';
import { DataService } from '../service/DataService';
import { BookSourceService } from '../service/BookSourceService';
import { BookSourcePromptService } from '../service/BookSourcePromptService';
import {
  OnlineTextNavigationTarget,
  OnlineTextPage,
  OnlineTextPageNavigator,
  OnlineTextPaginator
} from '../service/text/OnlineTextPaginator';
import { TextReadingProgressService } from '../service/text/TextReadingProgressService';
import { OnlineTextContentCache } from '../service/text/OnlineTextContentCache';
import { ReaderCacheService } from '../service/ReaderCacheService';
import { TextReadingSettingsService } from '../service/text/TextReadingSettingsService';
import { AppColor, AppFont, AppSpace, AppRadius, AppMaterial } from '../theme/Theme';
import { ChapterDataSource } from '../utils/ChapterDataSource';
import { SearchCache } from '../utils/SearchCache';
import { ReaderFullTextSearchPanel } from '../components/ReaderFullTextSearchPanel';
import { ReaderSearchMatch } from '../service/text/ReaderFullTextSearch';
import { WindowUtils } from '../utils/WindowUtils';
import { JianjianChatRoute } from '../model/JianjianAi';

const READER_LOG_DOMAIN: number = 0x0000;
const READER_LOG_TAG: string = 'ReaderPage';
const READER_FLOATING_BOTTOM: number = 4;
const READER_MIN_SAFE_BOTTOM: number = 8;
const READER_LANDSCAPE_TOP_GAP: number = 16;
/** 手势/悬浮小白条的最大正文避让：只需让过悬浮条本体，不占完整手势区。 */
const READER_GESTURE_SAFE_MAX: number = 16;
// 与首页 HdsTabs barFloatingStyle 官方沉浸栏同款视觉参数。
const READER_BAR_HEIGHT: number = 56;
const READER_BAR_MASK_HEIGHT: number = 92;
const READER_CHAPTER_ROW_HEIGHT: number = 64;
const READER_CHAPTER_JUMP_DISTANCE: number = 200;
const READER_TEXT_HORIZONTAL_PADDING: number = 24;
const READER_COLUMN_GAP: number = 48;
const READER_TEXT_HEADER_HEIGHT: number = 22;
const READER_TEXT_FOOTER_HEIGHT: number = 24;
const READER_TEXT_LAYOUT_GUARD: number = 4;

/** 与章节栏一致裁剪 HDS 材质，避免默认外投影落到正文上。 */
class ReaderControlClip implements AttributeModifier<CommonAttribute> {
  applyNormalAttribute(node: CommonAttribute): void {
    if (PlatformCompat.floatingTabs) node.borderRadius(READER_BAR_HEIGHT / 2, RenderStrategy.OFFSCREEN);
    else node.borderRadius(READER_BAR_HEIGHT / 2);
    node.clip(true);
  }
}

class ReaderOnlineTextTurnPreview {
  chapterIndex: number = 0;
  pageIndex: number = 0;
  content: string = '';
  pages: OnlineTextPage[] = [];
}

@ComponentV2
export struct ReaderPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param bookId: string = '';
  @Param targetResourceIndex: number = -1;
  @Param targetDomPos: string = '';
  @Local book: Book | null = null;
  @Local showSourceSwitch: boolean = false;
  @Local showReaderMenu: boolean = false;
  @Local showCommentSheet: boolean = false;
  @Local showAiSheet: boolean = false;
  @Local aiRequest: ReaderAiRequest = new ReaderAiRequest();
  @Local selectedComment: ReaderParagraphComment = new ReaderParagraphComment();
  @Local originalComments: ReaderCommentMessages | null = null;
  @Local commentChapterIndex: number = -1;
  private chapterComments: Map<number, ReaderParagraphComment[]> = new Map();
  private displayComments: Map<number, ReaderParagraphComment[]> = new Map();
  @Local showBookmarkSheet: boolean = false;
  @Local showReplaceSheet: boolean = false;
  @Local bookmarks: ReaderBookmark[] = [];
  @Local bookmarkBusy: boolean = false;
  private excerptBusy: boolean = false;
  @Local switchingComic: boolean = false;
  @Local replaceSample: string = '';
  private textDocuments: Map<number, ReaderTextDocument> = new Map();
  private textRulesGeneration: number = 0;
  @Local selectingText: boolean = false;
  @Local textSelectionRevision: number = 0;
  private selectionDismissTouch: ReaderTouchTracker = new ReaderTouchTracker();
  private selectionDismissStarted: boolean = false;
  private selectionDismissStartedAt: number = 0;
  @Local reloadingChapter: boolean = false;
  @Local loading: boolean = true;
  @Local readerError: string = '';
  @Local currentResourceIndex: number = 0;
  @Local currentChapterTitle: string = '';
  @Local fontSize: number = TextReadingSettings.FONT_SIZE_DEFAULT;
  @Local lineHeight: number = TextReadingSettings.LINE_HEIGHT_DEFAULT;
  @Local letterSpacing: number = 0;
  @Local previewLetterSpacing: number | undefined = undefined;
  @Local dialogueHighlight: boolean = false;
  @Local dialogueHighlightColor: string = '';
  @Local dialogueQuotePairs: string = ReaderDialogueRules.DEFAULT;
  @Local speechMark: string = 'color';
  @Local speechMarkColor: string = '';
  @Local paragraphSpacing: number = TextReadingSettings.PARAGRAPH_SPACING_DEFAULT;
  @Local previewParagraphSpacing: number = -1;
  @Local chapterHeadingVisible: boolean = true;
  @Local chapterHeadingSize: number = 26;
  @Local chapterHeadingStyle: string = 'plain';
  @Local previewChapterHeadingSize: number = 0;
  @Local pickingBackgroundImage: boolean = false;
  @Local membership: MembershipState = MembershipState.current;
  @Local followSystemTheme: boolean = true;
  @Local systemNightOverride: boolean = false;
  @Local bodyColor: string = '';
  @Local headerStyle: ReaderRegionStyle = new ReaderRegionStyle();
  @Local footerStyle: ReaderRegionStyle = new ReaderRegionStyle();
  @Local headingLayout: ReaderRegionStyle = new ReaderRegionStyle();
  @Local marginLeft: number = 16;
  @Local marginRight: number = 16;
  @Local marginTop: number = 12;
  @Local marginBottom: number = 12;
  /** 上边距上限：跟随阅读视口高度（最高一半），旋转/分屏时更新 */
  @Local marginTopMax: number = 64;
  @Local chapterQuery: string = '';
  private readonly readerColorListener = (): void => {
    if (this.leaving) return;
    this.refreshPalette();
    if (this.followSystemTheme) this.applyReadingSettings(false);
  };
  @Computed
  get themeAccent(): ResourceStr { return AppColor.Brand; }

  @Monitor('themeAccent')
  refreshThemeAccent(): void {
    if (!this.leaving) this.refreshPalette();
  }
  @Local themeId: string = TextReadingSettings.THEME_DEFAULT;
  @Local customBackground: string = TextReadingSettings.CUSTOM_BACKGROUND_DEFAULT;
  @Local customThemes: ReaderCustomTheme[] = ReaderCustomTheme.defaults();
  @Local customThemeIndex: number = 0;
  @Local imageBackground: string = TextReadingSettings.CUSTOM_BACKGROUND_DEFAULT;
  @Local imageFontColor: string = '';
  @Local effectiveThemeId: string = TextReadingSettings.THEME_DEFAULT;
  @Local backgroundPattern: string = ReaderPattern.None;
  @Local bgImagePath: string = '';
  @Local backgroundImageMode: ReaderImageMode = ReaderImageMode.Cover;
  @Local overlayAlpha: number = TextReadingSettings.OVERLAY_DEFAULT;

  private hasPersonalBackgroundImage(): boolean {
    return !this.systemNightOverride && this.backgroundPattern === ReaderPattern.Image && this.bgImagePath.length > 0;
  }

  @Computed
  get readingBackgroundImage(): string {
    if (this.hasPersonalBackgroundImage()) return this.bgImagePath;
    return ThemeBundles.resolve(AppAppearance.current.themeBundleId, this.palette.isDark).visual.background.readerImage;
  }

  @Computed
  get readingBackgroundPattern(): string {
    if (this.readingBackgroundImage.length > 0) return ReaderPattern.Image;
    return this.systemNightOverride ? ReaderPattern.None : this.backgroundPattern;
  }

  @Computed
  get readingBackgroundMode(): ReaderImageMode {
    return this.hasPersonalBackgroundImage() && this.isOnlineTextBook() ? this.backgroundImageMode : ReaderImageMode.Cover;
  }

  @Local tapRegions: string = ReaderTapPolicy.DEFAULT;
  @Local tapLeftPercent: number = 33;
  @Local tapRightPercent: number = 33;
  @Local tapTopPercent: number = 33;
  @Local tapBottomPercent: number = 33;
  @Local showChapterBar: boolean = true;
  @Local showBrightnessBar: boolean = true;
  @Local showParagraphComments: boolean = true;
  @Local readingBrightness: number = -1;
  private brightnessControl: ReaderBrightnessService = new ReaderBrightnessService();
  @Local showHeader: boolean = true;
  @Local cornerLayout: string = ReaderCornerLayout.DEFAULT;
  @Local showFooter: boolean = true;
  @Local showPageRules: boolean = true;
  @Local showChapterTitle: boolean = true;
  @Local showPageNumber: boolean = true;
  @Local showChapterNumber: boolean = true;
  @Local showBookName: boolean = true;
  private volumeKeys: ReaderVolumeKeyService = new ReaderVolumeKeyService();
  private smartKeys: ReaderSmartKeyService = new ReaderSmartKeyService();
  @Local readerVisible: boolean = false;
  @Local volumeKeyPageTurn: boolean = false;
  @Local smartKeyPageTurn: boolean = false;
  @Local smartKeySupported: boolean = false;
  @Local keyTurnRequest: number = 0;
  @Local autoPageRunning: boolean = false;
  @Local autoPagePaused: boolean = false;
  @Local autoPageSeconds: number = ReaderAutoPageService.DEFAULT_SECONDS;
  @Local autoScrollSpeed: number = 20;
  @Local autoScrollReady: boolean = false;
  private autoPage: ReaderAutoPageService = new ReaderAutoPageService();
  @Local pageTurnMode: string = TextReadingSettings.PAGE_TURN_MODE_DEFAULT;
  @Local pageTurnHaptic: string = 'none';
  @Local showReadingStatus: boolean = TextReadingSettings.SHOW_READING_STATUS_DEFAULT;
  @Local alwaysShowStatusBar: boolean = TextReadingSettings.ALWAYS_SHOW_STATUS_BAR_DEFAULT;
  /** 由 themeId / customBackground 解析出的当前配色；所有阅读色都从这里取 */
  @Local palette: ReaderPalette = resolvePalette(TextReadingSettings.THEME_DEFAULT,
    TextReadingSettings.CUSTOM_BACKGROUND_DEFAULT);
  @Local jumpingResourceIndex: number = -1;
  @Local readerBarVisible: boolean = false;
  private readerBarChapterTarget: number = -1;
  @Local chapterSliderPreview: number = -1;
  @Local chapterSliderDragging: boolean = false;
  @Local chapterSliderCommitting: boolean = false;
  @Local chapterSliderUndoPosition: TextReadingPosition | null = null;
  private chapterSliderGeneration: number = 0;
  @Local pageLabelWidthVp: number = 0;
  @Local showChapterSheet: boolean = false;
  @Local fullTextSearch: boolean = false;
  @Local chapterSegmented: boolean = false;
  @Local showSettingsSheet: boolean = false;
  @Local fontPanel: boolean = false;
  @Local fontWeight: number = 400;
  @Local textAlignment: string = 'justify';
  @Local previewFontSize: number = 0;
  @Local previewLineHeight: number = 0;
  @Local previewFontWeight: number = 0;
  @Local fontColor: string = '';
  @Local fontFamily: string = '';
  @Local systemTypographyRevision: number = 0;
  @Local fontPath: string = '';
  @Local fontName: string = '';
  @Local importedFonts: ReaderImportedFont[] = [];
  @Local screenOnMinutes: number = 0;
  @Local pickingFont: boolean = false;
  private screenOn: ReaderScreenOnService = new ReaderScreenOnService();
  @Local showSpeechSheet: boolean = false;
  @Local rolePanelOpen: boolean = false;
  @Local speechState: TextToSpeechState = TextToSpeechService.getInstance().state;
  private openingSpeechPlayer: boolean = false;
  private speechSelectionSerial: number = 0;
  @Local speechNavigationPending: boolean = false;
  @Local speechFollowPage: boolean = true;
  @Local speechBrowsing: boolean = false;
  @Local speechFollowOffset: number = -1;
  private speechNavigationSerial: number = 0;
  private speechPageFloor: number = -1;
  private speechPageFloorChapter: number = -1;
  private speechScrollPending: boolean = false;
  private speechScrollChapter: number = -1;
  private speechScrollOffset: number = -1;
  /** 详情页返回栈内阅读页时按所选章节跳转 */
  private readonly jumpChapterHandler: (e: emitter.EventData) => void = (e) => this.onJumpChapterEvent(e);
  @Local chapterListOffsetFromCurrent: number = 0;
  @Local leftSafeVp: number = WindowUtils.getLeftSafeVp();
  @Local rightSafeVp: number = WindowUtils.getRightSafeVp();
  @Local cutoutTopSafeVp: number = WindowUtils.getCutoutTopVp();
  @Local topSafeVp: number = WindowUtils.getStatusBarHeightVp();
  @Local bottomSafeVp: number = WindowUtils.getBottomSafeVp();
  @Local onlineTextPages: OnlineTextPage[] = [];
  @Local onlineTextPageIndex: number = 0;
  @Local continuousRevision: number = 0;
  @Local onlineTextLoading: boolean = false;
  @Local onlineTextTurnPreview: ReaderOnlineTextTurnPreview | null = null;
  @Local onlineTextSnapshotRevision: number = 0;
  private onlineTextTurnSerial: number = 0;
  private onlineTextTurnLoading: boolean = false;
  private onlineTextTurnConfirmed: boolean = false;
  @Local currentPosition: TextReadingPosition | null = null;
  private context: common.UIAbilityContext | null = null;
  private leaving: boolean = false;
  private chapterDataSource: ChapterDataSource = new ChapterDataSource();
  @Local chapterTopRequest: number = 0;
  @Local chapterBottomRequest: number = 0;
  @Local chapterDescending: boolean = false;
  private chapterListScroller: Scroller = new Scroller();
  /** 在线文本章节内存缓存：按书源、书籍及章节地址隔离 */
  private static onlineTextContentCache: Map<string, ReaderCommentChapter> = new Map();
  /** 在线文本章节内容缓存上限 */
  private static readonly MAX_TEXT_CONTENT_CACHE_SIZE: number = 50;

  /** 清除在线文本章节缓存 */
  static clearTextContentCache(): void {
    ReaderPage.onlineTextContentCache.clear();
  }

  private onlineTextContent: string = '';
  private diskCacheOwner: string = ReaderCacheService.owner();
  private onlineTextContentRequests: Map<number, Promise<ReaderCommentChapter>> = new Map();
  private onlineTextLoadSerial: number = 0;
  private textPreloader: TextChapterPreloader = new TextChapterPreloader();
  @Local readerViewportWidthVp: number = 0;
  @Local readerViewportHeightVp: number = 0;
  private readerTextWidthVp: number = 0;
  private readerTextHeightVp: number = 0;
  private readerSettingsRefreshTimerId: number = -1;
  private safeAreaChangeHandler: (topVp: number, bottomVp: number) => void =
    (topVp: number, bottomVp: number): void => {
      const cutoutChanged = Math.abs(this.cutoutTopSafeVp - WindowUtils.getCutoutTopVp()) >= 0.1;
      this.cutoutTopSafeVp = WindowUtils.getCutoutTopVp();
      const topChanged = Math.abs(this.topSafeVp - topVp) >= 0.1;
      const bottomChanged = Math.abs(this.bottomSafeVp - bottomVp) >= 0.1;
      const sideChanged = Math.abs(this.leftSafeVp - WindowUtils.getLeftSafeVp()) >= 0.1 ||
        Math.abs(this.rightSafeVp - WindowUtils.getRightSafeVp()) >= 0.1;
      this.leftSafeVp = WindowUtils.getLeftSafeVp();
      this.rightSafeVp = WindowUtils.getRightSafeVp();
      this.topSafeVp = topVp;
      this.bottomSafeVp = bottomVp;
      if (topChanged || bottomChanged || sideChanged || cutoutChanged) this.scheduleReaderSettingsRefresh();
    };

  private backgroundHandler = (): void => {
    this.showAiSheet = false;
    this.showCommentSheet = false;
    this.stopAutoPage();
    this.readingForeground = false;
    this.syncSessionTimer();
    this.volumeKeys.dispose();
    this.smartKeys.dispose();
    this.completeOnlineTextTurn(this.onlineTextTurnConfirmed);
    this.saveProgress();
    ReadingSessionService.end('reading');
  };

  private systemTypographyKey: string = '';
  private sessionTimer: number = -1;
  private sessionOpenedAt: number = 0;
  private originalProgressTimer: number = -1;
  private originalProgressSavedAt: number = 0;
  @Local readingForeground: boolean = true;
  private readingTime: ReadingTimeTracker = new ReadingTimeTracker();
  private foregroundHandler = (): void => {
    this.sessionOpenedAt = Date.now();
    this.readingForeground = true;
    this.syncSessionTimer();
    this.syncVolumeKeys();
    if (this.readerVisible) { this.syncSpeechPosition(); this.saveProgress(); }
  };

  private currentSystemTypographyKey(): string {
    if (this.context === null) return '';
    const config = this.context.config;
    return `${config.fontId ?? ''}:${config.fontSizeScale ?? 1}:${config.fontWeightScale ?? 1}`;
  }

  private typographyChangeHandler = (): void => {
    if (this.leaving) return;
    const key = this.currentSystemTypographyKey();
    if (key === this.systemTypographyKey) return;
    this.systemTypographyKey = key;
    this.systemTypographyRevision++;
    OnlineTextPaginator.invalidateLayouts();
    this.scheduleReaderSettingsRefresh();
  };

  @Local holdingHandSide: number = 0;
  @Local generalSettings: GeneralSettings = GeneralSettings.current;
  @Local speechMiniVerticalRatio: number = -1;
  private speechMiniDragStartY: number = 0;
  private holdingHand: ReaderHoldingHandService = new ReaderHoldingHandService();

  @Monitor('generalSettings.adaptiveHandedness')
  private syncHoldingHand(): void {
    this.holdingHand.setVisible(this.readerVisible && !this.leaving && this.generalSettings.adaptiveHandedness);
    if (!this.generalSettings.adaptiveHandedness) this.updateHoldingHand(0);
  }

  private updateHoldingHand(side: number): void {
    if (this.holdingHandSide === side) return;
    if (!this.readerVisible || this.leaving) {
      this.holdingHandSide = side;
      return;
    }
    // 仅换手时对位置做动画，保留悬浮播放器纵向拖动的实时响应。
    this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 1) }, (): void => {
      this.holdingHandSide = side;
    });
  }

  private readonly speechDisplayChanged = (settings: TextReadingSettings): void => {
    const dialogueRulesChanged = this.dialogueQuotePairs !== settings.dialogueQuotePairs;
    const commentsChanged = this.showParagraphComments !== settings.showParagraphComments;
    this.showParagraphComments = settings.showParagraphComments;
    this.speechFollowPage = settings.speechFollowPage;
    this.speechMark = settings.speechMark;
    this.speechMarkColor = settings.speechMarkColor;
    this.dialogueHighlight = settings.dialogueHighlight;
    this.dialogueHighlightColor = settings.dialogueHighlightColor;
    this.dialogueQuotePairs = settings.dialogueQuotePairs;
    if (dialogueRulesChanged || commentsChanged) this.repaginateOnlineText();
    if (this.speechFollowPage && this.speechBrowsing && this.readerVisible) this.returnToSpeech();
  };

  aboutToAppear(): void {
    TextReadingSettingsService.addListener(this.speechDisplayChanged);
    LibrarySyncActivity.reading.add(this.bookId);
    this.holdingHand.onChange = (left: boolean): void => { this.updateHoldingHand(left ? 1 : 2); };
    this.holdingHand.setVisible(this.generalSettings.adaptiveHandedness);
    emitter.on('app.reader.background', this.backgroundHandler);
    emitter.on('app.reader.foreground', this.foregroundHandler);
    emitter.on(EVT_READER_TYPOGRAPHY_CHANGED, this.typographyChangeHandler);
    this.leaving = false;
    this.sessionOpenedAt = Date.now();
    this.readerVisible = true;
    this.syncSessionTimer();
    this.readerBarVisible = false;
    this.syncReaderStatusBar();
    WindowUtils.setReaderActive(true);
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    this.context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.systemTypographyKey = this.currentSystemTypographyKey();
    WindowUtils.setStatusBarLight(false);
    WindowUtils.addSafeAreaListener(this.safeAreaChangeHandler);
    WindowUtils.addReaderColorListener(this.readerColorListener);
    WindowUtils.refreshAvoidArea();
    emitter.on(EVT_READER_JUMP_CHAPTER, this.jumpChapterHandler);
    this.brightnessControl.onFailure = (): void => this.showToast($r('app.string.reader_brightness_failed'));
    this.brightnessControl.init(this.context).catch((): void => {});
    this.brightnessControl.setVisible(true);
    this.screenOn.init(this.context).catch((): void => {});
    this.screenOn.setVisible(true);
    this.initializeReader();
  }

  aboutToDisappear(): void {
    TextReadingSettingsService.removeListener(this.speechDisplayChanged);
    this.textPreloader.cancel();
    LibrarySyncActivity.reading.delete(this.bookId);
    this.stopAutoPage();
    ReaderCacheService.release(this.diskCacheOwner);
    this.readerVisible = false;
    this.volumeKeys.dispose();
    this.smartKeys.dispose();
    this.screenOn.dispose();
    this.brightnessControl.dispose();
    this.holdingHand.setVisible(false);
    emitter.off('app.reader.background', this.backgroundHandler);
    emitter.off('app.reader.foreground', this.foregroundHandler);
    if (this.sessionTimer >= 0) clearInterval(this.sessionTimer);
    this.sessionTimer = -1;
    emitter.off(EVT_READER_TYPOGRAPHY_CHANGED, this.typographyChangeHandler);
    this.completeOnlineTextTurn(this.onlineTextTurnConfirmed);
    this.leaving = true;
    emitter.off(EVT_READER_JUMP_CHAPTER, this.jumpChapterHandler);
    WindowUtils.setReaderActive(false);
    this.onlineTextLoadSerial++;
    this.cancelReaderSettingsRefresh();
    this.saveProgress();
    ReadingSessionService.end('reading');
    this.saveReadingSettings();
    WindowUtils.removeSafeAreaListener(this.safeAreaChangeHandler);
    WindowUtils.removeReaderColorListener(this.readerColorListener);
    WindowUtils.setStatusBarLight(false);
  }

  private syncSessionTimer(): void {
    if (!this.readingForeground || !this.readerVisible || this.leaving) {
      if (this.sessionTimer >= 0) clearInterval(this.sessionTimer);
      this.sessionTimer = -1;
      return;
    }
    if (this.sessionTimer >= 0) return;
    this.sessionTimer = setInterval((): void => this.saveProgress(), 15000);
  }

  private cancelReaderSettingsRefresh(): void {
    if (this.readerSettingsRefreshTimerId !== -1) {
      clearTimeout(this.readerSettingsRefreshTimerId);
      this.readerSettingsRefreshTimerId = -1;
    }
  }

  /** 合并旋转和窗口缩放期间的多次尺寸回调。 */
  private readerTurnActive: boolean = false;
  private readerReflowPending: boolean = false;

  private readerTurnActiveChanged(active: boolean): void {
    this.readerTurnActive = active;
    this.epubOriginalCommands.activeChanged(active);
    if (!active && this.readerReflowPending) {
      this.readerReflowPending = false;
      this.scheduleReaderSettingsRefresh();
    }
  }

  private scheduleReaderSettingsRefresh(): void {
    this.cancelReaderSettingsRefresh();
    this.readerSettingsRefreshTimerId = setTimeout((): void => {
      this.readerSettingsRefreshTimerId = -1;
      if (this.leaving) return;
      if (this.readerTurnActive) { this.readerReflowPending = true; return; }
      this.applyReadingSettings();
    }, 120);
  }

  private handleViewportSizeChange(_oldValue: SizeOptions, newValue: SizeOptions): void {
    if (typeof newValue.width !== 'number' || typeof newValue.height !== 'number' ||
      newValue.width <= 0 || newValue.height <= 0) return;
    const changed = Math.abs(this.readerViewportWidthVp - newValue.width) >= 0.5 ||
      Math.abs(this.readerViewportHeightVp - newValue.height) >= 0.5;
    this.readerViewportWidthVp = newValue.width;
    this.readerViewportHeightVp = newValue.height;
    this.updateMarginTopMax();
    if (!changed) return;
    this.scheduleReaderSettingsRefresh();
  }

  /** 上边距允许到阅读视口一半；换小屏后把已保存的超大值压回上限内。 */
  private updateMarginTopMax(): void {
    const height = this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp :
      WindowUtils.getWindowHeightVp();
    const nextMax = Math.max(TextReadingSettings.MARGIN_UI_MAX, Math.floor(height / 2));
    if (Math.abs(nextMax - this.marginTopMax) < 1) return;
    this.marginTopMax = nextMax;
    if (this.marginTop > nextMax) {
      this.marginTop = nextMax;
      this.applyReadingSettings();
      this.saveReadingSettings();
    }
  }

  private async initializeReader(): Promise<void> {
    if (!this.context || !this.bookId) {
      this.failReader(AppLocale.text($r('app.string.localized_reader_page_001')));
      return;
    }
    this.loading = true;
    this.readerError = '';
    this.onlineTextLoadSerial++;
    this.onlineTextLoading = false;
    try {
      await this.restoreReadingSettings();
      if (this.leaving) return;
      let value = SearchCache.get(this.bookId);
      if (!value) value = await DataService.getBookById(this.context, this.bookId) ?? null;
      if (!value) {
        this.failReader(AppLocale.text($r('app.string.localized_reader_page_002')));
        return;
      }
      if (!this.canOpenBook(value)) {
        this.failReader(AppLocale.text($r('app.string.localized_reader_page_002')));
        return;
      }
      this.book = value;
      if (this.isOnlineTextBookValue(value) && await BookSourcePromptService.needsSwitch(value)) {
        if (this.leaving) return;
        this.failReader(AppLocale.text($r('app.string.book_source_switch_required_message'), value.title));
        if (await BookSourcePromptService.confirmSwitch(this.getUIContext(), value) && !this.leaving) {
          this.showSourceSwitch = true;
        }
        return;
      }
      if (this.isOnlineTextBookValue(value) && value.chapters.length === 0) {
        value.chapters = await DataService.getChaptersForBook(value.id);
      }
      if (this.isOnlineTextBookValue(value) && value.chapters.length === 0) {
        value = await BookSourceService.loadTextBook(value);

      }
      if (this.isOnlineTextBookValue(value) && value.chapters.length === 0) {
        this.failReader(AppLocale.text($r('app.string.localized_reader_page_003')));
        return;
      }
      if (this.leaving) return;
      // 阅读记录依赖持久书籍身份，已有目录时也必须保存。
      await DataService.upsertCachedBook(value);
      await PreferenceService.applyTocOrder(value);
      this.book = value;
      this.epubOriginalTheme = canIUse('SystemCapability.Web.Webview.Core') ?
        await EpubOriginalStore.theme(this.context.filesDir, value.id, value.chapters.length) : null;
      this.epubOriginalEnabled = this.epubOriginalTheme?.enabled ?? false;
      this.refreshPalette();
      this.chapterDataSource.setChapters(PreferenceService.orderedChapters(value));
      SearchCache.put(value);
      if (BookSourceService.pendingTextBook(value.id) !== undefined) {
        BookSourceService.loadTextBook(value, (loaded: Book): void => {
          if (this.leaving || this.book?.id !== loaded.id) return;
          // 只更新目录，不重载正文或改变当前字符位置。
          this.book = loaded;
          this.chapterDataSource.setChapters(PreferenceService.orderedChapters(loaded));
        }).catch((error: Error): void => {
          hilog.warn(READER_LOG_DOMAIN, READER_LOG_TAG, 'background toc failed: %{public}s', error.message);
        });
      }
      if (this.targetResourceIndex < 0) await LibrarySyncActivity.prepareResume(value.id);
      const startPosition = await this.resolveStartPosition(value);
      if (this.leaving) return;
      if (this.isOnlineTextBookValue(value)) {
        await this.prepareOnlineTextReader(value, startPosition);
      } else {
        this.failReader(this.context.resourceManager.getStringSync($r('app.string.reader_epub_legacy_reimport').id));
      }
      if (!this.leaving) this.saveProgress();
    } catch (e) {
      this.failReader(e instanceof Error ? e.message : String(e));
    }
  }

  private canOpenBook(book: Book): boolean {
    if (this.isOnlineTextBookValue(book)) return true;
    return this.resolveEpubFilePath(book).length > 0;
  }

  private async resolveStartPosition(book: Book): Promise<TextReadingPosition> {
    if (!this.context) return TextReadingPosition.of(book.id, 0, '', 0, this.chapterTitle(0));
    if (this.targetResourceIndex >= 0) {
      const target = this.clampResourceIndex(this.targetResourceIndex, book.chapters.length);
      return TextReadingPosition.atChar(book.id, target, this.targetDomPos, 0, 0, this.chapterTitle(target));
    }
    if (this.speechState.playing && this.speechState.bookId === book.id &&
      !LibrarySyncActivity.remoteText.has(book.id)) {
      return TextReadingPosition.atChar(book.id, this.speechState.chapterIndex, '', TextToSpeechService.getInstance().currentRawOffset(), 0, this.speechState.chapterTitle);
    }
    const saved = await TextReadingProgressService.get(this.context, book.id);
    if (saved) {
      const titleIndex = this.chapterIndexByTitle(book, saved.chapterTitle);
      if (titleIndex >= 0) {
        return TextReadingPosition.atChar(
          book.id, titleIndex, saved.domPos, saved.charOffset, saved.pageOffset, saved.chapterTitle);
      }
      const fallbackIndex = this.clampResourceIndex(saved.resourceIndex, book.chapters.length);
      return TextReadingPosition.atChar(
        book.id, fallbackIndex, saved.domPos, saved.charOffset, saved.pageOffset, this.chapterTitle(fallbackIndex));
    }
    const first = 0;
    return TextReadingPosition.atChar(book.id, first, '', 0, 0, this.chapterTitle(first));
  }

  private bookContentType(book: Book): string {
    return book.contentType ?? '';
  }

  private isOnlineTextBook(): boolean {
    const currentBook = this.book;
    return currentBook !== null && this.isOnlineTextBookValue(currentBook);
  }

  private isOnlineTextBookValue(book: Book): boolean {
    return this.bookContentType(book) === 'text' && this.resolveEpubFilePath(book).length === 0;
  }

  private async prepareOnlineTextReader(book: Book, startPosition: TextReadingPosition): Promise<void> {

    const count = Math.max(1, book.chapters.length);
    const resourceIndex = this.clampResourceIndex(startPosition.resourceIndex, count);
    if (book.id.startsWith('import_') && startPosition.domPos.startsWith('comic:') && book.chapters[resourceIndex]) {
      const content = await DataService.readImportedText(book, book.chapters[resourceIndex].source.value);
      const pattern = LocalTextImage.pattern();
      let match = pattern.exec(content);
      let index = 0;
      while (match !== null) {
        startPosition.charOffset = match.index;
        if (index >= startPosition.pageOffset) break;
        index++;
        match = pattern.exec(content);
      }
      startPosition.pageOffset = 0;
    }
    this.currentResourceIndex = resourceIndex;
    this.currentChapterTitle = this.chapterTitle(resourceIndex);
    this.currentPosition = TextReadingPosition.atChar(
      book.id, resourceIndex, '', startPosition.charOffset, startPosition.pageOffset, this.currentChapterTitle);
    const loaded = await this.loadOnlineTextChapter(
      resourceIndex, startPosition.charOffset, startPosition.pageOffset, false, true);
    if (!loaded || this.leaving) return;
    setTimeout((): void => {
      if (!this.leaving) this.hideReaderBar();
    }, 0);
  }

  private async loadOnlineTextChapter(resourceIndex: number, charOffset: number,
    pageOffset: number, openLastPage: boolean, initialLoad: boolean, forceReload: boolean = false): Promise<boolean> {
    const currentBook = this.book;
    if (currentBook === null || resourceIndex < 0 || resourceIndex >= currentBook.chapters.length) return false;
    this.completeOnlineTextTurn(false);
    const serial = ++this.onlineTextLoadSerial;
    this.onlineTextLoading = true;
    this.jumpingResourceIndex = resourceIndex;
    try {
      const content = await this.getOnlineTextChapterContent(currentBook, resourceIndex, forceReload);
      if (this.leaving || serial !== this.onlineTextLoadSerial) return false;
      if (this.epubOriginalEnabled && this.context) {
        this.onlineTextContent = content;
        this.currentResourceIndex = resourceIndex;
        this.currentChapterTitle = this.chapterTitle(resourceIndex);
        this.currentPosition = TextReadingPosition.atChar(currentBook.id, resourceIndex, '',
          Math.max(0, Math.min(charOffset, content.length)), 0, this.currentChapterTitle);
        const request = new EpubOriginalRequest();
        request.root = EpubOriginalStore.root(this.context.filesDir, currentBook.id);
        request.chapter = resourceIndex; request.text = content;
        request.offset = this.currentPosition.charOffset; request.end = openLastPage;
        this.epubOriginalRequest = request;
        this.loading = false; this.readerError = '';
        this.saveProgress();
        return true;
      }
      const hasCharOffset = charOffset > 0;
      charOffset = this.textDocuments.get(resourceIndex)?.toDisplay(charOffset) ?? charOffset;
      const pages = this.paginateOnlineTextContent(content, resourceIndex);
      let nextPageIndex = 0;
      if (openLastPage) {
        nextPageIndex = Math.max(0, pages.length - 1);
      } else if (hasCharOffset) {
        nextPageIndex = OnlineTextPaginator.pageIndexForOffset(pages, charOffset);
      } else {
        nextPageIndex = Math.max(0, Math.min(pageOffset, pages.length - 1));
      }
      this.onlineTextContent = content;
      this.onlineTextPages = pages;
      this.onlineTextPageIndex = nextPageIndex;
      this.currentResourceIndex = resourceIndex;
      this.currentChapterTitle = this.chapterTitle(resourceIndex);
      this.loading = false;
      this.readerError = '';
      const offset = !openLastPage && hasCharOffset ? Math.min(charOffset, content.length) :
        pages[nextPageIndex].startOffset;
      this.updateOnlineTextPosition(true, offset);
      this.updateSpeechPageEnds();
      if (this.pageTurnMode === PageTurnMode.Vertical) this.continuousRevision++;
      this.prefetchAdjacentOnlineTextChapters(resourceIndex);
      return true;
    } catch (e) {
      if (this.leaving || serial !== this.onlineTextLoadSerial) return false;
      const message = e instanceof Error ? e.message : String(e);
      hilog.error(READER_LOG_DOMAIN, READER_LOG_TAG,
        'online chapter load failed: %{public}s', message);
      if (initialLoad) {
        this.failReader(message || this.getUIContext().getHostContext()?.resourceManager
          .getStringSync($r('app.string.reader_content_load_failed').id) || '');
      } else {
        this.showToast(message || $r('app.string.reader_content_load_failed'));
      }
      return false;
    } finally {
      if (serial === this.onlineTextLoadSerial) {
        this.onlineTextLoading = false;
        this.jumpingResourceIndex = -1;
      }
    }
  }

  private async reloadCurrentChapter(): Promise<void> {
    const book = this.book;
    const context = this.context;
    if (!book || !context || this.reloadingChapter || this.onlineTextLoading) return;
    const index = this.currentResourceIndex;
    const chapter = book.chapters[index];
    if (!chapter) return;
    const offset = this.currentRawCharOffset();
    this.reloadingChapter = true;
    try {
      if (this.speechState.bookId === book.id) TextToSpeechService.getInstance().pause(false, false);
      this.completeOnlineTextTurn(false);
      // 等待同章预读落盘，再删除，防止旧请求覆盖重载结果。
      const pending = this.onlineTextContentRequests.get(index);
      if (pending) { try { await pending; } catch (_error) { /* retry below */ } }
      if (this.leaving) return;
      const key = OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id,
        chapter.originSourceValue ?? chapter.source.value);
      ReaderPage.onlineTextContentCache.delete(key);
      await OnlineTextContentCache.removeChapter(context, key);
      if (!this.leaving) await this.loadOnlineTextChapter(index, offset, 0, false, this.readerError.length > 0, true);
    } catch (_error) {
      if (!this.leaving) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.content_reload_failed') });
    } finally { this.reloadingChapter = false; }
  }

  private async switchSource(book: Book, index: number, matched: boolean, oldFavoriteId: string, replace: boolean): Promise<void> {
    const context = this.context;
    if (this.leaving || !this.showSourceSwitch || !context) return;
    const chapter = book.chapters[index];
    if (!chapter) return;
    const position = TextReadingPosition.atChar(book.id, index, '',
      matched ? this.currentRawCharOffset() : 0, 0, chapter.title);
    const chapterUrl = chapter.originSourceValue ?? chapter.source.value;
    const value = await BookSourceService.getTextChapterContent(book, chapterUrl, chapter.title, chapter.variables);
    const content = value.commentsLoaded ? value.content : OnlineTextPaginator.normalizeContent(value.content);
    if (!content.trim()) throw new Error(context.resourceManager.getStringSync($r('app.string.source_switch_empty_content').id));
    if (this.leaving || !this.showSourceSwitch) return;
    const key = OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id, chapterUrl);
    const cached = new ReaderCommentChapter();
    cached.content = content;
    cached.comments = value.comments;
    cached.commentsLoaded = value.commentsLoaded;
    ReaderPage.onlineTextContentCache.set(key, cached);
    await OnlineTextContentCache.write(context, key, content, value.comments, value.commentsLoaded);
    position.charOffset = Math.min(position.charOffset, content.length);
    await DataService.upsertCachedBook(book);
    await TextReadingProgressService.save(context, position);
    if (this.leaving || !this.showSourceSwitch) return;
    if (this.speechState.bookId === this.book?.id) TextToSpeechService.getInstance().pause(false, false);
    this.saveProgress();
    SearchCache.put(book);
    if (oldFavoriteId) await PreferenceService.replaceFavoriteSource(oldFavoriteId, book.id, replace);
    this.showSourceSwitch = false;
    this.navStack.replacePath({ name: 'reader', param: TextReaderRouteParams.of(book.id) }, false);
  }

  @Builder
  private buildSourceSwitchSheet(): void {
    BookSourceSwitchSheet({ book: this.book, chapterTitle: this.currentChapterTitle, chapterIndex: this.currentResourceIndex,
      onSelect: async (book: Book, index: number, matched: boolean, oldFavoriteId: string, replace: boolean): Promise<void> => {
        await this.switchSource(book, index, matched, oldFavoriteId, replace);
      }
    })
  }

  @Builder
  private buildSourceActions(): void {
    Row({ space: 8 }) {
      ImmersiveCircleButton({ icon: $r('sys.symbol.chevron_left'),
        label: $r('app.string.comic_back'), onPress: (): void => { this.saveProgress(); this.navStack.pop(); } })
      ReaderBookTitle({ title: this.book?.title ?? '' }).layoutWeight(1)
      if (this.book !== null && !this.book.id.startsWith('import_')) {
        ImmersiveCircleButton({
          icon: $r('sys.symbol.arrow_left_arrow_right'), iconSize: 24,
          label: $r('app.string.source_switch_title'),
          onPress: (): void => { this.showSourceSwitch = true; }
        })
          .enabled(!this.reloadingChapter && !this.onlineTextLoading)
          .bindSheet($$this.showSourceSwitch, this.buildSourceSwitchSheet(), {
            height: '82%', detents: ['82%', '45%', SheetSize.LARGE], dragBar: true, preferType: SheetType.BOTTOM, showClose: true,
            backgroundColor: AppMaterial.SheetBackground,
            blurStyle: AppMaterial.ReaderSheetBlur, systemMaterial: AppMaterial.ReaderSheetThick
          })
      }
      ImmersiveCircleButton({
        icon: $r('sys.symbol.info_circle'), iconSize: 24,
        label: $r('app.string.reader_details'),
        onPress: (): void => { this.openBookDetail(); }
      })
      ImmersiveCircleButton({
        icon: $r('sys.symbol.square_grid_2x2'), iconSize: 24,
        label: $r('app.string.reader_more'),
        onPress: (): void => { this.showReaderMenu = !this.showReaderMenu; }
      })
        .bindMenu(this.showReaderMenu, this.buildReaderMenu(), this.readerMenuOptions())
    }.width('100%')
      .padding({ left: this.leftSafeVp + 16, right: this.rightSafeVp + 12 })
      .hitTestBehavior(HitTestMode.Transparent)
      .position({ x: 0, y: this.topSafeVp + 4 })
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: -8 }))
        .animation({ duration: 240, curve: curves.cubicBezierCurve(0.2, 0, 0, 1) }))
  }

  private readerMenuOptions(): MenuOptions {
    const options: MenuOptions = {
      placement: Placement.BottomLeft,
      backgroundColor: AppMaterial.SheetBackground,
      onDisappear: (): void => { this.showReaderMenu = false; }
    };
    if (PlatformCompat.immersiveMaterial) options.systemMaterial = AppMaterial.Sheet;
    else options.backgroundBlurStyle = AppMaterial.SheetBlur;
    return options;
  }

  @Builder
  private buildReaderMenu(): void {
    Menu() {
      if (this.book?.sourceUrl) {
        MenuItem({ content: $r('app.string.content_reload'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_clockwise')) })
          .enabled(!this.reloadingChapter && !this.onlineTextLoading)
          .onClick((): void => { this.showReaderMenu = false; this.reloadCurrentChapter(); })
      }
      MenuItem({ content: $r('app.string.reader_bookmark_add'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.bookmark')) })
        .enabled(!this.loading && !this.onlineTextLoading && !this.bookmarkBusy && !this.readerError)
        .onClick((): void => { this.showReaderMenu = false; this.addBookmark(); })
      MenuItem({ content: $r('app.string.reader_bookmarks'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.bookmark')) })
        .onClick((): void => { this.showReaderMenu = false; this.openBookmarks(); })
      MenuItem({ content: $r('app.string.reader_excerpts'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.doc_text')) })
        .onClick((): void => this.openExcerpts()).id('reader-excerpts')
      if (this.isOnlineTextBook()) {
        MenuItem({ content: $r('app.string.role_cast_title'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.person')) })
          .enabled(!this.loading && !this.onlineTextLoading && !this.readerError)
          .onClick((): void => { this.openRoleSpeech(); }).id('reader-role-speech')
        MenuItem({ content: $r('app.string.jianjian_book_recap'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.book')) })
          .enabled(!this.loading && !this.onlineTextLoading && !this.readerError)
          .onClick((): void => { this.openJianjianBookChat(true); })
        MenuItem({ content: $r('app.string.jianjian_book_ask'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.book')) })
          .enabled(!this.loading && !this.onlineTextLoading && !this.readerError)
          .onClick((): void => { this.openJianjianBookChat(false); })
        MenuItem({ content: $r('app.string.reader_replace_rules'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_left_arrow_right')) })
          .enabled(!this.onlineTextLoading)
          .onClick((): void => { this.showReaderMenu = false; this.openReplaceRules(); })
      }
      if (this.book?.id.startsWith('import_') && this.book?.contentType === 'text') {
        MenuItem({ content: $r('app.string.reader_switch_comic'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_left_arrow_right')) })
          .enabled(!this.loading && !this.onlineTextLoading && !this.switchingComic)
          .onClick((): void => { this.showReaderMenu = false; this.switchToComic(); })
      }
    }
  }

  private openExcerpts(): void {
    const book = this.book;
    if (!book || this.leaving) return;
    this.showReaderMenu = false;
    this.stopAutoPage();
    this.saveProgress();
    this.navStack.pushPathByName('readingExcerpts', new ReadingExcerptRoute(ReadingExcerptService.bookKey(book), book.title));
  }

  private async saveExcerpt(chapterIndex: number, start: number, end: number, text: string): Promise<void> {
    const book = this.book;
    const context = this.context;
    if (!book || !context || this.excerptBusy || this.leaving || !this.readerVisible || this.loading ||
      this.onlineTextLoading || this.readerError || this.onlineTextTurnPreview !== null ||
      !Number.isInteger(chapterIndex) || chapterIndex < 0 || chapterIndex >= book.chapters.length) return;
    if (!text.trim()) return;
    if (text.length > 20000) { this.showToast($r('app.string.reader_excerpt_too_long')); return; }
    const document = this.textDocuments.get(chapterIndex);
    const rawStart = !this.epubOriginalEnabled && document ? document.toRaw(start) : start;
    const rawEnd = !this.epubOriginalEnabled && document ? document.toRaw(end) : end;
    if (!Number.isInteger(rawStart) || !Number.isInteger(rawEnd) || rawStart < 0 || rawEnd <= rawStart) {
      this.showToast($r('app.string.reader_excerpt_failed')); return;
    }
    this.excerptBusy = true;
    this.stopAutoPage();
    try {
      const result = await ReadingExcerptService.create(context, book, book.chapters[chapterIndex], chapterIndex,
        rawStart, rawEnd, text);
      if (!this.leaving) this.showToast(result.created ? $r('app.string.reader_excerpt_saved') : $r('app.string.reader_excerpt_exists'));
    } catch (_error) {
      if (!this.leaving) this.showToast($r('app.string.reader_excerpt_failed'));
    } finally { this.excerptBusy = false; }
  }

  private openReaderAi(chapter: number, action: ReaderAiAction, text: string): void {
    const book = this.book;
    if (!book || this.leaving || !this.readerVisible || this.loading || this.onlineTextLoading || this.showAiSheet ||
      this.onlineTextTurnPreview !== null || !Number.isInteger(chapter) || chapter < 0 || chapter >= book.chapters.length) return;
    if (action === ReaderAiAction.Dictionary && !text.trim()) return;
    const request = new ReaderAiRequest();
    request.action = action; request.chapterIndex = chapter; request.chapterTitle = book.chapters[chapter].title;
    request.text = text;
    this.stopAutoPage();
    this.hideReaderBar();
    this.showReaderMenu = false;
    this.selectingText = false;
    this.aiRequest = request;
    this.showAiSheet = true;
  }

  @Builder
  private buildAiSheet(): void {
    ReaderAiSheet({ request: this.aiRequest, active: this.showAiSheet,
      getChapter: async (index: number): Promise<string> => {
        if (!this.book || this.leaving || !this.showAiSheet) throw new Error('Reader unavailable');
        return this.getOnlineTextChapterContent(this.book, index);
      },
      onClose: (): void => { this.showAiSheet = false; },
      onSettings: (): void => {
        this.showAiSheet = false;
        this.saveProgress();
        this.navStack.pushPathByName('jianjianAiSettings', '');
      }
    })
  }

  private openJianjianBookChat(recap: boolean): void {
    const book = this.book;
    if (!book || this.loading || this.onlineTextLoading || !this.isOnlineTextBook()) return;
    this.showReaderMenu = false;
    this.stopAutoPage();
    this.saveProgress();
    ReadingSessionService.end('reading');
    const route = new JianjianChatRoute();
    route.bookId = book.id; route.sourceUrl = book.sourceUrl; route.bookUrl = book.bookUrl;
    route.chapterIndex = this.currentResourceIndex; route.charOffset = this.currentRawCharOffset();
    route.recap = recap;
    this.navStack.pushPathByName('jianjianChat', route);
  }

  private async switchToComic(): Promise<void> {
    const book = this.book;
    const context = this.context;
    if (!book || !context || this.switchingComic) return;
    this.switchingComic = true;
    let typeSaved = false;
    try {
      let hasImages = false;
      for (const chapter of book.chapters) {
        if (this.leaving) return;
        if ((await ComicReaderService.cached(context, book, chapter)).length > 0) { hasImages = true; break; }
      }
      if (!hasImages) { this.showToast($r('app.string.reader_switch_comic_no_images')); return; }
      if (this.leaving) return;
      if (this.speechState.selected && this.speechState.bookId === book.id) TextToSpeechService.getInstance().stop(false, true);
      const position = this.persistedPosition();
      if (position) {
        try { await TextReadingProgressService.save(context, position); }
        catch (error) {
          hilog.warn(READER_LOG_DOMAIN, READER_LOG_TAG, 'comic switch progress save failed: %{public}s',
            error instanceof Error ? error.message : String(error));
        }
      }
      const changed = await DataService.switchImportedBookToComic(book.id);
      typeSaved = true;
      changed.chapters = book.chapters;
      SearchCache.put(changed);
      this.navStack.replacePath({ name: 'comicReader', param: TextReaderRouteParams.of(book.id) }, false);
    } catch (error) {
      hilog.error(READER_LOG_DOMAIN, READER_LOG_TAG, 'comic switch failed saved=%{public}s: %{public}s',
        String(typeSaved), error instanceof Error ? error.message : String(error));
      this.showToast(typeSaved ? $r('app.string.reader_switch_comic_open_failed') : $r('app.string.reader_switch_comic_failed'));
    }
    finally { this.switchingComic = false; }
  }

  private async addBookmark(): Promise<void> {
    const book = this.book;
    const context = this.context;
    const chapter = book?.chapters[this.currentResourceIndex];
    if (!book || !context || !chapter || this.bookmarkBusy || this.onlineTextLoading) return;
    const mark = new ReaderBookmark();
    mark.id = ReaderToolsService.newId(); mark.bookId = book.id;
    mark.chapterId = chapter.id; mark.chapterUrl = chapter.originSourceValue ?? chapter.source.value;
    mark.chapterTitle = chapter.title.substring(0, 1024); mark.resourceIndex = this.currentResourceIndex;
    mark.charOffset = this.currentRawCharOffset(); mark.domPos = this.currentPosition?.domPos ?? '';
    mark.preview = LocalTextImage.speechContent(this.onlineTextContent)
      .substring(this.currentOnlineTextCharOffset(), this.currentOnlineTextCharOffset() + 120).trim();
    mark.createdAt = Date.now();
    this.bookmarkBusy = true;
    try {
      await ReaderToolsService.addBookmark(context, mark);
      if (!this.leaving) this.showToast($r('app.string.reader_bookmark_saved'));
    } catch (_error) { if (!this.leaving) this.showToast($r('app.string.reader_tools_storage_error')); }
    finally { this.bookmarkBusy = false; }
  }

  private async openBookmarks(): Promise<void> {
    if (!this.context || !this.book) return;
    try {
      const marks = await ReaderToolsService.bookmarks(this.context, this.book.id);
      if (this.leaving) return;
      this.bookmarks = marks;
      this.hideReaderBar();
      this.showBookmarkSheet = true;
    } catch (_error) { this.showToast($r('app.string.reader_tools_storage_error')); }
  }

  private async jumpToBookmark(mark: ReaderBookmark): Promise<void> {
    const book = this.book;
    if (!book || mark.bookId !== book.id || this.onlineTextLoading) return;
    let index = book.chapters.findIndex((chapter): boolean =>
      (chapter.originSourceValue ?? chapter.source.value) === mark.chapterUrl);
    if (index < 0 && !mark.chapterUrl) index = book.chapters.findIndex((chapter): boolean => chapter.id === mark.chapterId);
    if (index < 0) { this.showToast($r('app.string.reader_bookmark_missing')); return; }
    if (this.speechState.bookId === book.id) TextToSpeechService.getInstance().pause();
    this.showBookmarkSheet = false;
    if (this.isOnlineTextBook()) {
      if (await this.loadOnlineTextChapter(index, mark.charOffset, 0, false, false)) this.followReadingWithSpeech();
    }
  }

  @Builder
  private buildBookmarkSheet(): void {
    ReaderBookmarkSheet({ bookmarks: this.bookmarks,
      onJump: (mark: ReaderBookmark): void => { this.jumpToBookmark(mark); },
      onDelete: async (mark: ReaderBookmark): Promise<void> => {
        if (!this.context) return;
        await ReaderToolsService.removeBookmark(this.context, mark.id);
        this.bookmarks = this.bookmarks.filter((item): boolean => item.id !== mark.id);
      }
    })
  }

  private async openReplaceRules(): Promise<void> {
    if (!this.book || !this.context || this.onlineTextLoading) return;
    const book = this.book;
    try {
      const raw = await this.getRawOnlineTextChapterContent(book, this.currentResourceIndex);
      if (this.leaving) return;
      this.replaceSample = raw.substring(0, 32000);
    } catch (_error) { this.replaceSample = ''; }
    if (this.leaving) return;
    if (this.speechState.bookId === book.id) TextToSpeechService.getInstance().pause();
    this.hideReaderBar();
    this.showReplaceSheet = true;
  }

  @Builder
  private buildReplaceSheet(): void {
    ReaderReplaceSheet({ bookId: this.bookId, sample: this.replaceSample,
      onChanged: async (): Promise<void> => {
        if (this.leaving) return;
        const offset = this.currentRawCharOffset();
        if (this.speechState.bookId === this.bookId) TextToSpeechService.getInstance().stop();
        this.completeOnlineTextTurn(false);
        this.textRulesGeneration++;
        this.textDocuments.clear();
        await this.loadOnlineTextChapter(this.currentResourceIndex, offset, 0, false, this.readerError.length > 0);
      }
    })
  }

  private async getOnlineTextChapterContent(book: Book, resourceIndex: number, forceReload: boolean = false): Promise<string> {
    const generation = this.textRulesGeneration;
    const raw = await this.getRawOnlineTextChapterContent(book, resourceIndex, forceReload);
    if (this.context && book.id.startsWith('import_') && !this.epubStyles.has(resourceIndex)) {
      const styles = await EpubStyleStore.read(this.context.filesDir, book.id, book.chapters[resourceIndex].source.value);
      this.epubStyles.set(resourceIndex, styles);
    }
    const document = this.context && !this.epubOriginalEnabled ?
      await ReaderToolsService.render(this.context, book.id, raw) : ReaderTextDocument.original(raw);
    await LocalTextImageSizing.prepare(document.content);
    if (generation !== this.textRulesGeneration) return this.getOnlineTextChapterContent(book, resourceIndex);
    this.textDocuments.set(resourceIndex, document);
    this.displayComments.set(resourceIndex, ReaderCommentContent.display(this.chapterComments.get(resourceIndex) ?? [], document));
    if (this.textDocuments.size > 8) {
      for (const key of this.textDocuments.keys()) {
        if (key !== this.currentResourceIndex && key !== resourceIndex) {
          this.textDocuments.delete(key); this.epubStyles.delete(key);
          this.chapterComments.delete(key); this.displayComments.delete(key); break;
        }
      }
    }
    if (document.failed && resourceIndex === this.jumpingResourceIndex) this.showToast($r('app.string.reader_replace_failed'));
    return document.content;
  }

  private async getRawOnlineTextChapterContent(book: Book, resourceIndex: number, forceReload: boolean = false): Promise<string> {
    const chapter = book.chapters[resourceIndex];
    if (chapter === undefined) throw new Error(AppLocale.text($r('app.string.localized_reader_page_004')));
    const chapterUrl = chapter.originSourceValue ?? chapter.source.value;
    const cacheKey = OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id, chapterUrl);
    if (this.context && !this.leaving && book.sourceUrl) {
      const keys: string[] = [cacheKey];
      for (const index of [this.currentResourceIndex - 1, this.currentResourceIndex, this.currentResourceIndex + 1]) {
        const nearby = book.chapters[index];
        if (nearby) keys.push(OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id,
          nearby.originSourceValue ?? nearby.source.value));
      }
      OnlineTextContentCache.protect(this.context, this.diskCacheOwner, keys);
    }
    const cached = ReaderPage.onlineTextContentCache.get(cacheKey);
    if (!forceReload && cached !== undefined) {
      ReaderPage.onlineTextContentCache.delete(cacheKey);
      ReaderPage.onlineTextContentCache.set(cacheKey, cached);
      hilog.info(READER_LOG_DOMAIN, READER_LOG_TAG, 'reuse cached text content: %{public}s chapter %{public}d',
        book.title, resourceIndex);
      this.chapterComments.set(resourceIndex, cached.comments);
      return cached.content;
    }
    const pending = this.onlineTextContentRequests.get(resourceIndex);
    const request = pending ?? this.readOrFetchOnlineTextContent(book, chapter, chapterUrl, cacheKey, forceReload);
    this.onlineTextContentRequests.set(resourceIndex, request);
    try {
      const content = await request;
      // LRU 淘汰：缓存超限时移除最早的
      if (ReaderPage.onlineTextContentCache.size >= ReaderPage.MAX_TEXT_CONTENT_CACHE_SIZE) {
        for (const firstKey of ReaderPage.onlineTextContentCache.keys()) {
          ReaderPage.onlineTextContentCache.delete(firstKey);
          break;
        }
        hilog.info(READER_LOG_DOMAIN, READER_LOG_TAG, 'evict oldest text content from cache');
      }
      ReaderPage.onlineTextContentCache.set(cacheKey, content);
      hilog.info(READER_LOG_DOMAIN, READER_LOG_TAG, 'cached text content: %{public}s chapter %{public}d',
        book.title, resourceIndex);
      this.chapterComments.set(resourceIndex, content.comments);
      return content.content;
    } finally {
      this.onlineTextContentRequests.delete(resourceIndex);
    }
  }

  private async readOrFetchOnlineTextContent(book: Book, chapter: Chapter,
    chapterUrl: string, cacheKey: string, forceReload: boolean = false): Promise<ReaderCommentChapter> {
    const context = this.context;
    const saved = !forceReload && context !== null ? await OnlineTextContentCache.readChapter(context, cacheKey) : undefined;
    if (saved && (saved.commentsLoaded || !book.sourceUrl)) return saved;
    try {
      const value = await BookSourceService.getTextChapterContent(book, chapterUrl, chapter.title, chapter.variables);
      const result = new ReaderCommentChapter();
      result.content = value.commentsLoaded ? value.content : OnlineTextPaginator.normalizeContent(value.content);
      result.comments = value.comments;
      result.commentsLoaded = value.commentsLoaded;
      if (context !== null) await OnlineTextContentCache.write(context, cacheKey, result.content, result.comments, result.commentsLoaded);
      return result;
    } catch (error) {
      // 旧缓存首次补齐段评失败时仍可离线阅读正文。
      if (saved) return saved;
      throw new Error(String(error));
    }
  }

  private useReaderColumns(): boolean {
    const width = this.readerViewportWidthVp > 0 ? this.readerViewportWidthVp : WindowUtils.getWindowWidthVp();
    const height = this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp : WindowUtils.getWindowHeightVp();
    return this.pageTurnMode !== PageTurnMode.Vertical && width > height &&
      width - 2 * (Math.max(this.marginLeft, this.marginRight) + Math.max(this.leftSafeVp, this.rightSafeVp)) >=
        480 + READER_COLUMN_GAP;
  }

  private paginateOnlineTextContent(content: string, chapterIndex: number = this.currentResourceIndex): OnlineTextPage[] {
    const density = this.getUIContext().vp2px(1);
    const fontSizePx = this.getUIContext().fp2px(this.fontSize);
    const viewportWidthVp = this.readerViewportWidthVp > 0 ?
      this.readerViewportWidthVp : WindowUtils.getWindowWidthVp();
    const viewportHeightVp = this.readerViewportHeightVp > 0 ?
      this.readerViewportHeightVp : WindowUtils.getWindowHeightVp();
    const contentWidthVp = this.readerTextWidthVp > 0 ? this.readerTextWidthVp :
      Math.max(80, viewportWidthVp - this.readerLeftPadding() - this.readerRightPadding());
    const reservedHeightVp = this.readerTopInsetVp() + this.readerTextBottomPaddingVp() +
      Math.max(0, this.marginTop - 12) + this.readerHeaderHeight() +
      this.readerFooterHeight() + READER_TEXT_LAYOUT_GUARD;
    const contentHeightVp = this.readerTextHeightVp > 0 ?
      Math.max(1, this.readerTextHeightVp - READER_TEXT_LAYOUT_GUARD) :
      Math.max(80, viewportHeightVp - reservedHeightVp);
    const columns = this.useReaderColumns();
    const commentOffsets = this.visibleParagraphComments(chapterIndex).map((item: ReaderParagraphComment): number => item.offset);
    const pages = OnlineTextPaginator.paginate(content, Math.max(1, columns ? (contentWidthVp - READER_COLUMN_GAP) / 2 : contentWidthVp) * density,
      contentHeightVp * density, fontSizePx, this.lineHeight, this.fontFamily, this.fontWeight, this.textAlignment, this.paragraphSpacing, this.letterSpacing * density,
      this.chapterHeadingVisible ? this.chapterTitle(chapterIndex) : '', this.getUIContext().fp2px(this.chapterHeadingSize), this.chapterHeadingStyle,
      commentOffsets, (ReaderCommentLayout.ICON_SIZE + 2) * density, this.dialogueQuotePairs, this.headingLayout.pixels(density));
    return columns ? OnlineTextPage.spreads(content, pages) : pages;
  }

  private currentOnlineTextCharOffset(): number {
    if (this.currentPosition !== null && this.currentPosition.resourceIndex === this.currentResourceIndex) {
      return this.currentPosition.charOffset;
    }
    const page = this.onlineTextPages[this.onlineTextPageIndex];
    if (page !== undefined) return page.startOffset;
    const position = this.currentPosition;
    return position !== null ? position.charOffset : 0;
  }

  private currentRawCharOffset(): number {
    const offset = this.currentOnlineTextCharOffset();
    if (this.epubOriginalEnabled) return offset;
    return this.textDocuments.get(this.currentResourceIndex)?.toRaw(offset) ?? offset;
  }

  private persistedPosition(): TextReadingPosition | null {
    const position = this.currentPosition;
    if (!position) return null;
    return TextReadingPosition.atChar(position.bookId, position.resourceIndex, position.domPos,
      this.isOnlineTextBook() ? this.currentRawCharOffset() : position.charOffset,
      position.pageOffset, position.chapterTitle);
  }

  private handleReaderTextSizeChange(size: SizeOptions): void {
    if (typeof size.width !== 'number' || typeof size.height !== 'number' ||
      size.width <= 0 || size.height <= 0) return;
    if (Math.abs(this.readerTextWidthVp - size.width) < 0.5 &&
      Math.abs(this.readerTextHeightVp - size.height) < 0.5) return;
    this.readerTextWidthVp = size.width;
    this.readerTextHeightVp = size.height;
    this.scheduleReaderSettingsRefresh();
  }

  private repaginateOnlineText(): void {
    if (this.epubOriginalEnabled) return;
    if (this.readerTurnActive) { this.readerReflowPending = true; return; }
    this.completeOnlineTextTurn(this.onlineTextTurnConfirmed);
    if (!this.isOnlineTextBook() || this.onlineTextContent.length === 0) return;
    const charOffset = this.currentOnlineTextCharOffset();
    const pages = this.paginateOnlineTextContent(this.onlineTextContent);
    this.onlineTextPages = pages;
    this.onlineTextPageIndex = OnlineTextPaginator.pageIndexForOffset(pages, charOffset);
    // 窗口/安全区变化只改变分页；保留已确认字符，避免恢复视口后逐次回退。
    this.updateOnlineTextPosition(false, charOffset);
    this.updateSpeechPageEnds();
    if (this.pageTurnMode === PageTurnMode.Vertical) this.continuousRevision++;
  }

  private updateContinuousPosition(chapterIndex: number, offset: number, content: string, persist: boolean): void {
    if (this.leaving || this.onlineTextLoading || this.book === null) return;
    const chapterChanged = chapterIndex !== this.currentResourceIndex;
    if (chapterChanged || this.onlineTextContent !== content) {
      this.currentResourceIndex = chapterIndex;
      this.currentChapterTitle = this.chapterTitle(chapterIndex);
      this.onlineTextContent = content;
      this.onlineTextPages = this.paginateOnlineTextContent(content);
    }
    this.onlineTextPageIndex = OnlineTextPaginator.pageIndexForOffset(this.onlineTextPages, offset);
    this.currentPosition = TextReadingPosition.atChar(this.book.id, chapterIndex, '', offset,
      this.onlineTextPageIndex, this.currentChapterTitle);
    if (chapterChanged) this.prefetchAdjacentOnlineTextChapters(chapterIndex);
    if (persist) {
      this.saveProgress();
      if (this.speechScrollPending) {
        this.speechScrollPending = false;
        if (chapterIndex !== this.speechScrollChapter || offset !== this.speechScrollOffset) {
          this.followReadingWithSpeech();
        }
      }
    }
  }

  private updateOnlineTextPosition(persist: boolean, charOffset: number = -1): void {
    const currentBook = this.book;
    const page = this.onlineTextPages[this.onlineTextPageIndex];
    if (currentBook === null || page === undefined) return;
    this.currentPosition = TextReadingPosition.atChar(
      currentBook.id, this.currentResourceIndex, '',
      charOffset >= 0 ? Math.min(charOffset, this.onlineTextContent.length) : page.startOffset,
      this.onlineTextPageIndex, this.currentChapterTitle);
    if (persist) this.saveProgress();
  }

  private prefetchAdjacentOnlineTextChapters(resourceIndex: number): void {
    const currentBook = this.book;
    if (currentBook === null || !this.isOnlineTextBook()) return;
    this.textPreloader.start(resourceIndex, currentBook.chapters.length, async (index: number): Promise<void> => {
      await this.getRawOnlineTextChapterContent(currentBook, index);
    }, (): boolean => !this.leaving && this.book === currentBook && this.currentResourceIndex === resourceIndex);
  }

  private resolveEpubFilePath(book: Book): string {
    const variables = book.variables;
    if (variables !== undefined) {
      const filePath = variables['filePath'];
      if (filePath !== undefined && filePath.length > 0) return this.normalizeFilePath(filePath);
      const epubPath = variables['epubPath'];
      if (epubPath !== undefined && epubPath.length > 0) return this.normalizeFilePath(epubPath);
    }
    if (book.bookUrl.startsWith('/') || book.bookUrl.startsWith('file://')) {
      return this.normalizeFilePath(book.bookUrl);
    }
    if (book.sourceUrl.startsWith('/') || book.sourceUrl.startsWith('file://')) {
      return this.normalizeFilePath(book.sourceUrl);
    }
    return '';
  }

  private normalizeFilePath(path: string): string {
    if (path.startsWith('file://')) return path.substring(7);
    return path;
  }

  private retryReader(): void {
    this.initializeReader();
  }

  @Monitor('speechState.charOffset', 'speechState.chapterIndex', 'speechState.playing', 'speechState.loading')
  private syncSpeechPosition(): void {
    const speech = this.speechState;
    if (!this.readerVisible || this.leaving || this.loading || !this.book || !speech.active ||
      speech.bookId !== this.bookId || speech.loading || !this.isOnlineTextBook()) return;
    this.readingTime.checkpoint(this.book, !speech.playing && this.readingForeground);
    if (!speech.playing || this.speechBrowsing || this.speechNavigationPending || this.speechScrollPending || this.selectingText || this.showAiSheet ||
      this.onlineTextLoading || this.onlineTextTurnPreview !== null) return;
    if (speech.chapterIndex !== this.currentResourceIndex) {
      this.loadOnlineTextChapter(speech.chapterIndex,
        TextToSpeechService.getInstance().currentRawOffset(), 0, false, false);
      return;
    }
    if (this.epubOriginalEnabled) {
      this.epubOriginalCommands.seek(TextToSpeechService.getInstance().currentRawOffset());
      return;
    }
    let offset = speech.charOffset;
    // 翻页起点可能位于一句话中间，旧句首不能把刚翻的新页拉回上一页。
    if (this.speechPageFloorChapter === speech.chapterIndex && offset < this.speechPageFloor) {
      offset = this.speechPageFloor;
    } else {
      this.speechPageFloor = -1;
      this.speechPageFloorChapter = -1;
    }
    this.onlineTextPageIndex = OnlineTextPaginator.pageIndexForOffset(this.onlineTextPages, offset);
    this.updateOnlineTextPosition(false, offset);
    this.speechFollowOffset = offset;
  }

  private async startReaderSpeech(book: Book, chapterIndex: number, rawOffset: number, displayOffset: number): Promise<void> {
    this.speechBrowsing = false;
    const ticket = ++this.speechNavigationSerial;
    this.speechNavigationPending = true;
    this.speechPageFloorChapter = chapterIndex;
    this.speechPageFloor = displayOffset;
    try {
      if (chapterIndex === this.currentResourceIndex) this.updateSpeechPageEnds();
      await TextToSpeechService.getInstance().start(book, chapterIndex, rawOffset);
    } finally {
      if (ticket === this.speechNavigationSerial) {
        this.speechNavigationPending = false;
        this.syncSpeechPosition();
      }
    }
  }

  private updateSpeechPageEnds(): void {
    if (!this.book) return;
    TextToSpeechService.getInstance().setReadingPageEnds(this.book.id, this.currentResourceIndex,
      this.epubOriginalEnabled || this.pageTurnMode === PageTurnMode.Vertical ? [] :
        this.onlineTextPages.map((page: OnlineTextPage): number => page.endOffset));
  }

  private detachSpeechBrowsing(): boolean {
    const state = this.speechState;
    if (this.speechFollowPage || !state.active || state.bookId !== this.bookId ||
      (!state.playing && !state.loading)) return false;
    this.speechBrowsing = true;
    this.speechFollowOffset = -1;
    return true;
  }

  private async returnToSpeech(): Promise<void> {
    if (!this.book || this.onlineTextLoading || this.speechState.bookId !== this.bookId) return;
    this.speechPageFloor = -1;
    this.speechPageFloorChapter = -1;
    const speech = TextToSpeechService.getInstance();
    if (await this.loadOnlineTextChapter(speech.state.chapterIndex, speech.currentRawOffset(), 0, false, false)) {
      this.speechBrowsing = false;
      this.syncSpeechPosition();
    }
  }

  private async listenFromCurrentPage(): Promise<void> {
    if (!this.book || this.onlineTextLoading || !await this.requestSpeechLogin()) return;
    this.startReaderSpeech(this.book, this.currentResourceIndex, this.currentRawCharOffset(),
      this.currentOnlineTextCharOffset()).catch((_error: Error): void => {
      if (!this.leaving) this.showToast($r('app.string.tts_engine_error'));
    });
  }

  private followReadingWithSpeech(): void {
    const book = this.book;
    const speech = TextToSpeechService.getInstance();
    if (book === null || this.leaving || !this.isOnlineTextBook() ||
      !speech.state.active || speech.state.bookId !== book.id) return;
    if (this.detachSpeechBrowsing()) return;
    this.speechBrowsing = false;
    if (!speech.state.playing && !speech.state.loading) {
      this.speechPageFloorChapter = this.currentResourceIndex;
      this.speechPageFloor = this.currentOnlineTextCharOffset();
      this.speechFollowOffset = -1;
      this.updateSpeechPageEnds();
      speech.followPausedReading(book.id, this.currentResourceIndex, this.currentRawCharOffset());
      return;
    }
    // start 内部以 generation 取消旧请求，连续翻页只保留最后一次目标。
    this.startReaderSpeech(book, this.currentResourceIndex, this.currentRawCharOffset(),
      this.currentOnlineTextCharOffset()).catch((_error: Error): void => {
      if (!this.leaving) this.showToast($r('app.string.tts_engine_error'));
    });
  }

  private async readFromParagraph(chapterIndex: number, displayOffset: number): Promise<void> {
    const book = this.book;
    const context = this.context;
    if (book === null || context === null || this.leaving || !this.isOnlineTextBook() ||
      chapterIndex < 0 || chapterIndex >= book.chapters.length || !await this.requestSpeechLogin()) return;
    const ticket = ++this.speechSelectionSerial;
    this.speechScrollPending = false;
    this.hideReaderBar();
    try {
      const content = await this.getOnlineTextChapterContent(book, chapterIndex);
      const offset = Math.max(0, Math.min(displayOffset, Math.max(0, content.length - 1)));
      const paragraphStart = offset > 0 ? content.lastIndexOf('\n', offset - 1) + 1 : 0;
      const rawOffset = this.textDocuments.get(chapterIndex)?.toRaw(paragraphStart) ?? paragraphStart;
      const speech = TextToSpeechService.getInstance();
      await speech.initialize(context);
      if (this.leaving || !this.readerVisible || this.book?.id !== book.id || ticket !== this.speechSelectionSerial) return;
      speech.setReadingPageEnds(book.id, chapterIndex, this.pageTurnMode === PageTurnMode.Vertical ? [] :
        this.paginateOnlineTextContent(content, chapterIndex).map((page: OnlineTextPage): number => page.endOffset));
      await this.startReaderSpeech(book, chapterIndex, rawOffset, paragraphStart);
    } catch (_error) {
      if (!this.leaving && ticket === this.speechSelectionSerial) this.showToast($r('app.string.tts_engine_error'));
    }
  }

  private beginContinuousSpeechTurn(): void {
    this.detachSpeechBrowsing();
    if (!this.speechScrollPending) {
      this.speechScrollChapter = this.currentResourceIndex;
      this.speechScrollOffset = this.currentOnlineTextCharOffset();
    }
    this.speechScrollPending = true;
    this.hideReaderBar();
  }

  private saveProgress(): void {
    if (this.originalProgressTimer >= 0) clearTimeout(this.originalProgressTimer);
    this.originalProgressTimer = -1;
    this.originalProgressSavedAt = Date.now();
    this.readingTime.checkpoint(this.book, this.readerVisible && this.readingForeground && !this.leaving &&
      !this.loading && !this.onlineTextLoading && !this.speechState.playing);
    if (!this.context || !this.currentPosition) return;
    const position = this.persistedPosition();
    if (!position) return;
    if (this.book && !this.loading && !this.speechState.playing && !this.speechState.loading) {
      const location = SessionLocation.text(this.book, position);
      location.total = this.textDocuments.get(this.currentResourceIndex)?.rawLength ?? this.onlineTextContent.length;
      ReadingSessionService.checkpoint('reading', location,
        this.readerVisible && this.readingForeground && !this.leaving, this.sessionOpenedAt);
      this.sessionOpenedAt = 0;
    }
    const context = this.context;
    const book = this.book;
    TextReadingProgressService.save(context, position).then((): void => {
      if (book) ReaderWidgetService.update(context, book, position);
    }).catch((_e: Error): void => {});
  }

  private async restoreReadingSettings(): Promise<void> {
    const currentContext = this.context;
    if (currentContext === null) return;
    try {
      const settings = await TextReadingSettingsService.get(currentContext);
      this.smartKeySupported = await ReaderSmartKeyService.detectSupport();
      if (settings.themeId === ReaderThemeId.Custom && settings.customThemeIndex > 0) {
        settings.applyCustomThemeAccess(await MembershipService.instance.hasCurrentEntitlement());
      }
      this.autoPageSeconds = await PreferenceService.getAutoPageSeconds(false);
      this.autoScrollSpeed = await PreferenceService.getAutoScrollSpeed(false);
      this.followSystemTheme = settings.followSystemTheme;
      this.bodyColor = settings.bodyColor;
      this.headerStyle = settings.headerStyle;
      this.footerStyle = settings.footerStyle;
      this.headingLayout = settings.headingLayout;
      this.marginLeft = settings.marginLeft;
      this.marginRight = settings.marginRight;
      this.marginTop = settings.marginTop;
      this.marginBottom = settings.marginBottom;
      this.textAlignment = settings.textAlignment;
      this.fontWeight = settings.fontWeight;
      this.fontColor = settings.fontColor;
      this.fontPath = settings.fontPath;
      this.fontName = settings.fontName;
      this.importedFonts = await ReaderFontService.listEnabled(currentContext, this.fontPath, this.fontName);
      if (this.fontPath && !this.importedFonts.some((font: ReaderImportedFont): boolean => font.path === this.fontPath)) {
        this.fontPath = ''; this.fontName = '';
      }
      this.screenOnMinutes = settings.screenOnMinutes;
      this.screenOn.configure(this.screenOnMinutes);
      this.fontFamily = '';
      if (this.fontPath.length > 0) {
        try { this.fontFamily = ReaderFontService.register(currentContext, this.fontPath); }
        catch (_e) { this.fontPath = ''; this.fontName = ''; this.fontFamily = ''; }
      }
      this.fontSize = settings.fontSize;
      this.lineHeight = settings.lineHeight;
      this.letterSpacing = settings.letterSpacing;
      this.dialogueHighlight = settings.dialogueHighlight;
      this.dialogueHighlightColor = settings.dialogueHighlightColor;
      this.dialogueQuotePairs = settings.dialogueQuotePairs;
      this.speechMark = settings.speechMark;
      this.speechMarkColor = settings.speechMarkColor;
      this.paragraphSpacing = settings.paragraphSpacing;
      this.chapterHeadingVisible = settings.chapterHeadingVisible;
      this.chapterHeadingSize = settings.chapterHeadingSize;
      this.chapterHeadingStyle = settings.chapterHeadingStyle;
      this.themeId = settings.themeId;
      this.customBackground = settings.customBackground;
      this.customThemes = settings.customThemes;
      this.customThemeIndex = settings.customThemeIndex;
      this.imageBackground = settings.imageBackground;
      this.imageFontColor = settings.imageFontColor;
      this.backgroundPattern = settings.pattern;
      this.bgImagePath = settings.backgroundImage;
      this.backgroundImageMode = settings.backgroundImageMode;
      if (this.bgImagePath.length > 0) {
        let imageAvailable: boolean = false;
        try { imageAvailable = await fileIo.access(this.bgImagePath); } catch (_e) { /* 缺图保留主题配色。 */ }
        if (!imageAvailable) {
          this.bgImagePath = '';
          this.backgroundPattern = ReaderPattern.None;
        }
      }
      this.overlayAlpha = settings.overlayAlpha;
      this.tapLeftPercent = settings.tapLeftPercent;
      this.tapRightPercent = settings.tapRightPercent;
      this.tapTopPercent = settings.tapTopPercent;
      this.tapBottomPercent = settings.tapBottomPercent;
      this.showChapterBar = settings.showChapterBar;
      this.showBrightnessBar = settings.showBrightnessBar;
      this.showParagraphComments = settings.showParagraphComments;
      this.readingBrightness = settings.brightness;
      this.brightnessControl.configure(this.readingBrightness);
      this.showHeader = settings.showHeader;
      this.cornerLayout = settings.cornerLayout;
      this.showFooter = settings.showFooter;
      this.showPageRules = settings.showPageRules;
      this.showChapterTitle = settings.showChapterTitle;
      this.showPageNumber = settings.showPageNumber;
      this.showChapterNumber = settings.showChapterNumber;
      this.showBookName = settings.showBookName;
      this.tapRegions = settings.tapRegions;
      this.volumeKeyPageTurn = settings.volumeKeyPageTurn;
      this.smartKeyPageTurn = settings.smartKeyPageTurn;
      this.pageTurnMode = settings.pageTurnMode;
      this.pageTurnHaptic = settings.pageTurnHaptic;
      this.speechFollowPage = settings.speechFollowPage;
      this.showReadingStatus = settings.showReadingStatus;
      this.alwaysShowStatusBar = settings.alwaysShowStatusBar;
      this.syncReaderStatusBar();
      this.updateMarginTopMax();
      this.refreshPalette();
    } catch (e) {
      hilog.warn(READER_LOG_DOMAIN, READER_LOG_TAG, 'restore settings failed: %{public}s',
        e instanceof Error ? e.message : String(e));
      this.applyDefaultReadingSettings();
    }
  }

  /** 读盘失败或用户点「恢复默认」时回到出厂配置 */
  private applyDefaultReadingSettings(): void {
    this.speechFollowPage = true;
    this.speechBrowsing = false;
    this.followSystemTheme = true;
    this.bodyColor = '';
    this.headerStyle = new ReaderRegionStyle();
    this.footerStyle = new ReaderRegionStyle();
    this.headingLayout = new ReaderRegionStyle();
    this.marginLeft = 16;
    this.marginRight = 16;
    this.marginTop = 12;
    this.marginBottom = 12;
    this.textAlignment = 'justify';
    this.previewFontSize = 0; this.previewLineHeight = 0; this.previewParagraphSpacing = -1; this.previewFontWeight = 0; this.previewChapterHeadingSize = 0;
    this.fontWeight = 400;
    this.fontColor = '';
    this.fontFamily = '';
    this.fontPath = '';
    this.fontName = '';
    this.screenOnMinutes = 0;
    this.screenOn.configure(0);
    this.fontSize = TextReadingSettings.FONT_SIZE_DEFAULT;
    this.lineHeight = TextReadingSettings.LINE_HEIGHT_DEFAULT;
    this.letterSpacing = 0;
    this.dialogueHighlight = false;
    this.dialogueHighlightColor = '';
    this.dialogueQuotePairs = ReaderDialogueRules.DEFAULT;
    this.speechMark = 'color';
    this.speechMarkColor = '';
    this.paragraphSpacing = TextReadingSettings.PARAGRAPH_SPACING_DEFAULT;
    this.chapterHeadingVisible = true;
    this.chapterHeadingSize = 26;
    this.chapterHeadingStyle = 'plain';
    this.themeId = TextReadingSettings.THEME_DEFAULT;
    this.customBackground = TextReadingSettings.CUSTOM_BACKGROUND_DEFAULT;
    this.customThemes = ReaderCustomTheme.defaults();
    this.customThemeIndex = 0;
    this.imageBackground = TextReadingSettings.CUSTOM_BACKGROUND_DEFAULT;
    this.imageFontColor = '';
    this.backgroundPattern = ReaderPattern.None;
    this.bgImagePath = '';
    this.backgroundImageMode = ReaderImageMode.Cover;
    this.overlayAlpha = TextReadingSettings.OVERLAY_DEFAULT;
    this.tapLeftPercent = 33;
    this.tapRightPercent = 33;
    this.tapTopPercent = 33;
    this.tapBottomPercent = 33;
    this.showChapterBar = true;
    this.showBrightnessBar = true;
    this.showParagraphComments = true;
    this.readingBrightness = -1;
    this.brightnessControl.configure(-1);
    this.showHeader = true;
    this.cornerLayout = ReaderCornerLayout.DEFAULT;
    this.showFooter = true;
    this.showPageRules = true;
    this.showChapterTitle = true;
    this.showPageNumber = true;
    this.showChapterNumber = true;
    this.showBookName = true;
    this.tapRegions = ReaderTapPolicy.DEFAULT;
    this.volumeKeyPageTurn = false;
    this.smartKeyPageTurn = false;
    this.pageTurnMode = TextReadingSettings.PAGE_TURN_MODE_DEFAULT;
    this.pageTurnHaptic = 'none';
    this.showReadingStatus = TextReadingSettings.SHOW_READING_STATUS_DEFAULT;
    this.alwaysShowStatusBar = TextReadingSettings.ALWAYS_SHOW_STATUS_BAR_DEFAULT;
    this.syncReaderStatusBar();
    this.refreshPalette();
  }

  /** themeId / customBackground 变了就重算配色，并同步状态栏字色 */
  private refreshPalette(): void {
    // WindowUtils 由 EntryAbility.onConfigurationUpdate / 设置页同步，应用「跟随系统」时正确反映系统深浅色。
    const systemDark = WindowUtils.isDarkMode();
    this.systemNightOverride = this.followSystemTheme && systemDark;
    // 系统夜间只覆盖显示，不改写用户保存的图片、蒙层和白天主题。
    this.effectiveThemeId = resolveEffectiveThemeId(this.themeId, this.followSystemTheme, systemDark);
    const palette = resolvePalette(this.effectiveThemeId, this.customBackground, this.fontColor,
      this.imageBackground, this.imageFontColor);
    if (this.bodyColor) palette.primary = this.bodyColor;
    palette.accent = resolveReaderAccent(this.getUIContext().getHostContext(), this.themeAccent);
    this.palette = palette;
    // 深色底配白字状态栏，浅色底配黑字
    this.syncReaderStatusBarColor();
  }

  private syncReaderStatusBarColor(): void {
    const dark = this.epubOriginalEnabled ? hexLuminance(this.epubOriginalPaper) <= 0.55 : this.palette.isDark;
    WindowUtils.setReaderStatusBarLight(dark).catch((_e: Error): void => {});
  }

  private createReadingSettings(): TextReadingSettings {
    const settings = TextReadingSettings.ofAll(this.fontSize, this.lineHeight, this.themeId,
      this.customBackground, this.backgroundPattern, this.bgImagePath, this.overlayAlpha, this.pageTurnMode, this.showReadingStatus);
    settings.speechFollowPage = this.speechFollowPage;
    settings.letterSpacing = this.letterSpacing;
    settings.dialogueHighlight = this.dialogueHighlight;
    settings.dialogueHighlightColor = this.dialogueHighlightColor;
    settings.dialogueQuotePairs = this.dialogueQuotePairs;
    settings.speechMark = this.speechMark;
    settings.speechMarkColor = this.speechMarkColor;
    settings.paragraphSpacing = this.paragraphSpacing;
    settings.chapterHeadingVisible = this.chapterHeadingVisible;
    settings.chapterHeadingSize = this.chapterHeadingSize;
    settings.chapterHeadingStyle = this.chapterHeadingStyle;
    settings.textAlignment = this.textAlignment;
    settings.fontWeight = this.fontWeight;
    settings.fontColor = this.fontColor;
    settings.customThemes = this.customThemes;
    settings.customThemeIndex = this.customThemeIndex;
    settings.imageBackground = this.imageBackground;
    settings.imageFontColor = this.imageFontColor;
    settings.backgroundImageMode = this.backgroundImageMode;
    settings.fontPath = this.fontPath;
    settings.fontName = this.fontName;
    settings.screenOnMinutes = this.screenOnMinutes;
    settings.followSystemTheme = this.followSystemTheme;
    settings.alwaysShowStatusBar = this.alwaysShowStatusBar;
    settings.volumeKeyPageTurn = this.volumeKeyPageTurn;
    settings.smartKeyPageTurn = this.smartKeyPageTurn;
    settings.pageTurnHaptic = this.pageTurnHaptic;
    settings.tapRegions = this.tapRegions;
    settings.tapLeftPercent = this.tapLeftPercent;
    settings.tapRightPercent = this.tapRightPercent;
    settings.tapTopPercent = this.tapTopPercent;
    settings.tapBottomPercent = this.tapBottomPercent;
    settings.showChapterBar = this.showChapterBar;
    settings.showBrightnessBar = this.showBrightnessBar;
    settings.showParagraphComments = this.showParagraphComments;
    settings.brightness = this.readingBrightness;
    settings.showHeader = this.showHeader;
    settings.cornerLayout = this.cornerLayout;
    settings.showFooter = this.showFooter;
    settings.showPageRules = this.showPageRules;
    settings.showChapterTitle = this.showChapterTitle;
    settings.showPageNumber = this.showPageNumber;
    settings.showChapterNumber = this.showChapterNumber;
    settings.showBookName = this.showBookName;

    settings.bodyColor = this.bodyColor;
    settings.headerStyle = this.headerStyle;
    settings.footerStyle = this.footerStyle;
    settings.headingLayout = this.headingLayout;
    settings.marginLeft = this.marginLeft;
    settings.marginRight = this.marginRight;
    settings.marginTop = this.marginTop;
    settings.marginBottom = this.marginBottom;
    return settings;
  }

  private saveReadingSettings(): void {
    const currentContext = this.context;
    if (currentContext === null) return;
    TextReadingSettingsService.save(currentContext, this.createReadingSettings()).catch((e: Error): void => {
      hilog.warn(READER_LOG_DOMAIN, READER_LOG_TAG, 'save settings failed: %{public}s', e.message);
    });
  }

  private applyReadingSettings(reflow: boolean = true): void {
    if (reflow && this.isOnlineTextBook()) this.repaginateOnlineText();
  }

  private applyAppTypography(): void {
    if (this.epubOriginalEnabled) {
      // 原版预设始终可恢复；用户调整正文排版时切到已有的应用阅读设置。
      this.selectEpubOriginal(false).then((changed: boolean): void => {
        if (changed) { this.applyReadingSettings(); this.saveReadingSettings(); }
      });
    } else this.applyReadingSettings();
  }

  private handleMarginChange(edge: string, value: number, commit: boolean): void {
    const margin = TextReadingSettings.normalizeMargin(value, 16,
      edge === 'top' ? this.marginTopMax : TextReadingSettings.MARGIN_UI_MAX);
    if (this.useReaderColumns() && (edge === 'left' || edge === 'right')) {
      this.marginLeft = margin;
      this.marginRight = margin;
    } else {
      if (edge === 'left') this.marginLeft = margin;
      if (edge === 'right') this.marginRight = margin;
    }
    if (edge === 'top') this.marginTop = margin;
    if (edge === 'bottom') this.marginBottom = margin;
    this.applyAppTypography();
    if (commit) this.saveReadingSettings();
  }

  /** 拖动仅更新面板预览；松手一次性提交正文排版，避免每个 Slider 事件阻塞 UI。 */
  private handleFontSizeChange(value: number, commit: boolean): void {
    this.previewFontSize = TextReadingSettings.normalizeFontSize(value);
    if (!commit) return;
    this.fontSize = this.previewFontSize;
    this.previewFontSize = 0;
    this.cancelReaderSettingsRefresh();
    this.applyAppTypography();
    this.saveReadingSettings();
  }

  private handleParagraphSpacingChange(value: number, commit: boolean): void {
    this.previewParagraphSpacing = TextReadingSettings.normalizeParagraphSpacing(value);
    if (!commit) return;
    this.paragraphSpacing = this.previewParagraphSpacing;
    this.previewParagraphSpacing = -1;
    this.cancelReaderSettingsRefresh();
    this.applyAppTypography();
    this.saveReadingSettings();
  }

  private handleLineHeightChange(value: number, commit: boolean): void {
    this.previewLineHeight = TextReadingSettings.normalizeLineHeight(value);
    if (!commit) return;
    this.lineHeight = this.previewLineHeight;
    this.previewLineHeight = 0;
    this.cancelReaderSettingsRefresh();
    this.applyAppTypography();
    this.saveReadingSettings();
  }

  private disableSystemTheme(): void {
    if (!this.followSystemTheme) return;
    this.followSystemTheme = false;
    this.showToast($r('app.string.reader_follow_system_disabled'));
  }

  private applyCustomTheme(slot: number): void {
    this.customThemeIndex = ReaderCustomTheme.normalizeSlot(slot);
    const theme = this.customThemes[this.customThemeIndex];
    this.customBackground = theme.background;
    this.fontColor = theme.fontColor;
    this.bgImagePath = theme.backgroundImage;
    this.backgroundImageMode = theme.imageMode;
    this.overlayAlpha = theme.overlayAlpha;
    this.themeId = ReaderThemeId.Custom;
    this.backgroundPattern = this.bgImagePath.length > 0 ? ReaderPattern.Image : ReaderPattern.None;
  }

  @Monitor('membership.confirmedInactive', 'membership.revalidating', 'membership.expiresAt', 'membership.developerAccess')
  private onThemeMembershipChange(): void {
    if (this.loading || this.membership.revalidating || this.membership.hasAccess ||
      this.themeId !== ReaderThemeId.Custom || this.customThemeIndex === 0) return;
    this.applyCustomTheme(0);
    this.refreshPalette();
    this.applyReadingSettings(false);
  }

  private async canUseCustomTheme(slot: number): Promise<boolean> {
    if (ReaderCustomTheme.canUse(slot, false)) return true;
    const allowed = ReaderCustomTheme.canUse(slot, await MembershipService.instance.hasCurrentEntitlement());
    if (!allowed && !this.leaving) this.showToast($r('app.string.reader_custom_theme_membership_required'));
    return allowed;
  }

  private async handleCustomThemeSelect(slot: number): Promise<void> {
    if (!await this.canUseCustomTheme(slot) || this.leaving) return;
    this.applyCustomTheme(slot);
    this.handleThemeChange(ReaderThemeId.Custom);
  }

  private async handleCustomThemeSave(draft: ReaderCustomTheme): Promise<boolean> {
    const currentContext = this.context;
    if (currentContext === null || !await this.canUseCustomTheme(draft.slot) || this.leaving) return false;
    const theme = ReaderCustomTheme.copy(draft);
    const previous = this.customThemes[theme.slot].backgroundImage;
    const settings = this.createReadingSettings();
    settings.customThemes = this.customThemes.map((current: ReaderCustomTheme): ReaderCustomTheme =>
      current.slot === theme.slot ? theme : current);
    settings.applyCustomTheme(theme.slot);
    settings.followSystemTheme = false;
    try {
      await TextReadingSettingsService.save(currentContext, settings);
    } catch (_e) {
      // 回滚 Preferences 内存值，失败时编辑草稿和当前主题仍然保留。
      await TextReadingSettingsService.save(currentContext, this.createReadingSettings()).catch((_error: Error): void => {});
      if (!this.leaving) this.showToast($r('app.string.reader_theme_save_failed'));
      return false;
    }
    this.customThemes = settings.customThemes;
    if (!this.leaving) {
      if (this.epubOriginalTheme !== null && !await this.selectEpubOriginal(false)) return false;
      this.disableSystemTheme();
      this.applyCustomTheme(ReaderCustomTheme.canUse(theme.slot, this.membership.hasAccess) ? theme.slot : 0);
      this.refreshPalette();
      this.applyReadingSettings(false);
    }
    if (previous && previous !== theme.backgroundImage &&
      !this.customThemes.some((current: ReaderCustomTheme): boolean => current.backgroundImage === previous)) {
      await ReaderBackgroundImageService.remove(currentContext, previous);
    }
    return true;
  }

  private async handleThemeChange(themeId: string): Promise<void> {
    const keepOriginal = this.epubOriginalEnabled && (themeId === ReaderThemeId.Night || themeId === ReaderThemeId.Black);
    if (!keepOriginal && this.epubOriginalTheme !== null && !await this.selectEpubOriginal(false)) return;
    this.disableSystemTheme();
    this.themeId = TextReadingSettings.normalizeThemeId(themeId);
    this.backgroundPattern = this.themeId === ReaderThemeId.Custom && this.bgImagePath.length > 0 ?
      ReaderPattern.Image : ReaderPattern.None;
    this.refreshPalette();
    this.applyReadingSettings(false);
    this.saveReadingSettings();
  }

  private handlePageTurnModeChange(mode: string): void {
    if (this.epubOriginalEnabled) {
      this.epubOriginalCommands.capture().then((): void => {
        if (this.leaving) return;
        this.pageTurnMode = TextReadingSettings.normalizePageTurnMode(mode);
        this.loadOnlineTextChapter(this.currentResourceIndex, this.currentRawCharOffset(), 0, false, false);
        this.saveReadingSettings();
      });
      return;
    }
    this.completeOnlineTextTurn(this.onlineTextTurnConfirmed);
    const offset = this.currentOnlineTextCharOffset();
    this.pageTurnMode = TextReadingSettings.normalizePageTurnMode(mode);
    this.onlineTextPageIndex = OnlineTextPaginator.pageIndexForOffset(this.onlineTextPages, offset);
    this.updateOnlineTextPosition(true, offset);
    this.saveReadingSettings();
  }

  private handleResetDefaults(): void {
    this.applyDefaultReadingSettings();
    this.applyAppTypography();
    this.saveReadingSettings();
  }

  /**
   * 相册选图 → 复制进沙箱 files/reader_bg。
   * 相册 uri 是临时授权，重启后失效，所以必须落本地副本再引用。
   */
  private selectReaderFont(font: ReaderImportedFont): void {
    if (this.context === null || !font.enabled) return;
    try {
      const family = font.path.length > 0 ? ReaderFontService.register(this.context, font.path) : '';
      this.fontPath = font.path; this.fontName = font.name; this.fontFamily = family;
      this.applyAppTypography(); this.saveReadingSettings();
    } catch (_e) { this.showToast($r('app.string.reader_font_unavailable')); }
  }

  private async deleteReaderFont(font: ReaderImportedFont): Promise<void> {
    if (this.context === null || this.pickingFont) return;
    this.pickingFont = true;
    try {
      this.importedFonts = (await ReaderFontService.remove(this.context, font.path))
        .filter((item: ReaderImportedFont): boolean => item.enabled);
      if (this.fontPath === font.path) this.selectReaderFont(new ReaderImportedFont());
    } catch (_e) { this.showToast($r('app.string.reader_font_delete_failed')); }
    finally { this.pickingFont = false; }
  }

  private async refreshReaderFonts(): Promise<void> {
    const context = this.context;
    if (context === null || this.leaving) return;
    try {
      const fonts = await ReaderFontService.listEnabled(context, this.fontPath, this.fontName);
      if (this.leaving) return;
      this.importedFonts = fonts;
      if (this.fontPath && !fonts.some((font: ReaderImportedFont): boolean => font.path === this.fontPath)) {
        this.selectReaderFont(new ReaderImportedFont());
      }
    } catch (_error) { this.showToast($r('app.string.reader_font_unavailable')); }
  }

  private async pickReaderFont(): Promise<void> {
    if (this.context === null || this.pickingFont) return;
    this.pickingFont = true;
    try {
      const result = await ReaderFontService.pick(this.context);
      if (this.leaving) return;
      this.importedFonts = await ReaderFontService.listEnabled(this.context);
      if (result.fonts.length > 0) this.selectReaderFont(result.fonts[result.fonts.length - 1]);
      if (result.failures.length > 0) this.showToast($r('app.string.reader_font_partial', result.fonts.length, result.failures.length));
    } catch (_e) {
      this.showToast($r('app.string.reader_import_font_failed'));
    } finally { this.pickingFont = false; }
  }

  private async pickBackgroundImage(): Promise<string> {
    const currentContext = this.context;
    if (currentContext === null || this.pickingBackgroundImage) return '';
    this.pickingBackgroundImage = true;
    try {
      const path = await ReaderBackgroundImageService.pick(currentContext);
      if (this.leaving) {
        await ReaderBackgroundImageService.remove(currentContext, path);
        return '';
      }
      return path;
    } catch (_e) {
      this.showToast($r('app.string.reader_image_apply_failed'));
      return '';
    } finally { this.pickingBackgroundImage = false; }
  }

  private discardBackgroundImage(path: string): void {
    if (this.context !== null && !this.customThemes.some((theme: ReaderCustomTheme): boolean => theme.backgroundImage === path)) {
      ReaderBackgroundImageService.remove(this.context, path);
    }
  }

  private failReader(message: string): void {

    this.onlineTextLoading = false;
    this.jumpingResourceIndex = -1;
    this.readerError = message || AppLocale.text($r('app.string.localized_reader_page_005'));
    this.loading = false;
  }

  private chapterTitle(index: number): string {
    if (!this.book) return '';
    const chapter = this.book.chapters[index];
    return chapter ? chapter.title : '';
  }

  private chapterIndexByTitle(book: Book, title: string): number {
    if (!title) return -1;
    for (let i = 0; i < book.chapters.length; i++) {
      if (book.chapters[i].title === title) return i;
    }
    return -1;
  }

  private clampResourceIndex(index: number, count: number): number {
    if (count <= 0) return 0;
    return Math.max(0, Math.min(index, count - 1));
  }

  private chapterResourceIndex(chapter: Chapter): number {
    const currentBook = this.book;
    if (currentBook === null) return -1;
    return DataService.resolveChapterIndex(currentBook, chapter.id, chapter.title);
  }

  private chapterStableKey(chapter: Chapter): string {
    if (chapter.id.length > 0) return chapter.id;
    const originSourceValue = chapter.originSourceValue;
    if (originSourceValue !== undefined && originSourceValue.length > 0) return originSourceValue;
    if (chapter.source.value.length > 0) return chapter.source.value;
    return chapter.title;
  }

  private isCurrentChapter(chapter: Chapter): boolean {
    return this.chapterResourceIndex(chapter) === this.currentResourceIndex;
  }

  private async selectChapter(chapter: Chapter): Promise<void> {
    const resourceIndex = this.chapterResourceIndex(chapter);
    if (resourceIndex < 0) return;
    await this.jumpToResourceIndex(resourceIndex);
  }

  /** 两种排版共用章节身份及字符位置。 */
  private async jumpToResourceIndex(resourceIndex: number, keepReaderBar: boolean = false,
    charOffset: number = 0, pageOffset: number = 0): Promise<boolean> {
    if (this.jumpingResourceIndex >= 0) return false;
    const currentBook = this.book;
    if (currentBook === null) return false;
    if (resourceIndex < 0 || resourceIndex >= currentBook.chapters.length) return false;
    this.showChapterSheet = false;
    if (!keepReaderBar) this.hideReaderBar();
    if (this.isOnlineTextBook()) {
      this.detachSpeechBrowsing();
      const loaded = await this.loadOnlineTextChapter(resourceIndex, charOffset, pageOffset, false, false);
      if (loaded) this.followReadingWithSpeech();
      return loaded;
    }
    return false;
  }

  /** 详情页选中章节返回阅读页时触发；未指定章节时保持原进度。 */
  private onJumpChapterEvent(e: emitter.EventData): void {
    const data = e.data as ReaderJumpChapterEvent | undefined;
    if (data === undefined || data === null) return;
    if (this.leaving || data.bookId !== this.bookId) return;
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    this.showSpeechSheet = false;
    if (data.resourceIndex >= 0) {
      if (data.charOffset >= 0 && this.isOnlineTextBook()) {
        this.loadOnlineTextChapter(data.resourceIndex, data.charOffset, 0, false, false);
      } else {
        this.jumpToResourceIndex(data.resourceIndex);
      }
    }
  }

  private async prepareOnlineTextTurn(forward: boolean, beforeImagePreview?: () => Promise<void>): Promise<boolean> {
    if (this.onlineTextLoading || this.leaving) return false;
    const currentBook = this.book;
    if (currentBook === null) return false;
    // 只收起覆盖正文的工具栏，正文视口和系统栏始终保持不变。
    this.hideReaderBar();
    const displayIndex = PreferenceService.chapterDisplayIndex(currentBook, this.currentResourceIndex);
    const target: OnlineTextNavigationTarget = forward ? OnlineTextPageNavigator.next(
      displayIndex, this.onlineTextPageIndex,
      this.onlineTextPages.length, currentBook.chapters.length) :
      OnlineTextPageNavigator.previous(displayIndex, this.onlineTextPageIndex);
    target.chapterIndex = PreferenceService.chapterDisplayIndex(currentBook, target.chapterIndex);
    if (!target.moved) {
      if (forward) this.stopAutoPage();
      this.showToast(forward ? $r('app.string.reader_last_page') : $r('app.string.reader_first_page'));
      return false;
    }
    const ticket = ++this.onlineTextTurnSerial;
    const preview = new ReaderOnlineTextTurnPreview();
    preview.chapterIndex = target.chapterIndex;
    preview.content = this.onlineTextContent;
    preview.pages = this.onlineTextPages;
    try {
      if (target.chapterIndex !== this.currentResourceIndex) {
        this.onlineTextTurnLoading = true;
        this.onlineTextLoading = true;
        this.jumpingResourceIndex = target.chapterIndex;
        preview.content = await this.getOnlineTextChapterContent(currentBook, target.chapterIndex);
        if (this.leaving || ticket !== this.onlineTextTurnSerial) return false;
        preview.pages = this.paginateOnlineTextContent(preview.content, target.chapterIndex);
      }
      if (this.leaving || ticket !== this.onlineTextTurnSerial) return false;
      preview.pageIndex = target.openLastPage ? Math.max(0, preview.pages.length - 1) : target.pageIndex;
      const page = preview.pages[preview.pageIndex];
      if (beforeImagePreview && (this.pageHasImage(page) || this.epubStyle(preview.chapterIndex, page.startOffset).image)) {
        await beforeImagePreview();
        if (this.leaving || ticket !== this.onlineTextTurnSerial) return false;
      }
      const imagesReady = this.waitForTextPageImages(page, `${preview.chapterIndex}:${preview.pageIndex}`);
      this.onlineTextTurnPreview = preview;
      // 本地 PDF/插图的解码完成后才允许截图；在线纯文字无图片时立即继续。
      return await imagesReady && !this.leaving && ticket === this.onlineTextTurnSerial;
    } catch (e) {
      if (!this.leaving && ticket === this.onlineTextTurnSerial) {
        this.stopAutoPage();
        this.showToast(e instanceof Error ? e.message : String(e));
      }
      return false;
    } finally {
      if (ticket === this.onlineTextTurnSerial) {
        this.onlineTextTurnLoading = false;
        this.onlineTextLoading = false;
        this.jumpingResourceIndex = -1;
      }
    }
  }

  private completeOnlineTextTurn(commit: boolean): void {
    for (const resolve of this.textImageWaiters.values()) resolve(false);
    this.textImageWaiters.clear();
    const preview = this.onlineTextTurnPreview;
    this.onlineTextTurnConfirmed = false;
    this.onlineTextTurnSerial++;
    this.onlineTextTurnPreview = null;
    if (this.onlineTextTurnLoading) {
      this.onlineTextTurnLoading = false;
      this.onlineTextLoading = false;
      this.jumpingResourceIndex = -1;
    }
    if (commit && preview !== null && !this.leaving) {
      this.onlineTextContent = preview.content;
      this.onlineTextPages = preview.pages;
      this.onlineTextPageIndex = preview.pageIndex;
      this.currentResourceIndex = preview.chapterIndex;
      this.currentChapterTitle = this.chapterTitle(preview.chapterIndex);
      this.updateOnlineTextPosition(true);
      this.autoPage.restart();
      this.followReadingWithSpeech();
      this.prefetchAdjacentOnlineTextChapters(preview.chapterIndex);
    }
  }

  private playPageTurnHaptic(): void {
    if (!this.readerVisible || !this.readingForeground || this.leaving || this.autoPageRunning) return;
    ReaderHapticService.play(this.pageTurnHaptic);
  }

  private playOnlineTextTurnHaptic(forward: boolean): void {
    const currentBook = this.book;
    if (currentBook === null || this.onlineTextLoading || this.leaving || this.selectingText) return;
    const displayIndex = PreferenceService.chapterDisplayIndex(currentBook, this.currentResourceIndex);
    const target: OnlineTextNavigationTarget = forward ? OnlineTextPageNavigator.next(
      displayIndex, this.onlineTextPageIndex, this.onlineTextPages.length, currentBook.chapters.length) :
      OnlineTextPageNavigator.previous(displayIndex, this.onlineTextPageIndex);
    if (target.moved) this.playPageTurnHaptic();
  }

  private currentOnlineTextPageLayout(): OnlineTextPage {
    const preview = this.onlineTextTurnPreview;
    return (preview !== null ? preview.pages[preview.pageIndex] :
      this.onlineTextPages[this.onlineTextPageIndex]) ?? new OnlineTextPage();
  }

  private epubStyles: Map<number, EpubStyleRun[]> = new Map();
  @Local epubOriginalTheme: EpubOriginalTheme | null = null;
  @Local epubOriginalEnabled: boolean = false;
  @Local epubOriginalSwitching: boolean = false;
  @Local epubOriginalRequest: EpubOriginalRequest = new EpubOriginalRequest();
  @Local epubOriginalPreviewChapter: number = -1;
  @Local epubOriginalPage: number = 0;
  @Local epubOriginalPageCount: number = 1;
  @Local epubOriginalPaper: string = '#FFFFFF';
  @Local epubOriginalInk: string = '#303030';
  private epubOriginalCommands: EpubOriginalController = new EpubOriginalController();

  private async selectEpubOriginal(enabled: boolean): Promise<boolean> {
    const theme = this.epubOriginalTheme;
    const context = this.context;
    if (!theme || !context || this.epubOriginalSwitching || this.onlineTextLoading) return false;
    if (this.epubOriginalEnabled === enabled && theme.enabled === enabled) return true;
    this.epubOriginalSwitching = true;
    try {
      if (this.epubOriginalEnabled === enabled) {
        await EpubOriginalStore.select(context.filesDir, theme, enabled);
        return !this.leaving;
      }
      if (this.epubOriginalEnabled) await this.epubOriginalCommands.capture();
      if (this.leaving) return false;
      const offset = this.currentRawCharOffset();
      // 先准备当前章节，避免原版组件挂载时读到上一次的请求。
      const request = new EpubOriginalRequest();
      if (enabled) {
        const book = this.book;
        if (!book) return false;
        request.root = EpubOriginalStore.root(context.filesDir, book.id);
        request.chapter = this.currentResourceIndex;
        request.text = await this.getRawOnlineTextChapterContent(book, request.chapter);
        request.offset = Math.max(0, Math.min(offset, request.text.length));
        await EpubOriginalStore.parts(request.root, request.chapter);
      }
      if (this.leaving) return false;
      await EpubOriginalStore.select(context.filesDir, theme, enabled);
      if (this.leaving) return false;
      this.completeOnlineTextTurn(false);
      this.stopAutoPage();
      this.speechScrollPending = false;
      if (enabled) {
        this.epubOriginalRequest = request;
        this.onlineTextContent = request.text;
        this.currentPosition = TextReadingPosition.atChar(theme.bookId, request.chapter, '',
          request.offset, 0, this.currentChapterTitle);
      }
      this.epubOriginalEnabled = enabled;
      this.refreshPalette();
      this.textDocuments.clear();
      this.textRulesGeneration++;
      const loaded = enabled || await this.loadOnlineTextChapter(this.currentResourceIndex, offset, 0, false, false);
      this.updateSpeechPageEnds();
      return loaded;
    } catch (_error) {
      this.showToast($r('app.string.reader_theme_save_failed'));
      return false;
    } finally { this.epubOriginalSwitching = false; }
  }

  private async originalReaderFailed(): Promise<void> {
    if (!this.epubOriginalEnabled || this.leaving) return;
    const offset = this.currentRawCharOffset();
    this.epubOriginalEnabled = false;
    this.speechScrollPending = false;
    this.refreshPalette();
    this.showToast($r('app.string.reader_epub_original_failed'));
    await this.loadOnlineTextChapter(this.currentResourceIndex, offset, 0, false, false);
  }

  private updateOriginalPosition(chapter: number, offset: number, page: number, count: number): void {
    if (!this.epubOriginalEnabled || this.leaving || !this.book || chapter !== this.currentResourceIndex) return;
    if (!this.speechScrollPending && this.currentRawCharOffset() === offset &&
      this.epubOriginalPage === page && this.epubOriginalPageCount === count) return;
    this.epubOriginalPage = page; this.epubOriginalPageCount = count;
    this.currentPosition = TextReadingPosition.atChar(this.book.id, chapter, '', offset, 0, this.currentChapterTitle);
    if (this.pageTurnMode !== PageTurnMode.Vertical) this.saveProgress();
    else {
      // Keep the displayed position current, but merge progress/history/widget writes.
      // All existing leave/background save points flush this pending position immediately.
      if (this.originalProgressTimer >= 0) clearTimeout(this.originalProgressTimer);
      this.originalProgressTimer = setTimeout((): void => {
        this.originalProgressTimer = -1;
        this.saveProgress();
      }, Math.min(500, Math.max(0, 5000 - (Date.now() - this.originalProgressSavedAt))));
    }
    if (this.speechScrollPending) {
      this.speechScrollPending = false;
      if (chapter !== this.speechScrollChapter || offset !== this.speechScrollOffset) this.followReadingWithSpeech();
    }
  }

  private async originalChapterEdge(forward: boolean): Promise<void> {
    const book = this.book;
    if (!book || this.onlineTextLoading) return;
    const displayed = PreferenceService.chapterDisplayIndex(book, this.currentResourceIndex);
    const next = displayed + (forward ? 1 : -1);
    if (next < 0 || next >= book.chapters.length) {
      this.speechScrollPending = false;
      this.stopAutoPage();
      this.showToast(forward ? $r('app.string.reader_last_page') : $r('app.string.reader_first_page'));
      return;
    }
    this.detachSpeechBrowsing();
    const index = PreferenceService.chapterDisplayIndex(book, next);
    if (!await this.loadOnlineTextChapter(index, 0, 0, !forward, false)) this.speechScrollPending = false;
  }

  private async originalAdjacentRequest(forward: boolean, chapter: number,
    notify: boolean): Promise<EpubOriginalRequest | null> {
    const book = this.book;
    const context = this.context;
    if (!book || !context || this.leaving) return null;
    const next = PreferenceService.chapterDisplayIndex(book, chapter) + (forward ? 1 : -1);
    if (next < 0 || next >= book.chapters.length) {
      if (notify) {
        this.stopAutoPage();
        this.showToast(forward ? $r('app.string.reader_last_page') : $r('app.string.reader_first_page'));
      }
      return null;
    }
    const request = new EpubOriginalRequest();
    request.root = EpubOriginalStore.root(context.filesDir, book.id);
    request.chapter = PreferenceService.chapterDisplayIndex(book, next);
    request.text = await this.getRawOnlineTextChapterContent(book, request.chapter);
    request.end = !forward;
    return this.leaving ? null : request;
  }

  private commitOriginalChapter(request: EpubOriginalRequest): void {
    if (this.leaving) return;
    this.onlineTextContent = request.text;
    this.currentResourceIndex = request.chapter;
    this.currentChapterTitle = this.chapterTitle(request.chapter);
    this.epubOriginalRequest = request;
  }

  private async prepareOriginalTurn(forward: boolean): Promise<boolean> {
    this.beginContinuousSpeechTurn();
    return this.epubOriginalCommands.prepare(forward);
  }

  private async completeOriginalTurn(commit: boolean): Promise<void> {
    if (!commit) this.speechScrollPending = false;
    try {
      await this.epubOriginalCommands.complete(commit);
      if (commit) this.autoPage.restart();
    } finally { this.epubOriginalPreviewChapter = -1; }
  }

  private epubStyle(index: number, offset: number): EpubPageStyle {
    if (this.epubOriginalTheme !== null) return new EpubPageStyle();
    if (this.systemNightOverride || this.palette.isDark) return new EpubPageStyle();
    const rawOffset = this.textDocuments.get(index)?.toRaw(offset) ?? offset;
    return EpubStyleStore.at(this.epubStyles.get(index) ?? [], rawOffset);
  }

  private currentEpubStyle(): EpubPageStyle {
    return this.epubStyle(this.onlineTextChapterIndex(), this.pageTurnMode === PageTurnMode.Vertical ?
      this.currentOnlineTextCharOffset() : this.currentOnlineTextPageLayout().startOffset);
  }

  private currentOnlineTextColumn(column: number): OnlineTextPage {
    const page = this.currentOnlineTextPageLayout();
    return page.columns[column] ?? (column === 0 ? page : new OnlineTextPage());
  }

  private currentOnlineTextPageContent(): string {
    const preview = this.onlineTextTurnPreview;
    const page = preview !== null ? preview.pages[preview.pageIndex] :
      this.onlineTextPages[this.onlineTextPageIndex];
    return page !== undefined ? page.text : '';
  }

  private currentOnlineTextPageSource(): string {
    const page = this.onlineTextPages[this.onlineTextPageIndex];
    return page !== undefined ? this.onlineTextContent.substring(page.startOffset, page.endOffset) : '';
  }

  private onlineTextPageLabel(): string {
    if (this.epubOriginalEnabled) return `${this.epubOriginalPage + 1}/${this.epubOriginalPageCount}`;
    const preview = this.onlineTextTurnPreview;
    const total = Math.max(1, preview !== null ? preview.pages.length : this.onlineTextPages.length);
    const index = preview !== null ? preview.pageIndex : this.onlineTextPageIndex;
    return `${Math.min(index + 1, total)}/${total}`;
  }

  private onlineTextChapterIndex(): number {
    const preview = this.onlineTextTurnPreview;
    return preview !== null ? preview.chapterIndex : this.currentResourceIndex;
  }

  private onlineTextTurnRevision(): string {
    return `${JSON.stringify(this.headingLayout)}:${JSON.stringify(this.headerStyle)}:${JSON.stringify(this.footerStyle)}:${this.chapterHeadingVisible}:${this.chapterHeadingSize}:${this.chapterHeadingStyle}:` +
      `${this.currentResourceIndex}:${this.onlineTextPageIndex}:${this.fontSize}:${this.lineHeight}:${this.paragraphSpacing}:${this.letterSpacing}:${this.showParagraphComments}:` +
      `${this.cornerLayout}:${this.showChapterTitle}:${this.showPageNumber}:${this.showChapterNumber}:${this.showBookName}:${this.showReadingStatus}:${this.showPageRules}:` +
      `${this.textAlignment}:${this.fontFamily}:${this.systemTypographyRevision}:${this.fontWeight}:${this.fontColor}:${this.themeId}:${this.customBackground}:${this.readingBackgroundPattern}:${this.readingBackgroundImage}:${this.readingBackgroundMode}:${this.overlayAlpha}:` +
      `${this.readerHeaderHeight()}:${this.readerFooterHeight()}:${this.readerTopInsetVp()}:${this.leftSafeVp}:${this.rightSafeVp}:${this.topSafeVp}:${this.readerBottomInsetVp()}:${this.marginLeft}:${this.marginRight}:${this.marginTop}:${this.marginBottom}:${this.palette.background}:${this.palette.primary}`;
  }

  private pageHasImage(page: OnlineTextPage): boolean {
    return page.imageUrl.length > 0 || page.parts.some((part: OnlineTextPage): boolean => this.pageHasImage(part)) ||
      page.columns.some((column: OnlineTextPage): boolean => this.pageHasImage(column));
  }

  private textImageWaiters: Map<string, (ready: boolean) => void> = new Map();

  private waitForTextPageImages(page: OnlineTextPage, prefix: string): Promise<boolean> {
    const keys: string[] = [];
    this.collectTextPageImages(page, prefix, keys);
    if (keys.length === 0) return Promise.resolve(true);
    return Promise.all(keys.map((key: string): Promise<boolean> => new Promise<boolean>((resolve): void => {
      const timer = setTimeout((): void => {
        if (this.textImageWaiters.get(key) === finish) this.textImageWaiters.delete(key);
        resolve(false);
      }, 12000);
      const finish = (ready: boolean): void => { clearTimeout(timer); resolve(ready); };
      this.textImageWaiters.set(key, finish);
    }))).then((results: boolean[]): boolean => results.every((ready: boolean): boolean => ready));
  }

  private collectTextPageImages(page: OnlineTextPage, prefix: string, keys: string[]): void {
    if (page.imageUrl) keys.push(`${prefix}:${page.startOffset}:${page.imageUrl}`);
    for (const part of page.parts) this.collectTextPageImages(part, prefix, keys);
    for (const column of page.columns) this.collectTextPageImages(column, prefix, keys);
  }

  private textPageImageReady(key: string, ready: boolean): void {
    const resolve = this.textImageWaiters.get(key);
    this.textImageWaiters.delete(key);
    resolve?.(ready);
  }

  private canPrewarmOnlineTextPage(): boolean {
    // 异步图片和朗读高亮沿用即时截图，避免把尚未加载的图片或旧高亮带进翻页。
    return this.readerVisible && this.readingForeground && !this.onlineTextLoading && !this.speechState.active &&
      !this.readerBarVisible && !this.readingBackgroundImage && !this.currentEpubStyle().image &&
      !this.pageHasImage(this.currentOnlineTextPageLayout());
  }

  private onlineTextSnapshotKey(): string {
    return `${this.onlineTextSnapshotRevision}:${this.currentOnlineTextPageContent()}:${this.cornerText(0)}:${this.cornerText(1)}:` +
      `${this.cornerText(2)}:${this.cornerText(3)}:${this.dialogueHighlight}:${this.dialogueHighlightColor}:` +
      `${this.speechMark}:${this.speechMarkColor}:${this.palette.accent}:${this.palette.secondary}:${this.systemNightOverride}:` +
      JSON.stringify(this.visibleParagraphComments(this.onlineTextChapterIndex()));
  }

  private showToast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_e) {
      // 页面退出过程中提示能力可能已经释放。
    }
  }

  private autoPageAvailable(): boolean {
    return !this.loading && !this.onlineTextLoading && this.readerError.length === 0 &&
      !this.speechState.active && (this.epubOriginalEnabled || this.onlineTextPages.length > 0);
  }

  private toggleAutoPage(): void {
    if (this.autoPageRunning) { this.pauseAutoPage(); return; }
    if (!this.autoPageAvailable()) return;
    this.autoPageRunning = true;
    this.autoPagePaused = false;

    this.showSettingsSheet = false;
    this.hideReaderBar();
    this.screenOn.configure(-1);
    if (!this.isAutoScrollMode()) this.autoPage.start(this.autoPageSeconds, (): void => this.advanceAutoPage());
    this.syncAutoPage();
  }

  private pauseAutoPage(): void {
    if (!this.autoPageRunning) return;
    this.autoPage.stop();
    this.autoScrollReady = false;
    this.autoPageRunning = false;
    this.autoPagePaused = true;

    this.screenOn.configure(this.screenOnMinutes);
  }

  private stopAutoPage(): void {
    this.autoPage.stop();
    this.autoScrollReady = false;
    if (!this.autoPageRunning && !this.autoPagePaused) return;
    this.autoPageRunning = false;
    this.autoPagePaused = false;

    this.screenOn.configure(this.screenOnMinutes);
  }

  private setAutoPageInterval(seconds: number): void {
    this.autoPageSeconds = ReaderAutoPageService.normalizeSeconds(seconds);
    PreferenceService.setAutoPageSeconds(false, this.autoPageSeconds).catch((): void => {
      this.showToast($r('app.string.comic_save_failed'));
    });
  }

  private isAutoScrollMode(): boolean {
    return !this.epubOriginalEnabled && this.isOnlineTextBook() && this.pageTurnMode === PageTurnMode.Vertical;
  }

  private setAutoScrollSpeed(speed: number): void {
    this.autoScrollSpeed = speed;
    PreferenceService.setAutoScrollSpeed(false, speed).catch((): void => this.showToast($r('app.string.comic_save_failed')));
  }

  @Monitor('readerVisible', 'loading', 'readerError', 'readerBarVisible', 'onlineTextLoading',
    'onlineTextTurnPreview', 'selectingText', 'showChapterSheet', 'showSettingsSheet', 'showSpeechSheet',
    'showSourceSwitch', 'showBookmarkSheet', 'showCommentSheet', 'showAiSheet', 'showReplaceSheet', 'showReaderMenu', 'pickingFont',
    'pickingBackgroundImage', 'speechState.active')
  private syncAutoPage(): void {
    if (!this.readerVisible || this.speechState.active || this.readerError.length > 0) this.stopAutoPage();
    const ready = this.autoPageRunning && this.readingForeground && this.canTurnWithKeyboard() &&
      !this.onlineTextLoading && this.onlineTextTurnPreview === null && !this.selectingText;
    this.autoScrollReady = ready && this.isAutoScrollMode();
    this.autoPage.setReady(ready && !this.isAutoScrollMode());
  }

  private advanceAutoPage(): void {
    this.syncAutoPage();
    if (!this.autoPageRunning || !this.readingForeground || !this.canTurnWithKeyboard() ||
      this.onlineTextLoading || this.onlineTextTurnPreview !== null || this.selectingText) return;
    if (this.epubOriginalEnabled && this.pageTurnMode === PageTurnMode.Vertical) {
      this.epubOriginalCommands.turn(true);
    } else if (this.isOnlineTextBook()) {
      this.keyTurnRequest = Math.abs(this.keyTurnRequest) + 1;
    }
  }

  private canUseVolumeKeys(): boolean {
    return this.volumeKeyPageTurn && !this.readerBarVisible && this.canTurnWithKeyboard();
  }

  private canTurnWithKeyboard(): boolean {
    return this.readerVisible && this.readingForeground && !this.leaving && !this.loading &&
      this.readerError.length === 0 && !this.showChapterSheet && !this.showSettingsSheet &&
      !this.showSpeechSheet && !this.showSourceSwitch && !this.showBookmarkSheet && !this.showCommentSheet && !this.showAiSheet && !this.showReplaceSheet && !this.showReaderMenu && !this.pickingFont && !this.pickingBackgroundImage;
  }

  @Monitor('volumeKeyPageTurn', 'smartKeyPageTurn', 'smartKeySupported', 'readerVisible', 'readerBarVisible', 'loading', 'readerError', 'showChapterSheet',
    'showSettingsSheet', 'showSpeechSheet', 'showSourceSwitch', 'showBookmarkSheet', 'showCommentSheet', 'showAiSheet', 'showReplaceSheet', 'showReaderMenu', 'pickingFont', 'pickingBackgroundImage')
  syncVolumeKeys(): void {
    this.volumeKeys.setEnabled(this.canUseVolumeKeys(), (forward: boolean): void => this.handleVolumePageTurn(forward));
    this.smartKeys.setEnabled(this.smartKeySupported && this.smartKeyPageTurn && this.canTurnWithKeyboard(), (forward: boolean): void => {
      if (this.smartKeyPageTurn && this.canTurnWithKeyboard()) this.turnPageFromKey(forward);
    });
  }

  private handleVolumePageTurn(forward: boolean): void {
    if (!this.canUseVolumeKeys()) return;
    this.turnPageFromKey(forward);
  }

  private handleReaderKey(event: KeyEvent): void {
    if (event.type !== KeyType.Down || !this.canTurnWithKeyboard() || this.readerBarVisible) return;
    const forward = event.keyCode === KeyCode.KEYCODE_PAGE_DOWN || event.keyCode === KeyCode.KEYCODE_DPAD_RIGHT;
    const backward = event.keyCode === KeyCode.KEYCODE_PAGE_UP || event.keyCode === KeyCode.KEYCODE_DPAD_LEFT;
    if (!forward && !backward) return;
    this.turnPageFromKey(forward);
    event.stopPropagation();
  }

  private turnPageFromKey(forward: boolean): void {
    this.autoPage.restart();

    this.screenOn.touch();
    if (this.epubOriginalEnabled && this.pageTurnMode === PageTurnMode.Vertical) {
      this.epubOriginalCommands.turn(forward);
    } else if (this.isOnlineTextBook()) {
      this.keyTurnRequest = (Math.abs(this.keyTurnRequest) + 1) * (forward ? 1 : -1);
    }
  }

  @Builder
  readerTabStyle(icon: Resource, label: Resource, index: number) {
    Column() {
      SymbolGlyph(icon).fontSize(24).fontColor([this.readerTabSelected(index) ? AppColor.Brand : $r('sys.color.font_primary')])
        .accessibilityText(label)
    }.width('100%').height(48).justifyContent(FlexAlign.Center)
      .accessibilitySelected(this.readerTabSelected(index)).id(`reader-panel-tab-${index}`)
  }

  private readerTabSelected(index: number): boolean {
    if (index === 0) return this.showChapterSheet;
    return this.showSettingsSheet && this.fontPanel === (index === 2);
  }

  private adjacentChapterIndex(forward: boolean): number {
    return this.currentResourceIndex + (forward ? 1 : -1);
  }

  private canSwitchChapter(forward: boolean): boolean {
    const target = this.adjacentChapterIndex(forward);
    return !this.chapterSliderCommitting && this.book !== null && !this.loading && !this.onlineTextLoading &&
      !this.reloadingChapter && this.jumpingResourceIndex < 0 && !this.leaving &&
      this.isOnlineTextBook() && target >= 0 && target < this.book.chapters.length;
  }

  private chapterSliderIndex(): number {
    if (this.chapterSliderPreview >= 0) return this.chapterSliderPreview;
    return this.chapterSliderPosition(this.currentResourceIndex);
  }

  /** 滑条按目录显示顺序定位；上下章按钮独立按正文顺序前进。 */
  private chapterSliderPosition(index: number): number {
    return this.book !== null ? PreferenceService.chapterDisplayIndex(this.book, index) : index;
  }

  private resetChapterSlider(): void {
    this.chapterSliderGeneration++;
    this.chapterSliderPreview = -1;
    this.chapterSliderDragging = false;
    this.chapterSliderUndoPosition = null;
  }

  private switchAdjacentChapter(forward: boolean): void {
    if (!this.canSwitchChapter(forward)) return;
    this.resetChapterSlider();
    this.jumpToResourceIndex(this.adjacentChapterIndex(forward), true);
  }

  private chapterSliderPercent(): string {
    const count = this.book?.chapters.length ?? 0;
    const index = this.chapterSliderPosition(this.chapterSliderIndex());
    return count > 0 ? `${((index + 1) * 100 / count).toFixed(2)}%` : '0.00%';
  }

  private async changeChapterSlider(value: number, mode: SliderChangeMode): Promise<void> {
    if (this.book === null || this.book.chapters.length < 2 || !Number.isFinite(value) ||
      this.leaving || !this.readerBarVisible ||
      (!this.canSwitchChapter(false) && !this.canSwitchChapter(true))) return;
    this.chapterSliderPreview = Math.max(0, Math.min(Math.round(value), this.book.chapters.length - 1));
    this.chapterSliderDragging = mode === SliderChangeMode.Begin || mode === SliderChangeMode.Moving;
    if (mode !== SliderChangeMode.End && mode !== SliderChangeMode.Click) return;
    const target = this.chapterSliderPosition(this.chapterSliderPreview);
    if (target === this.currentResourceIndex) {
      this.chapterSliderPreview = -1;
      return;
    }
    const previousUndo = this.chapterSliderUndoPosition;
    if (previousUndo === null) {
      this.chapterSliderUndoPosition = TextReadingPosition.atChar(this.book.id, this.currentResourceIndex, '',
        this.currentRawCharOffset(), this.currentPosition?.pageOffset ?? 0, this.currentChapterTitle);
    }
    const generation = this.chapterSliderGeneration;
    this.chapterSliderCommitting = true;
    try {
      const loaded = await this.jumpToResourceIndex(target, true);
      if (!loaded && generation === this.chapterSliderGeneration) {
        this.chapterSliderUndoPosition = previousUndo;
      }
    } catch (error) {
      if (generation === this.chapterSliderGeneration) this.chapterSliderUndoPosition = previousUndo;
      hilog.warn(READER_LOG_DOMAIN, READER_LOG_TAG, 'chapter slider: %{public}s', String(error));
    } finally {
      this.chapterSliderPreview = -1;
      this.chapterSliderDragging = false;
      this.chapterSliderCommitting = false;
    }
  }

  private async undoChapterSlider(): Promise<void> {
    const position = this.chapterSliderUndoPosition;
    if (position === null || position.bookId !== this.book?.id || this.chapterSliderDragging ||
      this.chapterSliderCommitting || this.onlineTextLoading || this.jumpingResourceIndex >= 0 ||
      this.leaving || !this.readerBarVisible) return;
    const generation = this.chapterSliderGeneration;
    this.chapterSliderCommitting = true;
    try {
      const loaded = await this.jumpToResourceIndex(position.resourceIndex, true,
        position.charOffset, position.pageOffset);
      if (loaded && generation === this.chapterSliderGeneration) this.resetChapterSlider();
    } finally {
      this.chapterSliderCommitting = false;
    }
  }

  private chapterBarFloatingStyle(): HdsTabsFloatingStyle | undefined {
    if (!PlatformCompat.floatingTabs) return undefined;
    const width = this.readerControlWidthVp();
    return {
      barWidth: { smallWidth: width, mediumWidth: width, largeWidth: width },
      barSideMargin: 0,
      barBottomMargin: 0,
      gradientMask: { maskColor: Color.Transparent, maskHeight: 44 },
      systemMaterialEffect: HdsCompat.adaptiveMaterial,
      adaptToHandedness: false
    };
  }

  private chapterJumpHintVisible(): boolean {
    return (this.chapterSliderDragging || this.chapterSliderUndoPosition !== null) &&
      !this.showChapterSheet && !this.showSettingsSheet;
  }

  @Builder
  buildChapterJumpHint(): void {
    ReaderChapterJumpHint({
      availableWidth: this.readerControlWidthVp(),
      chapterTitle: this.chapterTitle(this.chapterSliderPosition(this.chapterSliderIndex())),
      percent: this.chapterSliderPercent(),
      undoEnabled: this.chapterSliderUndoPosition !== null && !this.chapterSliderDragging && !this.chapterSliderCommitting,
      onUndo: (): void => { this.undoChapterSlider(); }
    })
  }

  @Builder
  buildChapterBarContent(): void {
    Row() {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(20).fontColor([$r('sys.color.font_primary')])
      }.width(44).height(44).justifyContent(FlexAlign.Center)
        .accessibilityText($r('app.string.reader_previous_chapter'))
        .opacity(this.canSwitchChapter(false) ? 1 : 0.35).enabled(this.canSwitchChapter(false))
        .onClick((): void => { this.switchAdjacentChapter(false); })
      Slider({ value: this.chapterSliderIndex(), min: 0,
        max: Math.max(1, (this.book?.chapters.length ?? 0) - 1), step: 1, style: SliderStyle.OutSet })
        .attributeModifier(new SliderGestureModifier(0, Math.max(1, (this.book?.chapters.length ?? 0) - 1)))
        .layoutWeight(1).height(44).trackThickness(6).blockSize({ width: 16, height: 16 })
        .selectedColor(AppColor.Brand).trackColor($r('sys.color.comp_divider')).blockColor($r('sys.color.font_primary'))
        .showSteps(false).enabled(this.canSwitchChapter(false) || this.canSwitchChapter(true))
        .accessibilityText($r('app.string.reader_chapters'))
        .onChange((value: number, mode: SliderChangeMode): void => { this.changeChapterSlider(value, mode); })
        .onTouch((event: TouchEvent): void => {
          if (event.type === TouchType.Cancel && !this.chapterSliderCommitting) {
            this.chapterSliderPreview = -1;
            this.chapterSliderDragging = false;
          }
        })
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(20).fontColor([$r('sys.color.font_primary')])
      }.width(44).height(44).justifyContent(FlexAlign.Center)
        .accessibilityText($r('app.string.reader_next_chapter'))
        .opacity(this.canSwitchChapter(true) ? 1 : 0.35).enabled(this.canSwitchChapter(true))
        .onClick((): void => { this.switchAdjacentChapter(true); })
    }.width(Math.max(1, (this.readerViewportWidthVp - this.leftSafeVp - this.rightSafeVp) * 0.84))
      .height(44).padding({ left: 4, right: 4 })
  }

  @Builder
  chapterMaterialContent() {
    Row().width('100%').height(44)
  }

  @Builder
  buildReaderChapterBar(): void {
    // 提示条必须占有实际布局空间；平移到 44vp 父容器外会令撤销点击穿透正文。
    Column({ space: 8 }) {
      if (this.chapterJumpHintVisible()) {
        this.buildChapterJumpHint()
      }
      Stack({ alignContent: Alignment.Center }) {
        if (HdsCompat.materialSupported) {
          HdsTabs() {
            TabContent() {}.tabBar(this.chapterMaterialContent())
          }.width(this.readerControlWidthVp()).height(44).barPosition(BarPosition.End).barMode(BarMode.Fixed)
            .barHeight(44).barOverlap(true).scrollable(false)
            .attributeModifier(new CompatibleTabsModifier(this.chapterBarFloatingStyle(), 44))
            .backgroundColor(Color.Transparent).borderRadius(22, RenderStrategy.OFFSCREEN).clip(true)
            .onContentWillChange((): boolean => false).hitTestBehavior(HitTestMode.None)
        } else {
          Row() {}
            .width(this.readerControlWidthVp()).height(44).borderRadius(22).backgroundColor($r('sys.color.comp_background_primary'))
            .padding({ left: this.leftSafeVp + 12, right: this.rightSafeVp + 12 })
        }
        this.buildChapterBarContent()
      }.width('100%').height(44)
    }.width('100%').height(this.chapterJumpHintVisible() ? READER_BAR_HEIGHT + 8 + 44 : 44)
      .margin({ bottom: READER_BAR_HEIGHT + Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) + 8 })
  }

  /** 横屏隐藏状态栏时仍保护页眉两端，挖孔避让不包含另一侧的屏幕圆角。 */
  private readerTopInsetVp(): number {
    if (this.alwaysShowStatusBar) return this.topSafeVp;
    const landscape = this.readerViewportWidthVp > this.readerViewportHeightVp &&
      this.readerViewportHeightVp > 0;
    return Math.max(this.cutoutTopSafeVp, landscape ? READER_LANDSCAPE_TOP_GAP : 0);
  }

  private readerHeaderHeight(): number {
    return this.showHeader && (this.cornerVisible(0) || this.cornerVisible(1)) ? READER_TEXT_HEADER_HEIGHT + this.headerStyle.top + this.headerStyle.bottom : 0;
  }

  private cornerVisible(corner: number): boolean {
    switch (ReaderCornerLayout.content(this.cornerLayout, corner)) {
      case ReaderCornerContent.ChapterTitle: return this.showChapterTitle;
      case ReaderCornerContent.PageNumber: return this.showPageNumber;
      case ReaderCornerContent.ChapterNumber: return this.showChapterNumber;
      default: return this.showBookName;
    }
  }

  /** 页眉页脚与目标正文一起预览；阅读进度仍在翻页确认后提交。 */
  private readerCornerChapterIndex(): number {
    return this.epubOriginalEnabled && this.epubOriginalPreviewChapter >= 0 ?
      this.epubOriginalPreviewChapter : this.onlineTextChapterIndex();
  }

  private cornerText(corner: number): string {
    switch (ReaderCornerLayout.content(this.cornerLayout, corner)) {
      case ReaderCornerContent.ChapterTitle: return this.chapterTitle(this.readerCornerChapterIndex());
      case ReaderCornerContent.PageNumber:
        return this.pageTurnMode === PageTurnMode.Vertical ?
          `${Math.round(this.currentOnlineTextCharOffset() / Math.max(1, this.onlineTextContent.length) * 100)}%` :
          this.onlineTextPageLabel();
      case ReaderCornerContent.ChapterNumber:
        return this.book !== null ? `${this.readerCornerChapterIndex() + 1}/${this.book.chapters.length}` : '';
      default: return this.book?.title ?? '';
    }
  }

  private readerSideInset(left: boolean): number {
    const leftInset = this.marginLeft + this.leftSafeVp;
    const rightInset = this.marginRight + this.rightSafeVp;
    // 双栏以窗口中线对称，单侧挖孔/系统避让不能把整组正文推向另一侧。
    if (this.useReaderColumns()) {
      return Math.max(this.marginLeft, this.marginRight) + Math.max(this.leftSafeVp, this.rightSafeVp);
    }
    return left ? leftInset : rightInset;
  }

  private readerGutter(): number {
    const width = this.readerViewportWidthVp > 0 ? this.readerViewportWidthVp : WindowUtils.getWindowWidthVp();
    if (this.useReaderColumns()) {
      // 双栏基础留白只依赖窗口与安全区，不能抵消用户调整的左右边距。
      const safeInset = Math.max(this.leftSafeVp, this.rightSafeVp);
      return AdaptiveLayout.readerGutter(width, safeInset, safeInset, true);
    }
    return AdaptiveLayout.readerGutter(width, this.readerSideInset(true), this.readerSideInset(false));
  }

  private readerLeftPadding(): number {
    return this.readerSideInset(true) + this.readerGutter();
  }

  private readerRightPadding(): number {
    return this.readerSideInset(false) + this.readerGutter();
  }

  private readerFooterHeight(): number {
    return this.showFooter && (this.cornerVisible(2) || this.cornerVisible(3) || this.showReadingStatus) ? READER_TEXT_FOOTER_HEIGHT + this.footerStyle.top + this.footerStyle.bottom : 0;
  }

  private readerTextBottomPaddingVp(): number {
    const inset = this.readerBottomInsetVp();
    // 所有阅读模式的下边距同时容纳手势留白，避免在页脚下重复叠加。
    // 实体导航栏仍完整避让，并在栏上方保留用户设置的边距。
    if (WindowUtils.getSystemBottomVp() <= 0) {
      return Math.max(inset, this.marginBottom);
    }
    return inset + this.marginBottom;
  }

  private readerBottomInsetVp(): number {
    if (WindowUtils.getSystemBottomVp() > 0) return this.bottomSafeVp;
    return Math.max(READER_MIN_SAFE_BOTTOM, Math.min(this.bottomSafeVp, READER_GESTURE_SAFE_MAX));
  }

  private readerControlWidthVp(): number {
    return Math.max(1, (this.readerViewportWidthVp - this.leftSafeVp - this.rightSafeVp) * 0.84);
  }

  private readerFloatingStyle(): HdsTabsFloatingStyle | undefined {
    if (!PlatformCompat.floatingTabs) return undefined;
    const width = Math.max(1, this.readerControlWidthVp() - (this.isOnlineTextBook() ? 48 + 8 : 0));
    return {
      barWidth: { smallWidth: width, mediumWidth: width, largeWidth: width },
      barSideMargin: 0,
      barBottomMargin: 0,
      gradientMask: { maskColor: Color.Transparent, maskHeight: 0 },
      systemMaterialEffect: HdsCompat.adaptiveMaterial,
      lightColor: AppColor.Brand,
      adaptToHandedness: this.generalSettings.adaptiveHandedness
    };
  }

  @Builder
  buildReaderTabs(): void {
    // HdsTabs 保持稳定布局，显隐只作用于外层，避免浮动栏布局与属性动画互相干扰。
    Stack({ alignContent: Alignment.Bottom }) {
      Row({ space: 8 }) {
        Stack() {
          HdsTabs() {
            TabContent() {}.tabBar(this.readerTabStyle($r('sys.symbol.list_bullet'), $r('app.string.reader_chapters'), 0))
            TabContent() {}.tabBar(this.readerTabStyle($r('sys.symbol.gearshape'), $r('app.string.reader_settings'), 1))
            TabContent() {}.tabBar(this.readerTabStyle($r('sys.symbol.textformat'), $r('app.string.reader_font_tab'), 2))
          }
          .width('100%').height(READER_BAR_HEIGHT)
          .barOverlap(true)
          .barMode(BarMode.Fixed)
          .barPosition(BarPosition.End)
          .scrollable(false)
          .attributeModifier(new CompatibleTabsModifier(this.readerFloatingStyle(), READER_BAR_HEIGHT))
          .backgroundColor(Color.Transparent)
          .onTabBarClick((index: number): void => this.handleReaderTabClick(index))
          .onContentWillChange((): boolean => false)
        }.layoutWeight(1).height(READER_BAR_HEIGHT).attributeModifier(new ReaderControlClip())
        if (this.isOnlineTextBook()) {
          ReaderSpeechFloating({ playing: this.speechState.playing && this.speechState.bookId === this.bookId,
            onOpen: (): void => { this.openSpeechPlayer(); } })
        }
      }.width(this.readerControlWidthVp()).height(READER_BAR_HEIGHT)
        .alignItems(VerticalAlign.Center)
        .margin({ bottom: Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) + READER_FLOATING_BOTTOM })
      if (this.showChapterBar) { this.buildReaderChapterBar() }
    }
    .width('100%')
    .height(READER_BAR_MASK_HEIGHT + this.bottomSafeVp + READER_FLOATING_BOTTOM + 104)
    .animation(null)
    .translate({ y: this.readerBarVisible ? 0 : 24 })
    .opacity(this.readerBarVisible ? 1 : 0)
    .animation({ duration: 180, curve: curves.cubicBezierCurve(0.2, 0, 0, 1) })
    .animation(null)
    .hitTestBehavior(this.readerBarVisible ? HitTestMode.BLOCK_HIERARCHY : HitTestMode.None)
    .accessibilityLevel(this.readerBarVisible ? 'auto' : 'no-hide-descendants')
    .enabled(this.readerBarVisible)
  }

  private toggleReaderBar(): void {
    if (this.showChapterSheet || this.showSettingsSheet || this.showSpeechSheet || this.showSourceSwitch ||
      this.showBookmarkSheet || this.showCommentSheet || this.showAiSheet || this.showReplaceSheet || this.showReaderMenu) return;
    if (this.readerBarVisible) {
      this.hideReaderBar();
    } else {
      this.showReaderBar();
    }
  }

  private hideReaderBar(): void {
    this.resetChapterSlider();
    this.readerBarChapterTarget = -1;
    this.readerBarVisible = false;
    this.syncReaderStatusBar();
  }

  private showReaderBar(): void {
    if (!this.leaving) {
      this.readerBarVisible = true;
      this.syncReaderStatusBar();
    }
  }

  private syncReaderStatusBar(): void {
    WindowUtils.setReaderStatusBarVisible(this.alwaysShowStatusBar || this.readerBarVisible || this.showChapterSheet);
  }

  private openBookDetail(): void {
    const currentBook = this.book;
    if (currentBook === null) {
      this.showToast($r('app.string.reader_detail_unavailable'));
      return;
    }
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    SearchCache.put(currentBook);
    // 阅读页保留在栈内：详情页选章节后可返回原阅读页并跳转；防连点重复入栈。
    const names = this.navStack.getAllPathName();
    if (names.length > 0 && names[names.length - 1] === 'detail' &&
      this.navStack.getParamByIndex(names.length - 1) === currentBook.id) {
      return;
    }
    this.navStack.pushPathByName('detail', currentBook.id);
  }

  @Local readChapterIds: Set<string> = new Set<string>();

  private refreshReadChapters(): void {
    const bookId = this.book?.id ?? '';
    this.readChapterIds = new Set<string>();
    ReadingSessionService.readChapterIds(bookId).then((ids: Set<string>): void => {
      if (this.book?.id === bookId) this.readChapterIds = ids;
    });
  }

  private openChapterSheet(): void {
    this.refreshReadChapters();
    if (this.showChapterSheet) return;
    this.resetChapterSlider();
    this.fullTextSearch = false;
    const currentBook = this.book;
    if (currentBook === null || currentBook.chapters.length === 0) {
      this.showToast($r('app.string.reader_no_chapters'));
      return;
    }
    this.showSettingsSheet = false;
    this.chapterListOffsetFromCurrent = 0;
    this.chapterQuery = '';
    this.chapterDescending = currentBook.chaptersDescending ?? false;
    this.chapterDataSource.setChapters(PreferenceService.orderedChapters(currentBook));
    this.showChapterSheet = true;
    this.showReaderBar();
    this.scrollChapterListToCurrent();
  }

  private closeChapterSheet(): void {
    this.chapterPositionGeneration++;
    this.showChapterSheet = false;
    this.showReaderBar();
  }

  private async selectSearchMatch(match: ReaderSearchMatch): Promise<void> {
    this.closeChapterSheet();
    if (await this.loadOnlineTextChapter(match.chapterIndex, match.offset, 0, false, false)) {
      this.followReadingWithSpeech();
    }
  }

  private openSettingsSheet(fontPanel: boolean = false): void {
    this.resetChapterSlider();
    this.fontPanel = fontPanel;
    this.showChapterSheet = false;
    this.showReaderBar();
    this.showSettingsSheet = true;
  }

  private settingsAnchorBottom(): number {
    const safeBottom = Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM);
    return READER_BAR_HEIGHT + safeBottom + (this.showChapterBar ? 8 + 44 : READER_FLOATING_BOTTOM);
  }

  private onReaderPanelVisibilityChange(visible: boolean): void {
    if (visible) {
      if (this.showChapterSheet) this.scrollChapterListToCurrent();
      return;
    }
    this.chapterPositionGeneration++;
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    this.previewFontSize = 0;
    this.previewLineHeight = 0;
    this.previewParagraphSpacing = -1;
    this.previewFontWeight = 0;
    this.previewChapterHeadingSize = 0;
    this.previewLetterSpacing = undefined;
    if (!this.leaving) this.saveReadingSettings();
  }

  private closeSettingsSheet(): void {
    this.saveReadingSettings();
    this.showSettingsSheet = false;
    this.showReaderBar();
  }

  private toggleChapterOrder(): void {
    const book = this.book;
    if (!book) return;
    book.chaptersDescending = !book.chaptersDescending;
    this.chapterDescending = book.chaptersDescending;
    PreferenceService.saveTocOrder(book.id, book.chaptersDescending).catch((): void => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.chapter_order_save_failed') });
    });
    this.filterReaderChapters(this.chapterQuery);
    this.chapterTopRequest++;
  }

  private filterReaderChapters(query: string): void {
    this.chapterPositionGeneration++;
    this.chapterQuery = query;
    const keyword = query.trim().toLowerCase();
    const chapters = this.book ? PreferenceService.orderedChapters(this.book) : [];
    this.chapterDataSource.setChapters(chapters.filter((chapter: Chapter): boolean =>
      chapter.title.toLowerCase().includes(keyword)));
    if (!this.chapterSegmented) this.chapterListScroller.scrollToIndex(0, false);
  }

  private chapterPositionGeneration: number = 0;

  private scrollChapterListToCurrent(): void {
    if (this.chapterSegmented) return;
    if (this.chapterQuery.length > 0) this.filterReaderChapters('');
    const generation = ++this.chapterPositionGeneration;
    const currentBook = this.book;
    if (currentBook === null || currentBook.chapters.length === 0) return;
    const index = PreferenceService.chapterDisplayIndex(currentBook,
      this.clampResourceIndex(this.currentResourceIndex, currentBook.chapters.length));
    setTimeout((): void => {
      if (generation !== this.chapterPositionGeneration || this.chapterSegmented || !this.showChapterSheet) return;
      try {
        this.chapterListScroller.scrollToIndex(index, false, ScrollAlign.CENTER);
      } catch (_e) {
        return;
      }
      setTimeout((): void => {
        if (generation !== this.chapterPositionGeneration || this.chapterSegmented || !this.showChapterSheet) return;
        try {
          this.chapterListScroller.scrollToIndex(index, false, ScrollAlign.CENTER);
        } catch (_e) {
          // 弹层关闭或列表释放时无需继续定位。
        }
      }, 150);
    }, 50);
  }

  private jumpToCurrentChapter(): void {
    this.scrollChapterListToCurrent();
    this.chapterListOffsetFromCurrent = 0;
  }

  private shouldShowChapterJumpButton(): boolean {
    return !this.chapterSegmented && Math.abs(this.chapterListOffsetFromCurrent) > READER_CHAPTER_JUMP_DISTANCE;
  }

  private handleReaderTabClick(index: number): void {
    if (index === 0) {
      this.openChapterSheet();
    } else if (index === 1) {
      this.openSettingsSheet();
    } else if (index === 2) {
      this.openSettingsSheet(true);
    }
  }

  private async openSpeechSheet(): Promise<void> {
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    this.hideReaderBar();
    this.navStack.pushPathByName('readingSettings', '', (): void => { this.refreshReaderFonts(); });
  }

  private openRoleSpeech(): void {
    this.showReaderMenu = false;
    this.showChapterSheet = false;
    this.showSettingsSheet = false;
    this.stopAutoPage();
    this.hideReaderBar();
    this.rolePanelOpen = true;
    this.showSpeechSheet = true;
  }

  private async requestSpeechLogin(): Promise<boolean> {
    if (this.context === null) return false;
    const loggedIn = await AuthService.instance.requestSpeechLogin(this.context,
      (message: Resource): void => { if (!this.leaving) this.showToast(message); });
    return loggedIn && !this.leaving && this.readerVisible;
  }

  private async openSpeechPlayer(preservePaused: boolean = false): Promise<void> {
    const book = this.book;
    if (!this.isOnlineTextBook() || this.context === null || book === null ||
      this.onlineTextLoading || this.openingSpeechPlayer) return;
    this.openingSpeechPlayer = true;
    try {
      if (!await this.requestSpeechLogin()) return;
      const speech = TextToSpeechService.getInstance();
      await speech.initialize(this.context);
      if (this.leaving) return;
      this.saveProgress();
      this.hideReaderBar();
      SearchCache.put(book);
      if (speech.state.active && speech.state.bookId === book.id) {
        if (!preservePaused && !speech.state.playing && !speech.state.loading) speech.resume();
      } else {
        speech.start(book, this.currentResourceIndex, this.currentRawCharOffset());
      }
      this.navStack.pushPathByName('player', book.id);
    } catch (_error) {
      this.showToast($r('app.string.tts_engine_error'));
    } finally {
      this.openingSpeechPlayer = false;
    }
  }

  @Builder
  private buildSpeechSheet(): void {
    if (this.rolePanelOpen) {
      RoleSpeechPanel({ bookId: this.bookId, bookTitle: this.book?.title ?? '', embedded: true,
        active: this.showSpeechSheet && !this.leaving,
        onConfigureAi: (): void => {
          this.showSpeechSheet = false;
          this.navStack.pushPathByName('jianjianAiSettings', '');
        },
        onClose: (): void => { this.showSpeechSheet = false; } })
    } else {
    ReaderSpeechSheet({ state: this.speechState,
      speechMark: this.speechMark, speechMarkColor: this.speechMarkColor,
      speechDefaultColor: this.palette.accent, speechPreviewForeground: this.palette.primary,
      speechPreviewBackground: this.palette.background,
      onSpeechMarkColorChange: (color: string): void => {
        this.speechMarkColor = TextReadingSettings.normalizeSpeechMarkColor(color);
        this.saveReadingSettings();
      },
      onSpeechMarkChange: (value: string): void => {
        this.speechMark = TextReadingSettings.normalizeSpeechMark(value);
        this.saveReadingSettings();
      },
      showReadingMode: true, readingOnly: true, speechFollowPage: this.speechFollowPage,
      onFollowPageChange: (follow: boolean): void => {
        this.speechFollowPage = follow;
        this.saveReadingSettings();
        if (follow && this.speechBrowsing) this.returnToSpeech();
      },
      onClose: (): void => { this.showSpeechSheet = false; }
    })
    }
  }

  private visibleParagraphComments(chapter: number): ReaderParagraphComment[] {
    return this.showParagraphComments ? (this.displayComments.get(chapter) ?? []) : [];
  }

  private openParagraphComment(chapter: number, comment: ReaderParagraphComment): void {
    if (this.leaving || !this.book || this.onlineTextTurnPreview !== null || this.showCommentSheet) return;
    this.stopAutoPage();
    this.originalComments = null;
    this.selectedComment = comment;
    this.commentChapterIndex = chapter;
    this.showReaderMenu = false;
    this.readerBarVisible = false;
    this.showCommentSheet = true;
  }

  private openOriginalComment(chapter: number, comments: ReaderCommentMessages): void {
    if (this.leaving || !this.epubOriginalEnabled || this.showCommentSheet) return;
    this.stopAutoPage();
    this.originalComments = comments;
    this.commentChapterIndex = chapter;
    this.showReaderMenu = false;
    this.readerBarVisible = false;
    this.showCommentSheet = true;
  }

  @Monitor('currentResourceIndex', 'readerVisible')
  closeStaleComment(): void { this.showCommentSheet = false; this.showAiSheet = false; }

  @Builder
  private buildCommentSheet(): void {
    // 内容随系统弹层一起退场，不能先由显隐条件清空成一个空白弹框。
    ReaderCommentSheet({ book: this.book, chapterIndex: this.commentChapterIndex,
      comment: this.selectedComment, dark: this.palette.isDark, offlineComments: this.originalComments,
      onClose: (): void => { this.showCommentSheet = false; } })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width(0).height(0)
        .bindSheet(this.showAiSheet!!, this.buildAiSheet(), {
          height: '72%', detents: ['72%', SheetSize.LARGE], dragBar: true, showClose: false,
          preferType: SheetType.BOTTOM, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.ReaderSheetBlur, systemMaterial: AppMaterial.ReaderSheetThick,
          onDisappear: (): void => { this.showAiSheet = false; }
        })
      Column().width(0).height(0)
        .bindSheet(this.showCommentSheet!!, this.buildCommentSheet(), {
          height: '72%', detents: ['72%', SheetSize.LARGE], dragBar: true, showClose: false,
          preferType: SheetType.BOTTOM, backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.ReaderSheetBlur, systemMaterial: AppMaterial.ReaderSheetThick,
          onDisappear: (): void => { this.showCommentSheet = false; this.originalComments = null; }
        })
      Column().width(0).height(0)
        .bindSheet($$this.showBookmarkSheet, this.buildBookmarkSheet(), {
          height: '82%', detents: ['82%', '45%', SheetSize.LARGE], dragBar: true, preferType: SheetType.BOTTOM, showClose: true,
          backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.ReaderSheetBlur, systemMaterial: AppMaterial.ReaderSheetThick,
          onDisappear: (): void => { this.showBookmarkSheet = false; if (!this.leaving) this.showReaderBar(); }
        })
      Column().width(0).height(0)
        .bindSheet($$this.showReplaceSheet, this.buildReplaceSheet(), {
          height: '90%', detents: ['90%', '45%', SheetSize.LARGE], dragBar: true, preferType: SheetType.BOTTOM, showClose: true,
          backgroundColor: AppMaterial.SheetBackground,
          blurStyle: AppMaterial.ReaderSheetBlur, systemMaterial: AppMaterial.ReaderSheetThick,
          onDisappear: (): void => { this.showReplaceSheet = false; if (!this.leaving) this.showReaderBar(); }
        })
      // 背景层最底：预设底色或自定义图片与蒙层
      ReaderBackground({
        palette: this.palette,
        pattern: this.readingBackgroundPattern,
        bgImagePath: this.readingBackgroundImage,
        imageMode: this.readingBackgroundMode,
        overlayAlpha: this.overlayAlpha
      })
        // 每个弹层使用独立宿主；同一节点连续 bindSheet 会覆盖前一个绑定。
        .bindSheet($$this.showSpeechSheet, this.buildSpeechSheet(), {
          height: '82%', detents: ['82%', '45%', SheetSize.LARGE], dragBar: true, preferType: SheetType.BOTTOM, showClose: false,
          backgroundColor: AppMaterial.SheetBackground,
          maskColor: Color.Transparent,
          blurStyle: AppMaterial.ReaderSheetBlur,
          systemMaterial: AppMaterial.ReaderSheetThick,
          onDisappear: (): void => {
            this.showSpeechSheet = false;
            if (!this.leaving) this.showReaderBar();
          }
        })

      if (!this.loading && !this.readerError) {
        Stack({ alignContent: Alignment.Bottom }) {
            Stack({ alignContent: Alignment.Bottom }) {
              if (this.epubOriginalEnabled) {
                this.buildOriginalReader()
              } else if (this.isOnlineTextBook()) {
                this.buildOnlineTextReader()
              }

            }
            .width('100%')
            .height('100%')
          if (this.showChapterSheet || this.showSettingsSheet) {
            Row().width('100%').height('100%').backgroundColor(Color.Transparent)
              .hitTestBehavior(HitTestMode.Block)
              .onClick((): void => this.onReaderPanelVisibilityChange(false))
          }
          this.buildReaderTabs()
          if (this.speechBrowsing && this.speechState.active && this.speechState.bookId === this.bookId &&
            !this.readerBarVisible && !this.showChapterSheet && !this.showSettingsSheet && !this.showSpeechSheet) {
            Row({ space: 8 }) {
              ImmersiveActionButton({ label: $r('app.string.reader_speech_return'),
                onPress: (): void => { this.returnToSpeech(); } }).width(72).id('reader-speech-return')
              ImmersiveActionButton({ label: $r('app.string.reader_speech_from_here'),
                onPress: (): void => { this.listenFromCurrentPage(); } }).width(88).id('reader-speech-from-here')
            }.enabled(!this.onlineTextLoading).hitTestBehavior(HitTestMode.Default)
              .position({ bottom: this.readerTextBottomPaddingVp() + this.readerFooterHeight() + 8 })
          }
          if (this.showBrightnessBar && this.readerBarVisible) { this.buildBrightnessBar() }
          if (this.isOnlineTextBook()) {
            this.buildSpeechMiniPlayer()
          }
        }
        .width('100%')
        .height('100%')
      }

      if (this.loading) {
        this.buildLoadingState()
      } else if (this.readerError) {
        this.buildErrorState()
      }
      if (this.book !== null && (this.readerBarVisible || this.readerError.length > 0)) {
        this.buildSourceActions()
      }
      if (this.autoPageRunning || this.autoPagePaused) {
        // 仅按钮区域参与命中测试，避免全屏 Transparent 宿主把点击透传给正文。
        ReaderAutoPageControls({
          paused: this.autoPagePaused, scrolling: this.isAutoScrollMode(),
          onToggle: (): void => this.toggleAutoPage(),
          onClose: (): void => this.stopAutoPage()
        })
          .position({
            x: this.holdingHandSide === 1 ? this.leftSafeVp + 16 : Math.max(this.leftSafeVp + 16,
              (this.readerViewportWidthVp > 0 ? this.readerViewportWidthVp : WindowUtils.getWindowWidthVp()) -
                this.rightSafeVp - 16 - 136),
            y: Math.max(this.readerTopInsetVp(),
              (this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp : WindowUtils.getWindowHeightVp()) - 40 -
                (this.readerBarVisible ? Math.max(this.readerTextBottomPaddingVp() + 30,
                  Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) + READER_BAR_HEIGHT +
                    (this.showChapterBar ? 76 : READER_FLOATING_BOTTOM + 12)) : this.readerTextBottomPaddingVp() + 30))
          })
          .hitTestBehavior(HitTestMode.Default)
          .id('reader-auto-page-controls')
      }
      ReaderSettingsPopup({ visible: this.showChapterSheet || this.showSettingsSheet,
        viewportWidth: this.readerViewportWidthVp, viewportHeight: this.readerViewportHeightVp,
        topInset: this.topSafeVp, leftInset: this.leftSafeVp, rightInset: this.rightSafeVp,
        anchorBottom: this.settingsAnchorBottom(),
        preferredHeight: this.showChapterSheet ? 760 : 520, maxHeightRatio: this.showChapterSheet ? 0.84 : 0.64,
        onVisibilityChange: (visible: boolean): void => this.onReaderPanelVisibilityChange(visible) }) {
        if (this.showChapterSheet) {
          this.buildChapterSheet()
        } else {
          this.buildSettingsSheet()
        }
      }
    }
    .width('100%')
    .height('100%')
    .onTouch((event: TouchEvent): void => {
      if (event.type === TouchType.Down) this.screenOn.touch();
      this.handleSelectionDismissTouch(event);
    })
    .onKeyEvent((event: KeyEvent): void => this.handleReaderKey(event))
    .focusable(true)
    .defaultFocus(true)
    .onVisibleAreaChange([0, 1], (visible: boolean): void => {
      if (visible && !this.readerVisible) this.sessionOpenedAt = Date.now();
      this.readerVisible = visible;
      this.syncSessionTimer();
      if (visible) this.syncSpeechPosition();
      this.saveProgress();
      if (!visible) ReadingSessionService.end('reading');
      this.screenOn.setVisible(visible);
      this.brightnessControl.setVisible(visible);
      this.syncHoldingHand();
    })
    // 背景由 ReaderBackground 铺，根节点保持透明
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
    .onSizeChange((oldValue: SizeOptions, newValue: SizeOptions): void => {
      this.handleViewportSizeChange(oldValue, newValue);
    })
  }

  @Builder
  private speechMiniMaterialContent(): void {
    Stack().width('100%').height('100%')
  }

  private speechMiniVisible(): boolean {
    return this.readerBarVisible && this.speechState.active && this.speechState.bookId === this.bookId;
  }

  private speechMiniTop(): number { return this.readerTopInsetVp() + 48; }

  private speechMiniBottom(): number {
    const height = this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp : WindowUtils.getWindowHeightVp();
    const bottom = Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) +
      READER_BAR_HEIGHT + (this.showChapterBar ? 76 : READER_FLOATING_BOTTOM + 12);
    return Math.max(this.speechMiniTop(), height - bottom - 48);
  }

  private speechMiniY(): number {
    if (this.speechMiniVerticalRatio < 0) return this.speechMiniBottom();
    return this.speechMiniTop() + this.speechMiniVerticalRatio * (this.speechMiniBottom() - this.speechMiniTop());
  }

  private speechMiniX(): number {
    const width = this.readerViewportWidthVp > 0 ? this.readerViewportWidthVp : WindowUtils.getWindowWidthVp();
    return this.holdingHandSide === 2 ? Math.max(this.leftSafeVp + 12, width - this.rightSafeVp - 152) : this.leftSafeVp + 12;
  }

  @Builder
  private buildSpeechMiniPlayer(): void {
    Stack() {
      Stack() {
        if (HdsCompat.materialSupported) {
          HdsTabs({ barPosition: BarPosition.End, index: 0 }) {
            TabContent() { Column() }.height(48).tabBar(this.speechMiniMaterialContent())
          }.barMode(BarMode.Fixed).barHeight(48).barOverlap(true)
            .barFloatingStyle({
              barWidth: { smallWidth: 140, mediumWidth: 140, largeWidth: 140 },
              systemMaterialEffect: HdsCompat.material,
              barSideMargin: 0, barBottomMargin: 0,
              gradientMask: { maskColor: '#00000000', maskHeight: 48 },
              adaptToHandedness: false, thermoCtrl: true, barOpacity: 1
            })
            .scrollable(false).onContentWillChange((): boolean => false)
            .width(140).height(48).hitTestBehavior(HitTestMode.None)
        } else {
          Stack().width(140).height(48).borderRadius(24)
            .backgroundColor($r('sys.color.comp_background_primary'))
            .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
        }
        Row({ space: 4 }) {
          Button({ type: ButtonType.Circle }) {
            CoverImage({ url: this.speechState.cover, title: this.book?.title ?? '',
              author: this.book?.author ?? '', localPlaceholder: this.book?.id.startsWith('import_') ?? false,
              imgWidth: 40, imgHeight: 40, useFixedHeight: true, radius: 20,
            })
          }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
            .accessibilityText($r('app.string.tts_title')).id('reader-speech-cover')
            .onClick((): void => { this.openSpeechPlayer(true); })
          Button({ type: ButtonType.Circle }) {
            if (this.speechState.loading) {
              InfinityLoadingIndicator({ indicatorSize: 28 })
            } else {
              Stack() {
                SymbolGlyph(this.speechState.playing ? $r('sys.symbol.pause_fill') : $r('sys.symbol.play_fill'))
                  .fontSize(18).fontColor([this.palette.primary])
              }.width(32).height(32).borderRadius(16).border({ width: 1.5, color: this.palette.primary })
            }
          }.width(44).height(40).padding(0).backgroundColor(Color.Transparent)
            .accessibilityText(this.speechState.playing || this.speechState.loading ?
              $r('app.string.tts_pause') : $r('app.string.tts_play')).id('reader-speech-toggle')
            .onClick(async (): Promise<void> => {
              const speech = TextToSpeechService.getInstance();
              if (speech.state.playing || speech.state.loading) speech.pause();
              else if (await this.requestSpeechLogin()) await speech.resume();
            })
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(17).fontColor([this.palette.primary])
          }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
            .accessibilityText($r('app.string.tts_stop')).id('reader-speech-stop')
            .onClick((): void => { TextToSpeechService.getInstance().stop(false, true); this.saveProgress(); })
        }.width(140).height(48).padding(4)
      }.width(140).height(48).attributeModifier(new ReaderControlClip())
        // 内层统一淡化材质与控件，外层位置继续响应握持弹簧与实时拖动。
        .opacity(this.speechMiniVisible() ? 1 : 0)
        .animation({ duration: 180, curve: curves.cubicBezierCurve(0.2, 0, 0, 1) })
    }.width(140).height(48)
      .position({ x: this.speechMiniX(), y: this.speechMiniY() })
      .enabled(this.speechMiniVisible())
      .hitTestBehavior(this.speechMiniVisible() ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.speechMiniVisible() ? 'auto' : 'no-hide-descendants')
      .priorityGesture(GestureGroup(GestureMode.Sequence,
        LongPressGesture({ repeat: false, duration: 350 }).onAction((): void => {
          this.speechMiniDragStartY = this.speechMiniY();
        }),
        PanGesture({ direction: PanDirection.Vertical, distance: 1 })
          .onActionUpdate((event: GestureEvent): void => {
            const span = this.speechMiniBottom() - this.speechMiniTop();
            this.speechMiniVerticalRatio = span > 0 ? Math.max(0, Math.min(1,
              (this.speechMiniDragStartY + event.offsetY - this.speechMiniTop()) / span)) : 0;
          })
      ))
      .onTouch((event: TouchEvent): void => { event.stopPropagation(); })
      .id('reader-speech-mini-player')
  }

  private changeReadingBrightness(value: number, commit: boolean): void {
    this.readingBrightness = TextReadingSettings.normalizeBrightness(value);
    this.brightnessControl.configure(this.readingBrightness);
    if (commit) this.saveReadingSettings();
  }

  private brightnessBarHeight(): number {
    const height = this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp : WindowUtils.getWindowHeightVp();
    return Math.min(280, Math.max(160, height - this.readerTopInsetVp() -
      Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) - 180));
  }

  private brightnessBarX(): number {
    const width = this.readerViewportWidthVp > 0 ? this.readerViewportWidthVp : WindowUtils.getWindowWidthVp();
    return this.holdingHandSide === 1 ? this.leftSafeVp + 12 : Math.max(this.leftSafeVp + 12, width - this.rightSafeVp - 60);
  }

  private brightnessBarY(): number {
    const height = this.readerViewportHeightVp > 0 ? this.readerViewportHeightVp : WindowUtils.getWindowHeightVp();
    const top = this.readerTopInsetVp() + 48;
    const bottom = Math.max(this.bottomSafeVp, READER_MIN_SAFE_BOTTOM) + READER_BAR_HEIGHT + 76;
    return Math.max(top, top + (height - top - bottom - this.brightnessBarHeight()) / 2);
  }

  @Builder
  buildBrightnessBar() {
    ReaderBrightnessBar({ value: this.readingBrightness, barHeight: this.brightnessBarHeight(), foreground: this.palette.primary,
      onChange: (value: number, commit: boolean): void => { this.changeReadingBrightness(value, commit); } })
      .position({ x: this.brightnessBarX(), y: this.brightnessBarY() })
      .transition(TransitionEffect.OPACITY
        .combine(TransitionEffect.translate({ x: this.holdingHandSide === 1 ? -8 : 8 }))
        .animation({ duration: 240, curve: curves.cubicBezierCurve(0.2, 0, 0, 1) }))
      .onTouch((event: TouchEvent): void => { event.stopPropagation(); })
      .id('reader-brightness-bar')
  }

  private handleSelectionDismissTouch(event: TouchEvent): void {
    if (this.epubOriginalEnabled) return;
    this.selectionDismissTouch.update(event);
    if (event.type === TouchType.Down) {
      this.selectionDismissStarted = this.selectingText;
      this.selectionDismissStartedAt = Date.now();
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      if (event.type === TouchType.Up && this.selectionDismissStarted &&
        Date.now() - this.selectionDismissStartedAt < 500 && this.selectionDismissTouch.canTap()) {
        this.textSelectionRevision++;
        this.selectingText = false;
      }
      this.selectionDismissStarted = false;
    }
  }

  @Builder
  private buildReaderColumn(column: number): void {
    Column() {
      ReaderSpeechText({
        comments: this.visibleParagraphComments(this.onlineTextChapterIndex()),
        onComment: (comment: ReaderParagraphComment): void => this.openParagraphComment(this.onlineTextChapterIndex(), comment),
        epubStyle: this.epubStyle(this.onlineTextChapterIndex(), this.currentOnlineTextColumn(column).startOffset),
        onReadFrom: (offset: number): void => { this.readFromParagraph(this.onlineTextChapterIndex(), offset); },
        onExcerpt: (start: number, end: number, text: string): void => { this.saveExcerpt(this.onlineTextChapterIndex(), start, end, text); },
        onAi: (action: ReaderAiAction, text: string): void => this.openReaderAi(this.onlineTextChapterIndex(), action, text),
        selectionEnabled: this.onlineTextTurnPreview === null && !this.readerBarVisible && !this.showChapterSheet &&
          !this.showSourceSwitch && !this.showSettingsSheet && !this.showSpeechSheet && !this.showBookmarkSheet &&
          !this.showCommentSheet && !this.showAiSheet && !this.showReplaceSheet && !this.showReaderMenu,
        onSelectionChange: (active: boolean): void => { this.selectingText = active; },
        selectionRevision: this.textSelectionRevision,
        page: this.currentOnlineTextColumn(column), text: this.currentOnlineTextColumn(column).text,
        imagePageKey: `${this.onlineTextChapterIndex()}:${this.onlineTextTurnPreview?.pageIndex ?? this.onlineTextPageIndex}`,
        onImageReady: (key: string, ready: boolean): void => this.textPageImageReady(key, ready),
        source: (this.onlineTextTurnPreview?.content ?? this.onlineTextContent).substring(this.currentOnlineTextColumn(column).startOffset, this.currentOnlineTextColumn(column).endOffset),
        sourceStart: this.currentOnlineTextColumn(column).startOffset, state: this.speechState,
        highlightEnabled: this.speechState.bookId === this.bookId && this.speechState.chapterIndex === this.onlineTextChapterIndex(),
        letterSpacing: this.letterSpacing, dialogueHighlight: this.dialogueHighlight, dialogueHighlightColor: this.dialogueHighlightColor, speechMark: this.speechMark, speechMarkColor: this.speechMarkColor,
        fontSize: this.fontSize, lineHeight: this.lineHeight, palette: this.palette,
        fontFamily: this.fontFamily, fontWeight: this.fontWeight
      })
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }

  @Builder
  private buildReaderPageRule(): void {
    Divider().width('100%').height(0.5).strokeWidth(0.5)
      .color(this.palette.primary).opacity(0.16)
      .visibility(this.showPageRules ? Visibility.Visible : Visibility.None)
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private buildReaderHeader(): void {
    Row() {
      Text(this.cornerText(0))
        .fontSize(AppFont.Caption)
        .fontColor(this.headerStyle.color || (this.epubOriginalEnabled ? this.epubOriginalInk : this.palette.primary))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .visibility(this.cornerVisible(0) ? Visibility.Visible : Visibility.Hidden)
      Text(this.cornerText(1))
        .fontSize(AppFont.Caption)
        .fontColor(this.headerStyle.color || (this.epubOriginalEnabled ? this.epubOriginalInk : this.palette.primary))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.End)
        .constraintSize({ maxWidth: '50%' })
        .visibility(this.cornerVisible(1) ? Visibility.Visible : Visibility.Hidden)
        .onSizeChange((_previous: SizeOptions, current: SizeOptions): void => {
          if (typeof current.width === 'number') this.pageLabelWidthVp = current.width;
        })
    }
    .padding({ top: this.headerStyle.top, bottom: this.headerStyle.bottom, left: this.headerStyle.left, right: this.headerStyle.right })
    .width('100%')
    .height(this.readerHeaderHeight())
    .visibility(this.readerHeaderHeight() > 0 ? Visibility.Visible : Visibility.None)
    .alignItems(VerticalAlign.Center)
    .overlay(this.buildReaderPageRule(), { align: Alignment.Bottom })
  }

  @Builder
  private buildReaderFooter(): void {
    Row({ space: AppSpace.Sm }) {
      Text(this.cornerText(2))
        .fontSize(AppFont.Caption)
        .fontColor(this.footerStyle.color || (this.epubOriginalEnabled ? this.epubOriginalInk : this.palette.primary))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .visibility(this.cornerVisible(2) ? Visibility.Visible : Visibility.Hidden)
      if (this.showFooter && this.showReadingStatus) {
        ReaderStatusIndicator({
          color: this.footerStyle.color || (this.epubOriginalEnabled ? this.epubOriginalInk : this.palette.primary),
          onVisualChange: (): void => { this.onlineTextSnapshotRevision++; }
        })
      }
      Text(this.cornerText(3))
        .fontSize(AppFont.Caption)
        .fontColor(this.footerStyle.color || (this.epubOriginalEnabled ? this.epubOriginalInk : this.palette.primary))
        .layoutWeight(1)
        .textAlign(TextAlign.End)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .visibility(this.cornerVisible(3) ? Visibility.Visible : Visibility.Hidden)
    }
    .padding({ top: this.footerStyle.top, bottom: this.footerStyle.bottom, left: this.footerStyle.left, right: this.footerStyle.right })
    .width('100%')
    .height(this.readerFooterHeight())
    .visibility(this.readerFooterHeight() > 0 ? Visibility.Visible : Visibility.None)
    .alignItems(VerticalAlign.Center)
    .overlay(this.buildReaderPageRule(), { align: Alignment.Top })
  }

  @Builder
  buildOnlineTextPage(): void {
    Stack() {
      ReaderBackground({
        palette: this.palette,
        pattern: this.readingBackgroundPattern,
        bgImagePath: this.readingBackgroundImage,
        imageMode: this.readingBackgroundMode,
        overlayAlpha: this.overlayAlpha
      })
      EpubPageBackground({ style: this.currentEpubStyle() })
      Column() {
        this.buildReaderHeader()

        Column() {
          if (this.pageTurnMode === PageTurnMode.Vertical) {
            ReaderContinuousComponent({
              getComments: (index: number): ReaderParagraphComment[] => this.visibleParagraphComments(index),
              onComment: (index: number, comment: ReaderParagraphComment): void => this.openParagraphComment(index, comment),
              getEpubStyle: (index: number, offset: number): EpubPageStyle => this.epubStyle(index, offset),
              onReadFrom: (chapter: number, offset: number): void => { this.readFromParagraph(chapter, offset); },
              onExcerpt: (chapter: number, start: number, end: number, text: string): void => { this.saveExcerpt(chapter, start, end, text); },
              onAi: (chapter: number, action: ReaderAiAction, text: string): void => this.openReaderAi(chapter, action, text),
              selectionEnabled: !this.readerBarVisible && !this.showChapterSheet && !this.showSourceSwitch && !this.showSettingsSheet && !this.showSpeechSheet && !this.showBookmarkSheet && !this.showCommentSheet && !this.showAiSheet && !this.showReplaceSheet && !this.showReaderMenu,
              onSelectionChange: (active: boolean): void => { this.selectingText = active; },
              selectionRevision: this.textSelectionRevision,
              tapRegions: this.tapRegions,
          tapLeftPercent: this.tapLeftPercent,
          tapRightPercent: this.tapRightPercent,
          tapTopPercent: this.tapTopPercent,
          tapBottomPercent: this.tapBottomPercent,

              keyTurnRequest: this.keyTurnRequest,
              autoScrollReady: this.autoScrollReady, autoScrollSpeed: this.autoScrollSpeed,
              speechState: this.speechState,
              followOffset: this.speechBrowsing || this.speechNavigationPending || this.speechScrollPending || this.selectingText ? -1 : this.speechFollowOffset,
              revision: this.continuousRevision, chapterIndex: this.currentResourceIndex,
              content: this.onlineTextContent, charOffset: this.currentOnlineTextCharOffset(),
              chapterCount: this.book?.chapters.length ?? 0,
              fontSize: this.fontSize, lineHeight: this.lineHeight, paragraphSpacing: this.paragraphSpacing, palette: this.palette,
              headingLayout: this.headingLayout, chapterHeadingVisible: this.chapterHeadingVisible, chapterHeadingSize: this.chapterHeadingSize, chapterHeadingStyle: this.chapterHeadingStyle,
              letterSpacing: this.letterSpacing, dialogueHighlight: this.dialogueHighlight, dialogueHighlightColor: this.dialogueHighlightColor, speechMark: this.speechMark, speechMarkColor: this.speechMarkColor,
              textAlignment: this.textAlignment,
              fontFamily: this.fontFamily, fontWeight: this.fontWeight,
              bookId: this.bookId,
              topGestureInset: 0,
              getContent: async (index: number): Promise<string> => {
                if (this.book === null) throw new Error('Reader book unavailable');
                return this.getOnlineTextChapterContent(this.book, index);
              },
              getTitle: (index: number): string => this.chapterTitle(index),
              getKey: (index: number): string => `${this.bookId}:${this.book?.chapters[index]?.id ?? index}`,
              onPosition: (index: number, offset: number, content: string, persist: boolean): void =>
                this.updateContinuousPosition(index, offset, content, persist),
              onCenterTap: (): void => this.toggleReaderBar(),
              onScrollStart: (): void => this.beginContinuousSpeechTurn(),
              onPageTurn: (): void => this.playPageTurnHaptic(),
              onForwardEnd: (): void => this.stopAutoPage(),
              onAutoPageDelay: (): void => this.autoPage.restart()
            })
          } else {
            Row() {
              this.buildReaderColumn(0)
              if (this.currentOnlineTextPageLayout().columns.length > 0) {
                Blank().width(READER_COLUMN_GAP).height('100%').hitTestBehavior(HitTestMode.None)
                this.buildReaderColumn(1)
              }
            }.width('100%').height('100%').alignItems(VerticalAlign.Top)
          }
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .clip(true)
        .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => this.handleReaderTextSizeChange(size))

        this.buildReaderFooter()
      }
      .width('100%')
      .height('100%')
      .padding({
        left: this.readerLeftPadding(),
        right: this.readerRightPadding(),
        // 只让正文避开系统栏；背景和翻页纸面始终使用完整视口，保持图片连续。
        top: this.readerTopInsetVp() + Math.max(0, this.marginTop - 12),
        bottom: this.readerTextBottomPaddingVp()
      })

    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildOnlineTextReader(): void {
    Stack() {
      if (this.pageTurnMode === PageTurnMode.Vertical) {
        this.buildOnlineTextPage()
      } else {
        ReaderPageTurnComponent({
          selectionActive: this.selectingText,
          tapRegions: this.tapRegions,
          tapLeftPercent: this.tapLeftPercent,
          tapRightPercent: this.tapRightPercent,
          tapTopPercent: this.tapTopPercent,
          tapBottomPercent: this.tapBottomPercent,

          safeLeft: this.leftSafeVp, safeRight: this.rightSafeVp,
          safeTop: this.readerTopInsetVp() + Math.max(0, this.marginTop - 12) + this.readerHeaderHeight(),
          safeBottom: this.readerTextBottomPaddingVp(),
          footerHeight: this.readerFooterHeight(),
          keyTurnRequest: this.keyTurnRequest,
          mode: this.pageTurnMode,
          spread: this.useReaderColumns(),
          nativePagePreview: true,
          stableSurface: this.readingBackgroundImage.length > 0 || this.currentEpubStyle().image.length > 0 ||
            this.pageHasImage(this.currentOnlineTextPageLayout()),
          prewarmSnapshot: this.canPrewarmOnlineTextPage(),
          snapshotRevision: this.onlineTextSnapshotKey(),
          revision: this.onlineTextTurnRevision(),
          paperColor: this.palette.background,
          pageContent: (): void => this.buildOnlineTextPage(),
          onActiveChanged: (active: boolean): void => this.readerTurnActiveChanged(active),
          onPrepare: (forward: boolean, beforeImagePreview?: () => Promise<void>): Promise<boolean> =>
            this.prepareOnlineTextTurn(forward, beforeImagePreview),
          onTurnFeedback: (forward: boolean): void => this.playOnlineTextTurnHaptic(forward),
          onConfirm: (): void => { this.onlineTextTurnConfirmed = true; },
          onComplete: (commit: boolean): void => this.completeOnlineTextTurn(commit),
          onCenterTap: (): void => this.toggleReaderBar()
        })
      }
      if (this.onlineTextLoading && !this.onlineTextTurnLoading) {
        Column({ space: AppSpace.Sm }) {
          InfinityLoadingIndicator({ indicatorSize: 48 })
          this.buildLoadingHints(this.chapterTitle(this.jumpingResourceIndex))
        }
        .width('100%')
        .height('100%')
        .padding({ left: AppSpace.Xl, right: AppSpace.Xl })
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.palette.scrim)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildChapterSheet(): void {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column({ space: AppSpace.Xs }) {
      Row() {
        Text($r('app.string.reader_chapters'))
          .fontSize(18)
          .fontColor($r('sys.color.font_primary'))
          .fontWeight(FontWeight.Bold)
        Blank()
        if (this.isOnlineTextBook()) {
          Button(this.fullTextSearch ? $r('app.string.reader_chapters') : $r('app.string.reader_fulltext_search'))
            .fontSize(AppFont.Caption).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
            .onClick((): void => { this.fullTextSearch = !this.fullTextSearch; })
            .id('reader-fulltext-toggle')
        }
        Button($r('app.string.chapter_total_switch_text', this.book?.chapters.length ?? 0))
          .fontSize(AppFont.Caption).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
          .onClick((): void => {
            this.chapterSegmented = !this.chapterSegmented;
            this.chapterListOffsetFromCurrent = 0;
            if (!this.chapterSegmented && this.chapterQuery.length === 0) this.scrollChapterListToCurrent();
          })
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(18).fontColor([$r('sys.color.font_secondary')])
        }.width(36).height(36).backgroundColor(Color.Transparent)
          .accessibilityText($r('app.string.common_close')).id('reader-chapters-close')
          .onClick((): void => this.closeChapterSheet())
      }
      .width('100%')
      .padding({ left: 16, right: 8, top: 4 })

      if (this.fullTextSearch && this.showChapterSheet) {
        ReaderFullTextSearchPanel({ book: this.book,
          read: (index: number): Promise<string> => this.book === null ? Promise.resolve('') :
            this.getRawOnlineTextChapterContent(this.book, index),
          onSelect: (match: ReaderSearchMatch): void => { this.selectSearchMatch(match); }
        }).layoutWeight(1)
      } else {
      ChapterSheetActions({
        descending: this.chapterDescending,
        onOrder: (): void => this.toggleChapterOrder(),
        onTop: (): void => {
          this.chapterTopRequest++;
          this.chapterPositionGeneration++;
          if (!this.chapterSegmented && this.chapterDataSource.totalCount() > 0) this.chapterListScroller.scrollToIndex(0, false, ScrollAlign.START);
        },
        onBottom: (): void => {
          this.chapterBottomRequest++;
          this.chapterPositionGeneration++;
          if (!this.chapterSegmented && this.chapterDataSource.totalCount() > 0) this.chapterListScroller.scrollToIndex(this.chapterDataSource.totalCount() - 1, false, ScrollAlign.END);
        }
      })

      Search({ value: this.chapterQuery, placeholder: $r('app.string.reader_search_chapters') })
        .onChange((query: string): void => this.filterReaderChapters(query))
        .fontColor($r('sys.color.font_primary'))
        .placeholderColor($r('sys.color.font_tertiary'))
        .searchIcon({ size: 18, color: $r('sys.color.font_secondary') })
        .height(40)
        .borderRadius(AppRadius.Lg)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .margin({ left: AppSpace.Lg, right: AppSpace.Lg, top: 0, bottom: 0 })
      if (this.chapterSegmented) {
        ChapterSegmentGrid({
          readChapterIds: this.readChapterIds,
          highlightCurrent: false,
          book: this.book, topRequest: this.chapterTopRequest, bottomRequest: this.chapterBottomRequest,
          chapters: this.book?.chapters ?? [],
          currentId: this.book?.chapters[this.currentResourceIndex]?.id ?? '',
          keyword: this.chapterQuery,
          descending: this.chapterDescending,
          onSelect: (chapter: Chapter): void => { this.selectChapter(chapter); }
        }).layoutWeight(1)
      } else {
      if (this.chapterDataSource.totalCount() === 0) {
        Text($r('app.string.reader_no_matching_chapters'))
          .fontColor($r('sys.color.font_secondary'))
          .padding(AppSpace.Md)
      }
      List({ space: 0, scroller: this.chapterListScroller }) {
        LazyForEach(this.chapterDataSource, (chapter: Chapter) => {
          ListItem() {
            Row({ space: AppSpace.Sm }) {
              Column({ space: AppSpace.Xxs }) {
                Text(chapter.title)
                  .fontSize(AppFont.BodyL)
                  .fontColor(!this.isCurrentChapter(chapter) && this.readChapterIds.has(chapter.id) ?
                    $r('sys.color.font_secondary') : $r('sys.color.font_primary'))
                  .fontWeight(FontWeight.Normal)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (this.isCurrentChapter(chapter)) {
                SymbolGlyph($r('sys.symbol.scope'))
                  .fontSize(18)
                  .fontColor([AppColor.Brand])
              }
              ChapterCacheIndicator({ book: this.book, chapter: chapter })
            }
            .width('100%')
            .constraintSize({ minHeight: READER_CHAPTER_ROW_HEIGHT })
            .padding({ left: AppSpace.Lg, right: AppSpace.Lg, top: AppSpace.Sm, bottom: AppSpace.Sm })
            .backgroundColor(Color.Transparent)
            .onClick((): void => {
              this.selectChapter(chapter);
            })
          }
        }, (chapter: Chapter) => this.chapterStableKey(chapter))
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ bottom: AppSpace.Sm })
      .scrollBar(BarState.On)
      .cachedCount(8)
      .onScrollIndex((firstIndex: number, lastIndex: number): void => {
        const centerIndex = (firstIndex + lastIndex) / 2;
        this.chapterListOffsetFromCurrent =
          (centerIndex - (this.book ? PreferenceService.chapterDisplayIndex(this.book, this.currentResourceIndex) : 0)) * READER_CHAPTER_ROW_HEIGHT;
      })
      }
      }
      }
      .width('100%')
      .height('100%')

      if (!this.fullTextSearch && this.shouldShowChapterJumpButton()) {
        Row({ space: AppSpace.Xs }) {
          SymbolGlyph($r('sys.symbol.scope'))
            .fontSize(16)
            .fontColor(['#FFFFFF'])
          Text($r('app.string.reader_back_to_current_chapter'))
            .fontSize(AppFont.Caption)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Medium)
        }
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .borderRadius(22)
        .backgroundColor(AppColor.Brand)
        .shadow({ radius: 12, color: '#33000000', offsetY: 4 })
        .margin({ right: AppSpace.Lg, bottom: AppSpace.Lg })
        .onClick((): void => {
          this.jumpToCurrentChapter();
        })
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.scale({ x: 0.8, y: 0.8 }))
          .animation({ curve: curves.springMotion(0.4, 0.9) }))
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildOriginalPage(): void {
    Stack() {
    EpubOriginalReader({ request: this.epubOriginalRequest, commands: this.epubOriginalCommands,
      paged: this.pageTurnMode !== PageTurnMode.Vertical,
      spread: this.useReaderColumns(), forceDark: this.palette.isDark,
      viewportWidth: this.readerViewportWidthVp, viewportHeight: this.readerViewportHeightVp,
      paperColor: this.epubOriginalPaper,
      insetTop: this.readerTopInsetVp() + this.readerHeaderHeight() + 8,
      insetBottom: this.readerTextBottomPaddingVp() + this.readerFooterHeight(),
      insetLeft: this.leftSafeVp + 20, insetRight: this.rightSafeVp + 20,
      tapRegions: this.tapRegions, tapLeftPercent: this.tapLeftPercent, tapRightPercent: this.tapRightPercent,
      tapTopPercent: this.tapTopPercent, tapBottomPercent: this.tapBottomPercent,
      onPreview: (chapter: number, page: number, count: number): void => {
        this.epubOriginalPreviewChapter = this.readerTurnActive ? chapter : -1;
        this.epubOriginalPage = Math.max(0, page); this.epubOriginalPageCount = Math.max(1, count);
      },
      onPosition: (chapter: number, offset: number, page: number, count: number): void =>
        this.updateOriginalPosition(chapter, offset, page, count),
      onChapterEdge: (forward: boolean): void => { this.originalChapterEdge(forward); },
      adjacent: (forward: boolean, chapter: number, notify: boolean): Promise<EpubOriginalRequest | null> =>
        this.originalAdjacentRequest(forward, chapter, notify),
      onChapter: (request: EpubOriginalRequest): void => this.commitOriginalChapter(request),
      onSelectionChange: (active: boolean): void => { this.selectingText = active; },
      onNote: (chapter: number, comments: ReaderCommentMessages): void => this.openOriginalComment(chapter, comments),
      onExcerpt: (chapter: number, start: number, end: number, text: string): void => { this.saveExcerpt(chapter, start, end, text); },
      onAi: (chapter: number, action: ReaderAiAction, text: string): void => this.openReaderAi(chapter, action, text),
      onAppearance: (background: string, foreground: string): void => {
        this.epubOriginalPaper = background; this.epubOriginalInk = foreground;
        this.syncReaderStatusBarColor();
      },
      onCenterTap: (): void => this.toggleReaderBar(),
      onTurn: (): void => { this.beginContinuousSpeechTurn(); this.playPageTurnHaptic(); this.autoPage.restart(); },
      onFailure: (): void => { this.originalReaderFailed(); }
    }).width('100%').height('100%')
    // None 只跳过容器自身，撑满正文的 Blank 仍会截住 Web 的滚动和点击。
    Column() {
      Column() { this.buildReaderHeader() }
        .width('100%').padding({ left: this.readerLeftPadding(), right: this.readerRightPadding() })
      Blank().layoutWeight(1)
      Column() { this.buildReaderFooter() }
        .width('100%').padding({ left: this.readerLeftPadding(), right: this.readerRightPadding() })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.BLOCK_DESCENDANTS)
      .padding({ top: this.readerTopInsetVp(), bottom: this.readerTextBottomPaddingVp() })
    }.width('100%').height('100%').backgroundColor(this.epubOriginalPaper)
  }

  @Builder
  private buildOriginalReader(): void {
    if (this.pageTurnMode === PageTurnMode.Vertical) {
      this.buildOriginalPage()
    } else {
      ReaderPageTurnComponent({
        selectionActive: this.selectingText, ignoreChildGestures: true,
        tapRegions: this.tapRegions, tapLeftPercent: this.tapLeftPercent, tapRightPercent: this.tapRightPercent,
        tapTopPercent: this.tapTopPercent, tapBottomPercent: this.tapBottomPercent,
        safeLeft: this.leftSafeVp, safeRight: this.rightSafeVp,
        safeTop: this.readerTopInsetVp() + this.readerHeaderHeight(), safeBottom: this.bottomSafeVp,
        keyTurnRequest: this.keyTurnRequest, mode: this.pageTurnMode,
        spread: this.useReaderColumns(), footerHeight: this.readerFooterHeight(),
        stableSurface: true,
        prewarmSnapshot: !this.readerBarVisible && !this.selectingText && !this.speechState.active,
        snapshotRevision: `${this.epubOriginalRequest.chapter}:${this.epubOriginalPage}:${this.epubOriginalPageCount}:` +
          `${this.epubOriginalPaper}:${this.epubOriginalInk}:${this.cornerText(0)}:${this.cornerText(1)}:${this.cornerText(2)}:${this.cornerText(3)}`,
        paperColor: this.epubOriginalPaper, pageContent: (): void => this.buildOriginalPage(),
        onPrepare: (forward: boolean): Promise<boolean> => this.prepareOriginalTurn(forward),
        onActiveChanged: (active: boolean): void => this.readerTurnActiveChanged(active),
        onTurnFeedback: (): void => this.playPageTurnHaptic(),
        onComplete: (commit: boolean): Promise<void> => this.completeOriginalTurn(commit),
        onContentTap: (x: number, y: number): Promise<boolean> => this.epubOriginalCommands.openLinkAt(x, y),
        onContentPanStart: (x: number, y: number, dx: number, dy: number): Promise<boolean> => this.epubOriginalCommands.beginPan(x, y, dx, dy),
        onCenterTap: (): void => this.toggleReaderBar()
      })
    }
  }

  @Builder
  buildSettingsSheet(): void {
    ReaderSettingsSheet({
      epubOriginalAvailable: this.epubOriginalTheme !== null,
      epubOriginalEnabled: this.epubOriginalEnabled, epubOriginalSwitching: this.epubOriginalSwitching,
      epubOriginalBookTitle: this.book?.title ?? '',
      onEpubOriginalSelect: (): void => { this.selectEpubOriginal(true); },
      autoPageSeconds: this.autoPageSeconds, autoPageRunning: this.autoPageRunning, autoPagePaused: this.autoPagePaused,
      autoScrolling: this.isAutoScrollMode(), autoScrollSpeed: this.autoScrollSpeed,
      onAutoScrollSpeed: (speed: number): void => this.setAutoScrollSpeed(speed),
      autoPageAvailable: this.autoPageAvailable(),
      onAutoPageInterval: (seconds: number): void => this.setAutoPageInterval(seconds),
      onAutoPageToggle: (): void => this.toggleAutoPage(),
      supportsSpeech: this.isOnlineTextBook(),
      onSpeechSettings: (): void => { this.openSpeechSheet(); },
      fontPanel: this.fontPanel, fontWeight: this.previewFontWeight || this.fontWeight,
      fonts: this.importedFonts, fontPath: this.fontPath,
      onSelectFont: (font: ReaderImportedFont): void => this.selectReaderFont(font),
      onDeleteFont: (font: ReaderImportedFont): void => { this.deleteReaderFont(font); },
      fontFamily: this.fontFamily, fontName: this.fontName, screenOnMinutes: this.screenOnMinutes,
      onWeightChange: (weight: number, commit: boolean): void => {
        this.previewFontWeight = TextReadingSettings.normalizeFontWeight(weight);
        if (commit) {
          this.fontWeight = this.previewFontWeight;
          this.previewFontWeight = 0;
          this.cancelReaderSettingsRefresh();
          this.applyAppTypography(); this.saveReadingSettings();
        }
      },
      customThemes: this.customThemes,
      customThemeIndex: this.customThemeIndex,
      effectiveThemeId: this.effectiveThemeId,
      onCustomThemeSave: (theme: ReaderCustomTheme): Promise<boolean> => this.handleCustomThemeSave(theme),
      onCustomThemeSelect: (slot: number): void => { this.handleCustomThemeSelect(slot); },
      supportsImageMode: this.isOnlineTextBook(),
      onPickFont: (): void => { this.pickReaderFont(); },
      onSystemFont: (): void => {
        this.fontFamily = ''; this.fontPath = ''; this.fontName = '';
        this.applyAppTypography(); this.saveReadingSettings();
      },
      onScreenOnChange: (minutes: number): void => {
        this.screenOnMinutes = minutes; this.screenOn.configure(minutes); this.saveReadingSettings();
      },
      fontSize: this.previewFontSize || this.fontSize,
      lineHeight: this.previewLineHeight || this.lineHeight,
      paragraphSpacing: this.previewParagraphSpacing >= 0 ? this.previewParagraphSpacing : this.paragraphSpacing,
      paragraphSpacingEnabled: this.isOnlineTextBook(),
      bodyColor: this.bodyColor,
      onBodyColor: (color: string): void => { this.bodyColor = color; this.refreshPalette(); this.saveReadingSettings(); },
      headerStyle: this.headerStyle, footerStyle: this.footerStyle, headingLayout: this.headingLayout,
      onRegionStyle: (region: string, style: ReaderRegionStyle): void => {
        if (region === 'header') this.headerStyle = style;
        if (region === 'footer') this.footerStyle = style;
        if (region === 'heading') this.headingLayout = style;
        this.applyAppTypography();
        this.saveReadingSettings();
      },
      chapterHeadingVisible: this.chapterHeadingVisible,
      chapterHeadingSize: this.previewChapterHeadingSize || this.chapterHeadingSize,
      onChapterHeadingVisibleChange: (visible: boolean): void => {
        this.chapterHeadingVisible = visible;
        this.applyAppTypography(); this.saveReadingSettings();
      },
      onChapterHeadingSizeChange: (value: number, commit: boolean): void => {
        this.previewChapterHeadingSize = TextReadingSettings.normalizeChapterHeadingSize(value);
        if (!commit) return;
        this.chapterHeadingSize = this.previewChapterHeadingSize;
        this.previewChapterHeadingSize = 0;
        this.cancelReaderSettingsRefresh();
        this.applyAppTypography(); this.saveReadingSettings();
      },
      letterSpacing: this.previewLetterSpacing ?? this.letterSpacing,
      onLetterSpacingChange: (value: number, commit: boolean): void => {
        const spacing = TextReadingSettings.normalizeLetterSpacing(value);
        this.previewLetterSpacing = spacing;
        if (!commit) return;
        this.letterSpacing = spacing;
        this.previewLetterSpacing = undefined;
        this.cancelReaderSettingsRefresh();
        this.applyAppTypography();
        this.saveReadingSettings();
      },
      onParagraphSpacingChange: (value: number, commit: boolean): void => {
        this.handleParagraphSpacingChange(value, commit);
      },
      themeId: this.themeId,
      pattern: this.readingBackgroundPattern,
      bgImagePath: this.readingBackgroundImage,
      imageMode: this.readingBackgroundMode,
      overlayAlpha: this.overlayAlpha,
      tapRegions: this.tapRegions,
          tapLeftPercent: this.tapLeftPercent,
          tapRightPercent: this.tapRightPercent,
          tapTopPercent: this.tapTopPercent,
          tapBottomPercent: this.tapBottomPercent,

      showChapterBar: this.showChapterBar,
      showBrightnessBar: this.showBrightnessBar,
      showParagraphComments: this.showParagraphComments,
      showHeader: this.showHeader,
      cornerLayout: this.cornerLayout,
      onCornerChange: (corner: number, content: number): void => {
        this.cornerLayout = ReaderCornerLayout.swap(this.cornerLayout, corner, content);
        this.applyReadingSettings();
        this.saveReadingSettings();
      },
      showFooter: this.showFooter,
      showPageRules: this.showPageRules,
      showChapterTitle: this.showChapterTitle,
      showPageNumber: this.showPageNumber,
      showChapterNumber: this.showChapterNumber,
      showBookName: this.showBookName,
      onTapSizeChange: (edge: string, value: number, commit: boolean): void => {
        if (edge === 'left') this.tapLeftPercent = ReaderTapPolicy.percent(value, this.tapRightPercent);
        if (edge === 'right') this.tapRightPercent = ReaderTapPolicy.percent(value, this.tapLeftPercent);
        if (edge === 'top') this.tapTopPercent = ReaderTapPolicy.percent(value, this.tapBottomPercent);
        if (edge === 'bottom') this.tapBottomPercent = ReaderTapPolicy.percent(value, this.tapTopPercent);
        if (commit) this.saveReadingSettings();
      },
      onResetTapAreas: (): void => {
        this.tapLeftPercent = 33; this.tapRightPercent = 33;
        this.tapTopPercent = 33; this.tapBottomPercent = 33;
        this.tapRegions = ReaderTapPolicy.DEFAULT; this.saveReadingSettings();
      },
      onChromeChange: (field: string, enabled: boolean): void => {
        if (field === 'showParagraphComments') {
          this.showParagraphComments = enabled;
          this.repaginateOnlineText();
          this.saveReadingSettings();
          return;
        }
        if (field === 'showPageRules') {
          this.showPageRules = enabled;
          this.saveReadingSettings();
          return;
        }
        if (field === 'showBrightnessBar') this.showBrightnessBar = enabled;
        if (field === 'showChapterBar') this.showChapterBar = enabled;
        if (field === 'showHeader') this.showHeader = enabled;
        if (field === 'showFooter') this.showFooter = enabled;
        if (field === 'showChapterTitle') this.showChapterTitle = enabled;
        if (field === 'showPageNumber') this.showPageNumber = enabled;
        if (field === 'showChapterNumber') this.showChapterNumber = enabled;
        if (field === 'showBookName') this.showBookName = enabled;
        this.applyReadingSettings(); this.saveReadingSettings();
      },
      onTapRegionsChange: (value: string): void => {
        this.tapRegions = ReaderTapPolicy.normalize(value);
        this.saveReadingSettings();
      },
      volumeKeyPageTurn: this.volumeKeyPageTurn,
      onVolumeKeyPageTurnChange: (enabled: boolean): void => {
        this.volumeKeyPageTurn = enabled;
        this.saveReadingSettings();
      },
      smartKeyPageTurn: this.smartKeyPageTurn,
      smartKeySupported: this.smartKeySupported,
      onSmartKeyPageTurnChange: (enabled: boolean): void => {
        this.smartKeyPageTurn = enabled;
        this.saveReadingSettings();
      },
      pageTurnMode: this.pageTurnMode,
      pageTurnHaptic: this.pageTurnHaptic,
      onPageTurnHapticChange: (value: string): void => {
        this.pageTurnHaptic = TextReadingSettings.normalizePageTurnHaptic(value);
        this.saveReadingSettings();
        ReaderHapticService.play(this.pageTurnHaptic);
      },
      showReadingStatus: this.showReadingStatus,
      alwaysShowStatusBar: this.alwaysShowStatusBar,
      onStatusBarChange: (enabled: boolean): void => {
        this.alwaysShowStatusBar = enabled;
        this.applyReadingSettings();
        this.syncReaderStatusBar();
        this.saveReadingSettings();
      },
      palette: this.palette,
      followSystemTheme: this.followSystemTheme,
      linkedHorizontalMargins: this.useReaderColumns(),
      marginLeft: this.useReaderColumns() ? Math.max(this.marginLeft, this.marginRight) : this.marginLeft,
      marginRight: this.useReaderColumns() ? Math.max(this.marginLeft, this.marginRight) : this.marginRight,
      marginTop: this.marginTop, marginBottom: this.marginBottom,
      marginTopMax: this.marginTopMax,
      onFollowSystemChange: (enabled: boolean): void => {
        this.followSystemTheme = enabled;
        this.refreshPalette();
        this.applyAppTypography();
        this.saveReadingSettings();
      },
      onMarginChange: (edge: string, value: number, commit: boolean): void => {
        this.handleMarginChange(edge, value, commit);
      },
      onFontSizeChange: (value: number, commit: boolean): void => {
        this.handleFontSizeChange(value, commit);
      },
      onLineHeightChange: (value: number, commit: boolean): void => {
        this.handleLineHeightChange(value, commit);
      },
      onThemeChange: (themeId: string): void => {
        this.handleThemeChange(themeId);
      },
      textAlignment: this.textAlignment,
      onTextAlignmentChange: (value: string): void => {
        this.textAlignment = TextReadingSettings.normalizeTextAlignment(value);
        this.applyAppTypography(); this.saveReadingSettings();
      },
      onPageTurnModeChange: (mode: string): void => {
        this.handlePageTurnModeChange(mode);
      },
      onReadingStatusChange: (enabled: boolean): void => {
        this.showReadingStatus = enabled;
        this.applyReadingSettings();
        this.saveReadingSettings();
      },
      onPickImage: (): Promise<string> => this.pickBackgroundImage(),
      onDiscardImage: (path: string): void => this.discardBackgroundImage(path),
      onResetDefaults: (): void => {
        this.handleResetDefaults();
      },
      onClose: (): void => {
        this.closeSettingsSheet();
      }
    })
      .width('100%')
      .height('100%')
  }

  @Builder
  buildLoadingHints(chapterTitle: string) {
    Column({ space: AppSpace.Sm }) {
      Text($r('app.string.reader_loading'))
        .fontSize(AppFont.BodyL)
        .fontColor(Color.White)
      if (chapterTitle) {
        Text(chapterTitle)
          .fontSize(AppFont.BodyL)
          .fontColor(Color.White)
          .maxLines(2)
          .textAlign(TextAlign.Center)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    // 只反色加载圈下方的提示文字，适配实际底色和自定义图片。
    .blendMode(BlendMode.DIFFERENCE, BlendApplyType.OFFSCREEN)
  }

  @Builder
  buildLoadingState() {
    Column({ space: AppSpace.Sm }) {
      InfinityLoadingIndicator({ indicatorSize: 48 })
      this.buildLoadingHints(this.currentChapterTitle)
    }
    .width('100%')
    .height('100%')
    .padding({ left: AppSpace.Xl, right: AppSpace.Xl })
    .justifyContent(FlexAlign.Center)
    // 背景由 ReaderBackground 铺
  }

  @Builder
  buildErrorState() {
    Column({ space: AppSpace.Md }) {
      SymbolGlyph($r('sys.symbol.exclamationmark_circle'))
        .fontSize(42)
        .fontColor([AppColor.Brand])
      Text(this.readerError)
        .fontSize(AppFont.Body)
        .fontColor($r('sys.color.font_secondary'))
        .textAlign(TextAlign.Center)
        .maxLines(3)
      Button($r('app.string.common_retry'))
        .height(44)
        .fontSize(AppFont.Body)
        .fontColor('#FFFFFF')
        .backgroundColor(AppColor.Brand)
        .onClick(() => this.retryReader())
    }
    .width('100%')
    .height('100%')
    .padding({ left: AppSpace.Xl, right: AppSpace.Xl })
    .justifyContent(FlexAlign.Center)
    // 背景由 ReaderBackground 铺
  }
}
