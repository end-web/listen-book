import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { SliderGestureModifier } from '../utils/SliderGestureModifier';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { SettingsHintButton } from '../components/SettingsHintButton';
import { GeneralSettings } from '../model/GeneralSettings';
import { AppAppearance } from '../model/AppAppearance';
import { ThemeEditorRoute } from '../model/ThemeDocument';
import { MembershipState } from '../model/MembershipState';
import { VipFeatureBadge } from '../components/VipFeatureBadge';
import { MembershipService } from '../service/MembershipService';
import { ImmersiveActionButton } from '../components/ImmersiveActionButton';
import { ImmersiveOptionTabs } from '../components/ImmersiveOptionTabs';
import { ConfigurationConstant } from '@kit.AbilityKit';
import { common } from '@kit.AbilityKit';
import { Binding, UIUtils } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppTheme, AppRadius, AppSpace, AppFont, AppColor } from '../theme/Theme';
import { AudioPlaybackMode, PreferenceService } from '../service/PreferenceService';
import { AudioService } from '../service/AudioService';
import { AudioFocusService } from '../service/AudioFocusService';
import { ChapterCacheService } from '../service/ChapterCacheService';
import { WidgetUpdater } from '../service/WidgetUpdater';
import { WindowUtils } from '../utils/WindowUtils';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { PlatformCompat } from '../utils/PlatformCompat';
import { ReaderPage } from './ReaderPage';
import { RankingSettingsComponent } from '../components/RankingSettingsComponent';
import { AppearanceSettingsComponent } from '../components/AppearanceSettingsComponent';
import { CoverSuperResolutionService } from '../service/CoverSuperResolutionService';
import { ReaderCacheService, ReaderCacheKind, ReaderCacheUsage, ReaderCacheCleanup } from '../service/ReaderCacheService';
import { OnlineTextContentCache } from '../service/text/OnlineTextContentCache';

interface ThemeOption {
  mode: number;
  label: ResourceStr;
}

interface TabOption {
  idx: number;
  label: ResourceStr;
}

const THEME_OPTIONS: ThemeOption[] = [
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET, label: $r('app.string.language_system') },
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT, label: $r('app.string.localized_settings_page_001') },
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_DARK, label: $r('app.string.localized_settings_page_002') }
];

const TAB_OPTIONS: TabOption[] = [
  { idx: 0, label: $r('app.string.bottom_tab_icon_home') },
  { idx: 1, label: $r('app.string.hicar_shelf') },
  { idx: 2, label: $r('app.string.guide_group_record') },
  { idx: 3, label: $r('app.string.bottom_tab_icon_profile') }
];

interface PreloadOption {
  count: number;
  label: ResourceStr;
}

const PRELOAD_OPTIONS: PreloadOption[] = [
  { count: 0, label: $r('app.string.localized_settings_page_003') },
  { count: 1, label: $r('app.string.localized_settings_page_004') },
  { count: 3, label: $r('app.string.settings_preload_three_chapters') },
  { count: 5, label: $r('app.string.localized_settings_page_005') },
  { count: 10, label: $r('app.string.localized_settings_page_006') },
  { count: -1, label: '' }
];

const ROW_INDENT: number = AppSpace.Md;
const APP_LANGUAGES: string[] = ['default', 'zh-Hans', 'en'];
const SEARCH_CONCURRENCY_OPTIONS: number[] = [3, 6, 9, 12];
const MINI_PLAYER_HIDE_MINUTES: number[] = [-1, 0, 1, 5, 10, 20];
const AUDIO_PLAYBACK_MODES: AudioPlaybackMode[] = [
  AudioPlaybackMode.Default, AudioPlaybackMode.Coexistence, AudioPlaybackMode.AutoResume
];

enum SettingsCacheKind { Text, Comic, Audio }

@ComponentV2
struct LayoutInteractionSwitch {
  @Require @Param title: Resource;
  @Param hint: Resource | null = null;
  @Require @Param isOn: boolean;
  @Param available: boolean = true;
  @Require @Param controlId: string;
  @Event onSave: (enabled: boolean) => Promise<void> = async (): Promise<void> => {};

  private async change(enabled: boolean): Promise<void> {
    if (enabled === this.isOn) return;
    try {
      await this.onSave(enabled);
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    }
  }

  build() {
    Row() {
      Row({ space: 2 }) {
        Text(this.title).fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary).flexShrink(1)
        if (this.hint !== null) {
          SettingsHintButton({ title: this.title, message: this.hint })
        }
      }.layoutWeight(1).alignItems(VerticalAlign.Center)
      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .selectedColor(AppColor.Brand)
        .accessibilityText(this.title)
        .onChange((enabled: boolean): void => { this.change(enabled); })
        .id(this.controlId)
    }
    .width('100%')
    .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Xs, bottom: AppSpace.Xs })
    .constraintSize({ minHeight: 52 })
    .enabled(this.available)
    .gesture(TapGesture().onAction((): void => { this.change(!this.isOn); }))
  }
}

