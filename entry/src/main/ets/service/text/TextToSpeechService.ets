import { ReaderFloatingService } from './ReaderFloatingService';
import { DesktopLyricText } from '../../model/DesktopLyric';
import { PlatformCompat } from '../../utils/PlatformCompat';
import { ReaderTextDocument } from '../../model/ReaderTools';
import { ReaderToolsService } from './ReaderToolsService';
import { TextReadingProgressService } from './TextReadingProgressService';
import { LibrarySyncActivity } from '../sync/LibrarySyncModel';
import { CustomTtsConfig } from '../../model/CustomTtsConfig';
import { SHENGQIAO_PROVIDER } from '../../model/ShengqiaoPlugin';
import { MATCHA_PROVIDER } from '../../model/MatchaTts';
import { MatchaModelService } from './MatchaModelService';
import { MatchaTtsService } from './MatchaTtsService';
import { ShengqiaoPluginService } from './ShengqiaoPluginService';
import { ShengqiaoTtsService } from './ShengqiaoTtsService';
import { CustomTtsConfigParser } from './CustomTtsConfigParser';
import { HttpTtsAudioOutput, HttpTtsPlayer, HttpTtsFailure } from './HttpTtsPlayer';
import { SpeechPcmBuffer } from './SpeechPcmBuffer';
import { DiagnosticLogService } from '../DiagnosticLogService';
import { ReadingSessionService, SessionLocation } from '../ReadingSessionService';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { SpeechSynthesisSettings } from '../../model/SpeechSynthesisSettings';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { audio } from '@kit.AudioKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { systemDateTime } from '@kit.BasicServicesKit';
import { Book } from '../../model/Book';
import { SpeechPosition, SpeechVoice, TextToSpeechState } from '../../model/TextToSpeechState';
import { StatsService } from '../StatsService';
import { AudioService } from '../AudioService';
import { AudioFocusService } from '../AudioFocusService';
import { AVSessionCallbacks, AVSessionService } from '../AVSessionService';
import { BackgroundTaskService } from '../BackgroundTaskService';
import { PlaybackCoordinator } from '../PlaybackCoordinator';
import { AuthService } from '../AuthService';
import { PreferenceService } from '../PreferenceService';
import { TextChapterPreloader } from './TextChapterPreloader';
import { DataService } from '../DataService';
import { BookSourceService } from '../BookSourceService';
import { WidgetUpdater } from '../WidgetUpdater';
import { OnlineTextContentCache } from './OnlineTextContentCache';
import { OnlineTextPaginator } from './OnlineTextPaginator';
import { SpeechSegment, SpeechTextSegmenter } from './SpeechTextSegmenter';
import { RoleSpeechService } from './RoleSpeechService';
import { RoleAiService } from './RoleAiService';
import { TextReadingSettingsService } from './TextReadingSettingsService';

/** 提前识别下一整章，按播放顺序准备音频并在换章时接续。 */
class NextChapterSpeech {
  key: string = '';
  raw: string = '';
  document: ReaderTextDocument | null = null;
  chapter: string = '';
  quotes: string = '';
  segments: SpeechSegment[] = [];
  cancelled: boolean = false;
  tasks: Map<number, HttpTtsPlayer> = new Map();
  voices: Map<number, string> = new Map<number, string>();
  started: number = 0;
  textPreparation: Promise<void> = Promise.resolve();

  cancel(): void {
    this.cancelled = true;
    this.tasks.forEach((task: HttpTtsPlayer): void => task.cancel());
    this.tasks.clear();
  }
}

/** 独立于页面生命周期的系统/HTTP 朗读。停止/换书后旧请求由代次和 requestId 隔离。 */
export class TextToSpeechService {
  updateBookPresentation(book: Book): void {
    if (this.book?.id !== book.id) return;
    this.book.title = book.title;
    this.book.cover = book.cover;
    this.state.bookTitle = book.title;
    this.state.cover = book.cover;
    const chapter = this.book.chapters[this.state.chapterIndex];
    if (chapter) AVSessionService.getInstance().updateMetadata(this.book, chapter, true);
    this.syncPlayerCard();
  }
  private static instance: TextToSpeechService | null = null;
  private static readonly PCM_PREFETCH_DURATION_MS: number = 15000;
  readonly state: TextToSpeechState = new TextToSpeechState();
  private context: common.UIAbilityContext | null = null;
  private store: preferences.Preferences | null = null;
  private initPromise: Promise<void> | null = null;
  private engine: textToSpeech.TextToSpeechEngine | null = null;
  private httpPlayer: HttpTtsPlayer | null = null;
  private playbackPaused: boolean = false;
  private speechBuffering: boolean = false;
  private httpPlaybackChain: Promise<void> = Promise.resolve();
  private httpPrefetchTimer: number = -1;
  private unavailableVoices: Map<string, number> = new Map();
  private pluginHidden: Set<string> = new Set<string>();
  private httpTasks: Map<number, HttpTtsPlayer> = new Map();
  private httpTaskVoices: Map<number, string> = new Map<number, string>();
  private roles: RoleSpeechService = RoleSpeechService.getInstance();
  private nextChapterSpeech: NextChapterSpeech | null = null;
  private httpOutput: HttpTtsAudioOutput = new HttpTtsAudioOutput(
    (event: audio.InterruptEvent): void => AudioFocusService.getInstance().handleInterrupt('speech', event),
    (): void => this.pause(false, true, 'output-device-unavailable'),
    (): Promise<boolean> => this.prepareAudioOutput(),
    (buffering: boolean): void => this.setSpeechBuffering(buffering));
  private pcm: SpeechPcmBuffer = new SpeechPcmBuffer();
  private pcmPlaybackId: string = '';
  private lastAudioLogAt: number = 0;
  private downloadedVoices: Set<string> = new Set();
  private enginePerson: number = -1;
  private engineLanguage: string = '';
  private engineChain: Promise<void> = Promise.resolve();
  private book: Book | null = null;
  private segments: SpeechSegment[] = [];
  private sentenceSegments: SpeechSegment[] | null = null;
  private chapterContent: string = '';
  private textDocument: ReaderTextDocument | null = null;
  private segmentIndex: number = 0;
  private chapterTitlePending: boolean = false;
  private readingPageBookId: string = '';
  private readingPageChapter: number = -1;
  private readingPageEnds: number[] = [];
  private nextSystemId: string = '';
  private nextSystemIndex: number = -1;
  private nextSystemPcm: SpeechPcmBuffer = new SpeechPcmBuffer();
  private nextSystemAudio: ArrayBuffer | null = null;
  private generation: number = 0;
  private requestSequence: number = 0;
  private requestId: string = '';
  private watchdog: number = -1;
  private foreground: boolean = true;
  private sleepTimer: number = -1;
  private sleepDeadline: number = 0;
  private flushChain: Promise<void> = Promise.resolve();
  private lastSaveAt: number = 0;
  private lastWidgetState: string = '';
  private lastWidgetAt: number = 0;
  private spokenSince: number = -1;
  private pendingListenMs: number = 0;
  private listeners: Set<() => void> = new Set();
  private focusPaused: boolean = false;
  private routing: audio.AudioRoutingManager | null = null;
  private focusChain: Promise<void> = Promise.resolve();
  private prefetchedKey: string = '';
  private prefetchedText: string = '';
  private textPreloader: TextChapterPreloader = new TextChapterPreloader();
  private readonly onDeviceChange = (event: audio.DeviceChangeAction): void => {
    DiagnosticLogService.info('tts.device.change',
      `type=${event.type}; devices=${event.deviceDescriptors.map((device: audio.AudioDeviceDescriptor): number => device.deviceType).join(',')}`);
    if (event.type === audio.DeviceChangeType.DISCONNECT && (this.state.playing || this.state.loading || this.focusPaused)) {
      this.pause(false, true, 'global-device-disconnect');
    }
  };

  private readonly onBackgroundInterrupted = (): void => {
    if (!PlaybackCoordinator.speechActive || (!this.state.playing && !this.state.loading)) return;
    if (BackgroundTaskService.canRecoverSpeechPlayback()) {
      const ticket = this.generation;
      this.prepareAudioOutput().then(async (ready: boolean): Promise<void> => {
        if (ready && this.valid(ticket) && !this.playbackPaused && (this.state.playing || this.state.loading)) {
          await this.httpOutput.resume();
        }
      }).catch((error: Error): void => {
        if (this.valid(ticket)) {
          DiagnosticLogService.failure('tts.background.resume', error);
          this.pauseForBackground();
        }
      });
      return;
    }
    this.pauseForBackground();
  };

  private setSpeechBuffering(buffering: boolean): void {
    this.speechBuffering = buffering;
    if (this.playbackPaused || !this.requestId || (!this.state.playing && !this.state.loading)) return;
    if (buffering) this.recordSpokenTime();
    else if (this.audibleRequestId === this.requestId && this.spokenSince < 0) {
      this.spokenSince = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    }
    this.state.loading = buffering;
    this.state.playing = !buffering;
    this.recordSession();
    this.syncSession();
    this.notify();
  }

  private pauseForBackground(): void {
    this.pause(false, true, 'background-interrupted');
    this.state.error = this.message($r('app.string.player_background_interrupted'));
    this.notify();
  }

  static getInstance(): TextToSpeechService {
    if (TextToSpeechService.instance === null) TextToSpeechService.instance = new TextToSpeechService();
    return TextToSpeechService.instance;
  }

  currentBook(): Book | null {
    return this.book;
  }

  /** 从既有播放记录恢复书籍归属，发声由播放操作启动。 */
  restoreSelection(book: Book, chapterIndex: number, offset: number): void {
    const saved = this.savedPosition(book);
    if (saved !== null) {
      const index = book.chapters.findIndex((chapter): boolean =>
        (chapter.originSourceValue || chapter.source.value) === saved.chapterUrl);
      if (index >= 0) { chapterIndex = index; offset = saved.charOffset; }
    }
    this.book = book;
    this.state.bookId = book.id;
    this.state.bookTitle = book.title;
    this.state.cover = book.cover;
    this.state.chapterCount = book.chapters.length;
    this.state.chapterIndex = chapterIndex;
    this.state.chapterTitle = book.chapters[chapterIndex].title;
    this.state.charOffset = offset;
    this.state.playbackOffset = offset;
    this.state.selected = true;
    PlaybackCoordinator.speechActive = true;
    this.installSessionCallbacks();
    this.publishMetadata();
    this.syncSession();
    this.notify();
  }

  /** 试听只恢复由本次试听暂停的会话；换书、手动暂停、来电等都会使凭据失效。 */
  pauseForPreview(): number {
    const resume = this.state.active && (this.state.playing || this.state.loading);
    this.pause(false, true, 'voice-preview');
    return resume ? this.generation : -1;
  }

  canResumePreview(ticket: number): boolean {
    return ticket >= 0 && ticket === this.generation && this.state.active &&
      !this.state.playing && !this.state.loading;
  }

  async resumeAfterPreview(ticket: number): Promise<void> {
    if (this.canResumePreview(ticket)) await this.resume(false);
  }

  /** 角色音色在下一片段生效，当前正在发声的片段保持连续。 */
  roleVoiceChanged(bookId: string): void {
    if (this.state.bookId !== bookId) return;
    this.httpTasks.forEach((task: HttpTtsPlayer, index: number): void => {
      if (index > this.segmentIndex) {
        task.cancel(); this.httpTasks.delete(index); this.httpTaskVoices.delete(index);
      }
    });
    if (this.nextSystemIndex > this.segmentIndex) {
      this.nextSystemId = ''; this.nextSystemIndex = -1;
      this.nextSystemAudio = null; this.nextSystemPcm.reset();
    }
    this.clearNextChapterSpeech();
  }

  initialize(context: common.UIAbilityContext): Promise<void> {
    this.context = context;
    AVSessionService.getInstance().addDesktopLyricListener(this.syncDesktopLyric);
    PlaybackCoordinator.stopSpeech = (): Promise<void> => { this.stop(true, true); return this.focusChain; };
    BackgroundTaskService.subscribeInterruption(this.onBackgroundInterrupted);
    if (this.initPromise !== null) return this.initPromise;
    if (this.store !== null) return Promise.resolve();
    this.initPromise = this.loadSettings(context).finally((): void => { this.initPromise = null; });
    return this.initPromise;
  }

  static async reloadSettings(context: common.Context): Promise<void> {
    const service = TextToSpeechService.instance;
    if (service !== null && service.store !== null) await service.loadSettings(context);
  }

