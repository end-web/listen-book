import { ComicReaderAppearance } from '../model/ComicReaderAppearance';
import { PipSubtitleAppearance } from '../model/PipSubtitle';
import { PlatformCompat } from '../utils/PlatformCompat';
import { GeneralSettings } from '../model/GeneralSettings';
import { AudioCacheNetworkPolicy } from './AudioCacheNetworkPolicy';
import { BookPresentation, BookPresentationEdit } from '../model/BookPresentation';
import lazy { MembershipService } from './MembershipService';
import { MembershipState } from '../model/MembershipState';
import { preferences } from '@kit.ArkData';
import { i18n } from '@kit.LocalizationKit';
import { ReadingSessionService } from './ReadingSessionService';
import { application, common, ConfigurationConstant, Want } from '@kit.AbilityKit';
import { emitter } from '@kit.BasicServicesKit';
import { Book, Chapter } from '../model/Book';
import { AppAppearance } from '../model/AppAppearance';
import { AppThemeSelection } from '../model/AppThemeBundle';
import { ThemeBundles } from '../theme/ThemeBundles';
import { ThemePackageService } from './ThemePackageService';
import { LibrarySyncValue, LibrarySyncModel, LibrarySyncHistory, LIBRARY_SYNC_CHANGED } from './sync/LibrarySyncModel';

/** 书架收藏变化事件：加入、移出或最近阅听顺序变化后触发。 */
export const EVT_FAVORITES_CHANGED = 'app.favorites.changed';
export const EVT_SHELF_SOURCE_VISIBILITY_CHANGED = 'app.shelf.sourceVisibility.changed';
export const EVT_HOME_SOURCE_CHANGED = 'app.home.source.changed';
export const EVT_JIANJIAN_COMPANION_CHANGED = 'app.jianjian.companion.changed';

/**
 * 本地持久化：书架 / 播放历史 / 设置
 */
const STORE_NAME = 'listenbook_prefs';
const KEY_FAVORITES = 'favorite_book_ids';
const KEY_PINNED_FAVORITES = 'pinned_favorite_book_ids';
const KEY_SHELF_STATUS_FILTER = 'shelf_status_filter';
const KEY_RECORD_HEATMAP_EXPANDED = 'record_heatmap_expanded';
const KEY_HISTORY = 'play_history';
const KEY_LAST_PLAYED = 'last_played';
const KEY_COLOR_MODE = 'color_mode';
const KEY_APP_LANGUAGE = 'app_language';
const KEY_MATERIAL_STYLE = 'material_style';
const KEY_ACCENT_COLOR = 'accent_color';
const KEY_THEME_SELECTION = 'app_theme_preferences';
const KEY_IMPORTED_BOOKS = 'imported_books';
const KEY_DEFAULT_TAB = 'default_tab';
const KEY_JIANJIAN_COMPANION_ENABLED = 'jianjian_companion_enabled';
const KEY_AUTO_PLAY_ON_LAUNCH = 'auto_play_on_launch';
const KEY_COVER_SUPER_RESOLUTION = 'cover_super_resolution';
export const EVT_COVER_SUPER_RESOLUTION_CHANGED = 'app.cover.super_resolution.changed';
const KEY_AUDIO_INTERRUPT_MODE = 'audio_interrupt_mode';
const KEY_AUDIO_AUTO_RESUME = 'audio_auto_resume';
const KEY_AUDIO_FOCUS_MODE = 'audio_focus_mode_v2';
const KEY_AUDIO_COEXISTENCE_ENABLED = 'audio_coexistence_enabled';
const KEY_DEFAULT_PLAYBACK_SPEED = 'default_playback_speed';
const KEY_PRIVACY_AGREED_VERSION = 'privacy_agreed_version';
const KEY_HOME_GRID_COLUMNS = 'home_grid_columns';
const KEY_HOME_SOURCE_URL = 'home_source_url';
const KEY_HOME_SOURCE_MENU_COLUMNS = 'home_source_menu_columns';
const KEY_CACHED_BOOKS = 'cached_books_v1';
const KEY_PRELOAD_CHAPTERS = 'preload_chapters_count';
/** 搜索历史记录 */
const KEY_SEARCH_HISTORY = 'search_history_v1';
const KEY_SEARCH_CONCURRENCY = 'search_concurrency';
const MAX_SEARCH_HISTORY = 20;
/** 卡片侧持久化的播放快照(由主进程写,FormExtensionAbility 读) */
const KEY_WIDGET_PLAYER_SNAPSHOT = 'widget_player_snapshot_v1';
/** 已添加的卡片 formId 集合(按卡片名分桶) */
const KEY_WIDGET_FORM_IDS = 'widget_form_ids_v1';
/** 每本书独立的最新播放进度,key = `${KEY_PROGRESS_PREFIX}${bookId}` */
const KEY_PROGRESS_PREFIX = 'progress_v1_';
/** 每本书的章节级播放进度,key = `${KEY_CHAPTER_PROGRESS_PREFIX}${bookId}` */
const KEY_CHAPTER_PROGRESS_PREFIX = 'chapter_progress_v1_';
const MAX_CHAPTER_PROGRESS_PER_BOOK = 200;
/** 每本书独立的跳过头尾设置,key = `${KEY_SKIP_PREFIX}${bookId}`。
 *  独立小 KV,不再搭车缓存书索引——避免冷启动走 legacy/persistUnsafe 兜底分支时把 skip 丢掉。 */
const KEY_SKIP_PREFIX = 'skip_v1_';
/** 每本书独立的目录顺序(倒序)开关,key = `${KEY_TOC_ORDER_PREFIX}${bookId}`。
 *  与跳过头尾同思路:独立小 KV 作为权威来源,倒序时写 true,正序删 key 保持 store 干净。 */
const KEY_TOC_ORDER_PREFIX = 'toc_order_v1_';
/** 华为账号登录身份标识(UnionID/OpenID),JSON 持久化 */
const KEY_HW_ACCOUNT = 'hw_account_v1';

export enum AudioPlaybackMode {
  Default = 0,
  Coexistence = 1,
  AutoResume = 2
}

export interface PlayHistoryItem {
  bookId: string;
  chapterId: string;
  progressMs: number;
  updatedAt: number;
  chapterTitle?: string;
  durationMs?: number;
  sourceUrl?: string;
  bookUrl?: string;
}

export interface LastPlayedItem {
  bookId: string;
  chapterId: string;
  progressMs: number;
  chapterTitle?: string;
  durationMs?: number;
  speed?: number;
}

/** 每本书独立的跳过头尾设置(秒) */
export interface SkipConfig {
  skipIntro: number;
  skipOutro: number;
}

export class BookSkipBackup {
  bookId: string = '';
  skipIntro: number = 0;
  skipOutro: number = 0;
}

export class PreferenceBackupSnapshot {
  favorites: string[] = [];
  pinnedFavorites: string[] | undefined = undefined;
  history: PlayHistoryItem[] = [];
  lastPlayed: LastPlayedItem | null = null;
  progresses: PlayProgress[] = [];
  skipConfigs: BookSkipBackup[] = [];
  descendingBookIds: string[] | undefined = undefined;
  colorMode: number = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  materialStyle: number = 0;
  accentColor: string = '';
  themeSelection: AppThemeSelection | undefined = undefined;
  defaultTab: number = 0;
  autoPlayOnLaunch: boolean = false;
  audioInterruptMode: number = 0;
  audioAutoResume: boolean = true;
  audioFocusMode: number | undefined = undefined;
  audioCoexistenceEnabled: boolean = false;
  defaultPlaybackSpeed: number = 1;
  homeGridColumns: number = 3;
  preloadChapters: number = 3;
  searchConcurrency: number = 3;
  searchRecommendations: boolean = true;
}

/**
 * 单本书的最新播放进度。
 * 与 PlayHistoryItem 的差异:per-book 一书一槽,永不溢出 50 条上限,
 * 切书前 reset AVPlayer 之前必须先把这条落盘,确保切回时拿到的是最新进度。
 */
export interface PlayProgress {
  bookId: string;
  chapterId: string;
  chapterTitle: string;
  chapterIndex: number;
  positionMs: number;
  durationMs: number;
  updatedAt: number;
  speed?: number;
  sourceUrl?: string;
  bookUrl?: string;
}

/** 单个章节的独立播放进度，用于手动切回章节时续播。 */
export class ChapterPlayProgress {
  bookId: string = '';
  chapterId: string = '';
  positionMs: number = 0;
  durationMs: number = 0;
  updatedAt: number = 0;
}

/** 卡片侧需要的最小快照,主进程写,FormExtensionAbility 读后渲染 */
export interface WidgetPlayerSnapshot {
  playbackKind?: string;
  charOffset?: number;
  bookId: string;
  bookTitle: string;
  author: string;
  cover: string;
  chapterId: string;
  chapterTitle: string;
  progressMs: number;
  durationMs: number;
  isPlaying: boolean;
  updatedAt: number;
}

/** 卡片名 -> formId 列表 */
interface FormIdBucket {
  name: string;
  ids: string[];
}

/** 华为账号登录身份标识(端侧直接返回,无需后端) */
export class HwAccount {
  unionID: string = '';
  openID: string = '';
  nickName: string = '';
  /** 仅保存本地头像缓存文件名，不保存短期有效的头像 URL。 */
  avatarFile: string = '';
  /** 登录时间戳 */
  loginAt: number = 0;

  static isValid(account: HwAccount | null): boolean {
    return account !== null && typeof account.unionID === 'string' &&
      account.unionID.trim().length > 0 && account.unionID.length <= 256 &&
      typeof account.openID === 'string' && account.openID.trim().length > 0 && account.openID.length <= 256 &&
      typeof account.loginAt === 'number' && Number.isFinite(account.loginAt) && account.loginAt > 0;
  }
}

export class PreferenceService {
  static async setBookGroup(bookIds: string[], group: string, groups: string[] = []): Promise<void> {
    await PreferenceService.ensureStore();
    const names = Array.from(new Set(BookPresentation.groups.concat(groups).concat(group ? [group] : [])));
    await PreferenceService.saveBookPresentation(BookPresentation.assignGroup(bookIds, group), names);
  }

  static async setBookHidden(bookIds: string[], hidden: boolean): Promise<void> {
    await PreferenceService.ensureStore();
    await PreferenceService.saveBookPresentation(BookPresentation.assignHidden(bookIds, hidden), BookPresentation.groups.slice());
  }

  static async setAudioCacheWifiOnly(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('audio_cache_wifi_only', false);
    try { await store.put('audio_cache_wifi_only', enabled); await store.flush(); }
    catch (_error) { await store.put('audio_cache_wifi_only', previous); throw new Error('Audio cache policy save failed'); }
    GeneralSettings.current.audioCacheWifiOnly = enabled;
    AudioCacheNetworkPolicy.getInstance().refresh();
  }