@ComponentV2
export struct SettingsPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  @Local generalSettings: GeneralSettings = GeneralSettings.current;
  @Local appearance: AppAppearance = AppAppearance.current;
  @Local savingGeneral: boolean = false;
  @Local currentMode: number = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  @Local appLanguage: string = 'default';
  @Local savingLanguage: boolean = false;
  @Local selectedThemeIndex: number = 0;
  @Local defaultTab: number = 0;
  @Local autoPlayOnLaunch: boolean = false;
  @Local isSavingAutoPlayOnLaunch: boolean = false;
  @Local defaultPlaybackSpeed: number = 1;
  @Local defaultPlaybackSpeedDraft: number = 1;
  @Local isSavingDefaultPlaybackSpeed: boolean = false;
  @Local audioPlaybackMode: AudioPlaybackMode = AudioPlaybackMode.AutoResume;
  @Local isSavingAudioPlaybackMode: boolean = false;
  @Local preloadCount: number = 3;
  @Local preloadDraft: string = '3';
  @Local preloadCustom: boolean = false;
  @Local membership: MembershipState = MembershipState.current;
  @Local membershipService: MembershipService = MembershipService.instance;
  @Local searchConcurrency: number = 3;
  @Local searchConcurrencyDraft: string = '3';
  @Local searchConcurrencyCustom: boolean = false;
  @Local isSavingSearchConcurrency: boolean = false;
  @Local isSavingPreload: boolean = false;
  @Local isLoaded: boolean = false;
  @Local preferencesLoadFailed: boolean = false;
  @Local searchConcurrencyLoading: boolean = true;
  @Local searchConcurrencyLoadFailed: boolean = false;
  private alive: boolean = false;
  private preferencesLoadSerial: number = 0;
  @Local coverSuperResolution: boolean = false;
  @Local isSavingCoverSuperResolution: boolean = false;
  @Local readerCacheUsage: ReaderCacheUsage = new ReaderCacheUsage();
  @Local readerCacheLoading: boolean = true;
  @Local readerCacheFailed: boolean = false;
  @Local audioCacheBytes: number = 0;
  @Local audioCacheLoading: boolean = true;
  @Local audioCacheFailed: boolean = false;
  @Local clearingCache: boolean = false;
  @Local viewportWidth: number = 0;
  @Local viewportHeight: number = 0;
  private viewportUpdateTimerId: number = -1;

  aboutToAppear(): void {
    this.alive = true;
    this.loadPrefs();
    this.loadReaderCacheUsage();
    this.loadAudioCacheUsage();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.preferencesLoadSerial++;
    this.cancelViewportUpdateTimer();
  }

  private cancelViewportUpdateTimer(): void {
    if (this.viewportUpdateTimerId !== -1) {
      clearTimeout(this.viewportUpdateTimerId);
      this.viewportUpdateTimerId = -1;
    }
  }

  private handleViewportSizeChange(newValue: SizeOptions): void {
    if (typeof newValue.width !== 'number' || typeof newValue.height !== 'number') return;
    const width: number = newValue.width;
    const height: number = newValue.height;
    if (Math.abs(width - this.viewportWidth) < 1 && Math.abs(height - this.viewportHeight) < 1) return;
    this.cancelViewportUpdateTimer();
    this.viewportUpdateTimerId = setTimeout(() => {
      this.viewportUpdateTimerId = -1;
      this.viewportWidth = width;
      this.viewportHeight = height;
    }, 0);
  }

  private isCompactLayout(): boolean {
    return AdaptiveLayout.isCompact(this.viewportWidth, this.viewportHeight);
  }

  private horizontalPadding(): number {
    return AdaptiveLayout.isCompact(this.viewportWidth, this.viewportHeight) ? AppSpace.Sm : AppSpace.Md;
  }

  private async loadPrefs(): Promise<void> {
    const serial = ++this.preferencesLoadSerial;
    this.isLoaded = false;
    this.preferencesLoadFailed = false;
    // 首屏只读取本地偏好；权益由现有生命周期静默刷新，提交会员设置时才等待鉴权。
    this.loadSearchConcurrency(serial);
    try {
      const mode = await PreferenceService.getColorMode();
      const appLanguage = await PreferenceService.getAppLanguage();
      const defaultTab = await PreferenceService.getDefaultTab();
      const autoPlay = await PreferenceService.getAutoPlayOnLaunch();
      const coverResolution = await PreferenceService.getCoverSuperResolution();
      const defaultPlaybackSpeed = await PreferenceService.getDefaultPlaybackSpeed();
      const audioPlaybackMode = await PreferenceService.getAudioPlaybackMode();
      const preloadCount = await PreferenceService.getPreloadChapters();
      if (!this.alive || serial !== this.preferencesLoadSerial) return;
      this.currentMode = mode;
      this.appLanguage = appLanguage;
      this.selectedThemeIndex = Math.max(0, THEME_OPTIONS.findIndex((opt: ThemeOption) => opt.mode === mode));
      this.defaultTab = defaultTab;
      this.autoPlayOnLaunch = autoPlay;
      this.coverSuperResolution = coverResolution && this.membership.hasAccess;
      this.defaultPlaybackSpeed = defaultPlaybackSpeed;
      this.defaultPlaybackSpeedDraft = defaultPlaybackSpeed;
      this.audioPlaybackMode = audioPlaybackMode;
      this.preloadCount = preloadCount;
      this.preloadDraft = preloadCount.toString();
      this.preloadCustom = !PRELOAD_OPTIONS.some((opt: PreloadOption): boolean => opt.count === preloadCount);
      this.isLoaded = true;
    } catch (_error) {
      if (this.alive && serial === this.preferencesLoadSerial) this.preferencesLoadFailed = true;
    }
  }

  private async loadSearchConcurrency(serial: number): Promise<void> {
    this.searchConcurrencyLoading = true;
    this.searchConcurrencyLoadFailed = false;
    try {
      const count = await PreferenceService.getStoredSearchConcurrency();
      if (!this.alive || serial !== this.preferencesLoadSerial) return;
      this.searchConcurrency = count;
      this.searchConcurrencyDraft = this.searchConcurrency.toString();
      this.searchConcurrencyCustom = !SEARCH_CONCURRENCY_OPTIONS.includes(this.searchConcurrency);
    } catch (_error) {
      if (this.alive && serial === this.preferencesLoadSerial) this.searchConcurrencyLoadFailed = true;
    } finally {
      if (this.alive && serial === this.preferencesLoadSerial) this.searchConcurrencyLoading = false;
    }
  }

  private async setDefaultTab(idx: number): Promise<void> {
    this.defaultTab = idx;
    await PreferenceService.setDefaultTab(idx);
  }

  private async setAppLanguage(index: number): Promise<void> {
    this.savingLanguage = true;
    try {
      await PreferenceService.setAppLanguage(APP_LANGUAGES[index]);
      this.appLanguage = APP_LANGUAGES[index];
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.language_restart_hint') });
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.savingLanguage = false;
    }
  }

  private async setCoverSuperResolution(enabled: boolean): Promise<void> {
    if (this.isSavingCoverSuperResolution || !CoverSuperResolutionService.supported() ||
      this.coverSuperResolution === enabled) return;
    const previous = this.coverSuperResolution;
    this.isSavingCoverSuperResolution = true;
    this.coverSuperResolution = enabled;
    try {
      if (enabled && !await this.membershipService.hasCurrentEntitlement()) {
        this.coverSuperResolution = previous;
        if (this.alive) this.getUIContext().getPromptAction().showToast({ message: this.membershipService.message });
        return;
      }
      if (!this.alive) return;
      await PreferenceService.setCoverSuperResolution(enabled);
    } catch (_error) {
      this.coverSuperResolution = previous;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingCoverSuperResolution = false;
    }
  }

  private async setAutoPlayOnLaunch(enabled: boolean): Promise<void> {
    if (this.isSavingAutoPlayOnLaunch || this.autoPlayOnLaunch === enabled) return;
    const previous = this.autoPlayOnLaunch;
    this.isSavingAutoPlayOnLaunch = true;
    this.autoPlayOnLaunch = enabled;
    try {
      await PreferenceService.setAutoPlayOnLaunch(enabled);
    } catch (error) {
      this.autoPlayOnLaunch = previous;
      hilog.warn(0xFF00, 'SettingsPage', 'Save auto play on launch failed: %{public}s', String(error));
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingAutoPlayOnLaunch = false;
    }
  }

  private async setDefaultPlaybackSpeed(speed: number): Promise<void> {
    if (!this.isLoaded || this.isSavingDefaultPlaybackSpeed) return;
    const rate = PreferenceService.normalizeDefaultPlaybackSpeed(speed);
    if (rate === this.defaultPlaybackSpeed) return;
    this.isSavingDefaultPlaybackSpeed = true;
    try {
      await PreferenceService.setDefaultPlaybackSpeed(rate);
      this.defaultPlaybackSpeed = rate;
      this.defaultPlaybackSpeedDraft = rate;
    } catch (_error) {
      this.defaultPlaybackSpeedDraft = this.defaultPlaybackSpeed;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingDefaultPlaybackSpeed = false;
    }
  }

  private async setAudioPlaybackMode(mode: AudioPlaybackMode): Promise<void> {
    if (!this.isLoaded || this.isSavingAudioPlaybackMode || this.audioPlaybackMode === mode) return;
    this.isSavingAudioPlaybackMode = true;
    try {
      await PreferenceService.setAudioPlaybackMode(mode);
      if (this.alive) this.audioPlaybackMode = mode;
      try {
        await AudioFocusService.getInstance().applyPlaybackMode(mode);
      } catch (error) {
        hilog.warn(0xFF00, 'SettingsPage', 'Apply audio playback mode failed: %{public}s', String(error));
        if (this.alive) {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_audio_mode_apply_failed') });
        }
      }
    } catch (error) {
      hilog.warn(0xFF00, 'SettingsPage', 'Save audio playback mode failed: %{public}s', String(error));
      if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingAudioPlaybackMode = false;
    }
  }

  private submitPreload(): void {
    if (!this.isLoaded || this.isSavingPreload) return;
    const count = Number(this.preloadDraft);
    if (!/^[0-9]+$/.test(this.preloadDraft) || !Number.isInteger(count) || count < 0 || count > 50) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_preload_range') });
      return;
    }
    this.setPreloadCount(count, this.preloadCustom);
  }

  private choosePreload(index: number): void {
    if (!this.isLoaded || this.isSavingPreload || index < 0 || index >= PRELOAD_OPTIONS.length) return;
    this.preloadCustom = PRELOAD_OPTIONS[index].count < 0;
    if (!this.preloadCustom) this.preloadDraft = PRELOAD_OPTIONS[index].count.toString();
  }

  private async setPreloadCount(count: number, custom: boolean = false): Promise<void> {
    if (this.isSavingPreload) return;
    this.isSavingPreload = true;
    try {
      await PreferenceService.setPreloadChapters(count);
      ChapterCacheService.getInstance().setPreloadCount(count);
      AudioService.getInstance().refreshPreload();
      this.preloadCount = count;
      this.preloadDraft = count.toString();
      this.preloadCustom = custom;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_preload_saved', count) });
    } catch (error) {
      this.preloadDraft = this.preloadCount.toString();
      hilog.warn(0xFF00, 'SettingsPage', 'Save preload failed: %{public}s', String(error));
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingPreload = false;
    }
  }

  @Monitor('membership.confirmedInactive')
  private onMembershipChanged(): void {
    if (this.membership.confirmedInactive && !this.membership.hasAccess) {
      this.coverSuperResolution = false;
    }
  }

  private async submitSearchConcurrency(): Promise<void> {
    if (this.isSavingSearchConcurrency) return;
    const count = Number(this.searchConcurrencyDraft);
    if (!new RegExp('^[0-9]+$').test(this.searchConcurrencyDraft) ||
      !Number.isInteger(count) || count < 1 || count > 12) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_search_concurrency_range') });
      return;
    }
    await this.setSearchConcurrency(count, this.searchConcurrencyCustom);
  }

  private async chooseSearchConcurrency(index: number): Promise<void> {
    if (this.isSavingSearchConcurrency || index < 0 || index > 4) return;
    this.searchConcurrencyCustom = index === 4;
    if (!this.searchConcurrencyCustom) this.searchConcurrencyDraft = SEARCH_CONCURRENCY_OPTIONS[index].toString();
  }

  private async setSearchConcurrency(count: number, custom: boolean): Promise<void> {
    if (!this.alive || this.isSavingSearchConcurrency || this.searchConcurrencyLoading ||
      this.searchConcurrencyLoadFailed) return;
    const previous = this.searchConcurrency;
    const previousCustom = this.searchConcurrencyCustom;
    this.isSavingSearchConcurrency = true;
    try {
      await PreferenceService.setSearchConcurrency(count);
      if (!this.alive) return;
      this.searchConcurrency = count;
      this.searchConcurrencyDraft = count.toString();
      this.searchConcurrencyCustom = custom;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_search_concurrency_saved', count) });
    } catch (error) {
      if (!this.alive) return;
      this.searchConcurrencyDraft = previous.toString();
      this.searchConcurrencyCustom = previousCustom;
      hilog.warn(0xFF00, 'SettingsPage', 'Save search concurrency failed: %{public}s', String(error));
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally {
      this.isSavingSearchConcurrency = false;
    }
  }

  private async setColorMode(mode: number): Promise<void> {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const appCtx = ctx.getApplicationContext();
    try {
      appCtx.setColorMode(mode);
    } catch (_e) { /* system API may throw on invalid context */ }
    this.currentMode = mode;
    const newIndex = THEME_OPTIONS.findIndex((opt: ThemeOption) => opt.mode === mode);
    this.selectedThemeIndex = newIndex !== -1 ? newIndex : 0;
    await PreferenceService.setColorMode(mode);

    // 延迟更新状态栏，让主题切换完成后再应用
    setTimeout(() => {
      WindowUtils.updateColorMode(mode);
    }, 100);
  }

  private async loadReaderCacheUsage(): Promise<void> {
    this.readerCacheLoading = true;
    this.readerCacheFailed = false;
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) throw new Error('Context unavailable');
      await OnlineTextContentCache.migrateStorage(context);
      const usage = await ReaderCacheService.usage();
      if (this.alive) this.readerCacheUsage = usage;
    } catch (_error) {
      if (this.alive) this.readerCacheFailed = true;
    } finally { if (this.alive) this.readerCacheLoading = false; }
  }

  private async loadAudioCacheUsage(): Promise<void> {
    this.audioCacheLoading = true;
    this.audioCacheFailed = false;
    try {
      const bytes = await ChapterCacheService.getInstance().getCacheUsage();
      if (this.alive) this.audioCacheBytes = bytes;
    } catch (_error) {
      if (this.alive) this.audioCacheFailed = true;
    } finally { if (this.alive) this.audioCacheLoading = false; }
  }

  private cacheSize(bytes: number): string {
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KiB`;
    if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MiB`;
    return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GiB`;
  }

  private cacheTitle(kind: SettingsCacheKind): ResourceStr {
    if (kind === SettingsCacheKind.Audio) return $r('app.string.settings_audio_cache_title');
    return kind === SettingsCacheKind.Text ? $r('app.string.settings_text_cache_title') : $r('app.string.settings_comic_cache_title');
  }

  private cacheLoading(kind: SettingsCacheKind): boolean {
    return kind === SettingsCacheKind.Audio ? this.audioCacheLoading : this.readerCacheLoading;
  }

  private cacheFailed(kind: SettingsCacheKind): boolean {
    return kind === SettingsCacheKind.Audio ? this.audioCacheFailed : this.readerCacheFailed;
  }

  private cacheSummary(kind: SettingsCacheKind): ResourceStr {
    if (this.cacheLoading(kind)) return $r('app.string.settings_reader_cache_loading');
    if (this.cacheFailed(kind)) return $r('app.string.settings_reader_cache_unavailable');
    if (kind === SettingsCacheKind.Audio) return $r('app.string.settings_reader_cache_summary',
      this.cacheSize(this.audioCacheBytes), this.cacheSize(ChapterCacheService.CACHE_LIMIT));
    return $r('app.string.settings_reader_cache_summary',
      this.cacheSize(kind === SettingsCacheKind.Text ? this.readerCacheUsage.textBytes : this.readerCacheUsage.comicBytes),
      this.cacheSize(kind === SettingsCacheKind.Text ? ReaderCacheService.TEXT_LIMIT : ReaderCacheService.COMIC_LIMIT));
  }

  private async refreshCacheUsage(kind: SettingsCacheKind): Promise<void> {
    if (kind === SettingsCacheKind.Audio) await this.loadAudioCacheUsage();
    else await this.loadReaderCacheUsage();
  }

  private async clearCache(kind: SettingsCacheKind): Promise<void> {
    if (this.clearingCache || this.cacheLoading(kind)) return;
    if (this.cacheFailed(kind)) { await this.refreshCacheUsage(kind); return; }
    this.clearingCache = true;
    try {
      const prompt = this.getUIContext().getPromptAction();
      let choiceIndex: number = -1;
      try {
        const choice = await prompt.showDialog({
          title: this.cacheTitle(kind),
          message: kind === SettingsCacheKind.Audio ? $r('app.string.settings_audio_cache_confirm') : $r('app.string.settings_reader_cache_confirm'),
          buttons: [{ text: $r('app.string.common_cancel'), color: AppTheme.TextSecondary },
            { text: $r('app.string.settings_reader_cache_clear'), color: AppColor.Brand }]
        });
        choiceIndex = choice.index;
      } catch (_dialogError) { return; }
      if (choiceIndex !== 1 || !this.alive) return;
      let result: ReaderCacheCleanup = new ReaderCacheCleanup();
      if (kind === SettingsCacheKind.Audio) {
        const audioResult = await ChapterCacheService.getInstance().clearAllCache();
        result.releasedBytes = audioResult.releasedBytes;
        result.protectedCount = audioResult.protectedCount;
        result.failed = audioResult.failed;
      } else {
        const context = this.getUIContext().getHostContext();
        if (!context) throw new Error('Context unavailable');
        result = kind === SettingsCacheKind.Text ? await OnlineTextContentCache.clear(context) :
          await ReaderCacheService.clear(ReaderCacheKind.Comic);
        if (kind === SettingsCacheKind.Text) ReaderPage.clearTextContentCache();
      }
      if (!this.alive) return;
      await this.refreshCacheUsage(kind);
      if (this.alive) {
        try {
          prompt.showToast({ message: $r('app.string.settings_reader_cache_result',
            this.cacheSize(result.releasedBytes), result.protectedCount, result.failed) });
        } catch (_toastError) { /* 占用已刷新，提示失败不改变清理结果。 */ }
      }
    } catch (_error) {
      if (this.alive) {
        await this.refreshCacheUsage(kind);
        if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_reader_cache_clear_failed') });
      }
    } finally { if (this.alive) this.clearingCache = false; }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column() {
          if (!this.isLoaded) {
            Row({ space: AppSpace.Sm }) {
              if (!this.preferencesLoadFailed) {
                InfinityLoadingIndicator({ indicatorSize: 20 })
              }
              Text(this.preferencesLoadFailed ? $r('app.string.settings_load_failed') : $r('app.string.settings_loading'))
                .fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).layoutWeight(1)
              if (this.preferencesLoadFailed) {
                Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                  .fontColor(AppColor.Brand).onClick((): void => { this.loadPrefs(); })
              }
            }.width('100%').padding({ bottom: AppSpace.Sm })
          }
          // 设置分组始终铺满当前容器，避免横屏按行配对后短卡片下方出现大块留白。
          GridRow({ columns: 1,
            gutter: Math.max(AppSpace.Sm,
              AdaptiveLayout.sectionSpacing(this.viewportWidth, this.viewportHeight) - AppSpace.Xxs) }) {
            GridCol() { this.buildAppearanceGroup() }.enabled(this.isLoaded)
            GridCol() { this.buildLanguageGroup() }.enabled(this.isLoaded && !this.savingLanguage)
            GridCol() { this.buildInteractionGroup() }
            GridCol() { this.buildLaunchGroup() }.enabled(this.isLoaded)
            GridCol() { this.buildPlaybackGroup() }.enabled(this.isLoaded)
            GridCol() { this.buildCacheGroup() }.enabled(this.isLoaded)
            GridCol() { this.buildSearchGroup() }
            GridCol() { this.buildGeneralGroup() }.enabled(this.isLoaded)
            GridCol() { RankingSettingsComponent() }
          }.width('100%')
        }.width('100%').padding({
          left: this.horizontalPadding(), right: this.horizontalPadding(),
          top: this.headerHeight + AppSpace.Sm, bottom: WindowUtils.getBottomSafeVp() + AppSpace.Xl
        })
      }.width('100%').height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
        this.buildHeader()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onSizeChange((_oldValue: SizeOptions, newValue: SizeOptions) => {
      this.handleViewportSizeChange(newValue);
    })
  }

  private async setSearchRecommendations(enabled: boolean): Promise<void> {
    if (!this.isLoaded || this.savingGeneral || enabled === this.generalSettings.searchRecommendations) return;
    this.savingGeneral = true;
    try { await PreferenceService.setSearchRecommendations(enabled); }
    catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally { this.savingGeneral = false; }
  }

  private async setAudioCacheWifiOnly(enabled: boolean): Promise<void> {
    if (!this.isLoaded || this.savingGeneral || enabled === this.generalSettings.audioCacheWifiOnly) return;
    this.savingGeneral = true;
    try { await PreferenceService.setAudioCacheWifiOnly(enabled); }
    catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally { this.savingGeneral = false; }
  }

  private async setMiniPlayerHideMinutes(index: number): Promise<void> {
    const minutes = MINI_PLAYER_HIDE_MINUTES[index];
    if (!this.isLoaded || this.savingGeneral || minutes === undefined ||
      minutes === this.generalSettings.miniPlayerHideMinutes) return;
    this.savingGeneral = true;
    try { await PreferenceService.setMiniPlayerHideMinutes(minutes); }
    catch (_error) {
      if (this.alive) this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    } finally { this.savingGeneral = false; }
  }

  private async setShowShelfSource(enabled: boolean): Promise<void> {
    if (this.savingGeneral) return;
    const previous: boolean = this.generalSettings.showShelfSource;
    if (previous === enabled) return;
    this.savingGeneral = true;
    this.generalSettings.showShelfSource = enabled;
    try {
      await PreferenceService.setShowShelfSource(enabled);
    } catch (_error) {
      this.generalSettings.showShelfSource = previous;
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.tts_save_error') });
    } finally { this.savingGeneral = false; }
  }

  @Builder
  buildGeneralGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.shelf_title'))
      Column() {
        this.buildSwitchItem(
          $r('app.string.settings_shelf_source'),
          '',
          UIUtils.makeBinding<boolean>(() => this.generalSettings.showShelfSource),
          (enabled: boolean): void => { this.setShowShelfSource(enabled); },
          UIUtils.makeBinding<boolean>(() => this.isLoaded && !this.savingGeneral)
        )
      }.width('100%')
        .backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildHeader() {
    Row() {
      SymbolGlyph($r('sys.symbol.chevron_left'))
        .fontSize(24)
        .fontColor([AppTheme.TextPrimary])
        .onClick(() => this.navStack.pop())
      Text($r('app.string.reader_settings'))
        .fontSize(AppFont.TitleL)
        .fontColor(AppTheme.TextPrimary)
        .fontWeight(FontWeight.Bold)
        .margin({ left: AppSpace.Sm })
    }
    .width('100%')
    .padding({
      top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm,
      left: AppSpace.Md,
      right: AppSpace.Md,
      bottom: this.isCompactLayout() ? AppSpace.Sm : AppSpace.Md
    })
  }

  @Builder
  buildGroupTitle(title: ResourceStr) {
    Text(title)
      .fontSize(AppFont.Body)
      .fontColor(AppTheme.TextTertiary)
      .padding({ left: AppSpace.Sm, bottom: 6 })
  }

  @Builder
  buildDivider() {
    Divider()
      .strokeWidth(0.5)
      .color(AppTheme.Divider)
      .margin({ left: ROW_INDENT })
  }

  @Builder
  buildAppearanceGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_appearance_group'))

      Column() {
        Row({ space: AppSpace.Sm }) {
          Column({ space: 2 }) {
            Text($r('app.string.settings_theme_mode'))
              .fontSize(AppFont.BodyL)
              .fontColor(AppTheme.TextPrimary)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          ImmersiveOptionTabs({
            labels: THEME_OPTIONS.map((opt: ThemeOption): ResourceStr => opt.label),
            selected: this.selectedThemeIndex,
            onSelect: (index: number): void => { this.setColorMode(THEME_OPTIONS[index].mode); }
          })

        }
        .width('100%')
        .padding({
          left: ROW_INDENT,
          right: AppSpace.Xs,
          top: AppSpace.Xs,
          bottom: AppSpace.Xs
        })
        .constraintSize({ minHeight: 56 })

        this.buildDivider()
        AppearanceSettingsComponent({ onEditTheme: (): void => {
          this.navStack.pushPathByName('themeEditor', new ThemeEditorRoute(AppAppearance.current.themeBundleId));
        } })
        this.buildDivider()
        Row({ space: AppSpace.Sm }) {
          Text($r('app.string.theme_bundle_title')).fontSize(AppFont.BodyL)
            .fontColor(AppTheme.TextPrimary).layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16)
            .fontColor([AppTheme.TextSecondary])
        }.width('100%').padding({ left: ROW_INDENT, right: ROW_INDENT,
          top: AppSpace.Sm, bottom: AppSpace.Sm }).constraintSize({ minHeight: 52 })
          .id('settings-app-background-entry')
          .onClick((): void => { this.navStack.pushPathByName('appBackground', ''); })
        this.buildDivider()
        this.buildSwitchItem(
          $r('app.string.settings_cover_super_resolution'),
          CoverSuperResolutionService.supported() ? $r('app.string.settings_cover_super_resolution_desc')
            : $r('app.string.settings_cover_super_resolution_unavailable'),
          UIUtils.makeBinding<boolean>(() => this.coverSuperResolution && this.membership.hasAccess),
          (enabled: boolean): void => { this.setCoverSuperResolution(enabled); },
          UIUtils.makeBinding<boolean>(() =>
            this.isLoaded && !this.isSavingCoverSuperResolution && CoverSuperResolutionService.supported()),
          true
        )
      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildLanguageGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.language_title'))
      Column() {
        this.buildSelectItem(
          $r('app.string.language_app'),
          UIUtils.makeBinding<string>(() => AppLocale.text($r('app.string.language_apply_hint'))),
          [
            { value: $r('app.string.language_system') },
            { value: $r('app.string.language_chinese') },
            { value: 'English' }
          ],
          UIUtils.makeBinding<number>(() => APP_LANGUAGES.indexOf(this.appLanguage)),
          (index: number): void => { this.setAppLanguage(index); },
          UIUtils.makeBinding<boolean>(() => this.isLoaded && !this.savingLanguage)
        )
      }.width('100%').id('settings-app-language')
        .backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildInteractionGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_interaction_group'))
      Column() {
        LayoutInteractionSwitch({
          title: $r('app.string.settings_aggregate_home'),
          hint: $r('app.string.settings_aggregate_home_hint'),
          isOn: this.generalSettings.aggregateHome,
          controlId: 'settings-aggregate-home',
          onSave: PreferenceService.setAggregateHome
        })
        this.buildDivider()
        LayoutInteractionSwitch({
          title: $r('app.string.appearance_floating_bottom_tabs'),
          isOn: this.appearance.verticalBottomTabs,
          available: PlatformCompat.supports(24),
          controlId: 'appearance-floating-bottom-tabs',
          onSave: PreferenceService.setVerticalBottomTabs
        })
        this.buildDivider()
        LayoutInteractionSwitch({
          title: $r('app.string.settings_swipe_switch_tabs'),
          hint: $r('app.string.settings_swipe_switch_tabs_desc'),
          isOn: this.generalSettings.swipeSwitchTabs,
          controlId: 'settings-swipe-switch-tabs',
          onSave: PreferenceService.setSwipeSwitchTabs
        })
        this.buildDivider()
        LayoutInteractionSwitch({
          title: $r('app.string.settings_ranking_scroll_feedback'),
          hint: $r('app.string.settings_ranking_scroll_feedback_desc'),
          isOn: this.generalSettings.rankingScrollFeedback,
          controlId: 'settings-ranking-scroll-feedback',
          onSave: PreferenceService.setRankingScrollFeedback
        })
        this.buildDivider()
        LayoutInteractionSwitch({
          title: $r('app.string.settings_adaptive_handedness'),
          hint: $r('app.string.settings_adaptive_handedness_desc'),
          isOn: this.generalSettings.adaptiveHandedness,
          controlId: 'settings-adaptive-handedness',
          onSave: PreferenceService.setAdaptiveHandedness
        })
      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildLaunchGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_launch_group'))

      Column() {
        this.buildSelectItem(
          $r('app.string.localized_settings_page_007'),
          UIUtils.makeBinding<string>(() => ''),
          TAB_OPTIONS.map((opt: TabOption): SelectOption => { return { value: opt.label }; }),
          UIUtils.makeBinding<number>(() => this.defaultTab),
          (index: number) => this.setDefaultTab(index),
          UIUtils.makeBinding<boolean>(() => this.isLoaded)
        )

        this.buildDivider()

        this.buildSwitchItem(
          $r('app.string.settings_auto_play_on_launch'),
          $r('app.string.settings_auto_play_on_launch_desc'),
          UIUtils.makeBinding<boolean>(() => this.autoPlayOnLaunch),
          (isOn: boolean) => this.setAutoPlayOnLaunch(isOn),
          UIUtils.makeBinding<boolean>(() => !this.isSavingAutoPlayOnLaunch)
        )
      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildPlaybackGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_playback_group'))

      Column() {
        Column({ space: AppSpace.Xs }) {
          Row({ space: AppSpace.Sm }) {
            Row({ space: 2 }) {
              Text($r('app.string.settings_default_playback_speed')).fontSize(AppFont.BodyL)
                .fontColor(AppTheme.TextPrimary).flexShrink(1)
              SettingsHintButton({
                title: $r('app.string.settings_default_playback_speed'),
                message: $r('app.string.settings_default_playback_speed_desc')
              })
            }.layoutWeight(1).alignItems(VerticalAlign.Center)
            Text(this.defaultPlaybackSpeedDraft.toFixed(2) + 'x')
              .fontSize(AppFont.BodyL).fontColor(AppColor.Brand)
              .id('settings-default-speed-value')
          }.width('100%')
          Row({ space: AppSpace.Xs }) {
            this.buildDefaultSpeedButton(false)
            Slider({ value: this.defaultPlaybackSpeedDraft, min: 0.5, max: PlatformCompat.maxPlaybackSpeed, step: 0.05 })
              .attributeModifier(new SliderGestureModifier(0.5, PlatformCompat.maxPlaybackSpeed))
              .blockColor(AppColor.Brand).selectedColor(AppColor.Brand).layoutWeight(1)
              .accessibilityText($r('app.string.settings_default_playback_speed'))
              .onChange((value: number, mode: SliderChangeMode): void => {
                this.defaultPlaybackSpeedDraft = PreferenceService.normalizeDefaultPlaybackSpeed(value);
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                  this.setDefaultPlaybackSpeed(this.defaultPlaybackSpeedDraft);
                }
              })
              .id('settings-default-speed-slider')
            this.buildDefaultSpeedButton(true)
          }.width('100%')
        }.width('100%')
          .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Sm, bottom: AppSpace.Sm })
          .enabled(this.isLoaded && !this.isSavingDefaultPlaybackSpeed)

        this.buildDivider()

        Row({ space: AppSpace.Sm }) {
          Row({ space: 2 }) {
            Text($r('app.string.settings_audio_mode_title'))
              .fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary).flexShrink(1)
            SettingsHintButton({
              title: $r('app.string.settings_audio_mode_title'),
              message: $r('app.string.settings_audio_mode_desc')
            })
          }.layoutWeight(1).alignItems(VerticalAlign.Center)
          ImmersiveOptionTabs({
            labels: [$r('app.string.settings_audio_mode_default'),
              $r('app.string.settings_audio_coexistence_title'), $r('app.string.settings_audio_auto_resume_title')],
            selected: this.audioPlaybackMode,
            onSelect: (index: number): void => { this.setAudioPlaybackMode(AUDIO_PLAYBACK_MODES[index]); }
          }).enabled(this.isLoaded && !this.isSavingAudioPlaybackMode)
            .accessibilityText($r('app.string.settings_audio_mode_title'))
            .id('settings-audio-mode')
        }.width('100%')
          .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Xs, bottom: AppSpace.Xs })
          .constraintSize({ minHeight: 52 })

        this.buildDivider()

        Column({ space: AppSpace.Xs }) {
          Row({ space: AppSpace.Sm }) {
            Row({ space: 2 }) {
              Text($r('app.string.settings_mini_player_hide')).fontSize(AppFont.BodyL)
                .fontColor(AppTheme.TextPrimary).flexShrink(1)
              SettingsHintButton({
                title: $r('app.string.settings_mini_player_hide'),
                message: $r('app.string.settings_mini_player_hide_desc')
              })
            }.layoutWeight(1).alignItems(VerticalAlign.Center)
            ImmersiveOptionTabs({
              labels: [$r('app.string.settings_mini_player_hide_off'), $r('app.string.settings_mini_player_hide_never'),
                $r('app.string.settings_mini_player_hide_1'), $r('app.string.settings_mini_player_hide_5'),
                $r('app.string.settings_mini_player_hide_10'), $r('app.string.settings_mini_player_hide_20')],
              selected: Math.max(0, MINI_PLAYER_HIDE_MINUTES.indexOf(this.generalSettings.miniPlayerHideMinutes)),
              onSelect: (index: number): void => { this.setMiniPlayerHideMinutes(index); }
            }).enabled(this.isLoaded && !this.savingGeneral)
          }.width('100%')
        }.width('100%')
          .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Sm, bottom: AppSpace.Sm })
      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildDefaultSpeedButton(increase: boolean) {
    Button({ type: ButtonType.Circle, stateEffect: false }) {
      SymbolGlyph(increase ? $r('sys.symbol.plus') : $r('sys.symbol.minus'))
        .fontSize(20).fontColor([AppColor.Brand])
    }
    .width(44).height(44)
    .backgroundColor(Color.Transparent).hoverEffect(HoverEffect.None)
    .enabled(this.isLoaded && !this.isSavingDefaultPlaybackSpeed &&
      (increase ? this.defaultPlaybackSpeedDraft < PlatformCompat.maxPlaybackSpeed : this.defaultPlaybackSpeedDraft > 0.5))
    .opacity((increase ? this.defaultPlaybackSpeedDraft < PlatformCompat.maxPlaybackSpeed : this.defaultPlaybackSpeedDraft > 0.5) ? 1 : 0.4)
    .accessibilityText(increase ? $r('app.string.player_speed_increase') : $r('app.string.player_speed_decrease'))
    .onClick((): void => {
      this.setDefaultPlaybackSpeed(this.defaultPlaybackSpeedDraft + (increase ? 0.05 : -0.05));
    })
    .id(increase ? 'settings-default-speed-increase' : 'settings-default-speed-decrease')
  }

  @Builder
  buildCacheGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_cache_group'))
      Column() {
        Row({ space: AppSpace.Sm }) {
          Column({ space: 4 }) {
            Text($r('app.string.audio_cache_wifi_only')).fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary)
            Text($r('app.string.audio_cache_wifi_only_hint')).fontSize(AppFont.Caption)
              .fontColor(AppTheme.TextSecondary)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Toggle({ type: ToggleType.Switch, isOn: this.generalSettings.audioCacheWifiOnly })
            .selectedColor(AppColor.Brand).enabled(this.isLoaded && !this.savingGeneral)
            .onChange((enabled: boolean): void => { this.setAudioCacheWifiOnly(enabled); })
            .id('settings-audio-cache-wifi-only')
        }.width('100%').padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Sm, bottom: AppSpace.Sm })
        this.buildDivider()
        Column({ space: AppSpace.Xs }) {
          Text($r('app.string.settings_preload_custom')).fontSize(AppFont.BodyL)
            .fontColor(AppTheme.TextPrimary).width('100%')
          Row({ space: AppSpace.Sm }) {
            ImmersiveOptionTabs({
              labels: PRELOAD_OPTIONS.map((opt: PreloadOption): ResourceStr => opt.count < 0 ? $r('app.string.settings_preload_custom_tab') : opt.label),
              fillWidth: true,
              selected: this.preloadCustom ? PRELOAD_OPTIONS.length - 1 : PRELOAD_OPTIONS.findIndex((opt: PreloadOption): boolean => opt.count === Number(this.preloadDraft)),
              onSelect: (index: number): void => { this.choosePreload(index); }
            }).layoutWeight(1.5)
            TextInput({ text: this.preloadDraft, placeholder: $r('app.string.settings_preload_input_hint') })
              .type(InputType.Number).maxLength(2).layoutWeight(1).height(40)
              .onChange((value: string): void => { this.preloadDraft = value; this.preloadCustom = true; })
            ImmersiveActionButton({ onPress: (): void => this.submitPreload() }).layoutWeight(0.8)
          }.width('100%').alignItems(VerticalAlign.Center)
          .enabled(this.isLoaded && !this.isSavingPreload)
        }.width('100%')
          .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Sm, bottom: AppSpace.Sm })

        this.buildDivider()

        this.buildCacheItem(SettingsCacheKind.Text)

        this.buildDivider()

        this.buildCacheItem(SettingsCacheKind.Comic)

        this.buildDivider()

        this.buildCacheItem(SettingsCacheKind.Audio)

      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildSearchGroup() {
    Column() {
      this.buildGroupTitle($r('app.string.settings_search_group'))
      Column() {
        this.buildSwitchItem(
          $r('app.string.settings_search_recommendations'),
          $r('app.string.settings_search_recommendations_desc'),
          UIUtils.makeBinding<boolean>(() => this.generalSettings.searchRecommendations),
          (enabled: boolean): void => { this.setSearchRecommendations(enabled); },
          UIUtils.makeBinding<boolean>(() => this.isLoaded && !this.savingGeneral)
        )
        this.buildDivider()
        Column({ space: AppSpace.Xs }) {
          Row({ space: 2 }) {
            Text($r('app.string.settings_search_concurrency'))
              .fontSize(AppFont.BodyL)
              .fontColor(AppTheme.TextPrimary)
              .flexShrink(1)
            SettingsHintButton({
              title: $r('app.string.settings_search_concurrency'),
              message: $r('app.string.settings_search_concurrency_description')
            })
          }.width('100%')
          if (this.searchConcurrencyLoadFailed) {
            Row({ space: AppSpace.Sm }) {
              Text($r('app.string.settings_search_load_failed')).fontSize(AppFont.Caption)
                .fontColor(AppTheme.TextSecondary).layoutWeight(1)
              Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                .fontColor(AppColor.Brand)
                .onClick((): void => { this.loadSearchConcurrency(this.preferencesLoadSerial); })
            }.width('100%')
          }
          Row({ space: AppSpace.Sm }) {
            ImmersiveOptionTabs({
              labels: ['3', '6', '9', '12', $r('app.string.settings_search_custom')],
              fillWidth: true,
              selected: this.searchConcurrencyCustom ? 4 : SEARCH_CONCURRENCY_OPTIONS.indexOf(Number(this.searchConcurrencyDraft)),
              onSelect: (index: number): void => {
                this.chooseSearchConcurrency(index);
              }
            }).layoutWeight(1.5)
            TextInput({ text: this.searchConcurrencyDraft, placeholder: $r('app.string.settings_search_concurrency_hint') })
              .type(InputType.Number).maxLength(2).layoutWeight(1).height(40)
              .onChange((value: string): void => {
                this.searchConcurrencyDraft = value;
                this.searchConcurrencyCustom = true;
              })
            ImmersiveActionButton({ onPress: (): void => { this.submitSearchConcurrency(); } }).layoutWeight(0.8)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .enabled(!this.isSavingSearchConcurrency && !this.searchConcurrencyLoading && !this.searchConcurrencyLoadFailed)
        }
        .width('100%')
        .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Sm, bottom: AppSpace.Sm })
      }
      .width('100%')
      .backgroundColor(SecondaryPageTheme.surface())
      .borderRadius(AppRadius.Lg)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildSelectItem(
    title: ResourceStr,
    subtitle: Binding<string>,
    options: SelectOption[],
    selected: Binding<number>,
    onSelect: (index: number) => void,
    enabled: Binding<boolean>
  ) {
    Row({ space: AppSpace.Sm }) {
      Row({ space: 2 }) {
        Text(title).fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary).flexShrink(1)
        if (subtitle.value.length > 0) {
          SettingsHintButton({ title: title, message: subtitle.value })
        }
      }.layoutWeight(1).alignItems(VerticalAlign.Center)
      ImmersiveOptionTabs({
        labels: options.map((option: SelectOption): ResourceStr => option.value),
        selected: selected.value,
        onSelect: (index: number): void => onSelect(index)
      }).enabled(enabled.value)
    }
    .width('100%')
    .padding({ left: ROW_INDENT, right: AppSpace.Xs, top: AppSpace.Xs, bottom: AppSpace.Xs })
    .constraintSize({ minHeight: 56 })
  }

  // 多参数 Builder 的普通布尔值只保留首帧；绑定保证加载、保存及失败回滚同步到开关。
  @Builder
  buildSwitchItem(
    title: ResourceStr,
    subtitle: ResourceStr,
    isOn: Binding<boolean>,
    onChange: (isOn: boolean) => void,
    enabled: Binding<boolean>,
    vipFeature: boolean = false,
    trialFeature: boolean = false
  ) {
    Row() {
      Row({ space: 2 }) {
        Text(title)
          .fontSize(AppFont.BodyL)
          .fontColor(AppTheme.TextPrimary)
          .flexShrink(1)
        if (vipFeature && MembershipState.featureEnabled) {
          VipFeatureBadge()
        }
        if (trialFeature) {
          Text($r('app.string.settings_limited_trial'))
            .fontSize(AppFont.Caption).fontColor(AppColor.Brand).flexShrink(0)
        }
        if (typeof subtitle !== 'string' || subtitle.length > 0) {
          SettingsHintButton({ title: title, message: subtitle })
        }
      }
      .alignItems(VerticalAlign.Center)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: isOn.value })
        .selectedColor(AppColor.Brand)
        .enabled(enabled.value)
        .onChange((on: boolean) => onChange(on))
    }
    .width('100%')
    .padding({
      left: ROW_INDENT,
      right: ROW_INDENT,
      top: AppSpace.Xs,
      bottom: AppSpace.Xs
    })
    .constraintSize({ minHeight: 52 })
  }

  @Builder
  buildCacheItem(kind: SettingsCacheKind) {
    Row() {
      Column({ space: 2 }) {
        Text(this.cacheTitle(kind))
          .fontSize(AppFont.BodyL)
          .fontColor(AppTheme.TextPrimary)
        Text(this.cacheSummary(kind))
          .fontSize(AppFont.Caption)
          .fontColor(AppTheme.TextTertiary)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.clearingCache || this.cacheLoading(kind)) {
        InfinityLoadingIndicator({ indicatorSize: 18 })
      } else {
        SymbolGlyph($r('sys.symbol.trash')).fontSize(18).fontColor([AppTheme.TextTertiary])
      }
    }
    .width('100%')
    .padding({ left: ROW_INDENT, right: ROW_INDENT, top: AppSpace.Xs, bottom: AppSpace.Xs })
    .constraintSize({ minHeight: 52 })
    .enabled(!this.clearingCache && !this.cacheLoading(kind))
    .onClick(() => this.clearCache(kind))
  }
}