  private async loadSettings(context: common.Context): Promise<void> {
    this.store = await preferences.getPreferences(context, { name: 'text_to_speech' });
    const gain = this.store.getSync('loudnessGain', 0);
    this.state.loudnessGain = typeof gain === 'number' && Number.isFinite(gain) ?
      Math.max(0, Math.min(24, Math.round(gain))) : 0;
    await this.httpOutput.setLoudnessGain(this.state.loudnessGain);
    const speed = this.store.getSync('speed', 1);
    const person = this.store.getSync('person', 13);
    const language = this.store.getSync('language', 'zh-CN');
    const follow = this.store.getSync('follow', true);
    const synthesis = this.store.getSync('synthesis', '{}');
    this.state.synthesis = SpeechSynthesisSettings.parse(typeof synthesis === 'string' ? synthesis : '{}');
    this.state.speed = typeof speed === 'number' && Number.isFinite(speed) ? Math.max(0.5, Math.min(PlatformCompat.maxPlaybackSpeed, speed)) : 1;
    this.state.person = typeof person === 'number' && Number.isFinite(person) ? person : 13;
    this.state.language = typeof language === 'string' ? language : 'zh-CN';
    this.state.follow = typeof follow === 'boolean' ? follow : true;
    await ShengqiaoPluginService.instance.initialize(context);
    await MatchaModelService.instance.initialize(context);
    const catalog = this.store.getSync('customTtsCatalog', '[]');
    try {
      this.state.customTtsConfigs = typeof catalog === 'string' && catalog !== '[]' ? CustomTtsConfigParser.parse(catalog, true) : [];
    } catch (_error) { this.state.customTtsConfigs = []; }
    const hidden = this.store.getSync('offlineTtsHidden', '[]');
    this.pluginHidden.clear();
    try {
      const ids: string[] = JSON.parse(typeof hidden === 'string' ? hidden : '[]');
      if (Array.isArray(ids)) for (const id of ids) {
        if (typeof id === 'string' && (id.startsWith('shengqiao:') || id.startsWith('matcha:'))) this.pluginHidden.add(id);
      }
    } catch (_error) { /* 隐藏列表读取完成后继续加载音色。 */ }
    this.mergeInstalledVoices();
    const selected = this.store.getSync('customTtsId', '');
    this.state.customTtsId = typeof selected === 'string' &&
      this.state.customTtsConfigs.some((item: CustomTtsConfig): boolean => item.id === selected && item.enabled) ? selected : '';
    if (!this.isChineseVoice(this.state.language)) {
      this.state.language = 'zh-CN';
      this.state.person = 13;
      this.saveSettings();
    }
    await RoleAiService.instance.initialize(context).catch((): void => {
      this.roles.state.error = $r('app.string.role_ai_config_error');
    });
  }

  addListener(listener: () => void): void {
    this.listeners.add(listener);
  }
  removeListener(listener: () => void): void {
    this.listeners.delete(listener);
  }

  private notify(): void {
    this.syncDesktopLyric();
    if (this.state.active && this.audibleBookId === this.book?.id &&
      this.audibleChapterId === this.book?.chapters[this.state.chapterIndex]?.id) {
      ReaderFloatingService.update(this.state.bookTitle, this.chapterContent, this.audibleOffset, true);
    }
    this.syncPlayerCard();
    if (!this.foreground) return;
    this.listeners.forEach((listener: () => void): void => listener());
  }

  private readonly syncDesktopLyric = (): void => {
    if (!this.state.active || !this.book || !PlaybackCoordinator.speechActive) return;
    const chapter = this.book.chapters[this.state.chapterIndex];
    if (!chapter) return;
    // 排队/合成会先移动逻辑位置，只记录实际出声的位置；暂停或下一段等待时保留末句。
    if (this.audibleRequestId && this.audibleRequestId === this.requestId) {
      this.audibleBookId = this.book.id;
      this.audibleChapterId = chapter.id;
      this.audibleOffset = this.state.playbackOffset;
      this.audibleLyric = DesktopLyricText.speech(this.chapterContent, this.audibleOffset);
    }
    const text = this.audibleBookId === this.book.id && this.audibleChapterId === chapter.id ? this.audibleLyric : '';
    AVSessionService.getInstance().updateDesktopLyric(this.book.id, chapter.id,
      text ? '[00:00.00]' + text : '', true);
  };

  private audibleRequestId: string = '';
  private audibleBookId: string = '';
  private audibleChapterId: string = '';
  private audibleOffset: number = 0;
  private audibleLyric: string = '';

  private syncPlayerCard(): void {
    const book = this.book;
    if (book === null || !PlaybackCoordinator.speechActive) return;
    const chapter = book.chapters[this.state.chapterIndex];
    const visibleState = JSON.stringify([book.id, book.title, book.author, book.cover, chapter?.id ?? '',
      chapter?.title ?? '', this.state.playing && !this.state.loading]);
    const now = Date.now();
    if (visibleState === this.lastWidgetState && now - this.lastWidgetAt < 5000) return;
    this.lastWidgetState = visibleState;
    this.lastWidgetAt = now;
    WidgetUpdater.updateSpeechCard(book, this.state).catch((error: Error): void => this.report(error));
  }

  private message(resource: Resource): string {
    return this.context?.resourceManager.getStringSync(resource.id) ?? '';
  }

  private report(error: Error): void {
    hilog.warn(0x0000, 'TextToSpeech', '%{public}s', error.message);
  }

  private isChineseVoice(language: string): boolean {
    return language.replace('_', '-').toLowerCase() === 'zh-cn';
  }

  async refreshVoices(): Promise<void> {
    try {
      const query: textToSpeech.VoiceQuery = { requestId: this.nextId(), online: 1 };
      const result = await textToSpeech.listVoices(query);
      const voices: SpeechVoice[] = [];
      for (const item of result) {
        if (item.status === 'EOM' || !this.isChineseVoice(item.language)) continue;
        const voiceId = `${item.language}:${item.person}:${item.style}`;
        const voice = this.state.voices.find((existing: SpeechVoice): boolean => existing.id === voiceId) ?? new SpeechVoice();
        voice.person = item.person;
        voice.language = item.language;
        voice.style = item.style;
        voice.id = `${item.language}:${item.person}:${item.style}`;
        voice.label = item.description || `${item.language} · ${item.person}`;
        voice.installed = this.downloadedVoices.has(voice.id) || item.status === 'INSTALLED' ||
          (item.person === 0 || item.person === 13);
        if (!voices.some((existing: SpeechVoice): boolean => existing.id === voice.id)) voices.push(voice);
      }
      this.state.voices = voices;
      if (voices.length === 0 && !this.state.customTtsId) this.state.error = this.message($r('app.string.tts_no_voices'));
    } catch (error) {
      if (!this.state.customTtsId) this.state.error = this.message($r('app.string.tts_engine_error'));
      this.report(error instanceof Error ? error : new Error(String(error)));
    }
  }

  async selectVoice(voice: SpeechVoice): Promise<void> {
    if (this.state.downloadingVoice || !this.isChineseVoice(voice.language)) return;
    this.state.error = '';
    if (!voice.installed) {
      this.state.downloadingVoice = voice.id;
      try {
        await this.downloadVoice(voice);
        this.downloadedVoices.add(voice.id);
        voice.installed = true;
        const current = this.state.voices.find((item: SpeechVoice): boolean => item.id === voice.id);
        if (current) current.installed = true;
      } catch (error) {
        this.state.error = this.message($r('app.string.tts_download_error'));
        this.report(error instanceof Error ? error : new Error(String(error)));
        return;
      } finally {
        this.state.downloadingVoice = '';
      }
    }
    const resume = this.state.playing || this.state.loading;
    this.pause(false, false, 'select-system-voice', resume);
    this.state.customTtsId = '';
    this.rebuildSpeechSegments();
    this.state.person = voice.person;
    this.state.language = voice.language;
    this.saveSettings();
    this.releaseEngine();
    if (resume) await this.resume(false);
  }

  async importCustomTts(configs: CustomTtsConfig[]): Promise<void> {
    const store = this.store;
    if (store === null || configs.length === 0) return;
    const catalog = this.state.customTtsConfigs.slice();
    const indexes: Map<string, number> = new Map();
    for (let index = 0; index < catalog.length; index++) indexes.set(catalog[index].id, index);
    for (const config of configs) {
      const index = indexes.get(config.id);
      if (index !== undefined) {
        config.enabled = catalog[index].enabled;
        if (catalog[index].voiceTraitsSource === 'manual') {
          config.voiceGender = catalog[index].voiceGender; config.voiceAges = catalog[index].voiceAges;
          config.voiceDescription = catalog[index].voiceDescription; config.voiceTraitsSource = 'manual';
        }
        catalog[index] = config;
      }
      else {
        indexes.set(config.id, catalog.length);
        catalog.push(config);
      }
    }
    if (catalog.filter((config: CustomTtsConfig): boolean =>
      config.provider !== SHENGQIAO_PROVIDER && config.provider !== MATCHA_PROVIDER).length >
      CustomTtsConfigParser.MAX_CONFIGS) throw new Error('TTS catalog full');
    const previous = JSON.stringify(this.state.customTtsConfigs);
    store.putSync('customTtsCatalog', JSON.stringify(catalog));
    try { await store.flush(); }
    catch (_error) { store.putSync('customTtsCatalog', previous); throw new Error('TTS save failed'); }
    this.state.customTtsConfigs = catalog;
    for (const config of configs) this.unavailableVoices.delete(config.id);
    PlaybackCoordinator.stopPreview?.();
    const selected = configs[configs.length - 1];
    await this.selectCustomTts(selected.enabled ? selected.id : this.state.customTtsId);
  }

  async selectCustomTts(id: string): Promise<void> {
    this.unavailableVoices.delete(id);
    if (id && !this.state.customTtsConfigs.some((item: CustomTtsConfig): boolean => item.id === id && item.enabled)) return;
    const resume = this.state.playing || this.state.loading;
    this.pause(false, false, 'select-custom-voice', resume);
    this.releaseEngine();
    this.state.customTtsId = id;
    this.roles.setVoices(this.roleVoiceCandidates(), id);
    this.rebuildSpeechSegments();
    this.state.error = '';
    this.saveSettings();
    if (resume) await this.resume(false);
  }

  async setCustomTtsEnabled(id: string, enabled: boolean): Promise<void> {
    await this.updateCustomTtsBatch([id], false, enabled);
  }

  async removeCustomTts(id: string): Promise<void> {
    await this.updateCustomTtsBatch([id], true, false);
  }

  async setCustomTtsVoiceTraits(id: string, gender: string, ages: string[], description: string): Promise<void> {
    const catalog = this.state.customTtsConfigs.map((item: CustomTtsConfig): CustomTtsConfig => {
      if (item.id !== id) return item;
      const updated: CustomTtsConfig = JSON.parse(JSON.stringify(item));
      updated.voiceGender = gender; updated.voiceAges = ages.slice();
      updated.voiceDescription = description.trim(); updated.voiceTraitsSource = 'manual';
      return updated;
    });
    await this.saveCustomTtsCatalog(catalog);
    this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    this.roleVoiceChanged(this.state.bookId);
  }

  /** 整批只持久化一次，成功后发布状态，当前音色失效时只切换一次。 */
  async updateCustomTtsBatch(ids: string[], remove: boolean, enabled: boolean): Promise<void> {
    const selected = new Set<string>(ids);
    const hidden = new Set<string>(this.pluginHidden);
    const catalog: CustomTtsConfig[] = [];
    for (const item of this.state.customTtsConfigs) {
      if (!selected.has(item.id)) { catalog.push(item); continue; }
      if (remove) {
        if (item.provider === SHENGQIAO_PROVIDER || item.provider === MATCHA_PROVIDER) hidden.add(item.id);
        continue;
      }
      const updated: CustomTtsConfig = {
        provider: item.provider, modelId: item.modelId,
        id: item.id, name: item.name, group: item.group, tier: item.tier, enabled: enabled, url: item.url,
        method: item.method, body: item.body, header: item.header, contentType: item.contentType,
        voiceGender: item.voiceGender, voiceAges: item.voiceAges,
        voiceDescription: item.voiceDescription, voiceTraitsSource: item.voiceTraitsSource
      };
      catalog.push(updated);
    }
    await this.saveCustomTtsCatalog(catalog, hidden);
    for (const id of ids) this.unavailableVoices.delete(id);
    PlaybackCoordinator.stopPreview?.();
    await this.selectCustomTts(selected.has(this.state.customTtsId) && (remove || !enabled) ? '' : this.state.customTtsId);
  }

  /** 只调整指定音色占用的位置，筛选外的音色保持原位。 */
  async reorderCustomTts(ids: string[]): Promise<void> {
    const byId = new Map<string, CustomTtsConfig>();
    for (const item of this.state.customTtsConfigs) byId.set(item.id, item);
    const ordered: CustomTtsConfig[] = [];
    const selected = new Set<string>();
    for (const id of ids) {
      const item = byId.get(id);
      if (item && !selected.has(id)) { ordered.push(item); selected.add(id); }
    }
    let index = 0;
    const catalog = this.state.customTtsConfigs.map((item: CustomTtsConfig): CustomTtsConfig =>
      selected.has(item.id) ? ordered[index++] : item);
    await this.saveCustomTtsCatalog(catalog);
  }

  private async saveCustomTtsCatalog(catalog: CustomTtsConfig[], hidden: Set<string> = this.pluginHidden): Promise<void> {
    const store = this.store;
    if (store === null) throw new Error('TTS store unavailable');
    const previous = this.state.customTtsConfigs;
    store.putSync('customTtsCatalog', JSON.stringify(catalog));
    store.putSync('offlineTtsHidden', JSON.stringify(Array.from(hidden)));
    try { await store.flush(); }
    catch (_error) {
      store.putSync('customTtsCatalog', JSON.stringify(previous));
      store.putSync('offlineTtsHidden', JSON.stringify(Array.from(this.pluginHidden)));
      throw new Error('TTS save failed');
    }
    this.pluginHidden = hidden;
    this.state.customTtsConfigs = catalog;
  }