  static async saveBookPresentation(edits: BookPresentationEdit[], groups: string[]): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previousEdits = store.getSync('book_presentation_v1', '[]');
    const previousGroups = store.getSync('shelf_groups_v1', '[]');
    const settings = GeneralSettings.current;
    const previousHidden = settings.hiddenShelfGroups;
    const previousAll = settings.showAllShelfGroup;
    const removed = BookPresentation.groups.filter((name: string): boolean => !groups.includes(name));
    const added = groups.filter((name: string): boolean => !BookPresentation.groups.includes(name));
    const previousOrder = store.getSync('shelf_collection_order', '[]');
    let nextOrder: string | undefined = undefined;
    if (removed.length > 0 || added.length > 0) {
      const order = BookPresentation.shelfGroupOrder(BookPresentation.groups,
        typeof previousOrder === 'string' ? previousOrder : '[]');
      const renamed = order.map((name: string): string =>
        removed.length === 1 && added.length === 1 && name === removed[0] ? added[0] : name);
      nextOrder = JSON.stringify(BookPresentation.shelfGroupOrder(groups, JSON.stringify(renamed)));
    }
    const hidden: string[] = JSON.parse(previousHidden);
    const nextHidden = hidden.map((name: string): string =>
      removed.length === 1 && added.length === 1 && name === removed[0] ? added[0] : name)
      .filter((name: string): boolean => groups.includes(name));
    const showAll = previousAll || (!settings.showUngroupedShelfGroup &&
      !groups.some((name: string): boolean => !nextHidden.includes(name)));
    try {
      await store.put('book_presentation_v1', JSON.stringify(edits));
      await store.put('shelf_groups_v1', JSON.stringify(groups));
      await store.put('hidden_shelf_groups', JSON.stringify(nextHidden));
      await store.put('show_all_shelf_group', showAll);
      if (nextOrder !== undefined) await store.put('shelf_collection_order', nextOrder);
      await store.flush();
    } catch (_error) {
      await store.put('book_presentation_v1', previousEdits);
      await store.put('shelf_groups_v1', previousGroups);
      await store.put('hidden_shelf_groups', previousHidden);
      await store.put('show_all_shelf_group', previousAll);
      if (nextOrder !== undefined) await store.put('shelf_collection_order', previousOrder);
      throw new Error('Book presentation save failed');
    }
    BookPresentation.edits = edits;
    BookPresentation.groups = groups;
    settings.hiddenShelfGroups = JSON.stringify(nextHidden);
    if (nextOrder !== undefined) settings.shelfCollectionOrder = nextOrder;
    settings.showAllShelfGroup = showAll;
    emitter.emit(EVT_FAVORITES_CHANGED);
  }

  private static async saveInteractionSwitch(key: string, enabled: boolean, fallback: boolean,
    apply: (selected: boolean) => void): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync(key, fallback) === true;
    if (enabled === previous) return;
    store.putSync(key, enabled);
    apply(enabled);
    try {
      await store.flush();
    } catch (error) {
      if (store.getSync(key, fallback) === enabled) {
        store.putSync(key, previous);
        apply(previous);
      }
      throw new Error(`Failed to save ${key}: ${String(error)}`);
    }
  }

  static setAdaptiveHandedness(enabled: boolean): Promise<void> {
    return PreferenceService.saveInteractionSwitch('adaptive_handedness', enabled, true,
      (selected: boolean): void => { GeneralSettings.current.adaptiveHandedness = selected; });
  }

  static async getAudioSubtitlesEnabled(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return store.getSync('audio_subtitles_enabled', false) === true &&
      await MembershipService.instance.hasCurrentEntitlement();
  }

  static async setAudioSubtitlesEnabled(enabled: boolean): Promise<void> {
    if (enabled && !await MembershipService.instance.hasCurrentEntitlement()) throw new Error('Membership required');
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('audio_subtitles_enabled', false);
    try {
      await store.put('audio_subtitles_enabled', enabled);
      await store.flush();
    } catch (error) {
      await store.put('audio_subtitles_enabled', previous);
      throw new Error(String(error));
    }
  }

  static async setSearchRecommendations(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('search_recommendations', true);
    try {
      await store.put('search_recommendations', enabled);
      await store.flush();
      GeneralSettings.current.searchRecommendations = enabled;
    } catch (error) {
      await store.put('search_recommendations', previous);
      throw new Error(`Failed to save search recommendations: ${String(error)}`);
    }
  }

  static normalizeMiniPlayerHideMinutes(minutes: number): number {
    return [-1, 0, 1, 5, 10, 20].includes(minutes) ? minutes : 0;
  }

  static async setSelectionMenu(order: string, hidden: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('reader_selection_menu', '');
    try {
      await store.put('reader_selection_menu', order + '|' + hidden);
      await store.flush();
      GeneralSettings.current.selectionMenuOrder = order;
      GeneralSettings.current.selectionMenuHidden = hidden;
    } catch (error) {
      await store.put('reader_selection_menu', previous);
      throw new Error(`Failed to save selection menu: ${String(error)}`);
    }
  }

  static async setMiniPlayerHideMinutes(minutes: number): Promise<void> {
    if (PreferenceService.normalizeMiniPlayerHideMinutes(minutes) !== minutes) {
      throw new Error('Invalid mini player hide duration');
    }
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('mini_player_hide_minutes', 0);
    try {
      await store.put('mini_player_hide_minutes', minutes);
      await store.flush();
      GeneralSettings.current.miniPlayerHideMinutes = minutes;
    } catch (error) {
      await store.put('mini_player_hide_minutes', previous);
      throw new Error(`Failed to save mini player hide duration: ${String(error)}`);
    }
  }

  static setSwipeSwitchTabs(enabled: boolean): Promise<void> {
    return PreferenceService.saveInteractionSwitch('swipe_switch_tabs', enabled, true,
      (selected: boolean): void => { GeneralSettings.current.swipeSwitchTabs = selected; });
  }

  static setRankingScrollFeedback(enabled: boolean): Promise<void> {
    return PreferenceService.saveInteractionSwitch('ranking_scroll_feedback', enabled, true,
      (selected: boolean): void => { GeneralSettings.current.rankingScrollFeedback = selected; });
  }

  static setAggregateHome(enabled: boolean): Promise<void> {
    return PreferenceService.saveInteractionSwitch('aggregate_home', enabled, false,
      (selected: boolean): void => { GeneralSettings.current.aggregateHome = selected; });
  }

  static async setJianjianCompanionEnabled(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous: boolean = store.getSync(KEY_JIANJIAN_COMPANION_ENABLED, false) === true;
    // 先响应显示，再异步落盘，避免 flush 延迟让开关看起来没有生效。
    GeneralSettings.current.jianjianCompanionEnabled = enabled;
    emitter.emit(EVT_JIANJIAN_COMPANION_CHANGED);
    try {
      await store.put(KEY_JIANJIAN_COMPANION_ENABLED, enabled);
      await store.flush();
    } catch (error) {
      GeneralSettings.current.jianjianCompanionEnabled = previous;
      emitter.emit(EVT_JIANJIAN_COMPANION_CHANGED);
      await store.put(KEY_JIANJIAN_COMPANION_ENABLED, previous);
      throw new Error(`Failed to save companion preference: ${String(error)}`);
    }
  }

  static async setJianjianNightCareEnabled(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = GeneralSettings.current.jianjianNightCareEnabled;
    GeneralSettings.current.jianjianNightCareEnabled = enabled;
    try {
      await store.put('jianjian_night_care', enabled);
      await store.flush();
    } catch (error) {
      GeneralSettings.current.jianjianNightCareEnabled = previous;
      await store.put('jianjian_night_care', previous);
      throw new Error('Failed to save night care preference');
    }
  }

  static async getComicVolumeKeyPageTurn(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return store.getSync('comic_volume_key_page_turn', false) === true;
  }

  static async getComicPageTurnHaptic(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_page_turn_haptic', 'none');
    return value === 'strong' || value === 'medium' || value === 'weak' ? value : 'none';
  }

  static async setComicPageTurnHaptic(value: string): Promise<void> {
    const level = value === 'strong' || value === 'medium' || value === 'weak' ? value : 'none';
    await PreferenceService.saveComicPreference('comic_page_turn_haptic', level, 'none');
  }

  static async getComicSmartKeyPageTurn(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return store.getSync('comic_smart_key_page_turn', false) === true;
  }

  static async setComicSmartKeyPageTurn(enabled: boolean): Promise<void> {
    await PreferenceService.saveComicPreference('comic_smart_key_page_turn', enabled, false);
  }

  static async setComicVolumeKeyPageTurn(enabled: boolean): Promise<void> {
    await PreferenceService.saveComicPreference('comic_volume_key_page_turn', enabled, false);
  }

  /** 翻页方式仅按书籍保存；未选择的书始终从滚动开始，不继承旧通用值。 */
  static async getComicReadingMode(bookId: string): Promise<number> {
    if (!bookId) return 0;
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_reading_mode_book_' + bookId, 0);
    return value === 1 || value === 2 || value === 3 || value === 4 ? value : 0;
  }

  static async getComicImagePreloadCount(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_image_preload_count', 5);
    return typeof value === 'number' && [0, 2, 5, 10, 20].includes(value) ? value : 5;
  }

  static async getComicPageLayout(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_page_layout', 1);
    return value === 0 || value === 2 ? value : 1;
  }

  static async getComicDisplayMode(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_display_mode', 0);
    return value === 1 || value === 2 || value === 3 ? value : 0;
  }

  static async setComicDisplayMode(mode: number): Promise<void> {
    if (![0, 1, 2, 3].includes(mode)) throw new Error('Invalid comic display mode');
    await PreferenceService.saveComicPreference('comic_display_mode', mode, 0);
  }

  static async getComicAppearance(): Promise<ComicReaderAppearance> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_appearance', '');
    return ComicReaderAppearance.decode(typeof value === 'string' ? value : '');
  }

  static async setComicAppearance(value: ComicReaderAppearance): Promise<void> {
    await PreferenceService.saveComicPreference('comic_appearance',
      JSON.stringify(ComicReaderAppearance.normalize(value)), '');
  }

  static async getComicTrimWhiteBorder(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return store.getSync('comic_trim_white_border', false) === true;
  }

  static async setComicTrimWhiteBorder(enabled: boolean): Promise<void> {
    await PreferenceService.saveComicPreference('comic_trim_white_border', enabled, false);
  }

  static async setComicPageLayout(layout: number): Promise<void> {
    if (![0, 1, 2].includes(layout)) throw new Error('Invalid comic page layout');
    await PreferenceService.saveComicPreference('comic_page_layout', layout, 1);
  }

  static async getComicPageOverlap(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_page_overlap', 10);
    return typeof value === 'number' && [0, 10, 20, 30].includes(value) ? value : 10;
  }

  static async setComicPageOverlap(overlap: number): Promise<void> {
    if (![0, 10, 20, 30].includes(overlap)) throw new Error('Invalid comic page overlap');
    await PreferenceService.saveComicPreference('comic_page_overlap', overlap, 10);
  }

  static async getComicTranslationDirection(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_translation_direction', 'ja-zh');
    return typeof value === 'string' && ['ja-zh', 'ko-zh', 'en-zh', 'zh-en'].includes(value) ? value : 'ja-zh';
  }

  static async setComicTranslationDirection(direction: string): Promise<void> {
    if (!['ja-zh', 'ko-zh', 'en-zh', 'zh-en'].includes(direction)) throw new Error('comic_offline_language');
    await PreferenceService.saveComicPreference('comic_translation_direction', direction, 'ja-zh');
  }

  static async setComicImagePreloadCount(count: number): Promise<void> {
    if (![0, 2, 5, 10, 20].includes(count)) throw new Error('Invalid comic image preload count');
    await PreferenceService.saveComicPreference('comic_image_preload_count', count, 5);
  }

  /** 仅记忆速度；自动翻页每次由用户启动，不恢复后台运行状态。 */
  static async getAutoPageSeconds(comic: boolean): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(comic ? 'comic_auto_page_seconds' : 'reader_auto_page_seconds', 10);
    return typeof value === 'number' && Number.isFinite(value) ? Math.max(3, Math.min(120, Math.round(value))) : 10;
  }

  static async setAutoPageSeconds(comic: boolean, seconds: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const value = Number.isFinite(seconds) ? Math.max(3, Math.min(120, Math.round(seconds))) : 10;
    await store.put(comic ? 'comic_auto_page_seconds' : 'reader_auto_page_seconds', value);
    await store.flush();
  }

  static async getAutoScrollSpeed(comic: boolean): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(comic ? 'comic_auto_scroll_speed' : 'reader_auto_scroll_speed', comic ? 30 : 20);
    return typeof value === 'number' && Number.isFinite(value) ?
      Math.max(6, Math.min(comic ? 120 : 100, Math.round(value / 2) * 2)) : (comic ? 30 : 20);
  }

  static async setAutoScrollSpeed(comic: boolean, speed: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const value = Number.isFinite(speed) ? Math.max(6, Math.min(comic ? 120 : 100, Math.round(speed / 2) * 2)) : (comic ? 30 : 20);
    await store.put(comic ? 'comic_auto_scroll_speed' : 'reader_auto_scroll_speed', value);
    await store.flush();
  }

  static async setComicReadingMode(mode: number, bookId: string): Promise<void> {
    if (!bookId) throw new Error('Comic book id is required');
    await PreferenceService.saveComicPreference('comic_reading_mode_book_' + bookId,
      mode === 1 || mode === 2 || mode === 3 || mode === 4 ? mode : 0, 0);
  }

  static async getComicChapterBar(fallback: boolean = true): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_chapter_bar', '');
    if (typeof value === 'boolean') return value;
    await PreferenceService.saveComicPreference('comic_chapter_bar', fallback, fallback);
    return fallback;
  }

  static async setComicChapterBar(enabled: boolean): Promise<void> {
    await PreferenceService.saveComicPreference('comic_chapter_bar', enabled, true);
  }

  private static async saveComicPreference(key: string, value: boolean | number | string,
    fallback: boolean | number | string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync(key, fallback);
    try {
      await store.put(key, value);
      await store.flush();
    } catch (error) {
      await store.put(key, previous);
      throw new Error(`Failed to save comic preference: ${String(error)}`);
    }
  }

  static async getComicBrightnessBar(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return store.getSync('comic_brightness_bar', true) !== false;
  }

  static async setComicBrightnessBar(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('comic_brightness_bar', enabled);
    await store.flush();
  }

  static async getComicBrightness(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('comic_brightness', -1);
    return typeof value === 'number' && Number.isFinite(value) && value >= 0 ? Math.min(1, value) : -1;
  }

  static async setComicBrightness(value: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('comic_brightness', Number.isFinite(value) && value >= 0 ? Math.min(1, value) : -1);
    await store.flush();
  }

  static async setHistoryEnabled(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('history_enabled', enabled);
    await store.flush();
    GeneralSettings.current.historyEnabled = enabled;
    if (!enabled) { ReadingSessionService.end('reading'); ReadingSessionService.end('audio'); ReadingSessionService.end('tts'); }
  }

  static async setShelfCollectionOrder(groups: string[]): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const order = JSON.stringify(groups);
    const previous = store.getSync('shelf_collection_order', '[]');
    try { await store.put('shelf_collection_order', order); await store.flush(); }
    catch (_error) { await store.put('shelf_collection_order', previous); throw new Error('Collection order save failed'); }
    GeneralSettings.current.shelfCollectionOrder = order;
  }

  static async setShelfCollectionOverviewVisible(visible: boolean): Promise<void> {
    GeneralSettings.current.shelfCollectionOverviewVisible = visible;
    const store = await PreferenceService.ensureStore();
    store.putSync('shelf_collection_overview_visible', visible);
    await store.flush();
  }

  private static collectionSizeSave: Promise<void> = Promise.resolve();
  private static collectionSizeRevision: number = 0;

  static setShelfCollectionExpanded(expanded: boolean): Promise<void> {
    const revision = ++PreferenceService.collectionSizeRevision;
    GeneralSettings.current.shelfCollectionExpanded = expanded;
    const task = PreferenceService.collectionSizeSave.then(async (): Promise<void> => {
      const store = await PreferenceService.ensureStore();
      const previous = store.getSync('shelf_collection_expanded', true) !== false;
      try {
        await store.put('shelf_collection_expanded', expanded);
        await store.flush();
      } catch (_error) {
        await store.put('shelf_collection_expanded', previous);
        if (revision === PreferenceService.collectionSizeRevision) {
          GeneralSettings.current.shelfCollectionExpanded = previous;
        }
        throw new Error('Collection size save failed');
      }
    });
    PreferenceService.collectionSizeSave = task.catch((): void => {});
    return task;
  }

  static async setDefaultShelfGroupVisible(ungrouped: boolean, visible: boolean): Promise<void> {
    await PreferenceService.setShelfGroupVisible(ungrouped ? BookPresentation.UNGROUPED : '', visible);
  }

  static async setShelfGroupVisible(group: string, visible: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const settings = GeneralSettings.current;
    if (group && group !== BookPresentation.UNGROUPED && !BookPresentation.groups.includes(group)) {
      throw new Error('Invalid shelf group');
    }
    const enabled = (settings.showAllShelfGroup ? [''] : [])
      .concat(settings.showUngroupedShelfGroup ? [BookPresentation.UNGROUPED] : [])
      .concat(BookPresentation.groups.filter((name: string): boolean => settings.isShelfGroupVisible(name)));
    if (!visible && enabled.includes(group) && enabled.length <= 1) throw new Error('Last visible shelf group');
    const hidden: string[] = JSON.parse(settings.hiddenShelfGroups);
    const nextHidden = JSON.stringify(visible ? hidden.filter((name: string): boolean => name !== group) :
      hidden.includes(group) ? hidden : hidden.concat(group));
    const key = group === '' ? 'show_all_shelf_group' : group === BookPresentation.UNGROUPED ?
      'show_ungrouped_shelf_group' : 'hidden_shelf_groups';
    const previous = store.getSync(key, group === '' || group === BookPresentation.UNGROUPED ? true : '[]');
    const value = group === '' || group === BookPresentation.UNGROUPED ? visible : nextHidden;
    try { await store.put(key, value); await store.flush(); }
    catch (_error) { await store.put(key, previous); throw new Error('Default group visibility save failed'); }
    if (group === '') settings.showAllShelfGroup = visible;
    else if (group === BookPresentation.UNGROUPED) settings.showUngroupedShelfGroup = visible;
    else settings.hiddenShelfGroups = nextHidden;
  }

  static async setShowShelfSource(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('show_shelf_source', enabled);
    await store.flush();
    GeneralSettings.current.showShelfSource = enabled;
    emitter.emit(EVT_SHELF_SOURCE_VISIBILITY_CHANGED);
  }

  private static store: preferences.Preferences | null = null;
  static async getAudioLoudnessGain(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('audio_loudness_gain', 0);
    return typeof value === 'number' && Number.isFinite(value) ? Math.max(0, Math.min(24, Math.round(value))) : 0;
  }

  static async setAudioLoudnessGain(value: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    store.putSync('audio_loudness_gain', value);
    await store.flush();
  }

  static async getAppIconSelection(): Promise<string | null> {
    const store = await PreferenceService.ensureStore();
    if (!store.hasSync('app_icon_selection')) return null;
    const value = store.getSync('app_icon_selection', '');
    return typeof value === 'string' ? value : '';
  }

  static async setAppIconSelection(value: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    store.putSync('app_icon_selection', value);
    await store.flush();
  }
  private static initPromise: Promise<void> | null = null;
  private static widgetContext: common.BaseContext | null = null;
  private static widgetStateWrites: Promise<void> = Promise.resolve();
  private static widgetFormWrites: Promise<void> = Promise.resolve();
  private static appearanceSave: Promise<void> = Promise.resolve();
  private static favoriteListener: (() => void) | null = null;
  private static historyListener: (() => void) | null = null;

  /** 由 EntryAbility 启动时注入,用于触发卡片刷新(避免与 WidgetUpdater 形成循环 import) */
  static onFavoriteChanged(cb: () => void): void {
    PreferenceService.favoriteListener = cb;
  }

  static onHistoryChanged(cb: () => void): void {
    PreferenceService.historyListener = cb;
  }

  private static notifyFavoriteChanged(): void {
    PreferenceService.favoriteListener?.();
  }

  private static notifyHistoryChanged(): void {
    PreferenceService.historyListener?.();
    emitter.emit(LIBRARY_SYNC_CHANGED);
  }

  static async init(context: common.BaseContext): Promise<void> {
    await ThemePackageService.ready();
    PreferenceService.widgetContext = context;
    if (PreferenceService.initPromise) {
      await PreferenceService.initPromise;
      return;
    }
    if (PreferenceService.store) return;
    if (!PreferenceService.initPromise) {
      ReadingSessionService.init(context);
      const options: preferences.Options = { name: STORE_NAME };
      PreferenceService.initPromise = preferences.getPreferences(context, options).then(async (s) => {
        PreferenceService.store = s;
        // 清理旧版在线句子，只删除已停用的缓存，不影响其他偏好。
        try {
          if (await s.has('daily_quote_v1')) {
            await s.delete('daily_quote_v1');
            await s.flush();
          }
        } catch (_error) { /* 清理失败不影响启动，下次初始化重试。 */ }
        try {
          const edits = s.getSync('book_presentation_v1', '[]');
          const groups = s.getSync('shelf_groups_v1', '[]');
          if (typeof edits === 'string') BookPresentation.edits = JSON.parse(edits);
          if (typeof groups === 'string') BookPresentation.groups = JSON.parse(groups);
        } catch (_error) { /* 损坏的展示偏好不影响书籍和目录 */ }
        GeneralSettings.current.searchRecommendations = s.getSync('search_recommendations', true) !== false;
        GeneralSettings.current.historyEnabled = s.getSync('history_enabled', true) !== false;
        GeneralSettings.current.audioCacheWifiOnly = s.getSync('audio_cache_wifi_only', false) === true;
        const collectionOrder = s.getSync('shelf_collection_order', '[]');
        GeneralSettings.current.shelfCollectionOrder = typeof collectionOrder === 'string' ? collectionOrder : '[]';
        GeneralSettings.current.shelfCollectionExpanded = s.getSync('shelf_collection_expanded', true) !== false;
        GeneralSettings.current.shelfCollectionOverviewVisible = s.getSync('shelf_collection_overview_visible', true) !== false;
        GeneralSettings.current.showShelfSource = s.getSync('show_shelf_source', true) !== false;
        GeneralSettings.current.showAllShelfGroup = s.getSync('show_all_shelf_group', true) !== false;
        GeneralSettings.current.showUngroupedShelfGroup = s.getSync('show_ungrouped_shelf_group', true) !== false;
        const hiddenGroups = s.getSync('hidden_shelf_groups', '[]');
        if (typeof hiddenGroups === 'string') {
          try {
            const parsed: string[] = JSON.parse(hiddenGroups);
            if (Array.isArray(parsed) && parsed.every((name: string): boolean => typeof name === 'string')) {
              GeneralSettings.current.hiddenShelfGroups = JSON.stringify(parsed);
            }
          } catch (_error) { GeneralSettings.current.hiddenShelfGroups = '[]'; }
        }
        if (!GeneralSettings.current.showAllShelfGroup && !GeneralSettings.current.showUngroupedShelfGroup &&
          !BookPresentation.groups.some((name: string): boolean => GeneralSettings.current.isShelfGroupVisible(name))) {
          GeneralSettings.current.showAllShelfGroup = true;
        }
        GeneralSettings.current.adaptiveHandedness = s.getSync('adaptive_handedness', true) !== false;
        GeneralSettings.current.swipeSwitchTabs = s.getSync('swipe_switch_tabs', true) !== false;
        GeneralSettings.current.aggregateHome = s.getSync('aggregate_home', false) === true;
        GeneralSettings.current.rankingScrollFeedback = s.getSync('ranking_scroll_feedback', true) !== false;
        const selectionMenu = s.getSync('reader_selection_menu', '');
        if (typeof selectionMenu === 'string') {
          const parts = selectionMenu.split('|');
          GeneralSettings.current.selectionMenuOrder = parts[0] ?? '';
          GeneralSettings.current.selectionMenuHidden = parts[1] ?? '';
        }
        const miniPlayerHideMinutes = s.getSync('mini_player_hide_minutes', 0);
        GeneralSettings.current.miniPlayerHideMinutes = PreferenceService.normalizeMiniPlayerHideMinutes(
          typeof miniPlayerHideMinutes === 'number' ? miniPlayerHideMinutes : 0);
        GeneralSettings.current.jianjianCompanionEnabled = s.getSync(KEY_JIANJIAN_COMPANION_ENABLED, false) === true;
        GeneralSettings.current.jianjianNightCareEnabled = s.getSync('jianjian_night_care', true) !== false;
        emitter.emit(EVT_JIANJIAN_COMPANION_CHANGED);
        AppAppearance.current.verticalBottomTabs = s.getSync('vertical_bottom_tabs', false) === true;
        const material = await s.get(KEY_MATERIAL_STYLE, AppAppearance.systemMaterial);
        const accent = await s.get(KEY_ACCENT_COLOR, '');
        const rawTheme = await s.get(KEY_THEME_SELECTION, '');
        const selection: AppThemeSelection = PreferenceService.decodeThemeSelection(
          typeof rawTheme === 'string' ? rawTheme : '',
          typeof accent === 'string' ? accent : '', typeof material === 'number' ? material : AppAppearance.systemMaterial);
        PreferenceService.publishThemeSelection(selection);
      });
    }
    await PreferenceService.initPromise;
  }

  static async ensureReady(context: common.BaseContext): Promise<void> {
    if (PreferenceService.store) return;
    await PreferenceService.init(context);
  }

  /**
   * 抛弃当前进程内的 preferences 缓存,强制下次 init 重新从文件读。
   * preferences 不支持多进程并发,FormExtensionAbility 进程的内存缓存
   * 不会感知主进程后续 put 的值;每次进入 onUpdateForm 前调一次,
   * 才能拿到主进程最新写入的卡片快照(避免卡片显示暂停但实际还在播)。
   */
  static async invalidateCache(context: common.BaseContext): Promise<void> {
    try {
      await preferences.removePreferencesFromCache(context, { name: STORE_NAME });
    } catch (_e) { /* ignore */ }
    PreferenceService.store = null;
    PreferenceService.initPromise = null;
  }

  private static async ensureStore(): Promise<preferences.Preferences> {
    if (!PreferenceService.store) {
      if (PreferenceService.initPromise) {
        await PreferenceService.initPromise;
      }
      if (!PreferenceService.store) {
        throw new Error('PreferenceService not initialized');
      }
    }
    return PreferenceService.store;
  }

  static async getFavorites(): Promise<string[]> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_FAVORITES, '[]') as string;
    return JSON.parse(raw) as string[];
  }

  static async getPipSubtitleAppearance(): Promise<PipSubtitleAppearance> {
    const store = await PreferenceService.ensureStore();
    const appearance = new PipSubtitleAppearance();
    const fontSize = store.getSync('pip_subtitle_font_size', appearance.fontSize);
    const textColor = store.getSync('pip_subtitle_text_color', appearance.textColor);
    const backgroundColor = store.getSync('pip_subtitle_background_color', appearance.backgroundColor);
    if (typeof fontSize === 'number') appearance.fontSize = fontSize;
    if (typeof textColor === 'string') appearance.textColor = textColor;
    if (typeof backgroundColor === 'string') appearance.backgroundColor = backgroundColor;
    return appearance;
  }

  static async setPipSubtitleAppearance(appearance: PipSubtitleAppearance): Promise<void> {
    const store = await PreferenceService.ensureStore();
    store.putSync('pip_subtitle_font_size', appearance.fontSize);
    store.putSync('pip_subtitle_text_color', appearance.textColor);
    store.putSync('pip_subtitle_background_color', appearance.backgroundColor);
    await store.flush();
  }

  static async getPinnedFavorites(): Promise<string[]> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_PINNED_FAVORITES, '[]');
    if (typeof raw !== 'string') return [];
    const pinned: string[] = JSON.parse(raw);
    const favorites = new Set(await PreferenceService.getFavorites());
    return pinned.filter((id: string): boolean => favorites.has(id));
  }

  /** 置顶书保持独立顺序，其余按最近加入或阅听的持久化顺序显示。 */
  static async getShelfFavorites(): Promise<string[]> {
    const favorites = await PreferenceService.getFavorites();
    const pinned = await PreferenceService.getPinnedFavorites();
    const pinnedSet = new Set(pinned);
    return pinned.concat(favorites.filter((id: string): boolean => !pinnedSet.has(id)));
  }

  /** 只前移已收藏的书；同步读改写避免进度回调把已移出的书重新加入。 */
  static async promoteFavorite(bookId: string): Promise<void> {
    if (!bookId) return;
    const store = await PreferenceService.ensureStore();
    const raw = store.getSync(KEY_FAVORITES, '[]');
    if (typeof raw !== 'string') return;
    const favorites: string[] = JSON.parse(raw);
    const index = favorites.indexOf(bookId);
    if (index <= 0) return;
    favorites.splice(index, 1);
    favorites.unshift(bookId);
    store.putSync(KEY_FAVORITES, JSON.stringify(favorites));
    await store.flush();
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId } });
  }

  static async setFavoritesPinned(bookIds: string[], pinned: boolean): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const favorites = new Set(await PreferenceService.getFavorites());
    const selected = new Set(bookIds.filter((id: string): boolean => favorites.has(id)));
    if (selected.size === 0) return;
    const previous = await s.get(KEY_PINNED_FAVORITES, '[]');
    const remaining = (await PreferenceService.getPinnedFavorites())
      .filter((id: string): boolean => !selected.has(id));
    const next = pinned ? Array.from(selected).concat(remaining) : remaining;
    try {
      await s.put(KEY_PINNED_FAVORITES, JSON.stringify(next));
      await s.flush();
    } catch (error) {
      await s.put(KEY_PINNED_FAVORITES, previous);
      const failure: Error = error;
      throw failure;
    }
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

  private static async prunePinnedFavorites(favorites: string[]): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_PINNED_FAVORITES, '[]');
    if (typeof raw !== 'string') return;
    const pinned: string[] = JSON.parse(raw);
    const keep = new Set(favorites);
    const remaining = pinned.filter((id: string): boolean => keep.has(id));
    if (remaining.length !== pinned.length) await s.put(KEY_PINNED_FAVORITES, JSON.stringify(remaining));
  }

  /** 批量加入书架，保留既有收藏及排序。 */
  static async addFavorites(bookIds: string[]): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const current = await PreferenceService.getFavorites();
    const existing = new Set<string>(current);
    const additions = Array.from(new Set<string>(bookIds)).filter((id: string): boolean => !existing.has(id));
    if (additions.length === 0) return;
    await store.put(KEY_FAVORITES, JSON.stringify(additions.concat(current)));
    await store.flush();
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

  static async toggleFavorite(bookId: string): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getFavorites();
    const idx = list.indexOf(bookId);
    let added: boolean;
    if (idx >= 0) {
      list.splice(idx, 1);
      added = false;
    } else {
      list.unshift(bookId);
      added = true;
    }
    await s.put(KEY_FAVORITES, JSON.stringify(list));
    await PreferenceService.prunePinnedFavorites(list);
    await s.flush();
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId } });
    return added;
  }

  static async removeFavorite(bookId: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getFavorites();
    const idx = list.indexOf(bookId);
    if (idx >= 0) {
      list.splice(idx, 1);
      await s.put(KEY_FAVORITES, JSON.stringify(list));
      await PreferenceService.prunePinnedFavorites(list);
      await s.flush();
      PreferenceService.notifyFavoriteChanged();
      emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId } });
    }
  }

  /** 确认换源后保留书架顺序和置顶，原书缓存与阅读记录继续保留。 */
  static async replaceFavoriteSource(oldId: string, newId: string, replace: boolean = true): Promise<void> {
    if (!oldId || !newId || oldId === newId) return;
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getFavorites();
    const replaceExisting = replace && list.includes(oldId);
    const replaced = replaceExisting ? list.filter((id: string): boolean => id !== newId)
      .map((id: string): string => id === oldId ? newId : id) :
      (list.includes(newId) ? list : [newId, ...list]);
    const pinned = await PreferenceService.getPinnedFavorites();
    const nextPinned = Array.from(new Set(pinned.map((id: string): string => replaceExisting && id === oldId ? newId : id)));
    await s.put(KEY_FAVORITES, JSON.stringify(replaced));
    await s.put(KEY_PINNED_FAVORITES, JSON.stringify(nextPinned));
    await s.flush();
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: newId } });
  }

  static async isFavorite(bookId: string): Promise<boolean> {
    const list = await PreferenceService.getFavorites();
    return list.includes(bookId);
  }

  /** 批量移出书架只落盘、通知一次，保留阅读记录、进度及本地文件。 */
  static async removeFavorites(bookIds: string[]): Promise<void> {
    if (bookIds.length === 0) return;
    const selected = new Set<string>(bookIds);
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getFavorites();
    const remaining = list.filter((id: string): boolean => !selected.has(id));
    if (remaining.length === list.length) return;
    await s.put(KEY_FAVORITES, JSON.stringify(remaining));
    await PreferenceService.prunePinnedFavorites(remaining);
    await s.flush();
    PreferenceService.notifyFavoriteChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

  // ===== 华为账号登录身份标识 =====

  static async getHwAccount(): Promise<HwAccount | null> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_HW_ACCOUNT, '');
    if (typeof raw !== 'string' || raw.length === 0 || raw.length > 2048) {
      return null;
    }
    try {
      const parsed: HwAccount | null = JSON.parse(raw);
      if (!parsed || !HwAccount.isValid(parsed)) return null;
      const account = new HwAccount();
      account.unionID = parsed.unionID;
      account.openID = parsed.openID;
      account.loginAt = parsed.loginAt;
      account.nickName = typeof parsed.nickName === 'string' ? parsed.nickName.trim().substring(0, 256) : '';
      account.avatarFile = typeof parsed.avatarFile === 'string' && /^[a-f0-9-]{36}\.img$/.test(parsed.avatarFile)
        ? parsed.avatarFile : '';
      return account;
    } catch (_e) {
      return null;
    }
  }

  static async setHwAccount(account: HwAccount): Promise<void> {
    if (!HwAccount.isValid(account)) throw new Error('Invalid Huawei account');
    await PreferenceService.writeHwAccount(JSON.stringify(account));
  }

  static async clearHwAccount(): Promise<void> {
    await PreferenceService.writeHwAccount('');
  }

  private static async writeHwAccount(raw: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const previous = await s.get(KEY_HW_ACCOUNT, '');
    try {
      if (raw) await s.put(KEY_HW_ACCOUNT, raw);
      else await s.delete(KEY_HW_ACCOUNT);
      await s.flush();
    } catch (_error) {
      // put/delete 先改变 Preferences 内存缓存；落盘失败后回滚，避免下次恢复误报成功。
      try {
        if (typeof previous === 'string' && previous) await s.put(KEY_HW_ACCOUNT, previous);
        else await s.delete(KEY_HW_ACCOUNT);
      } catch (_rollbackError) { /* 仍向调用方报告保存失败。 */ }
      throw new Error('Huawei account persistence failed');
    }
  }

  static async getHistory(): Promise<PlayHistoryItem[]> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_HISTORY, '[]') as string;
    return JSON.parse(raw) as PlayHistoryItem[];
  }

  static async upsertHistory(item: PlayHistoryItem): Promise<void> {
    if (!GeneralSettings.current.historyEnabled) return;
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getHistory();
    const idx = list.findIndex((it) => it.bookId === item.bookId);
    if (idx >= 0) {
      list.splice(idx, 1);
    }
    list.unshift(item);
    if (list.length > 50) {
      list.length = 50;
    }
    await s.put(KEY_HISTORY, JSON.stringify(list));
    await s.flush();
    PreferenceService.notifyHistoryChanged();
  }

  static async removeHistory(bookId: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getHistory();
    const filtered = list.filter((it) => it.bookId !== bookId);
    await s.put(KEY_HISTORY, JSON.stringify(filtered));
    await s.flush();
    PreferenceService.notifyHistoryChanged();
  }

  static async setLastPlayed(bookId: string, chapterId: string, progressMs: number = 0,
    chapterTitle?: string, durationMs?: number, speed?: number): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const item: LastPlayedItem = { bookId, chapterId, progressMs, chapterTitle, durationMs, speed };
    await s.put(KEY_LAST_PLAYED, JSON.stringify(item));
    await s.flush();
  }

  /** 同一播放快照的四组键一次落盘，完成后再通知卡片与同步服务。 */
  static async savePlaybackSnapshot(progress: PlayProgress): Promise<void> {
    if (!progress.bookId || !progress.chapterId) return;
    const store = await PreferenceService.ensureStore();
    const historyEnabled = GeneralSettings.current.historyEnabled;
    if (historyEnabled) {
      const history = await PreferenceService.getHistory();
      const item: PlayHistoryItem = {
        bookId: progress.bookId, chapterId: progress.chapterId, progressMs: progress.positionMs,
        updatedAt: progress.updatedAt, chapterTitle: progress.chapterTitle, durationMs: progress.durationMs,
        sourceUrl: progress.sourceUrl, bookUrl: progress.bookUrl
      };
      const next = history.filter((saved: PlayHistoryItem): boolean => saved.bookId !== progress.bookId);
      next.unshift(item);
      await store.put(KEY_HISTORY, JSON.stringify(next.slice(0, 50)));
    }
    const lastPlayed: LastPlayedItem = {
      bookId: progress.bookId, chapterId: progress.chapterId, progressMs: progress.positionMs,
      chapterTitle: progress.chapterTitle, durationMs: progress.durationMs, speed: progress.speed
    };
    const chapter = new ChapterPlayProgress();
    chapter.bookId = progress.bookId;
    chapter.chapterId = progress.chapterId;
    chapter.positionMs = progress.positionMs;
    chapter.durationMs = progress.durationMs;
    chapter.updatedAt = progress.updatedAt;
    const saved = await PreferenceService.loadChapterProgresses(progress.bookId);
    const chapters = saved.filter((item: ChapterPlayProgress): boolean => item.chapterId !== progress.chapterId);
    chapters.unshift(chapter);
    if (chapters.length > MAX_CHAPTER_PROGRESS_PER_BOOK) chapters.length = MAX_CHAPTER_PROGRESS_PER_BOOK;
    await store.put(KEY_LAST_PLAYED, JSON.stringify(lastPlayed));
    await store.put(KEY_PROGRESS_PREFIX + progress.bookId, JSON.stringify(progress));
    await store.put(KEY_CHAPTER_PROGRESS_PREFIX + progress.bookId, JSON.stringify(chapters));
    await store.flush();
    PreferenceService.progressMemo.set(progress.bookId, progress);
    PreferenceService.chapterProgressMemo.set(progress.bookId, chapters);
    if (historyEnabled) PreferenceService.notifyHistoryChanged();
    else emitter.emit(LIBRARY_SYNC_CHANGED);
    await PreferenceService.promoteFavorite(progress.bookId).catch((): void => {
      // 书架排序失败不影响已保存的播放进度。
    });
  }

  static async getLastPlayed(): Promise<LastPlayedItem | null> {
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_LAST_PLAYED, '') as string;
    if (!raw) return null;
    try {
      return JSON.parse(raw) as LastPlayedItem;
    } catch (e) {
      return null;
    }
  }

  /**
   * 单本书最新进度。
   * 内存缓存命中时同步返回(快路径,supports 切书前后的快速读写);否则去 store 读。
   */
  private static progressMemo: Map<string, PlayProgress> = new Map();

  static async getProgress(bookId: string): Promise<PlayProgress | null> {
    if (!bookId) return null;
    const memo = PreferenceService.progressMemo.get(bookId);
    if (memo) return memo;
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_PROGRESS_PREFIX + bookId, '') as string;
    if (!raw) return null;
    try {
      const p = JSON.parse(raw) as PlayProgress;
      PreferenceService.progressMemo.set(bookId, p);
      return p;
    } catch (_e) {
      return null;
    }
  }

  static getProgressSync(bookId: string): PlayProgress | null {
    if (!bookId) return null;
    return PreferenceService.progressMemo.get(bookId) ?? null;
  }

  static async saveProgress(p: PlayProgress): Promise<void> {
    if (!p || !p.bookId) return;
    PreferenceService.progressMemo.set(p.bookId, p);
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_PROGRESS_PREFIX + p.bookId, JSON.stringify(p));
    await s.flush();
    emitter.emit(LIBRARY_SYNC_CHANGED);
    await PreferenceService.promoteFavorite(p.bookId).catch((): void => {
      // 书架排序失败不影响已保存的播放进度。
    });
  }

  static async removeProgress(bookId: string): Promise<void> {
    if (!bookId) return;
    PreferenceService.progressMemo.delete(bookId);
    PreferenceService.chapterProgressMemo.delete(bookId);
    const s = await PreferenceService.ensureStore();
    await s.delete(KEY_PROGRESS_PREFIX + bookId);
    await s.delete(KEY_CHAPTER_PROGRESS_PREFIX + bookId);
    const lastPlayed = await PreferenceService.getLastPlayed();
    if (lastPlayed?.bookId === bookId) await s.delete(KEY_LAST_PLAYED);
    await s.flush();
  }

  private static chapterProgressMemo: Map<string, ChapterPlayProgress[]> = new Map();

  private static async loadChapterProgresses(bookId: string): Promise<ChapterPlayProgress[]> {
    const memo = PreferenceService.chapterProgressMemo.get(bookId);
    if (memo !== undefined) return memo;
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_CHAPTER_PROGRESS_PREFIX + bookId, '') as string;
    if (!raw) {
      const empty: ChapterPlayProgress[] = [];
      PreferenceService.chapterProgressMemo.set(bookId, empty);
      return empty;
    }
    try {
      const items = JSON.parse(raw) as ChapterPlayProgress[];
      PreferenceService.chapterProgressMemo.set(bookId, items);
      return items;
    } catch (_e) {
      const empty: ChapterPlayProgress[] = [];
      PreferenceService.chapterProgressMemo.set(bookId, empty);
      return empty;
    }
  }

  static async getChapterProgress(bookId: string, chapterId: string): Promise<ChapterPlayProgress | null> {
    if (!bookId || !chapterId) return null;
    const items = await PreferenceService.loadChapterProgresses(bookId);
    for (const item of items) {
      if (item.chapterId === chapterId) return item;
    }
    return null;
  }

  static async saveChapterProgress(progress: ChapterPlayProgress): Promise<void> {
    if (!progress.bookId || !progress.chapterId) return;
    const saved = await PreferenceService.loadChapterProgresses(progress.bookId);
    const next = saved.filter((item: ChapterPlayProgress): boolean => item.chapterId !== progress.chapterId);
    next.unshift(progress);
    const limited = next.length > MAX_CHAPTER_PROGRESS_PER_BOOK
      ? next.slice(0, MAX_CHAPTER_PROGRESS_PER_BOOK) : next;
    PreferenceService.chapterProgressMemo.set(progress.bookId, limited);
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_CHAPTER_PROGRESS_PREFIX + progress.bookId, JSON.stringify(limited));
    await s.flush();
  }

  /**
   * 跳过头尾(每本书独立)。独立 KV 存储,不依赖缓存书索引。
   * 内存缓存命中同步返回,supports 冷启动恢复时贴回 currentBook。
   */
  private static skipMemo: Map<string, SkipConfig> = new Map();

  static async getSkipConfig(bookId: string): Promise<SkipConfig | null> {
    if (!bookId) return null;
    const memo = PreferenceService.skipMemo.get(bookId);
    if (memo) return memo;
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_SKIP_PREFIX + bookId, '') as string;
    if (!raw) return null;
    try {
      const cfg = JSON.parse(raw) as SkipConfig;
      PreferenceService.skipMemo.set(bookId, cfg);
      return cfg;
    } catch (_e) {
      return null;
    }
  }

  static async saveSkipConfig(bookId: string, skipIntro: number, skipOutro: number): Promise<void> {
    if (!bookId) return;
    const cfg: SkipConfig = { skipIntro: skipIntro || 0, skipOutro: skipOutro || 0 };
    PreferenceService.skipMemo.set(bookId, cfg);
    const s = await PreferenceService.ensureStore();
    // 全 0 视为清除:删掉 key 保持 store 干净,读回落 null → 不覆盖
    if (cfg.skipIntro <= 0 && cfg.skipOutro <= 0) {
      await s.delete(KEY_SKIP_PREFIX + bookId);
    } else {
      await s.put(KEY_SKIP_PREFIX + bookId, JSON.stringify(cfg));
    }
    await s.flush();
  }

  /**
   * 把独立存储里的跳过头尾贴回 book 对象(store 有记录则以 store 为准)。
   * 冷启动恢复 currentBook / PlayerPage 载入书时调用,消除缓存书索引丢 skip 的影响。
   */
  static async applySkipConfig(book: Book | null | undefined): Promise<void> {
    if (!book || !book.id) return;
    await PreferenceService.applyTocOrder(book);
    const cfg = await PreferenceService.getSkipConfig(book.id);
    if (cfg) {
      book.skipIntro = cfg.skipIntro;
      book.skipOutro = cfg.skipOutro;
      return;
    }
    // store 无记录:若 book 自带非零 skip(旧方案存在缓存书壳里),一次性迁移进独立 store,
    // 让老用户无需重新设置,下次冷启动即从权威 store 读回。
    const bi = book.skipIntro ?? 0;
    const bo = book.skipOutro ?? 0;
    if (bi > 0 || bo > 0) {
      await PreferenceService.saveSkipConfig(book.id, bi, bo);
    }
  }

  private static tocOrderMemo: Map<string, boolean> = new Map();

  /** 排序偏好仅控制目录展示；阅读和播放始终按原始章节顺序前进。 */
  private static isTocDescending(book: Book): boolean {
    return PreferenceService.tocOrderMemo.get(book.id) ?? book.chaptersDescending ?? false;
  }

  static orderedChapters(book: Book): Chapter[] {
    const chapters = book.chapters.slice();
    return PreferenceService.isTocDescending(book) ? chapters.reverse() : chapters;
  }

  static chapterDisplayIndex(book: Book, index: number): number {
    if (index < 0) return -1;
    return PreferenceService.isTocDescending(book) ? book.chapters.length - 1 - index : index;
  }

  /** 读取本书的目录顺序;默认正序。 */
  static async getTocOrder(bookId: string): Promise<boolean> {
    if (!bookId) return false;
    const memo = PreferenceService.tocOrderMemo.get(bookId);
    if (memo !== undefined) return memo;
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_TOC_ORDER_PREFIX + bookId, false) as boolean;
    PreferenceService.tocOrderMemo.set(bookId, raw === true);
    return raw === true;
  }

  /** 保存本书的目录顺序;正序视为清除。 */
  static async saveTocOrder(bookId: string, descending: boolean): Promise<void> {
    if (!bookId) return;
    PreferenceService.tocOrderMemo.set(bookId, descending);
    const s = await PreferenceService.ensureStore();
    if (descending) {
      await s.put(KEY_TOC_ORDER_PREFIX + bookId, true);
    } else {
      await s.delete(KEY_TOC_ORDER_PREFIX + bookId);
    }
    await s.flush();
  }

  /** 把独立存储里的目录顺序贴回 book 对象;详情页/播放页/阅读页载入书时调用。 */
  static async applyTocOrder(book: Book | null | undefined): Promise<void> {
    if (!book || !book.id) return;
    book.chaptersDescending = await PreferenceService.getTocOrder(book.id);
  }

  static async getRankingCategories(): Promise<string> {
    const s = await PreferenceService.ensureStore();
    const value = await s.get('ranking_categories_v1', '');
    return typeof value === 'string' ? value : '';
  }

  static async getRankingBoardOrder(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = store.getSync('ranking_board_order_v1', '');
    return typeof value === 'string' ? value : '';
  }

  static async setRankingBoardOrder(value: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = store.getSync('ranking_board_order_v1', '');
    try {
      await store.put('ranking_board_order_v1', value);
      await store.flush();
    } catch (error) {
      await store.put('ranking_board_order_v1', previous);
      throw new Error(String(error));
    }
  }

  static async setRankingCategories(value: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put('ranking_categories_v1', value);
    await s.flush();
  }

  static async getColorMode(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_COLOR_MODE, ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) as number;
  }

  static async getAppLanguage(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const language = await store.get(KEY_APP_LANGUAGE, 'default');
    return typeof language === 'string' ? language : 'default';
  }

  static async setAppLanguage(language: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_APP_LANGUAGE, language);
    await store.flush();
    // 应用语言切换会更新窗口配置，系统调用保持在主线程。
    i18n.System.setAppPreferredLanguage(language);
    const restartWant: Want = {
      bundleName: 'com.huan.listenbook',
      moduleName: 'entry',
      abilityName: 'EntryAbility'
    };
    application.getApplicationContext().restartApp(restartWant);
  }

  static async setColorMode(mode: number): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_COLOR_MODE, mode);
    await s.flush();
  }

  static setVerticalBottomTabs(enabled: boolean): Promise<void> {
    return PreferenceService.saveInteractionSwitch('vertical_bottom_tabs', enabled, false,
      (selected: boolean): void => { AppAppearance.current.verticalBottomTabs = selected; });
  }

  static async setMaterialStyle(value: number): Promise<void> {
    return PreferenceService.enqueueAppearanceSave((): AppThemeSelection =>
      new AppThemeSelection(AppAppearance.current.themeBundleId, AppAppearance.current.accent,
        AppAppearance.normalizeMaterial(value)));
  }

  static async setAccentColor(value: string): Promise<void> {
    return PreferenceService.enqueueAppearanceSave((): AppThemeSelection =>
      new AppThemeSelection(AppAppearance.current.themeBundleId, AppAppearance.normalizeAccent(value),
        AppAppearance.current.material));
  }

  static async applyThemeBundle(id: string): Promise<void> {
    if (ThemeBundles.normalizeId(id) !== id) throw new Error('Unknown theme bundle');
    await PreferenceService.enqueueAppearanceSave((): AppThemeSelection => {
      const bundle = ThemeBundles.resolve(id);
      const selection = new AppThemeSelection(bundle.id, bundle.accent,
        bundle.custom ? AppAppearance.current.material : bundle.materialStyle);
      selection.schemaVersion = 2;
      return selection;
    }, id !== ThemeBundles.DefaultId);
    const bundle = ThemeBundles.resolve(id);
    if (!bundle.custom) await PreferenceService.setVerticalBottomTabs(bundle.verticalBottomTabs);
  }

  static async resetThemeBundleOverrides(): Promise<void> {
    return PreferenceService.enqueueAppearanceSave((): AppThemeSelection => {
      const bundle = ThemeBundles.resolve(AppAppearance.current.themeBundleId);
      return new AppThemeSelection(bundle.id, bundle.accent, AppAppearance.current.material);
    });
  }

  private static decodeThemeSelection(raw: string, legacyAccent: string, legacyMaterial: number): AppThemeSelection {
    const fallback = new AppThemeSelection(ThemeBundles.DefaultId,
      AppAppearance.normalizeAccent(legacyAccent), AppAppearance.normalizeMaterial(legacyMaterial));
    if (raw.length === 0 || raw.length > 2048) return fallback;
    try {
      const decoded: AppThemeSelection | null = JSON.parse(raw);
      if (decoded === null || typeof decoded !== 'object' || (decoded.schemaVersion !== 1 && decoded.schemaVersion !== 2) ||
        typeof decoded.themeBundleId !== 'string' || typeof decoded.accentColor !== 'string' ||
        typeof decoded.materialStyle !== 'number') return fallback;
      const bundle = ThemeBundles.resolve(decoded.themeBundleId);
      const accent = AppAppearance.normalizeAccent(decoded.accentColor);
      // 墨山旧套装推荐色跟随新版配色迁移，保留其他自定义强调色。
      const resolvedAccent = bundle.id === 'ink-wash' &&
        (accent === '#A34335' || accent === '#4F6558' || accent === '#356044' ||
          accent === '#383838') ? bundle.accent : accent;
      const selection = new AppThemeSelection(bundle.id, resolvedAccent, AppAppearance.normalizeMaterial(decoded.materialStyle));
      selection.schemaVersion = decoded.schemaVersion;
      return selection;
    } catch (_error) {
      return fallback;
    }
  }

  private static publishThemeSelection(selection: AppThemeSelection): void {
    AppAppearance.current.useLegacyThemeOverrides = selection.schemaVersion === 1;
    AppAppearance.current.themeBundleId = selection.themeBundleId;
    AppAppearance.current.accent = selection.accentColor;
    AppAppearance.current.material = selection.materialStyle;
  }

  /** 在队列内读取当前外观，避免连续调色/切套装覆盖刚保存的其他字段。 */
  private static enqueueAppearanceSave(create: () => AppThemeSelection, requireMembership: boolean = false): Promise<void> {
    const task: Promise<void> = PreferenceService.appearanceSave.then(async (): Promise<void> => {
      if (requireMembership && !await MembershipService.instance.hasCurrentEntitlement()) {
        throw new Error('MEMBERSHIP_REQUIRED');
      }
      const store = await PreferenceService.ensureStore();
      const selection: AppThemeSelection = create();
      if (selection.themeBundleId !== ThemeBundles.DefaultId && !MembershipState.current.hasAccess) {
        throw new Error('MEMBERSHIP_REQUIRED');
      }
      const previous = await store.get(KEY_THEME_SELECTION, '');
      try {
        await store.put(KEY_THEME_SELECTION, JSON.stringify(selection));
        await store.flush();
      } catch (error) {
        // 同时回滚 Preferences 内存值，后续其他设置 flush 也不会提交失败的主题。
        await store.put(KEY_THEME_SELECTION, previous);
        throw new Error(error instanceof Error ? error.message : 'Theme preferences save failed');
      }
      PreferenceService.publishThemeSelection(selection);
    });
    PreferenceService.appearanceSave = task.catch((): void => {});
    return task;
  }

  static async getImportedBooks(): Promise<string> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_IMPORTED_BOOKS, '[]') as string;
  }

  static async saveImportedBooks(json: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_IMPORTED_BOOKS, json);
    await s.flush();
  }

  static async getDefaultTab(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    const idx = await s.get(KEY_DEFAULT_TAB, 0);
    if (typeof idx !== 'number' || !Number.isInteger(idx) || idx < 0 || idx > 3) return 0;
    return idx;
  }

  static async getShelfGroup(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get('shelf_selected_group', '');
    return typeof value === 'string' ? value : '';
  }

  static async getShelfViewMode(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get('shelf_view_mode', 3);
    return value === 0 || value === 1 || value === 3 ? value : 3;
  }

  static async getRecordEditLocked(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return await store.get('record_edit_locked', false) === true;
  }

  private static recordHeatmapSave: Promise<void> = Promise.resolve();

  /** 本机界面偏好，独立于阅听数据；未保存时默认展开。 */
  static async getRecordHeatmapExpanded(): Promise<boolean> {
    await PreferenceService.recordHeatmapSave;
    const store = await PreferenceService.ensureStore();
    return await store.get(KEY_RECORD_HEATMAP_EXPANDED, true) !== false;
  }

  static setRecordHeatmapExpanded(expanded: boolean): Promise<void> {
    const task = PreferenceService.recordHeatmapSave.then(async (): Promise<void> => {
      const store = await PreferenceService.ensureStore();
      const previous = store.getSync(KEY_RECORD_HEATMAP_EXPANDED, true) !== false;
      try {
        await store.put(KEY_RECORD_HEATMAP_EXPANDED, expanded);
        await store.flush();
      } catch (error) {
        await store.put(KEY_RECORD_HEATMAP_EXPANDED, previous);
        throw new Error(`Failed to save record heatmap expansion: ${String(error)}`);
      }
    });
    PreferenceService.recordHeatmapSave = task.catch((): void => {});
    return task;
  }

  static async setRecordEditLocked(locked: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = await store.get('record_edit_locked', false);
    try {
      await store.put('record_edit_locked', locked);
      await store.flush();
    } catch (error) {
      await store.put('record_edit_locked', previous);
      throw new Error(`Failed to save record edit lock: ${String(error)}`);
    }
  }

  static async setShelfViewMode(mode: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('shelf_view_mode', mode === 2 ? 3 : (mode === 1 || mode === 3 ? mode : 0));
    await store.flush();
  }

  static async setShelfGroup(group: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('shelf_selected_group', group);
    await store.flush();
  }

  static async getShelfStatusFilter(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(KEY_SHELF_STATUS_FILTER, 0);
    return value === 1 || value === 2 ? value : 0;
  }

  static async setShelfStatusFilter(value: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_SHELF_STATUS_FILTER, value === 1 || value === 2 ? value : 0);
    await store.flush();
  }

  static async setDefaultTab(idx: number): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_DEFAULT_TAB, idx);
    await s.flush();
  }

  static async getPrivacyAgreedVersion(): Promise<string> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_PRIVACY_AGREED_VERSION, '') as string;
  }

  static async setPrivacyAgreedVersion(version: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_PRIVACY_AGREED_VERSION, version);
    await s.flush();
  }

  static normalizeDefaultPlaybackSpeed(speed: number | undefined): number {
    if (typeof speed !== 'number' || !Number.isFinite(speed) || speed <= 0) return 1;
    return Math.round(Math.max(0.5, Math.min(PlatformCompat.maxPlaybackSpeed, speed)) * 20) / 20;
  }

  /** 仅供没有单本倍速记录的有声书起播时使用，不修改正在播放的书。 */
  static async getDefaultPlaybackSpeed(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(KEY_DEFAULT_PLAYBACK_SPEED, 1);
    return PreferenceService.normalizeDefaultPlaybackSpeed(typeof value === 'number' ? value : undefined);
  }

  static async setDefaultPlaybackSpeed(speed: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = await store.get(KEY_DEFAULT_PLAYBACK_SPEED, 1);
    try {
      await store.put(KEY_DEFAULT_PLAYBACK_SPEED, PreferenceService.normalizeDefaultPlaybackSpeed(speed));
      await store.flush();
    } catch (error) {
      await store.put(KEY_DEFAULT_PLAYBACK_SPEED, previous);
      const failure: Error = error;
      throw failure;
    }
  }

  /** 仅保留旧备份字段：0=自动恢复，1=共存，2=压低音量；播放不再读取此偏好。 */
  static async getAudioFocusMode(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const mode = await store.get(KEY_AUDIO_FOCUS_MODE, 0);
    return mode === 1 || mode === 2 ? mode : 0;
  }

  static async setAudioFocusMode(mode: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    const previous = await store.get(KEY_AUDIO_FOCUS_MODE, 0);
    await store.put(KEY_AUDIO_FOCUS_MODE, mode === 1 || mode === 2 ? mode : 0);
    try { await store.flush(); }
    catch (error) {
      await store.put(KEY_AUDIO_FOCUS_MODE, previous);
      const failure: Error = error;
      throw failure;
    }
  }

  static async getAudioPlaybackMode(): Promise<AudioPlaybackMode> {
    if (await PreferenceService.getAudioCoexistenceEnabled()) return AudioPlaybackMode.Coexistence;
    return await PreferenceService.getAudioAutoResume() ? AudioPlaybackMode.AutoResume : AudioPlaybackMode.Default;
  }

  static async setAudioPlaybackMode(mode: AudioPlaybackMode): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_AUDIO_COEXISTENCE_ENABLED, mode === AudioPlaybackMode.Coexistence);
    await store.put(KEY_AUDIO_AUTO_RESUME, mode === AudioPlaybackMode.AutoResume);
    await store.flush();
  }

  static async getAudioCoexistenceEnabled(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return (await store.get(KEY_AUDIO_COEXISTENCE_ENABLED, false)) === true;
  }

  static async setAudioCoexistenceEnabled(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_AUDIO_COEXISTENCE_ENABLED, enabled);
    await store.flush();
  }

  /** 仅供旧备份兼容；当前播放统一使用系统策略。 */
  static async getAudioInterruptMode(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_AUDIO_INTERRUPT_MODE, 0) as number;
  }

  static async setAudioInterruptMode(mode: number): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_AUDIO_INTERRUPT_MODE, mode);
    await s.flush();
  }

  /** 打开应用时续播上次内容；新安装和旧版本升级默认关闭。 */
  static async getAutoSleepEnabled(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return (await store.get('auto_sleep_enabled', false)) === true;
  }

  static async setAutoSleepEnabled(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put('auto_sleep_enabled', enabled);
    await store.flush();
  }

  static async getLastSleepMode(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    return (await store.get('last_sleep_mode', 1)) === 2 ? 2 : 1;
  }

  static async getLastSleepChapters(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get('last_sleep_chapters', 1);
    return typeof value === 'number' && Number.isInteger(value) && value >= 1 && value <= 999 ? value : 1;
  }

  static async setLastSleepChapters(count: number): Promise<void> {
    if (!Number.isInteger(count) || count < 1 || count > 999) return;
    const store = await PreferenceService.ensureStore();
    await store.put('last_sleep_chapters', count);
    await store.put('last_sleep_mode', 2);
    await store.flush();
  }

  static async getLastSleepMinutes(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get('last_sleep_minutes', 30);
    return typeof value === 'number' && Number.isInteger(value) && value >= 1 && value <= 1440 ? value : 30;
  }

  static async setLastSleepMinutes(minutes: number): Promise<void> {
    if (!Number.isInteger(minutes) || minutes < 1 || minutes > 1440) return;
    const store = await PreferenceService.ensureStore();
    await store.put('last_sleep_minutes', minutes);
    await store.put('last_sleep_mode', 1);
    await store.flush();
  }

  static async getAutoPlayOnLaunch(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return (await store.get(KEY_AUTO_PLAY_ON_LAUNCH, false)) === true;
  }

  static async getCoverSuperResolution(): Promise<boolean> {
    return await PreferenceService.getStoredCoverSuperResolution() &&
      await MembershipService.instance.hasCurrentEntitlement();
  }

  /** 原始偏好仅供内部读取；设置页和执行入口均使用 getCoverSuperResolution。 */
  static async getStoredCoverSuperResolution(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return (await store.get(KEY_COVER_SUPER_RESOLUTION, false)) === true;
  }

  static async getComicSuperResolution(): Promise<boolean> {
    const store = await PreferenceService.ensureStore();
    return (await store.get('comicSuperResolution', false)) === true &&
      await MembershipService.instance.hasCurrentEntitlement();
  }

  static async setComicSuperResolution(enabled: boolean): Promise<void> {
    if (enabled && !await MembershipService.instance.hasCurrentEntitlement()) {
      throw new Error('MEMBERSHIP_REQUIRED');
    }
    const store = await PreferenceService.ensureStore();
    const previous = await store.get('comicSuperResolution', false);
    try {
      await store.put('comicSuperResolution', enabled);
      await store.flush();
    } catch (error) {
      await store.put('comicSuperResolution', previous);
      throw new Error(`Failed to save comic super resolution preference: ${String(error)}`);
    }
  }

  static async setCoverSuperResolution(enabled: boolean): Promise<void> {
    if (enabled && !await MembershipService.instance.hasCurrentEntitlement()) {
      throw new Error('MEMBERSHIP_REQUIRED');
    }
    const store = await PreferenceService.ensureStore();
    const previous = await store.get(KEY_COVER_SUPER_RESOLUTION, false);
    try {
      await store.put(KEY_COVER_SUPER_RESOLUTION, enabled);
      await store.flush();
    } catch (error) {
      await store.put(KEY_COVER_SUPER_RESOLUTION, previous);
      throw new Error(`Failed to save cover super resolution preference: ${String(error)}`);
    }
    emitter.emit(EVT_COVER_SUPER_RESOLUTION_CHANGED);
  }

  static async setAutoPlayOnLaunch(enabled: boolean): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_AUTO_PLAY_ON_LAUNCH, enabled);
    await store.flush();
  }

  /** 失去焦点暂停后，是否在系统通知 RESUME 时自动恢复播放 */
  static async getAudioAutoResume(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_AUDIO_AUTO_RESUME, true) as boolean;
  }

  static async setAudioAutoResume(enabled: boolean): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_AUDIO_AUTO_RESUME, enabled);
    await s.flush();
  }

  /** 首页默认听书源，以导入源 URL 持久化。 */
  static async getHomeSourceUrl(): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(KEY_HOME_SOURCE_URL, '');
    return typeof value === 'string' ? value : '';
  }

  static async setHomeSourceUrl(sourceUrl: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_HOME_SOURCE_URL, sourceUrl);
    await store.flush();
    emitter.emit(EVT_HOME_SOURCE_CHANGED);
  }

  /** 频道是首页浏览偏好，不改动书源的搜索变量或定义。 */
  static async getHomeSourceChannel(sourceUrl: string): Promise<string> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(`home_source_channel:${sourceUrl}`, '');
    return typeof value === 'string' ? value : '';
  }

  static async setHomeSourceChannel(sourceUrl: string, channel: string): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(`home_source_channel:${sourceUrl}`, channel);
    await store.flush();
  }

  /** 首页切源弹框列数，与首页书籍栅格设置独立。 */
  static async getHomeSourceMenuColumns(): Promise<number> {
    const store = await PreferenceService.ensureStore();
    const value = await store.get(KEY_HOME_SOURCE_MENU_COLUMNS, 1);
    return value === 2 ? 2 : 1;
  }

  static async setHomeSourceMenuColumns(columns: number): Promise<void> {
    const store = await PreferenceService.ensureStore();
    await store.put(KEY_HOME_SOURCE_MENU_COLUMNS, columns === 2 ? 2 : 1);
    await store.flush();
  }

  /** 首页书籍栅格列数：1 / 2 / 3，默认 3 */
  static async getHomeGridColumns(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    const v = await s.get(KEY_HOME_GRID_COLUMNS, 3) as number;
    if (v < 1) return 1;
    if (v > 3) return 3;
    return v;
  }

  static async setHomeGridColumns(cols: number): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const clamped = cols < 1 ? 1 : (cols > 3 ? 3 : cols);
    await s.put(KEY_HOME_GRID_COLUMNS, clamped);
    await s.flush();
  }

  /** 缓存书池：来自搜索 / 在线源的书籍快照,用于让收藏 + 历史能在书架/历史页找到对应 Book */
  static async getCachedBooks(): Promise<string> {
    const s = await PreferenceService.ensureStore();
    return await s.get(KEY_CACHED_BOOKS, '[]') as string;
  }

  static async putCachedBookJson(json: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_CACHED_BOOKS, json);
    await s.flush();
  }

  /**
   * 清空"书架 + 播放记录":收藏 / 历史 / 每本进度 / 上次播放 / 卡片快照 / 旧缓存池。
   * 保留:应用设置、登录信息、卡片 formId 等其余偏好。
   */
  static async clearBookshelfAndHistory(): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.delete(KEY_FAVORITES);
    await s.delete(KEY_PINNED_FAVORITES);
    await s.delete(KEY_HISTORY);
    await s.delete(KEY_LAST_PLAYED);
    await s.delete(KEY_WIDGET_PLAYER_SNAPSHOT);
    await PreferenceService.writeWidgetSnapshot('null');
    await s.delete(KEY_CACHED_BOOKS);
    // 逐本进度 progress_v1_* + 逐本跳过头尾 skip_v1_*:枚举全部 key,前缀匹配删除
    try {
      const all = await s.getAll() as Record<string, Object>;
      for (const key of Object.keys(all)) {
        if (key.startsWith(KEY_PROGRESS_PREFIX) || key.startsWith(KEY_CHAPTER_PROGRESS_PREFIX)
          || key.startsWith(KEY_SKIP_PREFIX)) {
          await s.delete(key);
        }
      }
    } catch (_e) { /* ignore */ }
    PreferenceService.progressMemo.clear();
    PreferenceService.chapterProgressMemo.clear();
    PreferenceService.skipMemo.clear();
    await s.flush();
    PreferenceService.notifyFavoriteChanged();
    PreferenceService.notifyHistoryChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

  /** 清空在线收藏与播放记录，保留本地导入书的收藏和每本书的跳过头尾设置。 */
  static async clearOnlineFavoritesAndHistory(): Promise<void> {
    const s = await PreferenceService.ensureStore();
    // 保留 import_* 收藏 ID
    const ids = await PreferenceService.getFavorites();
    const importIds = ids.filter((id: string) => id.startsWith('import_'));
    await s.put(KEY_FAVORITES, JSON.stringify(importIds));
    await PreferenceService.prunePinnedFavorites(importIds);
    await s.delete(KEY_HISTORY);
    await s.delete(KEY_LAST_PLAYED);
    await s.delete(KEY_WIDGET_PLAYER_SNAPSHOT);
    await PreferenceService.writeWidgetSnapshot('null');
    await s.delete(KEY_CACHED_BOOKS);
    // 仅删 progress_v1_*，保留 skip_v1_*
    try {
      const all = await s.getAll() as Record<string, Object>;
      for (const key of Object.keys(all)) {
        if (key.startsWith(KEY_PROGRESS_PREFIX) || key.startsWith(KEY_CHAPTER_PROGRESS_PREFIX)) {
          await s.delete(key);
        }
      }
    } catch (_e) { /* ignore */ }
    PreferenceService.progressMemo.clear();
    PreferenceService.chapterProgressMemo.clear();
    // skipMemo 不清——跳过头尾设置是用户主动配置
    await s.flush();
    PreferenceService.notifyFavoriteChanged();
    PreferenceService.notifyHistoryChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

  /** 卡片快照:主进程写,FormExtensionAbility 在 onAddForm/onUpdateForm 里读 */
  static async getWidgetPlayerSnapshot(): Promise<WidgetPlayerSnapshot | null> {
    await PreferenceService.widgetStateWrites.catch((): void => {});
    const s = await PreferenceService.widgetStore('player_widget_state');
    let raw = await s.get(KEY_WIDGET_PLAYER_SNAPSHOT, '');
    if (!raw) raw = await (await PreferenceService.ensureStore()).get(KEY_WIDGET_PLAYER_SNAPSHOT, '');
    if (typeof raw !== 'string') return null;
    if (!raw) return null;
    try {
      return JSON.parse(raw) as WidgetPlayerSnapshot;
    } catch (_e) {
      return null;
    }
  }

  static async setWidgetPlayerSnapshot(snap: WidgetPlayerSnapshot): Promise<void> {
    await PreferenceService.writeWidgetSnapshot(JSON.stringify(snap));
  }

  /** 主进程写快照，卡片进程写登记；分库避免整份 Preferences 缓存互相覆盖。 */
  private static async widgetStore(name: string): Promise<preferences.Preferences> {
    const context = PreferenceService.widgetContext;
    if (!context) throw new Error('Widget preferences not initialized');
    await preferences.removePreferencesFromCache(context, { name: name });
    return preferences.getPreferences(context, { name: name });
  }

  private static writeWidgetSnapshot(raw: string): Promise<void> {
    const write = PreferenceService.widgetStateWrites.catch((): void => {}).then(async (): Promise<void> => {
      const store = await PreferenceService.widgetStore('player_widget_state');
      await store.put(KEY_WIDGET_PLAYER_SNAPSHOT, raw);
      await store.flush();
    });
    PreferenceService.widgetStateWrites = write;
    return write;
  }

  private static async widgetFormBuckets(store: preferences.Preferences): Promise<FormIdBucket[]> {
    let raw = await store.get(KEY_WIDGET_FORM_IDS, '');
    // 新存储尚无登记时兼容旧版；写入空数组后不再恢复已删除的旧 ID。
    if (!raw) raw = await (await PreferenceService.ensureStore()).get(KEY_WIDGET_FORM_IDS, '[]');
    if (typeof raw !== 'string') return [];
    return JSON.parse(raw);
  }

  /** 已添加到桌面的卡片 formId 列表(按卡片名 name 分桶) */
  static async getWidgetFormIds(name: string): Promise<string[]> {
    await PreferenceService.widgetFormWrites.catch((): void => {});
    const s = await PreferenceService.widgetStore('player_widget_forms');
    const arr = await PreferenceService.widgetFormBuckets(s);
    const bucket = arr.find((b) => b.name === name);
    return bucket ? bucket.ids.slice() : [];
  }

  static async addWidgetFormId(name: string, formId: string): Promise<void> {
    await PreferenceService.changeWidgetFormId(name, formId, false);
  }

  static async removeWidgetFormId(name: string, formId: string): Promise<void> {
    await PreferenceService.changeWidgetFormId(name, formId, true);
  }

  private static changeWidgetFormId(name: string, formId: string, remove: boolean): Promise<void> {
    const write = PreferenceService.widgetFormWrites.catch((): void => {}).then(async (): Promise<void> => {
      const s = await PreferenceService.widgetStore('player_widget_forms');
      const arr = await PreferenceService.widgetFormBuckets(s);
      let bucket = arr.find((item: FormIdBucket): boolean => item.name === name);
      if (!bucket) {
        bucket = { name: name, ids: [] };
        arr.push(bucket);
      }
      if (remove) bucket.ids = bucket.ids.filter((id: string): boolean => id !== formId);
      else if (formId && !bucket.ids.includes(formId)) bucket.ids.push(formId);
      await s.put(KEY_WIDGET_FORM_IDS, JSON.stringify(arr));
      await s.flush();
    });
    PreferenceService.widgetFormWrites = write;
    return write;
  }

  static async getPreloadChapters(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    const count = await s.get(KEY_PRELOAD_CHAPTERS, 3) as number;
    if (Number.isInteger(count) && count >= 0 && count <= 50) {
      return count;
    }
    return 3;
  }

  static async setPreloadChapters(count: number): Promise<void> {
    if (!Number.isInteger(count) || count < 0 || count > 50) throw new Error('Invalid preload count');
    const s = await PreferenceService.ensureStore();
    const previous = await PreferenceService.getPreloadChapters();
    await s.put(KEY_PRELOAD_CHAPTERS, count);
    try {
      await s.flush();
    } catch (error) {
      await s.put(KEY_PRELOAD_CHAPTERS, previous);
      throw new Error(String(error));
    }
  }

  static async getSearchConcurrency(): Promise<number> {
    return PreferenceService.getStoredSearchConcurrency();
  }

  /** 搜索和设置均读取本机偏好，不依赖会员或联网核验。 */
  static async getStoredSearchConcurrency(): Promise<number> {
    const s = await PreferenceService.ensureStore();
    const count = await s.get(KEY_SEARCH_CONCURRENCY, 3);
    return typeof count === 'number' && Number.isInteger(count) && count >= 1 && count <= 12 ? count : 3;
  }

  static async setSearchConcurrency(count: number): Promise<void> {
    if (!Number.isInteger(count) || count < 1 || count > 12) {
      throw new Error('Search concurrency must be an integer from 1 to 12');
    }
    const s = await PreferenceService.ensureStore();
    const previous = await s.get(KEY_SEARCH_CONCURRENCY, 3);
    await s.put(KEY_SEARCH_CONCURRENCY, count);
    try {
      await s.flush();
    } catch (error) {
      await s.put(KEY_SEARCH_CONCURRENCY, previous);
      if (error instanceof Error) throw error;
      throw new Error(String(error));
    }
  }

  /** 获取搜索历史 */
  static async setSearchHistory(history: string[]): Promise<void> {
    if (!GeneralSettings.current.historyEnabled) return;
    const s = await PreferenceService.ensureStore();
    await s.put(KEY_SEARCH_HISTORY, JSON.stringify(history.slice(0, MAX_SEARCH_HISTORY)));
    await s.flush();
  }

  static async getSearchExact(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return s.get('search_exact', false).then((value): boolean => value === true);
  }

  static async getSearchByAuthor(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return s.get('search_by_author', false).then((value): boolean => value === true);
  }

  static async getSearchTextOnly(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return s.get('search_text_only', false).then((value): boolean => value === true);
  }

  static async getSearchAudioOnly(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return s.get('search_audio_only', false).then((value): boolean => value === true);
  }

  static async getSearchComicOnly(): Promise<boolean> {
    const s = await PreferenceService.ensureStore();
    return s.get('search_comic_only', false).then((value): boolean => value === true);
  }

  static async setSearchOptions(exact: boolean, byAuthor: boolean,
    textOnly: boolean = false, audioOnly: boolean = false, comicOnly: boolean = false): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.put('search_exact', exact);
    await s.put('search_by_author', byAuthor);
    await s.put('search_text_only', textOnly);
    await s.put('search_audio_only', audioOnly);
    await s.put('search_comic_only', comicOnly);
    await s.flush();
  }

  static async getSearchHistory(): Promise<string[]> {
    if (!GeneralSettings.current.historyEnabled) return [];
    const s = await PreferenceService.ensureStore();
    const raw = await s.get(KEY_SEARCH_HISTORY, '[]') as string;
    try {
      return JSON.parse(raw) as string[];
    } catch (_e) {
      return [];
    }
  }

  /** 添加搜索历史 */
  static async addSearchHistory(keyword: string): Promise<void> {
    if (!GeneralSettings.current.historyEnabled) return;
    if (!keyword || keyword.trim().length === 0) return;
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getSearchHistory();
    const trimmed = keyword.trim();
    const idx = list.indexOf(trimmed);
    if (idx >= 0) {
      list.splice(idx, 1);
    }
    list.unshift(trimmed);
    if (list.length > MAX_SEARCH_HISTORY) {
      list.length = MAX_SEARCH_HISTORY;
    }
    await s.put(KEY_SEARCH_HISTORY, JSON.stringify(list));
    await s.flush();
  }

  /** 删除单条搜索历史 */
  static async removeSearchHistory(keyword: string): Promise<void> {
    const s = await PreferenceService.ensureStore();
    const list = await PreferenceService.getSearchHistory();
    const filtered = list.filter((item: string) => item !== keyword);
    await s.put(KEY_SEARCH_HISTORY, JSON.stringify(filtered));
    await s.flush();
  }

  /** 清空全部搜索历史 */
  static async clearSearchHistory(): Promise<void> {
    const s = await PreferenceService.ensureStore();
    await s.delete(KEY_SEARCH_HISTORY);
    await s.flush();
  }

  /** 自动同步只读取书架和续播白名单，不导出账号、历史、设置或本地文件。 */
  static async exportLibrarySyncValues(): Promise<LibrarySyncValue[]> {
    const store = await PreferenceService.ensureStore();
    return PreferenceService.librarySyncValues(store);
  }

  private static librarySyncValues(store: preferences.Preferences): LibrarySyncValue[] {
    const values: LibrarySyncValue[] = [];
    const shelfRaw = store.getSync(KEY_FAVORITES, '[]');
    const pinRaw = store.getSync(KEY_PINNED_FAVORITES, '[]');
    const favorites: string[] = JSON.parse(typeof shelfRaw === 'string' ? shelfRaw : '[]');
    const pins: string[] = JSON.parse(typeof pinRaw === 'string' ? pinRaw : '[]');
    for (const id of favorites) {
      if (LibrarySyncValue.online(id)) values.push(new LibrarySyncValue('shelf', id, '1'));
    }
    for (const id of pins) {
      if (LibrarySyncValue.online(id) && favorites.includes(id)) values.push(new LibrarySyncValue('pin', id, '1'));
    }
    for (const edit of BookPresentation.edits) {
      if (LibrarySyncValue.online(edit.bookId) && edit.group) values.push(new LibrarySyncValue('group', edit.bookId, edit.group));
    }
    const historyRaw = store.getSync(KEY_HISTORY, '[]');
    const history: PlayHistoryItem[] = JSON.parse(typeof historyRaw === 'string' ? historyRaw : '[]');
    for (const item of history) {
      if (!item || !LibrarySyncValue.online(item.bookId)) continue;
      const record = new LibrarySyncHistory();
      record.bookId = item.bookId; record.chapterId = item.chapterId;
      record.progressMs = item.progressMs; record.updatedAt = item.updatedAt;
      record.chapterTitle = item.chapterTitle; record.durationMs = item.durationMs;
      record.sourceUrl = item.sourceUrl; record.bookUrl = item.bookUrl;
      const raw = JSON.stringify(record);
      if (LibrarySyncModel.validHistory(record.bookId, raw)) values.push(new LibrarySyncValue('history', record.bookId, raw));
    }
    for (const key of Object.keys(store.getAllSync())) {
      if (!key.startsWith(KEY_PROGRESS_PREFIX)) continue;
      const id = key.substring(KEY_PROGRESS_PREFIX.length);
      const raw = store.getSync(key, '');
      if (LibrarySyncValue.online(id) && typeof raw === 'string' && LibrarySyncModel.validProgress('play', id, raw)) {
        values.push(new LibrarySyncValue('play', id, raw));
      }
    }
    return values.sort(LibrarySyncModel.order);
  }

  /** 同步比较并写入，读写之间不 await；本轮抓取之后发生的本机操作优先留给下一轮。 */
  static async applyLibrarySyncValues(records: LibrarySyncValue[], expected: LibrarySyncValue[],
    guard: () => void = (): void => {}): Promise<LibrarySyncValue[]> {
    const store = await PreferenceService.ensureStore();
    guard();
    const current = new Map<string, string>();
    PreferenceService.librarySyncValues(store).forEach((v: LibrarySyncValue): void => {
      current.set(LibrarySyncValue.key(v), v.value);
    });
    const baseline = new Map<string, string>();
    expected.forEach((v: LibrarySyncValue): void => { baseline.set(LibrarySyncValue.key(v), v.value); });
    const shelfRaw = store.getSync(KEY_FAVORITES, '[]');
    const pinRaw = store.getSync(KEY_PINNED_FAVORITES, '[]');
    let favorites: string[] = JSON.parse(typeof shelfRaw === 'string' ? shelfRaw : '[]');
    let pins: string[] = JSON.parse(typeof pinRaw === 'string' ? pinRaw : '[]');
    const edits: BookPresentationEdit[] = JSON.parse(JSON.stringify(BookPresentation.edits));
    const applied: LibrarySyncValue[] = [];
    let shelfChanged = false;
    const historyRaw = store.getSync(KEY_HISTORY, '[]');
    let history: PlayHistoryItem[] = JSON.parse(typeof historyRaw === 'string' ? historyRaw : '[]');
    let historyChanged = false;
    for (const record of records) {
      const key = LibrarySyncValue.key(record);
      if ((current.get(key) ?? '') !== (baseline.get(key) ?? '') || !LibrarySyncValue.online(record.bookId)) continue;
      if (record.kind === 'shelf') {
        favorites = favorites.filter((id: string): boolean => id !== record.bookId);
        if (record.value) favorites.push(record.bookId);
        shelfChanged = true;
      } else if (record.kind === 'pin') {
        pins = pins.filter((id: string): boolean => id !== record.bookId);
        if (record.value) pins.push(record.bookId);
        shelfChanged = true;
      } else if (record.kind === 'group') {
        let edit = edits.find((item: BookPresentationEdit): boolean => item.bookId === record.bookId);
        if (!edit) { edit = new BookPresentationEdit(); edit.bookId = record.bookId; edits.push(edit); }
        edit.group = record.value;
        shelfChanged = true;
      } else if (record.kind === 'history') {
        if (record.value && !LibrarySyncModel.validHistory(record.bookId, record.value)) continue;
        history = history.filter((item: PlayHistoryItem): boolean => item.bookId !== record.bookId);
        if (record.value) {
          const item: PlayHistoryItem = JSON.parse(record.value);
          history.push(item);
        }
        historyChanged = true;
      } else if (record.kind === 'play') {
        if (record.value) {
          if (!LibrarySyncModel.validProgress('play', record.bookId, record.value)) continue;
          const progress: PlayProgress = JSON.parse(record.value);
          store.putSync(KEY_PROGRESS_PREFIX + record.bookId, record.value);
          PreferenceService.progressMemo.set(record.bookId, progress);
          // 手动点回远端当前章节也应使用同一个最新时间位置。
          const chapter = new ChapterPlayProgress();
          chapter.bookId = progress.bookId; chapter.chapterId = progress.chapterId;
          chapter.positionMs = progress.positionMs; chapter.durationMs = progress.durationMs; chapter.updatedAt = progress.updatedAt;
          const chapterRaw = store.getSync(KEY_CHAPTER_PROGRESS_PREFIX + record.bookId, '[]');
          const saved: ChapterPlayProgress[] = JSON.parse(typeof chapterRaw === 'string' ? chapterRaw : '[]');
          const next = [chapter].concat(saved.filter((item: ChapterPlayProgress): boolean => item.chapterId !== chapter.chapterId))
            .slice(0, MAX_CHAPTER_PROGRESS_PER_BOOK);
          store.putSync(KEY_CHAPTER_PROGRESS_PREFIX + record.bookId, JSON.stringify(next));
          PreferenceService.chapterProgressMemo.set(record.bookId, next);
        } else {
          store.deleteSync(KEY_PROGRESS_PREFIX + record.bookId);
          PreferenceService.progressMemo.delete(record.bookId);
        }
      } else continue;
      applied.push(record);
    }
    if (shelfChanged) {
      store.putSync(KEY_FAVORITES, JSON.stringify(favorites));
      store.putSync(KEY_PINNED_FAVORITES, JSON.stringify(pins.filter((id: string): boolean => favorites.includes(id))));
      store.putSync('book_presentation_v1', JSON.stringify(edits));
      BookPresentation.edits = edits;
      BookPresentation.groups = Array.from(new Set(BookPresentation.groups.concat(edits.map((e: BookPresentationEdit): string => e.group))))
        .filter((name: string): boolean => !!name);
      store.putSync('shelf_groups_v1', JSON.stringify(BookPresentation.groups));
    }
    if (historyChanged) {
      const localHistory = history.filter((item: PlayHistoryItem): boolean => !LibrarySyncValue.online(item.bookId));
      const onlineHistory = history.filter((item: PlayHistoryItem): boolean => LibrarySyncValue.online(item.bookId))
        .sort((a: PlayHistoryItem, b: PlayHistoryItem): number => b.updatedAt - a.updatedAt || a.bookId.localeCompare(b.bookId))
        .slice(0, Math.max(0, 50 - localHistory.length));
      store.putSync(KEY_HISTORY, JSON.stringify(localHistory.concat(onlineHistory)
        .sort((a: PlayHistoryItem, b: PlayHistoryItem): number => b.updatedAt - a.updatedAt || a.bookId.localeCompare(b.bookId))));
    }
    if (applied.length > 0) await store.flush();
    if (historyChanged) PreferenceService.notifyHistoryChanged();
    if (shelfChanged) { PreferenceService.notifyFavoriteChanged(); emitter.emit(EVT_FAVORITES_CHANGED); }
    return applied;
  }

  /** 导出允许跨设备迁移的白名单偏好，不包含账号、卡片和本地导入数据。 */
  static async exportBackupSnapshot(): Promise<PreferenceBackupSnapshot> {
    await PreferenceService.appearanceSave;
    const snapshot = new PreferenceBackupSnapshot();
    snapshot.descendingBookIds = [];
    snapshot.favorites = (await PreferenceService.getFavorites())
      .filter((id: string) => !id.startsWith('import_'));
    snapshot.pinnedFavorites = (await PreferenceService.getPinnedFavorites())
      .filter((id: string): boolean => !id.startsWith('import_'));
    snapshot.history = (await PreferenceService.getHistory())
      .filter((item: PlayHistoryItem): boolean => !!item && typeof item.bookId === 'string' &&
        !item.bookId.startsWith('import_'));
    const lastPlayed = await PreferenceService.getLastPlayed();
    snapshot.lastPlayed = lastPlayed && typeof lastPlayed.bookId === 'string' &&
      !lastPlayed.bookId.startsWith('import_') ? lastPlayed : null;
    snapshot.colorMode = await PreferenceService.getColorMode();
    snapshot.materialStyle = AppAppearance.current.material;
    snapshot.accentColor = AppAppearance.current.accent;
    snapshot.themeSelection = new AppThemeSelection(AppAppearance.current.themeBundleId,
      AppAppearance.current.accent, AppAppearance.current.material);
    snapshot.defaultTab = await PreferenceService.getDefaultTab();
    snapshot.autoPlayOnLaunch = await PreferenceService.getAutoPlayOnLaunch();
    snapshot.audioInterruptMode = await PreferenceService.getAudioInterruptMode();
    snapshot.audioAutoResume = await PreferenceService.getAudioAutoResume();
    snapshot.audioFocusMode = await PreferenceService.getAudioFocusMode();
    snapshot.audioCoexistenceEnabled = await PreferenceService.getAudioCoexistenceEnabled();
    snapshot.defaultPlaybackSpeed = await PreferenceService.getDefaultPlaybackSpeed();
    snapshot.homeGridColumns = await PreferenceService.getHomeGridColumns();
    snapshot.preloadChapters = await PreferenceService.getPreloadChapters();
    snapshot.searchConcurrency = await PreferenceService.getSearchConcurrency();
    snapshot.searchRecommendations = GeneralSettings.current.searchRecommendations;
    const s = await PreferenceService.ensureStore();
    const all = await s.getAll() as Record<string, Object>;
    for (const key of Object.keys(all)) {
      if (key.startsWith(KEY_PROGRESS_PREFIX)) {
        const bookId = key.substring(KEY_PROGRESS_PREFIX.length);
        if (bookId.startsWith('import_')) continue;
        const progress = await PreferenceService.getProgress(bookId);
        if (progress) snapshot.progresses.push(progress);
      } else if (key.startsWith(KEY_TOC_ORDER_PREFIX)) {
        const bookId = key.substring(KEY_TOC_ORDER_PREFIX.length);
        if (bookId && !bookId.startsWith('import_') && await PreferenceService.getTocOrder(bookId)) {
          snapshot.descendingBookIds.push(bookId);
        }
      } else if (key.startsWith(KEY_SKIP_PREFIX)) {
        const bookId = key.substring(KEY_SKIP_PREFIX.length);
        if (bookId.startsWith('import_')) continue;
        const config = await PreferenceService.getSkipConfig(bookId);
        if (config) {
          const backup = new BookSkipBackup();
          backup.bookId = bookId;
          backup.skipIntro = config.skipIntro;
          backup.skipOutro = config.skipOutro;
          snapshot.skipConfigs.push(backup);
        }
      }
    }
    return snapshot;
  }

  /** 恢复跨设备偏好，保留目标设备已有的本地导入书数据。 */
  static async restoreBackupSnapshot(snapshot: PreferenceBackupSnapshot): Promise<void> {
    await PreferenceService.appearanceSave;
    const s = await PreferenceService.ensureStore();
    const localFavorites = (await PreferenceService.getFavorites())
      .filter((id: string) => id.startsWith('import_'));
    const existingPins = await PreferenceService.getPinnedFavorites();
    const localHistory = (await PreferenceService.getHistory())
      .filter((item: PlayHistoryItem) => item.bookId.startsWith('import_'));
    const restoredFavorites = snapshot.favorites
      .filter((id: string) => !!id && !id.startsWith('import_'));
    const restoredHistory = snapshot.history
      .filter((item: PlayHistoryItem) => !!item && !!item.bookId && !item.bookId.startsWith('import_'));
    await s.put(KEY_FAVORITES, JSON.stringify(localFavorites.concat(restoredFavorites)));
    const restoredPins = snapshot.pinnedFavorites ?? existingPins;
    const nextPins = existingPins.filter((id: string): boolean => localFavorites.includes(id))
      .concat(restoredPins.filter((id: string): boolean => restoredFavorites.includes(id)));
    await s.put(KEY_PINNED_FAVORITES, JSON.stringify(Array.from(new Set(nextPins))));
    await s.put(KEY_HISTORY, JSON.stringify(localHistory.concat(restoredHistory).slice(0, 50)));
    if (snapshot.lastPlayed && !snapshot.lastPlayed.bookId.startsWith('import_')) {
      await s.put(KEY_LAST_PLAYED, JSON.stringify(snapshot.lastPlayed));
    } else {
      await s.delete(KEY_LAST_PLAYED);
    }

    const all = await s.getAll() as Record<string, Object>;
    for (const key of Object.keys(all)) {
      if (key.startsWith(KEY_PROGRESS_PREFIX)) {
        const bookId = key.substring(KEY_PROGRESS_PREFIX.length);
        if (!bookId.startsWith('import_')) await s.delete(key);
      } else if (snapshot.descendingBookIds !== undefined && key.startsWith(KEY_TOC_ORDER_PREFIX)) {
        const bookId = key.substring(KEY_TOC_ORDER_PREFIX.length);
        if (!bookId.startsWith('import_')) await s.delete(key);
      } else if (key.startsWith(KEY_CHAPTER_PROGRESS_PREFIX)) {
        const bookId = key.substring(KEY_CHAPTER_PROGRESS_PREFIX.length);
        if (!bookId.startsWith('import_')) await s.delete(key);
      } else if (key.startsWith(KEY_SKIP_PREFIX)) {
        const bookId = key.substring(KEY_SKIP_PREFIX.length);
        if (!bookId.startsWith('import_')) await s.delete(key);
      }
    }
    PreferenceService.progressMemo.clear();
    PreferenceService.chapterProgressMemo.clear();
    PreferenceService.skipMemo.clear();
    if (snapshot.descendingBookIds !== undefined) {
      PreferenceService.tocOrderMemo.clear();
      for (const bookId of snapshot.descendingBookIds) {
        if (!bookId || bookId.startsWith('import_')) continue;
        PreferenceService.tocOrderMemo.set(bookId, true);
        await s.put(KEY_TOC_ORDER_PREFIX + bookId, true);
      }
    }
    for (const progress of snapshot.progresses) {
      if (!progress || !progress.bookId || progress.bookId.startsWith('import_')) continue;
      PreferenceService.progressMemo.set(progress.bookId, progress);
      await s.put(KEY_PROGRESS_PREFIX + progress.bookId, JSON.stringify(progress));
    }
    for (const skip of snapshot.skipConfigs) {
      if (!skip || !skip.bookId || skip.bookId.startsWith('import_')) continue;
      const config: SkipConfig = { skipIntro: skip.skipIntro, skipOutro: skip.skipOutro };
      PreferenceService.skipMemo.set(skip.bookId, config);
      await s.put(KEY_SKIP_PREFIX + skip.bookId, JSON.stringify(config));
    }

    const material: number = AppAppearance.normalizeMaterial(snapshot.materialStyle ?? 0);
    const accent: string = AppAppearance.normalizeAccent(snapshot.accentColor ?? '');
    const selection: AppThemeSelection = PreferenceService.decodeThemeSelection(
      snapshot.themeSelection === undefined ? '' : JSON.stringify(snapshot.themeSelection), accent, material);
    const previousTheme = await s.get(KEY_THEME_SELECTION, '');
    await s.put(KEY_COLOR_MODE, snapshot.colorMode);
    await s.put(KEY_DEFAULT_TAB, snapshot.defaultTab);
    await s.put(KEY_AUTO_PLAY_ON_LAUNCH, snapshot.autoPlayOnLaunch === true);
    await s.put(KEY_AUDIO_INTERRUPT_MODE, snapshot.audioInterruptMode);
    await s.put(KEY_AUDIO_AUTO_RESUME, snapshot.audioAutoResume);
    await s.put(KEY_AUDIO_FOCUS_MODE,
      snapshot.audioFocusMode === 1 || snapshot.audioFocusMode === 2 ? snapshot.audioFocusMode : 0);
    await s.put(KEY_AUDIO_COEXISTENCE_ENABLED, snapshot.audioCoexistenceEnabled === true);
    await s.put(KEY_DEFAULT_PLAYBACK_SPEED,
      PreferenceService.normalizeDefaultPlaybackSpeed(snapshot.defaultPlaybackSpeed));
    await s.put(KEY_HOME_GRID_COLUMNS, snapshot.homeGridColumns);
    await s.put(KEY_PRELOAD_CHAPTERS, Number.isFinite(snapshot.preloadChapters) ?
      Math.max(0, Math.min(50, Math.round(snapshot.preloadChapters))) : 3);
    await s.put('search_recommendations', snapshot.searchRecommendations !== false);
    await s.put(KEY_SEARCH_CONCURRENCY, typeof snapshot.searchConcurrency === 'number' &&
      Number.isInteger(snapshot.searchConcurrency) && snapshot.searchConcurrency >= 1 &&
      snapshot.searchConcurrency <= 12 ? snapshot.searchConcurrency : 3);
    try {
      await s.put(KEY_THEME_SELECTION, JSON.stringify(selection));
      await s.flush();
    } catch (error) {
      await s.put(KEY_THEME_SELECTION, previousTheme);
      throw new Error(error instanceof Error ? error.message : 'Theme preferences restore failed');
    }
    PreferenceService.publishThemeSelection(selection);
    GeneralSettings.current.searchRecommendations = snapshot.searchRecommendations !== false;
    PreferenceService.notifyFavoriteChanged();
    PreferenceService.notifyHistoryChanged();
    emitter.emit(EVT_FAVORITES_CHANGED, { data: { bookId: '' } });
  }

}