  private mergeInstalledVoices(): void {
    const available = new Map<string, CustomTtsConfig>();
    for (const voice of ShengqiaoPluginService.instance.voices()) available.set(voice.id, voice);
    for (const voice of MatchaModelService.instance.voices()) available.set(voice.id, voice);
    const catalog: CustomTtsConfig[] = [];
    for (const saved of this.state.customTtsConfigs) {
      if (saved.provider !== SHENGQIAO_PROVIDER && saved.provider !== MATCHA_PROVIDER) { catalog.push(saved); continue; }
      const voice = available.get(saved.id);
      if (!voice || this.pluginHidden.has(saved.id)) continue;
      voice.enabled = saved.enabled;
      voice.voiceGender = saved.voiceGender; voice.voiceAges = saved.voiceAges;
      voice.voiceDescription = saved.voiceDescription; voice.voiceTraitsSource = saved.voiceTraitsSource;
      catalog.push(voice); available.delete(saved.id);
    }
    available.forEach((voice: CustomTtsConfig): void => {
      if (!this.pluginHidden.has(voice.id)) catalog.push(voice);
    });
    this.state.customTtsConfigs = catalog;
  }

  async refreshShengqiaoVoices(imported: boolean = false): Promise<void> {
    PlaybackCoordinator.stopPreview?.();
    this.pause(false, false, 'refresh-shengqiao-voices');
    if (imported) for (const id of Array.from(this.pluginHidden)) {
      if (id.startsWith('shengqiao:')) this.pluginHidden.delete(id);
    }
    this.mergeInstalledVoices();
    await this.saveCustomTtsCatalog(this.state.customTtsConfigs);
    for (const id of Array.from(this.unavailableVoices.keys())) {
      if (id.startsWith('shengqiao:')) this.unavailableVoices.delete(id);
    }
    if (this.state.customTtsId.startsWith('shengqiao:') && !ShengqiaoPluginService.instance.state.active) {
      this.state.customTtsId = ''; this.saveSettings();
    }
    this.state.error = '';
    this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    this.rebuildSpeechSegments(); this.notify();
  }

  private customBatching(): boolean {
    return this.state.customTtsId.length > 0;
  }

  async refreshMatchaVoices(importedIds: string[] = []): Promise<void> {
    PlaybackCoordinator.stopPreview?.();
    this.pause(false, false, 'refresh-matcha-voices');
    for (const id of importedIds) this.pluginHidden.delete(`matcha:${id}`);
    this.mergeInstalledVoices();
    await this.saveCustomTtsCatalog(this.state.customTtsConfigs);
    for (const id of Array.from(this.unavailableVoices.keys())) {
      if (id.startsWith('matcha:')) this.unavailableVoices.delete(id);
    }
    if (this.state.customTtsId.startsWith('matcha:') &&
      !this.state.customTtsConfigs.some((voice: CustomTtsConfig): boolean => voice.id === this.state.customTtsId && voice.enabled)) {
      this.state.customTtsId = ''; this.saveSettings();
    }
    this.state.error = '';
    this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    this.rebuildSpeechSegments(); this.notify();
  }

  private downloadVoice(voice: SpeechVoice): Promise<void> {
    return new Promise<void>((resolve, reject): void => {
      let finished = false;
      const timer = setTimeout((): void => {
        if (finished) return;
        finished = true;
        reject(new Error('Voice download timed out'));
      }, 180000);
      const params: textToSpeech.VoiceDownload = {
        requestId: this.nextId(), person: voice.person, language: voice.language, style: voice.style
      };
      try {
        textToSpeech.downloadVoice(params, (error, response): void => {
          if (finished) return;
          if (error) {
            finished = true;
            clearTimeout(timer);
            if (error.code === 1002300010) resolve();
            else reject(new Error(error.message));
            return;
          }
          response.on('complete', (): void => {
            if (finished) return;
            finished = true;
            clearTimeout(timer);
            resolve();
          });
          response.on('error', (downloadError): void => {
            if (finished) return;
            finished = true;
            clearTimeout(timer);
            reject(new Error(String(downloadError)));
          });
        });
      } catch (error) {
        finished = true;
        clearTimeout(timer);
        reject(error instanceof Error ? error : new Error(String(error)));
      }
    });
  }

  async setLoudnessGain(gain: number): Promise<void> {
    if (this.initPromise !== null) await this.initPromise;
    if (this.store === null) { this.state.error = this.message($r('app.string.tts_save_error')); return; }
    if (this.state.loudnessBusy) return;
    this.state.loudnessBusy = true;
    try {
      if (await this.httpOutput.setLoudnessGain(gain)) {
        this.state.loudnessGain = Math.round(gain);
        this.saveSettings();
        await this.flushChain;
      } else this.state.error = this.message($r('app.string.player_volume_boost_failed'));
    } finally { this.state.loudnessBusy = false; }
  }

  setSpeed(speed: number): void {
    if (!Number.isFinite(speed)) return;
    const next = Math.round(Math.max(0.5, Math.min(PlatformCompat.maxPlaybackSpeed, speed)) * 100) / 100;
    if (next === this.state.speed) return;
    const config = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === this.state.customTtsId);
    if (!this.roles.enabled && config && !CustomTtsConfigParser.usesSpeed(config) && this.httpOutput.canSetPlaybackSpeed(next)) {
      try { this.httpOutput.setPlaybackSpeed(next); }
      catch (error) {
        DiagnosticLogService.failure('tts.speed.failed', error, `speed=${next}`);
        this.pause(false, false, 'speed-failed');
        this.state.error = this.message($r('app.string.tts_custom_play_error')); this.notify(); return;
      }
      this.state.speed = next;
      if (this.usesDurationPrefetch(config.provider) && this.state.playing) this.prefetchHttp(config, this.generation, true);
      this.saveSettings();
      this.syncSession();
      this.notify();
      hilog.info(0x0000, 'SpeechFlow', 'local playback speed=%{public}s', String(next));
      return;
    }
    const resume = this.state.playing || this.state.loading;
    this.pause(false, false, 'speed-change', resume);
    this.state.speed = next;
    this.saveSettings();
    if (resume) this.resume(false);
  }

  setFollow(follow: boolean): void {
    this.state.follow = follow;
    this.saveSettings();
    this.notify();
  }

  async setSynthesisSettings(value: SpeechSynthesisSettings): Promise<void> {
    if (!SpeechSynthesisSettings.validRules(value.replacements)) throw new Error('Invalid TTS replacement rules');
    const store = this.store;
    if (store === null) throw new Error('TTS settings unavailable');
    const next = SpeechSynthesisSettings.normalize(value);
    if (this.chapterContent.length > 0) SpeechTextSegmenter.batches(this.chapterContent, next,
      this.customBatching(), [], this.roles.boundaries());
    const previous = this.state.synthesis;
    store.putSync('synthesis', JSON.stringify(next));
    try { await store.flush(); }
    catch (error) { store.putSync('synthesis', JSON.stringify(previous)); throw new Error(String(error)); }
    const resume = this.state.playing || this.state.loading;
    this.pause(false, false, 'synthesis-settings', resume);
    this.state.synthesis = next;
    if (this.chapterContent.length > 0) this.rebuildSpeechSegments();
    this.notify();
    if (resume) this.resume(false);
  }

  setSleep(minutes: number, chapterEnd: boolean = false): void {
    this.sleepDeadline = minutes > 0 ? systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) + minutes * 60000 : 0;
    this.state.stopAtChapterEnd = chapterEnd;
    if (chapterEnd) this.clearNextChapterSpeech();
    this.state.remainingSeconds = Math.max(0, minutes * 60);
    this.scheduleSleepTimer();
  }

  private scheduleSleepTimer(): void {
    if (this.sleepTimer !== -1) clearTimeout(this.sleepTimer);
    this.sleepTimer = -1;
    if (this.sleepDeadline <= 0) return;
    const remaining = Math.max(0, this.sleepDeadline - systemDateTime.getUptime(systemDateTime.TimeType.STARTUP));
    this.state.remainingSeconds = Math.ceil(remaining / 1000);
    if (remaining === 0) {
      this.pause(false, true, 'sleep-timer');
      this.setSleep(0);
      return;
    }
    this.sleepTimer = setTimeout((): void => {
      this.sleepTimer = -1;
      this.scheduleSleepTimer();
    }, this.foreground ? Math.min(1000, remaining) : remaining);
  }

  async start(book: Book, chapterIndex: number, offset: number, restore: boolean = false): Promise<void> {
    const context = this.context;
    if (!AuthService.instance.isLoggedIn || context === null || book.contentType !== 'text' || book.chapters.length === 0) return;
    BackgroundTaskService.resumeAfterUserAction();
    const nextSpeech = !restore && offset === 0 ? this.matchNextChapterSpeech(book, chapterIndex) : null;
    // 手动切入已准备的下一章时，继续使用该章的音频队列。
    if (nextSpeech !== null) {
      nextSpeech.tasks.forEach((task: HttpTtsPlayer, part: number): void => {
        if (task.consumed) { task.cancel(); nextSpeech.tasks.delete(part); nextSpeech.voices.delete(part); }
      });
      this.nextChapterSpeech = null;
    }
    this.pause(false, false, 'start-playback', this.book?.id === book.id);
    this.nextChapterSpeech = nextSpeech;
    this.audibleRequestId = '';
    this.audibleBookId = '';
    this.audibleChapterId = '';
    this.audibleLyric = '';
    if (this.book !== null && this.book.id !== book.id) { this.setSleep(0); this.pendingListenMs = 0; }
    this.focusPaused = false;
    AudioFocusService.getInstance().cancelRecovery('speech');
    const ticket = ++this.generation;
    if (restore) {
      await LibrarySyncActivity.prepareResume(book.id);
      if (ticket !== this.generation || !AuthService.instance.isLoggedIn) return;
    }
    PlaybackCoordinator.speechActive = true;
    this.state.active = true;
    this.state.loading = true;
    this.state.error = '';
    try {
      await this.initialize(context);
      await PreferenceService.applyTocOrder(book);
      if (!this.valid(ticket)) return;
      this.book = book;
      this.state.bookId = book.id;
      this.state.bookTitle = book.title;
      this.state.cover = book.cover;
      this.state.chapterCount = book.chapters.length;
      this.state.selected = true;
      this.segments = [];
      this.setChapterContent('');
      this.textDocument = null;
      this.prefetchedKey = '';
      this.prefetchedText = '';
      if (restore && LibrarySyncActivity.remoteText.has(book.id)) {
        const remote = await TextReadingProgressService.get(context, book.id);
        if (!this.valid(ticket)) return;
        if (remote !== null) {
          const titleIndex = book.chapters.findIndex((chapter): boolean => chapter.title === remote.chapterTitle);
          chapterIndex = titleIndex >= 0 ? titleIndex : remote.resourceIndex;
          offset = remote.charOffset;
        }
      } else if (restore) {
        const saved = this.savedPosition(book);
        if (saved !== null) {
          const index = book.chapters.findIndex((chapter): boolean =>
            (chapter.originSourceValue || chapter.source.value) === saved.chapterUrl);
          // 目录重排时只按原章节 URL 恢复，删除的章节回退用户当前阅读位置。
          if (index >= 0) { chapterIndex = index; offset = saved.charOffset; }
        }
      }
      LibrarySyncActivity.remoteText.delete(book.id);
      this.state.chapterIndex = Math.max(0, Math.min(chapterIndex, book.chapters.length - 1));
      this.state.charOffset = Math.max(0, offset);
      this.state.playbackOffset = this.state.charOffset;
      await this.preparePlayback(ticket);
      if (!this.valid(ticket)) return;
      await this.loadChapter(this.state.chapterIndex, this.state.charOffset, ticket);
    } catch (error) {
      if (this.valid(ticket)) this.fail(error instanceof Error ? error : new Error(String(error)));
    }
  }

  /** 暂停时手动阅读只移动续读位置，不启动合成；系统媒体键也沿用此位置。 */
  followPausedReading(bookId: string, chapterIndex: number, rawOffset: number): void {
    if (!this.state.active || this.state.playing || this.state.loading || this.book === null ||
      this.book.id !== bookId || !Number.isInteger(chapterIndex) || chapterIndex < 0 ||
      chapterIndex >= this.book.chapters.length || !Number.isFinite(rawOffset)) return;
    AudioFocusService.getInstance().cancelRecovery('speech');
    if (this.focusPaused && this.context !== null) BackgroundTaskService.stopSpeech(this.context);
    this.focusPaused = false;
    this.generation++;
    this.cancelSpeechPlayback();
    if (chapterIndex !== this.state.chapterIndex) {
      this.setChapterContent('');
      this.textDocument = null;
      this.state.contentLength = 0;
    }
    this.state.chapterIndex = chapterIndex;
    this.state.chapterTitle = this.book.chapters[chapterIndex].title;
    this.state.charOffset = this.textDocument?.toDisplay(Math.max(0, rawOffset)) ?? Math.max(0, rawOffset);
    this.state.playbackOffset = this.state.charOffset;
    this.segments = [];
    this.segmentIndex = 0;
    this.state.sentence = '';
    this.state.highlightOffset = -1;
    this.state.highlightEnd = -1;
    this.state.error = '';
    LibrarySyncActivity.remoteText.delete(bookId);
    this.savePosition(true, false);
    this.publishMetadata();
    this.notify();
  }

  async resume(checkCloud: boolean = true): Promise<void> {
    await this.resumePlayback(checkCloud, false);
  }

  private async resumePlayback(checkCloud: boolean, fromFocus: boolean): Promise<void> {
    const context = this.context;
    if (!AuthService.instance.isLoggedIn || this.state.playing || this.state.loading || this.book === null || context === null) return;
    const resumeBook = this.book;
    const resumeAudio = this.playbackPaused;
    const resumeTicket = ++this.generation;
    if (checkCloud && !resumeAudio) await LibrarySyncActivity.prepareResume(resumeBook.id);
    if (resumeTicket !== this.generation || !AuthService.instance.isLoggedIn || this.book !== resumeBook || this.state.playing || this.state.loading) return;
    if (!resumeAudio && !fromFocus && LibrarySyncActivity.remoteText.has(resumeBook.id)) {
      const remote = await TextReadingProgressService.get(context, resumeBook.id);
      if (resumeTicket !== this.generation || this.book !== resumeBook) return;
      if (remote !== null) {
        const titleIndex = resumeBook.chapters.findIndex((chapter): boolean => chapter.title === remote.chapterTitle);
        const index = titleIndex >= 0 ? titleIndex : remote.resourceIndex;
        await this.start(resumeBook, index, remote.charOffset, false);
        return;
      }
      LibrarySyncActivity.remoteText.delete(resumeBook.id);
    }
    this.focusPaused = false;
    AudioFocusService.getInstance().cancelRecovery('speech');
    const ticket = ++this.generation;
    PlaybackCoordinator.speechActive = true;
    this.state.active = true;
    this.state.selected = true;
    this.state.loading = !resumeAudio || this.speechBuffering;
    this.state.playing = resumeAudio && !this.speechBuffering;
    this.state.error = '';
    if (!fromFocus) BackgroundTaskService.resumeAfterUserAction();
    this.syncSession();
    try {
      await this.preparePlayback(ticket, resumeAudio);
      if (!this.valid(ticket)) return;
      if (resumeAudio) {
        const ready = await this.prepareAudioOutput();
        if (!this.valid(ticket)) return;
        if (!ready) throw new Error('TTS focus cancelled');
        const resumeRequest = this.requestId;
        this.playbackPaused = false;
        await this.httpOutput.resume();
        if (!this.valid(ticket)) return;
        this.state.loading = this.speechBuffering;
        this.state.playing = !this.speechBuffering;
        this.recordSession();
        const voiceId = this.httpTaskVoices.get(this.segmentIndex) ?? this.state.customTtsId;
        const voice = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === voiceId);
        ShengqiaoTtsService.instance.setPlaybackActive(voice?.provider === SHENGQIAO_PROVIDER, voice?.modelId ?? '');
        if (resumeRequest.length === 0) { this.speakNext(ticket); return; }
        if (this.requestId === resumeRequest) {
          if (!this.speechBuffering && this.spokenSince < 0 && this.audibleRequestId === this.requestId) {
            this.spokenSince = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
          }
          this.prefetchHttp(null, ticket, true);
          this.queueHttpSpeech();
          this.syncSession();
          this.notify();
        }
        return;
      }
      if (this.segments.length === 0) {
        await this.loadChapter(this.state.chapterIndex, this.currentRawOffset(), ticket);
      } else {
        if (this.state.charOffset > (this.segments[this.segmentIndex]?.start ?? 0)) this.rebuildSpeechSegments();
        this.publishMetadata();
        await this.prepareChapterSpeech(ticket);
        if (!this.valid(ticket)) return;
        this.speakNext(ticket);
      }
    } catch (error) {
      if (this.valid(ticket)) this.fail(error instanceof Error ? error : new Error(String(error)));
    }
  }

  pause(forFocus: boolean = false, preserveAudio: boolean = true, reason: string = 'user-command',
    continueSession: boolean = false): void {
    ShengqiaoTtsService.instance.setPlaybackActive(false);
    this.focusPaused = forFocus;
    if (!forFocus) this.releaseFocus();
    this.state.charOffset = Math.max(this.state.charOffset, this.state.playbackOffset);
    DiagnosticLogService.info('tts.pause',
      `reason=${reason}; foreground=${this.foreground}; focus=${forFocus}; preserveAudio=${preserveAudio}; ` +
      `playing=${this.state.playing}; loading=${this.state.loading}; identifyingRoles=${this.state.identifyingRoles}; ` +
      `chapter=${this.state.chapterIndex}; chapters=${this.state.chapterCount}; segment=${this.segmentIndex}; segments=${this.segments.length}; ` +
      `offset=${this.state.charOffset}; length=${this.state.contentLength}; stopAtChapterEnd=${this.state.stopAtChapterEnd}; ` +
      `sleepRemainingMs=${Math.max(0, this.sleepDeadline - systemDateTime.getUptime(systemDateTime.TimeType.STARTUP))}; ` +
      `bg=${BackgroundTaskService.isRunning()}`);
    this.recordSpokenTime();
    this.recordSession();
    this.generation++;
    this.clearWatchdog();
    this.state.playing = false;
    this.state.loading = false;
    this.state.identifyingRoles = false;
    if (preserveAudio && (this.playbackPaused || (this.httpPlayer !== null && this.requestId.length > 0 &&
      this.audibleRequestId === this.requestId))) {
      this.playbackPaused = true;
      const ticket = this.generation;
      this.httpOutput.pause().catch((error: Error): void => {
        if (this.valid(ticket)) this.fail(error);
      });
    } else this.cancelSpeechPlayback();
    this.savePosition(true);
    this.syncSession();
    if (!continueSession) ReadingSessionService.end('tts');
    // 焦点暂停仍有续播意图；让系统管理长时任务的挂起，主动暂停才立即释放。
    if (!forFocus && this.context !== null) BackgroundTaskService.stopSpeech(this.context);
    this.notify();
  }

  private cancelSpeechPlayback(): void {
    this.playbackPaused = false;
    this.speechBuffering = false;
    this.roles.cancel();
    this.requestId = '';
    this.pcm.reset();
    this.pcmPlaybackId = '';
    try { this.engine?.stop(); } catch (_error) { /* 引擎由系统管理。 */ }
    this.httpPlayer?.cancel();
    this.httpPlayer = null;
    this.clearHttpPrefetch();
    this.httpPlaybackChain = this.httpPlaybackChain.catch((): void => {}).then((): Promise<void> => this.httpOutput.release());
  }

  stop(preserveDesktopLyric: boolean = false, releaseSelection: boolean = false): void {
    this.pause(false, false, 'stop');
    this.setSleep(0);
    this.releaseEngine();
    this.state.active = false;
    this.segments = [];
    if (this.state.selected) AVSessionService.getInstance().endSpeechPlayback(!preserveDesktopLyric);
    this.state.highlightOffset = -1;
    this.state.highlightEnd = -1;
    if (releaseSelection) {
      this.state.selected = false;
      PlaybackCoordinator.speechActive = false;
      AVSessionService.getInstance().restoreAudioCallbacks();
    }
    this.notify();
  }

  async removeSavedPositions(context: common.Context, bookIds: string[]): Promise<void> {
    if (bookIds.includes(this.state.bookId)) {
      this.stop(false, true);
      this.book = null;
      this.state.bookId = '';
      this.notify();
    }
    await this.flushChain;
    const store = this.store ?? await preferences.getPreferences(context, { name: 'text_to_speech' });
    for (const id of bookIds) store.deleteSync(`position_${id}`);
    await store.flush();
  }

  async moveChapter(delta: number): Promise<void> {
    if (this.book === null) return;
    const target = this.state.chapterIndex + delta;
    if (target < 0 || target >= this.book.chapters.length) return;
    await this.start(this.book, target, 0);
  }

  private valid(ticket: number): boolean {
    return ticket === this.generation && PlaybackCoordinator.speechActive;
  }

  private validRequest(id: string): boolean {
    return id === this.requestId && PlaybackCoordinator.speechActive;
  }

  private async preparePlayback(ticket: number, preserveAudio: boolean = false): Promise<void> {
    PlaybackCoordinator.stopPreview?.();
    await AudioService.getInstance().suspendForSpeech();
    if (!preserveAudio) await this.httpPlaybackChain.catch((): void => {});
    if (!this.valid(ticket) || this.context === null) return;
    this.installSessionCallbacks();
    if (!this.state.customTtsId) await this.ensureEngine(ticket);
    if (!this.valid(ticket)) return;
    await this.acquireFocus(ticket);
    if (!this.valid(ticket)) return;
    const ready = await this.prepareAudioOutput();
    if (!ready && this.valid(ticket)) throw new Error('TTS audio focus acquisition failed');
  }

  private async prepareAudioOutput(): Promise<boolean> {
    const ticket = this.generation;
    if (!await AudioFocusService.getInstance().ensureActive('speech') || !this.valid(ticket)) return false;
    const context = this.context;
    if (context === null) return false;
    const sessionReady = await AVSessionService.getInstance().ensurePlaybackReady(context);
    if (!this.valid(ticket)) return false;
    if (!sessionReady) throw new Error('TTS media session activation failed');
    const ready = await BackgroundTaskService.recoverSpeechPlayback(context);
    if (!this.valid(ticket)) return false;
    if (!ready) { this.pauseForBackground(); return false; }
    return true;
  }

  private ensureEngine(ticket: number): Promise<void> {
    const task = this.engineChain.catch((): void => {}).then(async (): Promise<void> => {
      if (!this.valid(ticket)) return;
      if (this.engine !== null && this.enginePerson === this.state.person &&
        this.engineLanguage === this.state.language) return;
      this.releaseEngine();
      const person = this.state.person;
      const language = this.state.language;
      const params: textToSpeech.CreateEngineParams = {
        language: language, person: person, online: 1,
        extraParams: { 'isBackStage': true, 'name': 'ListenBookSpeech' }
      };
      const engine = await this.createEngineWithTimeout(params);
      if (!this.valid(ticket)) { engine.shutdown(); return; }
      this.engine = engine;
      this.enginePerson = person;
      this.engineLanguage = language;
      const listener: textToSpeech.SpeakListener = {
        onStart: (id: string, response: textToSpeech.StartResponse): void => {
          if (id === this.nextSystemId) {
            try { this.nextSystemPcm.configure(response); }
            catch (_error) { this.discardSystemPrefetch(id); }
            return;
          }
          if (id !== this.requestId) return;
          try { this.pcm.configure(response); }
          catch (error) { this.fail(new Error(String(error))); }
        },
        onComplete: (id: string, response: textToSpeech.CompleteResponse): void => {
          if (id === this.nextSystemId) {
            if (response.type !== 0 || this.nextSystemAudio !== null) return;
            try { this.nextSystemAudio = this.nextSystemPcm.toWave(); }
            catch (_error) { this.discardSystemPrefetch(id); return; }
            this.nextSystemPcm.reset();
            if (id === this.requestId) this.playPreparedSystemSpeech(id, this.generation);
            return;
          }
          if (id !== this.requestId || response.type !== 0 || this.pcmPlaybackId === id) return;
          this.pcmPlaybackId = id;
          this.playSystemSpeech(id, this.generation);
        },
        onStop: (id: string, _response: textToSpeech.StopResponse): void => {
          if (id === this.nextSystemId) { this.discardSystemPrefetch(id); return; }
          if (id === this.requestId) this.pause(false, true, 'system-engine-stop');
        },
        onError: (id: string, code: number, _message: string): void => {
          if (id === this.nextSystemId) { this.discardSystemPrefetch(id); return; }
          if (id === this.requestId) this.fail(new Error(`TTS error ${code}`));
        },
        onData: (id: string, data: ArrayBuffer, response: textToSpeech.SynthesisResponse): void => {
          if (id === this.nextSystemId) {
            try { this.nextSystemPcm.append(data, response); }
            catch (_error) { this.discardSystemPrefetch(id); }
            return;
          }
          if (id !== this.requestId) return;
          try { this.pcm.append(data, response); }
          catch (error) { this.fail(new Error(String(error))); }
        }
      };
      engine.setListener(listener);
    });
    this.engineChain = task;
    return task;
  }

  private createEngineWithTimeout(params: textToSpeech.CreateEngineParams): Promise<textToSpeech.TextToSpeechEngine> {
    return new Promise<textToSpeech.TextToSpeechEngine>((resolve, reject): void => {
      let finished = false;
      const timer = setTimeout((): void => {
        finished = true;
        reject(new Error('Speech engine initialization timed out'));
      }, 20000);
      textToSpeech.createEngine(params).then((engine: textToSpeech.TextToSpeechEngine): void => {
        if (finished) { engine.shutdown(); return; }
        finished = true;
        clearTimeout(timer);
        resolve(engine);
      }).catch((error: Error): void => {
        if (finished) return;
        finished = true;
        clearTimeout(timer);
        reject(error);
      });
    });
  }

  private releaseEngine(): void {
    MatchaTtsService.instance.release().catch((): void => {});
    const engine = this.engine;
    this.engine = null;
    this.enginePerson = -1;
    if (engine !== null) {
      try { engine.shutdown(); } catch (_error) { /* 已回收 */ }
    }
  }

  private async loadChapter(index: number, offset: number, ticket: number): Promise<void> {
    const book = this.book;
    if (book === null || !this.valid(ticket)) return;
    const nextSpeech = offset === 0 ? this.matchNextChapterSpeech(book, index) : null;
    const continuing = this.state.playing && nextSpeech?.tasks.get(0)?.consumed === true;
    this.clearHttpPrefetch(nextSpeech !== null);
    this.state.loading = !continuing;
    this.state.chapterIndex = index;
    this.state.chapterTitle = book.chapters[index].title;
    this.chapterTitlePending = offset === 0;
    this.state.charOffset = offset;
    this.state.playbackOffset = offset;
    this.state.contentLength = 0;
    this.state.sentence = '';
    this.state.highlightOffset = -1;
    this.state.highlightEnd = -1;
    this.segments = [];
    this.setChapterContent('');
    this.textDocument = null;
    this.publishMetadata();
    this.syncSession();
    try {
      // 等待正文与分段，复用已完成的角色识别和音频任务。
      if (nextSpeech !== null) await nextSpeech.textPreparation;
      if (!this.valid(ticket)) return;
      const raw = nextSpeech !== null && !nextSpeech.cancelled && nextSpeech.raw ? nextSpeech.raw :
        await this.fetchChapter(book, index);
      const document = nextSpeech?.document ?? (this.context ?
        await ReaderToolsService.render(this.context, book.id, raw) : ReaderTextDocument.original(raw));
      if (!this.valid(ticket)) return;
      const content = document.content;
      this.textDocument = document;
      this.state.charOffset = document.toDisplay(offset);
      this.state.playbackOffset = this.state.charOffset;
      this.setChapterContent(content);
      if (nextSpeech !== null && nextSpeech.document !== null) {
        this.roles.activateChapter(nextSpeech.chapter, content, nextSpeech.quotes);
      } else if (this.context !== null) {
        const settings = await TextReadingSettingsService.get(this.context);
        if (!this.valid(ticket)) return;
        this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
        await this.roles.prepare(this.context, book.id, book.title,
          book.chapters[index].originSourceValue || book.chapters[index].source.value, content, settings.dialogueQuotePairs);
        if (!this.valid(ticket)) return;
      }
      if (nextSpeech !== null && nextSpeech.document !== null) this.segments = nextSpeech.segments;
      else this.rebuildSpeechSegments();
      const hasBodySegment = this.segments.some((segment: SpeechSegment): boolean =>
        !this.isChapterTitleSegment(segment));
      if (!hasBodySegment && content.trim().length === 0) throw new Error('Empty chapter');
      this.state.contentLength = content.length;
      this.segmentIndex = this.chapterTitlePending && this.isChapterTitleSegment(this.segments[0]) ? 0 :
        SpeechTextSegmenter.indexAt(this.segments, this.state.charOffset);
      if (nextSpeech !== null && !nextSpeech.cancelled &&
        this.matchNextChapterSpeech(book, index) === nextSpeech && this.segmentIndex === 0) {
        nextSpeech.tasks.forEach((task: HttpTtsPlayer, part: number): void => {
          if (this.segments[part]?.text === nextSpeech.segments[part]?.text) {
            this.httpTasks.set(part, task);
            this.httpTaskVoices.set(part, nextSpeech.voices.get(part) ?? this.state.customTtsId);
            nextSpeech.tasks.delete(part);
          }
        });
        hilog.info(0x0000, 'SpeechFlow', 'next chapter speech reused chapter=%{public}d parts=%{public}d', index, this.httpTasks.size);
      }
      this.clearNextChapterSpeech();
      await this.prepareChapterSpeech(ticket);
      if (!this.valid(ticket)) return;
      this.speakNext(ticket);
      this.prefetch(book, index + 1, ticket);
    } catch (error) {
      if (this.valid(ticket)) this.fail(error instanceof Error ? error : new Error(String(error)), true);
    }
  }

  private async fetchChapter(book: Book, index: number): Promise<string> {
    const chapter = book.chapters[index];
    const url = chapter.originSourceValue || chapter.source.value;
    const key = OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id, url);
    if (key === this.prefetchedKey && this.prefetchedText) return this.prefetchedText;
    const context = this.context;
    if (context !== null) {
      const saved = await OnlineTextContentCache.read(context, key);
      if (saved !== undefined) {
        hilog.info(0x0000, 'SpeechFlow', 'text cache hit chapter=%{public}d', index);
        return saved;
      }
    }
    hilog.info(0x0000, 'SpeechFlow', 'text cache miss chapter=%{public}d', index);
    const value = await BookSourceService.getTextChapterContent(book, url, chapter.title, chapter.variables);
    const content = value.commentsLoaded ? value.content : OnlineTextPaginator.normalizeContent(value.content);
    if (context !== null) await OnlineTextContentCache.write(context, key, content, value.comments, value.commentsLoaded);
    return content;
  }

  private async prefetch(book: Book, index: number, ticket: number): Promise<void> {
    if (index < 0 || index >= book.chapters.length) return;
    this.textPreloader.start(index - 1, book.chapters.length, async (next: number): Promise<void> => {
      const content = await this.fetchChapter(book, next);
      if (!this.valid(ticket) || next !== index) return;
      const chapter = book.chapters[next];
      this.prefetchedKey = OnlineTextContentCache.key(book.sourceUrl, book.bookUrl || book.id,
        chapter.originSourceValue || chapter.source.value);
      this.prefetchedText = content;
    }, (): boolean => this.valid(ticket));
  }

  private async speakNext(ticket: number): Promise<void> {
    if (!this.valid(ticket) || this.book === null || this.playbackPaused) return;
    if (this.sleepDeadline > 0 && systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) >= this.sleepDeadline) {
      this.pause(false, true, 'sleep-deadline'); this.setSleep(0); return;
    }
    if (this.segmentIndex >= this.segments.length) {
      this.state.charOffset = this.state.contentLength;
      this.savePosition(true);
      const next = this.state.chapterIndex + 1;
      if (this.state.stopAtChapterEnd || next < 0 || next >= this.book.chapters.length) {
        this.pause(false, true, this.state.stopAtChapterEnd ? 'chapter-end' : 'book-end'); this.setSleep(0); return;
      }
      this.loadChapter(next, 0, ticket);
      return;
    }
    const segment = this.segments[this.segmentIndex];
    const offset = segment.start + segment.leadingWhitespace;
    if (this.roles.enabled) this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    if (!this.isChapterTitleSegment(segment) && !this.roles.readyAt(offset)) {
      this.state.loading = true;
      this.state.identifyingRoles = true;
      this.syncSession();
      this.notify();
      try { await this.roles.ensureAt(offset); }
      finally {
        if (this.valid(ticket)) this.state.identifyingRoles = false;
      }
      if (!this.valid(ticket) || segment !== this.segments[this.segmentIndex]) return;
    }
    const voiceId = this.segmentVoiceId(segment);
    if (!voiceId && this.engine === null) {
      try { await this.ensureEngine(ticket); }
      catch (error) { if (this.valid(ticket)) this.fail(new Error(String(error))); return; }
      if (!this.valid(ticket) || segment !== this.segments[this.segmentIndex]) return;
    }
    this.state.charOffset = segment.start;
    this.state.playbackOffset = segment.start;
    this.state.sentence = segment.text;
    this.requestId = this.nextId();
    this.pcm.reset();
    this.pcmPlaybackId = '';
    const continuingSystemSpeech = this.state.playing && !this.state.loading && !voiceId &&
      this.nextSystemIndex === this.segmentIndex && this.nextSystemId.length > 0 && this.nextSystemAudio !== null;
    const continuingHttpSpeech = this.state.playing && !this.state.loading && voiceId.length > 0 &&
      this.httpTasks.get(this.segmentIndex)?.ready === true;
    this.state.playing = continuingSystemSpeech || continuingHttpSpeech;
    this.state.loading = !this.state.playing;
    this.syncSession();
    this.savePosition(false);
    this.notify();
    const params: textToSpeech.SpeakParams = {
      requestId: this.requestId,
      extraParams: { 'queueMode': 0, 'speed': Math.min(2, this.state.speed), 'volume': 1, 'pitch': 1,
        'languageContext': this.state.language, 'audioType': 'pcm', 'soundChannel': 1, 'playType': 0, 'isBackStage': true }
    };
    try {
      this.clearWatchdog();
      this.watchdog = setTimeout((): void => {
        if (this.valid(ticket)) this.fail(new Error('Speech callback timed out'));
      }, voiceId ? (this.state.synthesis.timeoutSeconds * 4 + 2) *
        (this.state.synthesis.retries + 1) * 1000 + 30000 : 150000);
      if (voiceId) this.speakHttp(segment.text, this.requestId, ticket, voiceId);
      else if (this.nextSystemIndex === this.segmentIndex && this.nextSystemId.length > 0) {
        this.requestId = this.nextSystemId;
        this.playPreparedSystemSpeech(this.requestId, ticket);
      } else this.engine?.speak(segment.text, params);
    } catch (error) {
      this.fail(error instanceof Error ? error : new Error(String(error)));
    }
  }

  private discardSystemPrefetch(id: string): void {
    if (id !== this.nextSystemId) return;
    const waiting = id.length > 0 && id === this.requestId;
    this.nextSystemId = '';
    this.nextSystemIndex = -1;
    this.nextSystemAudio = null;
    this.nextSystemPcm.reset();
    // 预取失败不打断当前音频；已到下一段时按普通合成重试。
    if (waiting) this.speakNext(this.generation);
  }

  private prefetchSystemPage(): void {
    const segment = this.segments[this.segmentIndex];
    // 每个片段都提前合成下一片段，滚动阅读/后台朗读也不等待段间重新请求。
    if (!segment || this.nextSystemId.length > 0 ||
      this.segmentIndex + 1 >= this.segments.length) return;
    const next = this.segments[this.segmentIndex + 1];
    if (!this.roles.readyAt(next.start + next.leadingWhitespace) || this.segmentVoiceId(next)) return;
    this.nextSystemId = this.nextId();
    this.nextSystemIndex = this.segmentIndex + 1;
    const params: textToSpeech.SpeakParams = {
      requestId: this.nextSystemId,
      extraParams: { 'queueMode': 0, 'speed': Math.min(2, this.state.speed), 'volume': 1, 'pitch': 1,
        'languageContext': this.state.language, 'audioType': 'pcm', 'soundChannel': 1, 'playType': 0, 'isBackStage': true }
    };
    try { this.engine?.speak(this.segments[this.nextSystemIndex].text, params); }
    catch (_error) { this.discardSystemPrefetch(this.nextSystemId); }
  }

  private playPreparedSystemSpeech(id: string, ticket: number): void {
    const buffer = this.nextSystemAudio;
    if (buffer === null) return;
    this.nextSystemId = '';
    this.nextSystemIndex = -1;
    this.nextSystemAudio = null;
    this.pcmPlaybackId = id;
    this.playSystemSpeech(id, ticket, buffer);
  }

  private playSystemSpeech(id: string, ticket: number, prepared: ArrayBuffer | null = null): void {
    const context = this.context;
    if (context === null || !this.valid(ticket)) return;
    let buffer: ArrayBuffer;
    try { buffer = prepared ?? this.pcm.toWave(); }
    catch (error) { this.fail(new Error(String(error))); return; }
    this.pcm.reset();
    this.prefetchSystemPage();
    const player = new HttpTtsPlayer();
    this.httpPlayer = player;
    this.httpPlaybackChain = this.httpPlaybackChain.catch((): void => {}).then(async (): Promise<void> => {
      if (!this.validRequest(id)) return;
      try {
        await player.speakAudio(context, buffer, Math.max(1, this.state.speed / 2), id, (): void => {
          if (!this.validRequest(id) || this.playbackPaused) return;
          this.audibleRequestId = id;
          if (this.spokenSince < 0) this.spokenSince = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
          this.highlightParagraph();
          this.logCrossPagePlayback(id);
          this.state.loading = false;
          this.state.playing = true;
          this.recordSession();
          this.clearWatchdog();
          this.prefetchHttp(null, this.generation, true);
          if (Date.now() - this.lastAudioLogAt >= 60000) {
            this.lastAudioLogAt = Date.now();
            DiagnosticLogService.info('tts.audio.start', `foreground=${this.foreground}; bytes=${buffer.byteLength}; offset=${this.state.charOffset}; bg=${BackgroundTaskService.isRunning()}`);
          }
          this.syncSession();
          this.notify();
        }, this.httpOutput, (position: number, duration: number): void => {
          if (!this.validRequest(id) || !this.state.playing || this.state.loading) return;
          this.followSpeechProgress(position, duration);
        });
        if (!this.validRequest(id)) return;
        this.recordSpokenTime();
        this.state.charOffset = this.segments[this.segmentIndex].end;
        this.state.playbackOffset = this.state.charOffset;
        this.recordSession();
        this.requestId = '';
        this.clearWatchdog();
        this.advanceSpeechSegment();
        this.speakNext(this.generation);
      } catch (error) {
        if (this.validRequest(id)) this.fail(new Error(String(error)));
      } finally {
        if (this.httpPlayer === player) this.httpPlayer = null;
      }
    });
  }

  private clearHttpPrefetch(preserveNextChapter: boolean = false): void {
    if (this.httpPrefetchTimer !== -1) clearTimeout(this.httpPrefetchTimer);
    this.httpPrefetchTimer = -1;
    if (!preserveNextChapter) this.clearNextChapterSpeech();
    this.nextSystemId = '';
    this.nextSystemIndex = -1;
    this.nextSystemAudio = null;
    this.nextSystemPcm.reset();
    this.httpTasks.forEach((task: HttpTtsPlayer): void => task.cancel());
    this.httpTasks.clear();
    this.httpTaskVoices.clear();
  }

  private followSpeechProgress(position: number, duration: number): void {
    if (!Number.isFinite(position) || !Number.isFinite(duration) || duration <= 0 || position < 0) return;
    const segment = this.segments[this.segmentIndex];
    if (!segment || this.isChapterTitleSegment(segment)) return;
    // 合成接口没有逐字时间戳。仅用真实播放进度估算页界，不切音频、不逐字刷新 UI。
    const readStart = segment.start + segment.leadingWhitespace;
    const offset = Math.min(segment.end - 1,
      readStart + Math.floor((segment.end - readStart) * Math.min(1, position / duration)));
    if (offset > this.state.playbackOffset) this.state.playbackOffset = offset;
    this.syncDesktopLyric();
    const previousParagraph = this.state.highlightOffset;
    this.highlightParagraph();
    if (this.state.highlightOffset !== previousParagraph && this.state.highlightOffset >= 0) {
      this.state.charOffset = Math.max(this.state.charOffset, this.state.highlightOffset);
      this.savePosition(false);
      this.notify();
    }
    if (this.readingPageBookId !== this.state.bookId || this.readingPageChapter !== this.state.chapterIndex) return;
    let pageOffset = this.state.charOffset;
    for (const end of this.readingPageEnds) {
      if (end > pageOffset && end > segment.start && end < segment.end && end <= offset) pageOffset = end;
    }
    if (pageOffset === this.state.charOffset) return;
    hilog.info(0x0000, 'SpeechFlow', 'page request=%{public}s range=%{public}d-%{public}d offset=%{public}d time=%{public}d/%{public}d',
      this.requestId, segment.start, segment.end, pageOffset, position, duration);
    this.state.charOffset = pageOffset;
    this.savePosition(false);
    this.notify();
  }

  private logCrossPagePlayback(id: string): void {
    const segment = this.segments[this.segmentIndex];
    if (!segment || this.readingPageBookId !== this.state.bookId ||
      this.readingPageChapter !== this.state.chapterIndex ||
      !this.readingPageEnds.some((end: number): boolean => end > segment.start && end < segment.end)) return;
    hilog.info(0x0000, 'SpeechFlow', 'play request=%{public}s range=%{public}d-%{public}d custom=%{public}s',
      id, segment.start, segment.end, this.state.customTtsId.length > 0 ? 'true' : 'false');
  }

  private rebuildSpeechSegments(): void {
    const activeSegment = this.segments[this.segmentIndex];
    const resumeChapterTitle = this.chapterTitlePending && this.state.charOffset === 0 &&
      (this.segments.length === 0 || this.isChapterTitleSegment(activeSegment));
    if (this.chapterTitlePending && this.state.charOffset > 0) this.chapterTitlePending = false;
    const pageEnds: number[] = [];
    // 手动从新页起读仍按指定页首切入；自然播放的后续页界不拆词。
    if (this.state.charOffset > 0) {
      pageEnds.push(this.state.charOffset);
    }
    this.segments = this.chapterSpeechSegments(this.chapterContent, this.state.chapterTitle, this.state.synthesis,
      this.customBatching(), pageEnds, this.roles.boundaries(), this.chapterTitlePending);
    if (!this.segments.some((segment: SpeechSegment): boolean => this.isChapterTitleSegment(segment))) {
      this.chapterTitlePending = false;
    }
    this.segmentIndex = resumeChapterTitle && this.chapterTitlePending ? 0 :
      SpeechTextSegmenter.indexAt(this.segments, this.state.charOffset);
  }

  private chapterSpeechSegments(content: string, title: string, settings: SpeechSynthesisSettings, custom: boolean,
    pageEnds: number[] = [], roleBoundaries: number[] = [], includeTitle: boolean = true): SpeechSegment[] {
    const bodySegments = SpeechTextSegmenter.batches(content, settings, custom, pageEnds, roleBoundaries);
    if (!includeTitle || title.trim().length === 0) return bodySegments;
    const titleSegments = SpeechTextSegmenter.batches(title, settings, custom);
    for (const segment of titleSegments) {
      segment.start = 0;
      segment.end = 0;
      segment.leadingWhitespace = 0;
    }
    return titleSegments.concat(bodySegments);
  }

  private isChapterTitleSegment(segment: SpeechSegment | undefined): boolean {
    return segment !== undefined && segment.start === 0 && segment.end === 0;
  }

  private advanceSpeechSegment(): void {
    const segment = this.segments[this.segmentIndex];
    const next = this.segments[this.segmentIndex + 1];
    if (this.chapterTitlePending && this.isChapterTitleSegment(segment) && !this.isChapterTitleSegment(next)) {
      this.chapterTitlePending = false;
    }
    this.segmentIndex++;
  }

  setReadingPageEnds(bookId: string, chapterIndex: number, offsets: number[]): void {
    if (this.readingPageBookId === bookId && this.readingPageChapter === chapterIndex &&
      offsets.length === this.readingPageEnds.length && offsets.every((offset: number, index: number): boolean =>
        offset === this.readingPageEnds[index])) return;
    this.readingPageBookId = bookId;
    this.readingPageChapter = chapterIndex;
    this.readingPageEnds = offsets.slice();
    // 只更新页界映射，重新排版不废弃仍可复用的完整语句音频。
  }

  roleVoiceCandidates(): CustomTtsConfig[] {
    const now = Date.now();
    return this.state.customTtsConfigs.filter((item: CustomTtsConfig): boolean =>
      item.enabled && (this.unavailableVoices.get(item.id) ?? 0) <= now);
  }

  async prepareRoleBook(bookId: string, roles: RoleSpeechService): Promise<number> {
    const context = this.context;
    if (context === null) throw new Error('Reading context unavailable');
    roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    if (this.state.bookId === bookId && roles === this.roles && this.chapterContent) return this.state.playbackOffset;
    let book = await DataService.getBookById(context, bookId);
    if (book === undefined) throw new Error('Book unavailable');
    if (book.chapters.length === 0) book = await BookSourceService.loadTextBook(book);
    await PreferenceService.applyTocOrder(book);
    const position = await TextReadingProgressService.get(context, bookId);
    const titleIndex = book.chapters.findIndex((chapter): boolean => chapter.title === position?.chapterTitle);
    const index = titleIndex >= 0 ? titleIndex : Math.max(0, Math.min(position?.resourceIndex ?? 0, book.chapters.length - 1));
    const chapter = book.chapters[index];
    const document = await ReaderToolsService.render(context, bookId, await this.fetchChapter(book, index));
    const settings = await TextReadingSettingsService.get(context);
    await roles.prepare(context, bookId, book.title, chapter.originSourceValue || chapter.source.value,
      document.content, settings.dialogueQuotePairs);
    return document.toDisplay(position?.charOffset ?? 0);
  }

  private segmentVoiceId(segment: SpeechSegment): string {
    if (this.isChapterTitleSegment(segment)) return this.state.customTtsId;
    const requested = this.roles.voiceAt(segment.start + segment.leadingWhitespace);
    if (requested && (this.unavailableVoices.get(requested) ?? 0) <= Date.now() &&
      this.state.customTtsConfigs.some((item: CustomTtsConfig): boolean => item.id === requested && item.enabled)) return requested;
    return this.state.customTtsId;
  }

  private async prepareChapterSpeech(ticket: number): Promise<void> {
    if (!this.roles.enabled && !this.localSpeechActive()) return;
    const segments = this.segments;
    const current = segments[this.segmentIndex];
    const offset = current === undefined ? this.state.charOffset : current.start + current.leadingWhitespace;
    this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
    const prepareAudio = (): void => {
      if (this.valid(ticket) && this.segments === segments) {
        this.prefetchHttp(null, ticket, this.state.playing && !this.state.loading, true);
      }
    };
    if (this.roles.enabled) {
      this.state.identifyingRoles = !this.roles.playbackReady(offset);
      try { await this.roles.ensurePlayback(offset, prepareAudio); }
      finally {
        if (this.valid(ticket) && this.segments === segments) this.state.identifyingRoles = false;
      }
      if (!this.valid(ticket) || this.segments !== segments) return;
      this.roles.ensureChapter(prepareAudio, offset).catch((): void => {});
    }
    if (!this.valid(ticket) || this.segments !== segments) return;
    prepareAudio();
    const target = TextToSpeechService.PCM_PREFETCH_DURATION_MS * this.state.speed;
    let duration = 0;
    for (let index = this.segmentIndex; index < segments.length && duration < target; index++) {
      const segment = segments[index];
      const voiceId = this.segmentVoiceId(segment);
      const voice = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === voiceId && item.enabled);
      const task = this.httpTasks.get(index);
      if (voice?.provider !== MATCHA_PROVIDER || task === undefined) break;
      try { await task.prepare(voice, segment.text, this.state.speed); }
      catch (_error) { return; }
      if (!this.valid(ticket) || this.segments !== segments) return;
      duration += task.durationMs;
      prepareAudio();
    }
  }

  /** 设置修改后按原文位置重建，旧音色的预取音频不再复用。 */
  async refreshRoleSpeech(resumePlayback: boolean = false, reidentify: boolean = false): Promise<void> {
    this.pause(false, false, 'role-settings', resumePlayback);
    const ticket = this.generation;
    const book = this.book;
    if (this.context !== null && book !== null && this.chapterContent) {
      const settings = await TextReadingSettingsService.get(this.context);
      const chapter = book.chapters[this.state.chapterIndex];
      if (ticket !== this.generation || !chapter) return;
      this.roles.setVoices(this.roleVoiceCandidates(), this.state.customTtsId);
      await this.roles.prepare(this.context, book.id, book.title, chapter.originSourceValue || chapter.source.value,
        this.chapterContent, settings.dialogueQuotePairs);
      if (ticket !== this.generation) return;
      if (reidentify) {
        await this.roles.retryChapter();
        if (ticket !== this.generation) return;
        await this.roles.ensureChapter();
        if (ticket !== this.generation) return;
      }
      this.rebuildSpeechSegments();
    }
    if (resumePlayback) await this.resume(false);
  }

  private currentSpeechProvider(): string {
    const segment = this.segments[this.segmentIndex];
    const voiceId = this.httpTaskVoices.get(this.segmentIndex) ??
      (segment === undefined ? this.state.customTtsId : this.segmentVoiceId(segment));
    return this.state.customTtsConfigs.find((voice: CustomTtsConfig): boolean => voice.id === voiceId)?.provider ?? '';
  }

  private localSpeechActive(): boolean { return this.currentSpeechProvider() === MATCHA_PROVIDER; }

  private usesDurationPrefetch(provider: string): boolean {
    return provider === MATCHA_PROVIDER || (provider === SHENGQIAO_PROVIDER && this.state.speed <= 4);
  }

  private httpPrefetchEnd(first: boolean, playing: boolean, byDuration: boolean): number {
    const end = Math.min(this.segments.length,
      this.segmentIndex + (first ? 1 : this.state.synthesis.concurrency) + (playing ? 1 : 0));
    if (first || !byDuration) return end;
    return this.durationPrefetchEnd(this.segments, this.httpTasks, this.segmentIndex + 1,
      TextToSpeechService.PCM_PREFETCH_DURATION_MS * this.state.speed);
  }

  private durationPrefetchEnd(segments: SpeechSegment[], tasks: Map<number, HttpTtsPlayer>, start: number, target: number): number {
    let duration = 0;
    let preparing = 0;
    let end = Math.min(segments.length, start);
    while (end < segments.length && duration < target) {
      const task = tasks.get(end);
      if (task?.complete && task.ready && task.durationMs > 0) duration += task.durationMs;
      else {
        if (preparing >= this.state.synthesis.concurrency) break;
        preparing++;
      }
      end++;
    }
    return end;
  }

  private currentChapterSpeechQueued(): boolean {
    for (let index = this.segmentIndex + 1; index < this.segments.length; index++) {
      const segment = this.segments[index];
      if (!this.isChapterTitleSegment(segment) && !this.roles.readyAt(segment.start + segment.leadingWhitespace)) return false;
      const task = this.httpTasks.get(index);
      if (task === undefined || (task.complete && !task.ready) ||
        this.httpTaskVoices.get(index) !== this.segmentVoiceId(segment)) return false;
    }
    return true;
  }

  private currentChapterPreparedDuration(): number {
    let duration = 0;
    for (let index = this.segmentIndex + 1; index < this.segments.length; index++) {
      const task = this.httpTasks.get(index);
      if (task?.complete && task.ready) duration += task.durationMs;
    }
    return duration;
  }

  private prefetchHttp(config: CustomTtsConfig | null, ticket: number, playing: boolean = false, headStarted: boolean = false): void {
    const first = !playing && !headStarted && !this.httpTasks.has(this.segmentIndex);
    const byDuration = this.usesDurationPrefetch(config?.provider ?? this.currentSpeechProvider());
    const end = this.httpPrefetchEnd(first, playing, byDuration);
    if (first) {
      if (this.httpPrefetchTimer !== -1) clearTimeout(this.httpPrefetchTimer);
      this.httpPrefetchTimer = setTimeout((): void => {
        this.httpPrefetchTimer = -1;
        if (this.valid(ticket)) this.prefetchHttp(config, ticket, false, true);
      }, 600);
    }
    const speed = this.state.speed;
    for (let index = this.segmentIndex; index < end; index++) {
      const segment = this.segments[index];
      if (!this.isChapterTitleSegment(segment) && !this.roles.readyAt(segment.start + segment.leadingWhitespace)) {
        if (byDuration) break;
        continue;
      }
      // 配音确认只改变后续片段；预取回调不能取消当前已经消费的音频。
      if (index === this.segmentIndex && this.httpPlayer !== null && this.httpTasks.get(index) === this.httpPlayer) continue;
      const voiceId = this.segmentVoiceId(segment);
      if (this.httpTasks.has(index) && this.httpTaskVoices.get(index) !== voiceId) {
        this.httpTasks.get(index)?.cancel(); this.httpTasks.delete(index); this.httpTaskVoices.delete(index);
      }
      if (this.httpTasks.has(index) || !voiceId) continue;
      if (index > this.segmentIndex && this.pendingHttpSynthesis() >= this.state.synthesis.concurrency) break;
      const voice = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === voiceId && item.enabled);
      if (!voice) continue;
      const task = new HttpTtsPlayer(this.state.synthesis.timeoutSeconds, this.state.synthesis.retries);
      const text = this.segments[index].text;
      this.httpTasks.set(index, task);
      this.httpTaskVoices.set(index, voice.id);
      if (!this.valid(ticket)) return;
      task.prepare(voice, text, speed).then((): void => {
        if (this.httpTasks.get(index) !== task || this.segments[index] !== segment ||
          this.playbackPaused || !PlaybackCoordinator.speechActive) return;
        if (first) {
          if (this.httpPrefetchTimer !== -1) clearTimeout(this.httpPrefetchTimer);
          this.httpPrefetchTimer = -1;
        }
        this.prefetchHttp(config, this.generation, this.state.playing && !this.state.loading, true);
      }).catch((): void => { /* 到该段时由播放路径处理已重试的失败。 */ });
    }
    if (playing) this.prefetchNextChapterSpeech();
    this.queueHttpSpeech();
  }

  private queueHttpSpeech(): void {
    if (this.httpPlayer === null || this.playbackPaused || this.requestId !== this.audibleRequestId ||
      (!this.state.playing && !this.state.loading)) return;
    const next = this.segmentIndex + 1;
    let task: HttpTtsPlayer | undefined;
    let voiceId: string | undefined;
    if (next < this.segments.length) {
      task = this.httpTasks.get(next);
      voiceId = this.httpTaskVoices.get(next);
    } else if (!this.state.stopAtChapterEnd) {
      task = this.nextChapterSpeech?.tasks.get(0);
      voiceId = this.nextChapterSpeech?.voices.get(0);
    }
    const config = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === voiceId && item.enabled);
    if (task !== undefined && config !== undefined) task.queue(this.httpOutput, config, this.state.speed);
  }

  private pendingHttpSynthesis(): number {
    let pending = 0;
    this.httpTasks.forEach((task: HttpTtsPlayer): void => { if (!task.complete) pending++; });
    this.nextChapterSpeech?.tasks.forEach((task: HttpTtsPlayer): void => { if (!task.complete) pending++; });
    return pending;
  }

  private nextChapterSpeechKey(book: Book, index: number): string {
    // 下一章沿用当前配置，角色识别独立于音频预读范围。
    const chapter = book.chapters[index];
    const config = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === this.state.customTtsId);
    if (!chapter || (config === undefined ? !this.roles.enabled : !config.enabled)) return '';
    return JSON.stringify([book.id, book.sourceUrl, book.bookUrl || book.id,
      chapter.originSourceValue || chapter.source.value, chapter.variables,
      config ?? null, config !== undefined && CustomTtsConfigParser.usesSpeed(config) ? this.state.speed : 1,
      this.state.synthesis, this.roles.enabled]);
  }

  private matchNextChapterSpeech(book: Book, index: number): NextChapterSpeech | null {
    const slot = this.nextChapterSpeech;
    return slot !== null && !slot.cancelled && slot.key === this.nextChapterSpeechKey(book, index) ? slot : null;
  }

  private clearNextChapterSpeech(): void {
    this.roles.cancelAhead();
    this.nextChapterSpeech?.cancel();
    this.nextChapterSpeech = null;
  }

  private prefetchNextChapterSpeech(): void {
    const book = this.book;
    const context = this.context;
    if (book === null || context === null || this.state.stopAtChapterEnd ||
      !this.state.playing || this.state.loading || !this.roles.chapterReady(this.state.charOffset)) return;
    if (this.nextChapterSpeech !== null) { this.fillNextChapterSpeech(this.nextChapterSpeech); return; }
    const index = this.state.chapterIndex + 1;
    const key = this.nextChapterSpeechKey(book, index);
    if (!key) return;
    const slot = new NextChapterSpeech();
    slot.key = key;
    slot.chapter = book.chapters[index].originSourceValue || book.chapters[index].source.value;
    this.nextChapterSpeech = slot;
    const settings = SpeechSynthesisSettings.normalize(this.state.synthesis);
    slot.textPreparation = (async (): Promise<void> => {
      try {
        const raw = await this.fetchChapter(book, index);
        if (slot.cancelled) return;
        const document = await ReaderToolsService.render(context, book.id, raw);
        if (slot.cancelled) return;
        const readingSettings = await TextReadingSettingsService.get(context);
        if (slot.cancelled) return;
        slot.quotes = readingSettings.dialogueQuotePairs;
        const boundaries = this.roles.chapterBoundaries(slot.chapter, document.content, slot.quotes);
        slot.segments = this.chapterSpeechSegments(document.content, book.chapters[index].title, settings,
          this.customBatching(), [], boundaries);
        slot.document = document;
        slot.raw = raw;
        this.fillNextChapterSpeech(slot);
      } catch (_error) { /* 到章时沿用普通正文加载。 */ }
    })();
    if (settings.rolePreloadEnabled && this.roles.enabled) {
      slot.textPreparation.then(async (): Promise<void> => {
        if (slot.cancelled || slot.document === null) return;
        await this.roles.prepareAhead(slot.chapter, slot.document.content, slot.quotes,
          (): boolean => !slot.cancelled && this.nextChapterSpeech === slot,
          (): void => this.fillNextChapterSpeech(slot));
        await this.prepareFurtherChapterRoles(context, book, index, settings.rolePreloadChapters, slot);
      }).catch((): void => {});
    }
  }

  /** 紧邻下一章识别结束后，继续串行识别更远章节。 */
  private async prepareFurtherChapterRoles(context: common.UIAbilityContext, book: Book, firstNextIndex: number,
    count: number, slot: NextChapterSpeech): Promise<void> {
    const end = Math.min(book.chapters.length, firstNextIndex + count);
    for (let index = firstNextIndex + 1; index < end; index++) {
      if (slot.cancelled || this.nextChapterSpeech !== slot) return;
      const raw = await this.fetchChapter(book, index);
      if (slot.cancelled || this.nextChapterSpeech !== slot) return;
      const document = await ReaderToolsService.render(context, book.id, raw);
      if (slot.cancelled || this.nextChapterSpeech !== slot) return;
      const chapter = book.chapters[index];
      await this.roles.prepareAhead(chapter.originSourceValue || chapter.source.value, document.content, slot.quotes,
        (): boolean => !slot.cancelled && this.nextChapterSpeech === slot,
        (): void => {});
    }
  }

  private fillNextChapterSpeech(slot: NextChapterSpeech): void {
    if (slot.cancelled || slot.document === null || this.nextChapterSpeech !== slot || this.state.loading ||
      !this.state.playing) return;
    const config = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean =>
      item.id === this.state.customTtsId && item.enabled);
    if (config === undefined) return;
    const byDuration = this.usesDurationPrefetch(config.provider) || this.usesDurationPrefetch(this.currentSpeechProvider());
    if (byDuration && !this.currentChapterSpeechQueued()) return;
    const settings = this.state.synthesis;
    let pending = this.pendingHttpSynthesis();
    const limit = byDuration ? this.durationPrefetchEnd(slot.segments, slot.tasks, 0,
      Math.max(0, TextToSpeechService.PCM_PREFETCH_DURATION_MS * this.state.speed - this.currentChapterPreparedDuration())) :
      Math.min(slot.segments.length, settings.concurrency + 1);
    while (pending < settings.concurrency && slot.started < limit) {
      const part = slot.started;
      const segment = slot.segments[part];
      if (!this.isChapterTitleSegment(segment) &&
        !this.roles.chapterReadyAt(slot.chapter, segment.start + segment.leadingWhitespace)) break;
      const requested = this.isChapterTitleSegment(segment) ? '' :
        this.roles.chapterVoiceAt(slot.chapter, segment.start + segment.leadingWhitespace);
      const voice = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean =>
        item.id === requested && item.enabled && (this.unavailableVoices.get(item.id) ?? 0) <= Date.now()) ?? config;
      const task = new HttpTtsPlayer(settings.timeoutSeconds, settings.retries);
      slot.started++;
      slot.tasks.set(part, task);
      slot.voices.set(part, voice.id);
      pending++;
      hilog.info(0x0000, 'SpeechFlow', 'next chapter speech prepare part=%{public}d', part);
      task.prepare(voice, segment.text, this.state.speed).then((): void => {
        this.fillNextChapterSpeech(slot);
        this.queueHttpSpeech();
      }).catch((): void => {
        if (slot.tasks.get(part) === task) { task.cancel(); slot.tasks.delete(part); }
        this.fillNextChapterSpeech(slot);
      });
    }
  }

  private speakHttp(text: string, id: string, ticket: number, voiceId: string): void {
    const config = this.state.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === voiceId);
    const context = this.context;
    if (!config || context === null) { this.fail(new Error('TTS config unavailable')); return; }
    const unavailableUntil = this.unavailableVoices.get(config.id) ?? 0;
    if (unavailableUntil > Date.now()) {
      this.pause(false, false, 'voice-unavailable');
      this.state.error = this.message($r('app.string.tts_error_voice'));
      this.notify();
      return;
    }
    this.unavailableVoices.delete(config.id);
    ShengqiaoTtsService.instance.setPlaybackActive(config.provider === SHENGQIAO_PROVIDER, config.modelId);
    this.prefetchHttp(config, ticket);
    const index = this.segmentIndex;
    const player = this.httpTasks.get(index);
    if (!player) { this.fail(new Error('TTS task unavailable')); return; }
    const continuing = this.state.playing && player.ready;
    this.state.loading = !continuing;
    this.state.playing = continuing;
    this.speechBuffering = !continuing;
    this.syncSession();
    this.notify();
    hilog.info(0x0000, 'SpeechQueue', 'enqueue chapter=%{public}d part=%{public}d ready=%{public}s',
      this.state.chapterIndex, index, String(player.ready));
    // 等待上一任务释放播放器，避免切换配置时两种声音重叠。
    this.httpPlaybackChain = this.httpPlaybackChain.catch((): void => {}).then(async (): Promise<void> => {
      if (!this.validRequest(id)) return;
      this.httpPlayer = player;
      hilog.info(0x0000, 'SpeechQueue', 'consume chapter=%{public}d part=%{public}d', this.state.chapterIndex, index);
      try {
        await player.speak(context, config, text, this.state.speed, id, (): void => {
          if (!this.validRequest(id) || this.playbackPaused) return;
          this.audibleRequestId = id;
          this.speechBuffering = false;
          if (this.spokenSince < 0) this.spokenSince = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
          this.state.loading = false;
          this.state.playing = true;
          this.recordSession();
          this.clearWatchdog();
          this.prefetchHttp(config, this.generation, true);
          if (Date.now() - this.lastAudioLogAt >= 60000) {
            this.lastAudioLogAt = Date.now();
            DiagnosticLogService.info('tts.http.start',
              `provider=${config.provider || 'http'}; chapter=${this.state.chapterIndex}; segment=${index}; ` +
              `offset=${this.state.charOffset}; speed=${this.state.speed}; foreground=${this.foreground}; bg=${BackgroundTaskService.isRunning()}`);
          }
          this.highlightParagraph();
          this.logCrossPagePlayback(id);
          this.syncSession();
          this.notify();
        }, this.httpOutput, (position: number, duration: number): void => {
          if (!this.validRequest(id) || !this.state.playing || this.state.loading) return;
          this.followSpeechProgress(position, duration);
        });
        if (!this.validRequest(id)) return;
        this.recordSpokenTime();
        this.state.charOffset = this.segments[this.segmentIndex].end;
        this.state.playbackOffset = this.state.charOffset;
        this.recordSession();
        this.requestId = '';
        this.clearWatchdog();
        this.httpTasks.delete(index);
        this.httpTaskVoices.delete(index);
        this.advanceSpeechSegment();
        this.speakNext(this.generation);
      } catch (error) {
        if (this.validRequest(id)) {
          DiagnosticLogService.failure('tts.http.failed', error,
            `provider=${config.provider || 'http'}; kind=${error instanceof HttpTtsFailure ? error.kind : 'playback'}; ` +
            `chapter=${this.state.chapterIndex}; segment=${index}; offset=${this.state.playbackOffset}; ` +
            `audible=${this.audibleRequestId === id}; foreground=${this.foreground}; bg=${BackgroundTaskService.isRunning()}`);
          if (error instanceof HttpTtsFailure && error.kind === 'voice' && this.roles.enabled &&
            config.id !== this.state.customTtsId && this.audibleRequestId !== id) {
            this.unavailableVoices.set(config.id, Date.now() + 5 * 60 * 1000);
            this.roles.state.error = $r('app.string.role_voice_fallback');
            this.clearHttpPrefetch(); this.requestId = ''; this.clearWatchdog();
            this.speakNext(this.generation);
            return;
          }
          this.pause(false, false, 'http-failed');
          if (error instanceof HttpTtsFailure && error.kind === 'voice') {
            this.unavailableVoices.set(config.id, Date.now() + 5 * 60 * 1000);
          }
          this.state.error = this.httpFailureMessage(error instanceof HttpTtsFailure ? error.kind : 'playback');
          this.notify();
        }
      } finally {
        if (this.httpPlayer === player) this.httpPlayer = null;
      }
    });
  }

  private httpFailureMessage(kind: string): string {
    if (kind === 'matcha_synthesis_failed') return this.message($r('app.string.matcha_synthesis_failed'));
    if (kind === 'shengqiao_login_required') return this.message($r('app.string.shengqiao_login_required'));
    if (kind === 'shengqiao_login_failed') return this.message($r('app.string.shengqiao_login_failed'));
    if (kind === 'shengqiao_enable_required') return this.message($r('app.string.shengqiao_enable_required'));
    if (kind === 'auth') return this.message($r('app.string.tts_error_auth'));
    if (kind === 'rate') return this.message($r('app.string.tts_error_rate'));
    if (kind === 'server') return this.message($r('app.string.tts_error_server'));
    if (kind === 'config') return this.message($r('app.string.tts_error_config'));
    if (kind === 'network') return this.message($r('app.string.tts_error_network'));
    if (kind === 'audio') return this.message($r('app.string.tts_error_audio'));
    if (kind === 'voice') return this.message($r('app.string.tts_error_voice'));
    return this.message($r('app.string.tts_custom_play_error'));
  }

  setForeground(foreground: boolean): void {
    this.foreground = foreground;
    this.scheduleSleepTimer();
    if (foreground) this.notify();
  }

  private highlightParagraph(): void {
    const segment = this.segments[this.segmentIndex];
    if (!segment || this.isChapterTitleSegment(segment)) return;
    const offset = Math.max(segment.start + segment.leadingWhitespace, this.state.playbackOffset);
    const start = this.chapterContent.lastIndexOf('\n', Math.max(0, offset - 1)) + 1;
    const end = this.chapterContent.indexOf('\n', offset);
    if (this.state.highlightOffset !== start) this.state.highlightOffset = start;
    const paragraphEnd = end < 0 ? this.chapterContent.length : end;
    if (this.state.highlightEnd !== paragraphEnd) this.state.highlightEnd = paragraphEnd;
  }

  private recordSpokenTime(): void {
    if (this.spokenSince < 0 || this.book === null) return;
    this.pendingListenMs += Math.max(0, systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) - this.spokenSince);
    this.spokenSince = -1;
    const seconds = Math.floor(this.pendingListenMs / 1000);
    if (seconds < 1) return;
    this.pendingListenMs -= seconds * 1000;
    const book = this.book;
    StatsService.addListenSeconds(seconds, { bookId: book.id, title: book.title, author: book.author,
      cover: book.cover, sourceUrl: book.sourceUrl, bookUrl: book.bookUrl,
      contentType: book.contentType === 'comic' ? 'comic' : 'text' }, Date.now())
      .catch((error: Error): void => this.report(error));
  }

  private clearWatchdog(): void {
    if (this.watchdog !== -1) clearTimeout(this.watchdog);
    this.watchdog = -1;
  }

  private nextId(): string { return `tts${Date.now()}n${++this.requestSequence}`; }

  private fail(error: Error, content: boolean = false): void {
    DiagnosticLogService.info('tts.failed', `${error.message}; foreground=${this.foreground}; offset=${this.state.charOffset}`);
    this.pause(false, false, content ? 'content-failed' : 'speech-failed');
    this.releaseEngine();
    this.state.error = this.message(content ? $r('app.string.tts_content_error') : $r('app.string.tts_engine_error'));
    this.report(error);
  }

  private savedPosition(book: Book): SpeechPosition | null {
    const raw = this.store?.getSync(`position_${book.id}`, '');
    if (typeof raw !== 'string' || raw.length === 0) return null;
    try {
      const value: SpeechPosition = JSON.parse(raw);
      if (value === null || value.sourceUrl !== book.sourceUrl || value.bookUrl !== book.bookUrl ||
        typeof value.chapterUrl !== 'string' || !Number.isFinite(value.charOffset) || value.charOffset < 0) return null;
      return value;
    } catch (_error) { return null; }
  }

  currentChapterContent(): string { return this.chapterContent; }

  private setChapterContent(content: string): void {
    this.chapterContent = content;
    this.sentenceSegments = null;
  }

  private chapterSentences(): SpeechSegment[] {
    if (this.sentenceSegments === null) this.sentenceSegments = SpeechTextSegmenter.split(this.chapterContent);
    return this.sentenceSegments;
  }
  currentRawOffset(): number { return this.textDocument?.toRaw(this.state.charOffset) ?? this.state.charOffset; }

  hasSavedPosition(book: Book): boolean { return this.savedPosition(book) !== null; }

  private recordSession(): void {
    const book = this.book;
    if (book === null || !this.state.playing || this.state.loading || this.playbackPaused ||
      this.audibleRequestId.length === 0 || this.audibleRequestId !== this.requestId) return;
    const chapter = book.chapters[this.state.chapterIndex];
    if (chapter === undefined) return;
    ReadingSessionService.end('reading');
    ReadingSessionService.checkpoint('tts', SessionLocation.audio(book, chapter,
      this.currentRawOffset(), this.textDocument?.rawLength ?? this.state.contentLength), true);
  }

  private savePosition(force: boolean, updateSession: boolean = true): void {
    const book = this.book;
    const store = this.store;
    if (book !== null && !this.state.playing && !this.state.loading && LibrarySyncActivity.remoteText.has(book.id)) return;
    if (store === null || book === null || (!force && Date.now() - this.lastSaveAt < 5000)) return;
    const chapter = book.chapters[this.state.chapterIndex];
    if (chapter === undefined) return;
    if (updateSession) this.recordSession();
    const value = new SpeechPosition();
    value.sourceUrl = book.sourceUrl;
    value.bookUrl = book.bookUrl;
    value.chapterUrl = chapter.originSourceValue || chapter.source.value;
    value.chapterIndex = this.state.chapterIndex;
    value.charOffset = this.currentRawOffset();
    try {
      store.putSync(`position_${book.id}`, JSON.stringify(value));
      this.lastSaveAt = Date.now();
      this.flush();
    } catch (_error) { this.state.error = this.message($r('app.string.tts_save_error')); }
  }

  private saveSettings(): void {
    if (this.store === null) return;
    try {
    this.store.putSync('loudnessGain', this.state.loudnessGain);
    this.store.putSync('speed', this.state.speed);
    this.store.putSync('person', this.state.person);
    this.store.putSync('language', this.state.language);
    this.store.putSync('follow', this.state.follow);
    this.store.putSync('customTtsId', this.state.customTtsId);
    this.flush();
    } catch (_error) { this.state.error = this.message($r('app.string.tts_save_error')); }
  }

  private flush(): void {
    const store = this.store;
    if (store === null) return;
    this.flushChain = this.flushChain.then((): Promise<void> => store.flush()).catch((error: Error): void => {
      this.state.error = this.message($r('app.string.tts_save_error'));
      this.report(error);
    });
  }

  private installSessionCallbacks(): void {
    const callbacks: AVSessionCallbacks = {
      onPlay: (): void => { this.resume(); }, onPause: (): void => this.pause(false, true, 'media-session'),
      onPlayNext: (): void => { this.moveChapter(1); },
      onPlayPrevious: (): void => { this.moveChapter(-1); },
      onFastForward: (_ms: number): void => this.skipSentence(1),
      onRewind: (_ms: number): void => this.skipSentence(-1),
      // TTS 没有精确时长，不把字符数伪装成毫秒或支持虚假的时间拖动。
      onSeek: (_ms: number): void => {}, onSetSpeed: (speed: number): void => this.setSpeed(speed),
      onSetLoopMode: (): void => {}, onCollection: (): void => { this.toggleFavorite(); },
      onCastConnected: (): void => this.pause(false, true, 'cast-connected')
    };
    AVSessionService.getInstance().setSpeechCallbacks(callbacks);
  }

  skipSentence(delta: number): void {
    if (this.segments.length === 0) return;
    const sentences = this.chapterSentences();
    if (sentences.length === 0) return;
    const current = SpeechTextSegmenter.indexAt(sentences, this.state.playbackOffset);
    const target = Math.max(0, Math.min(sentences.length - 1, current + delta));
    this.pause(false, false, 'skip-sentence', true);
    this.state.charOffset = sentences[target].start;
    this.state.playbackOffset = this.state.charOffset;
    this.rebuildSpeechSegments();
    if (this.book) LibrarySyncActivity.remoteText.delete(this.book.id);
    this.resume(false);
  }

  /** 按本章正文百分比定位到对应语音片段，保持原来的播放/暂停状态。 */
  seekProgress(percent: number): void {
    if (!Number.isFinite(percent) || !this.state.active ||
      this.book === null || this.segments.length === 0 || this.state.contentLength <= 0) return;
    const playing = this.state.playing || this.state.loading;
    const offset = Math.floor(Math.max(0, Math.min(100, percent)) * this.state.contentLength / 100);
    const sentences = this.chapterSentences();
    if (sentences.length === 0) return;
    const index = Math.min(sentences.length - 1, SpeechTextSegmenter.indexAt(sentences, offset));
    const target = sentences[index].start;
    const current = this.segments[this.segmentIndex];
    if (!this.state.loading && this.state.playing && current && target >= current.start && target < current.end &&
      this.httpOutput.seekRatio((target - current.start) / Math.max(1, current.end - current.start))) {
      // 提供方无逐字时间戳，以当前片段的正文比例定位音频，不重新合成。
      this.state.charOffset = target;
      this.state.playbackOffset = target;
      this.highlightParagraph();
      this.savePosition(true);
      this.notify();
      hilog.info(0x0000, 'SpeechFlow', 'seek reused playing audio offset=%{public}d', target);
      return;
    }
    // 暂时摘下尚未播放的任务，停止旧播放器后按范围及文本重新匹配。
    const savedTasks = new Map<number, HttpTtsPlayer>();
    const savedVoices = new Map<number, string>();
    const previousSegments = this.segments;
    this.httpTasks.forEach((task: HttpTtsPlayer, part: number): void => {
      if (task !== this.httpPlayer && !task.consumed) {
        savedTasks.set(part, task); savedVoices.set(part, this.httpTaskVoices.get(part) ?? ''); this.httpTasks.delete(part);
      }
    });
    this.pause(false, false, 'seek-progress', playing);
    if (this.book) LibrarySyncActivity.remoteText.delete(this.book.id);
    this.state.charOffset = target;
    this.state.playbackOffset = this.state.charOffset;
    this.rebuildSpeechSegments();
    savedTasks.forEach((task: HttpTtsPlayer, part: number): void => {
      const old = previousSegments[part];
      const match = this.segments.findIndex((item: SpeechSegment): boolean => old !== undefined &&
        item.start === old.start && item.end === old.end && item.text === old.text &&
        this.segmentVoiceId(item) === savedVoices.get(part));
      if (playing && match >= this.segmentIndex) {
        this.httpTasks.set(match, task);
        this.httpTaskVoices.set(match, savedVoices.get(part) ?? '');
      } else task.cancel();
    });
    const prefetchEnd = this.httpPrefetchEnd(false, true, this.usesDurationPrefetch(this.currentSpeechProvider()));
    this.httpTasks.forEach((task: HttpTtsPlayer, part: number): void => {
      if (part >= prefetchEnd) {
        task.cancel(); this.httpTasks.delete(part); this.httpTaskVoices.delete(part);
      }
    });
    const segment = this.segments[this.segmentIndex];
    if (!segment) return;
    this.state.sentence = segment.text;
    this.highlightParagraph();
    this.savePosition(true);
    this.notify();
    if (playing) this.resume(false);
  }

  private async toggleFavorite(): Promise<void> {
    const book = this.book;
    if (book === null) return;
    try {
      const favorite = await PreferenceService.toggleFavorite(book.id);
      if (favorite) await DataService.upsertCachedBook(book);
      this.syncSession();
    } catch (error) { this.report(error instanceof Error ? error : new Error(String(error))); }
  }

  private publishMetadata(): void {
    if (this.book === null) return;
    this.syncDesktopLyric();
    AVSessionService.getInstance().updateMetadata(this.book, this.book.chapters[this.state.chapterIndex], true);
  }

  private async syncSession(): Promise<void> {
    if (!PlaybackCoordinator.speechActive || this.book === null) return;
    const ticket = this.generation;
    const favorite = await PreferenceService.isFavorite(this.book.id).catch((): boolean => false);
    if (!this.valid(ticket)) return;
    await AVSessionService.getInstance().updatePlaybackState(this.state.playing || this.state.loading,
      0, this.state.speed, 0, favorite, true, this.state.loading);
  }

  private acquireFocus(ticket: number): Promise<void> {
    const task = this.focusChain.catch((): void => {}).then(async (): Promise<void> => {
      if (!this.valid(ticket)) return;
      if (this.routing === null) {
        this.routing = audio.getAudioManager().getRoutingManager();
        this.routing.on('deviceChange', audio.DeviceFlag.OUTPUT_DEVICES_FLAG, this.onDeviceChange);
      }
      await AudioFocusService.getInstance().acquire('speech', (): void => {
        if (this.state.playing || this.state.loading) this.pause(true, true, 'audio-focus');
      }, async (): Promise<void> => {
        if (!this.focusPaused || !PlaybackCoordinator.speechActive) return;
        await this.resumePlayback(false, true);
      });
    });
    this.focusChain = task;
    return task;
  }

  private releaseFocus(): void {
    const release = AudioFocusService.getInstance().release('speech');
    if (this.routing !== null) {
      this.routing.off('deviceChange', this.onDeviceChange);
      this.routing = null;
    }
    this.focusChain = this.focusChain.catch((): void => {}).then((): Promise<void> => release);
  }
}
