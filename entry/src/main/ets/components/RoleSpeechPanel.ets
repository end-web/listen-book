import { InfinityLoadingIndicator } from './InfinityLoadingIndicator';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { sendableContextManager } from '@kit.AbilityKit';
import { emitter } from '@kit.BasicServicesKit';
import { CustomTtsConfig } from '../model/CustomTtsConfig';
import { RoleAiState, RoleSpeaker, RoleSpeechBook, RoleSpeechSample, RoleSpeechState, RoleVoiceRequest } from '../model/RoleSpeech';
import { JianjianAiService } from '../service/JianjianAiService';
import { TextToSpeechState } from '../model/TextToSpeechState';
import { RoleAiService } from '../service/text/RoleAiService';
import { RoleVoiceMetadata } from '../service/text/RoleVoiceMetadata';
import { ROLE_SPEECH_UPDATED, RoleSpeechService } from '../service/text/RoleSpeechService';
import { TextToSpeechService } from '../service/text/TextToSpeechService';
import { VoicePreviewService, VoicePreviewState } from '../service/text/VoicePreviewService';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { ReaderTtsDataSource } from './ReaderTtsTabs';
import { ListDataSource } from '../utils/ListDataSource';

export class RoleSpeechPanelController {
  private handler: (() => boolean) | null = null;

  setBackHandler(handler: (() => boolean) | null): void { this.handler = handler; }
  back(): boolean { return this.handler ? this.handler() : false; }
}

class RoleSpeakerDataSource implements IDataSource {
  private items: RoleSpeaker[] = [];
  private listeners: DataChangeListener[] = [];
  update(items: RoleSpeaker[]): void {
    this.items = items.slice();
    this.listeners.forEach((listener: DataChangeListener): void => listener.onDataReloaded());
  }
  totalCount(): number { return this.items.length; }
  getData(index: number): RoleSpeaker { return this.items[index]; }
  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) this.listeners.push(listener);
  }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners = this.listeners.filter((item: DataChangeListener): boolean => item !== listener);
  }
}

/** 阅读器与设置页共用 AI 角色配音交互。 */
@ComponentV2
export struct RoleSpeechPanel {
  @Param controller: RoleSpeechPanelController = new RoleSpeechPanelController();
  @Param bookId: string = '';
  @Param bookTitle: string = '';
  @Param showBooks: boolean = false;
  @Param showSettings: boolean = true;
  @Param embedded: boolean = false;
  @Param active: boolean = true;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Event onConfigureAi: () => void = () => {};
  @Event onClose: () => void = () => {};
  @Event onOpenBook: (book: RoleSpeechBook) => void = () => {};
  @Local ai: RoleAiState = RoleAiService.instance.state;
  @Local liveRoles: RoleSpeechState = RoleSpeechService.getInstance().state;
  @Local savedRoles: RoleSpeechState = new RoleSpeechState();
  @Local speech: TextToSpeechState = TextToSpeechService.getInstance().state;
  @Local targetId: string = '';
  @Local targetTitle: string = '';
  @Local ready: boolean = false;
  @Local failed: boolean = false;
  @Local saving: boolean = false;
  @Local editing: boolean = false;
  @Local selectedRole: string = '';
  @Local selectedName: ResourceStr = '';
  @Local selectedVoice: string = '';
  @Local selectedProfile: string = '';
  @Local selectedGender: string = 'pending';
  @Local selectedGenderSource: string = 'ai';
  @Local selectedAge: string = 'pending';
  @Local selectedAgeSource: string = 'ai';
  @Local selectedSource: string = 'manual';
  @Local matchingVoice: boolean = false;
  @Local voiceQuery: string = '';
  @Local sampleText: string = '';
  @Local savedBooks: RoleSpeechBook[] = [];
  private service: TextToSpeechService = TextToSpeechService.getInstance();
  private storedRoles: RoleSpeechService = new RoleSpeechService();
  private preview: VoicePreviewService = new VoicePreviewService();
  @Local previewState: VoicePreviewState = this.preview.state;
  private speakers: RoleSpeakerDataSource = new RoleSpeakerDataSource();
  private voices: ReaderTtsDataSource = new ReaderTtsDataSource();
  private books: ListDataSource<RoleSpeechBook> = new ListDataSource<RoleSpeechBook>();
  private alive: boolean = false;
  private matchingClient: JianjianAiService | null = null;
  private readonly backgroundHandler = (): void => { this.preview.stop(); this.cancelVoiceMatch(); };
  private readonly rolesUpdatedHandler = (event: emitter.GenericEventData<string>): void => {
    if (this.alive && !this.saving && (this.showBooks || event.data === this.targetId)) this.load();
  };

  aboutToAppear(): void {
    this.alive = true;
    this.controller.setBackHandler((): boolean => this.closeEditor());
    emitter.on('app.reader.background', this.backgroundHandler);
    emitter.on<string>(ROLE_SPEECH_UPDATED, this.rolesUpdatedHandler);
    this.load();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.controller.setBackHandler(null);
    this.cancelVoiceMatch();
    emitter.off('app.reader.background', this.backgroundHandler);
    emitter.off<string>(ROLE_SPEECH_UPDATED, this.rolesUpdatedHandler);
    this.finishPreview();
  }

  @Monitor('active')
  activeChanged(): void {
    if (!this.active) { this.cancelVoiceMatch(); this.finishPreview(); }
    else if (this.alive && this.ready) this.load();
  }

  private cancelVoiceMatch(): void {
    this.matchingClient?.cancel(); this.matchingClient = null; this.matchingVoice = false;
  }

  private closeEditor(): boolean {
    if (!this.editing) return false;
    if (this.saving) return true;
    this.cancelVoiceMatch();
    this.finishPreview();
    this.editing = false;
    return true;
  }

  private async finishPreview(): Promise<void> {
    try { await this.preview.stopAndResume(); } catch (_error) { /* 原会话错误由播放器展示。 */ }
  }

  private roles(): RoleSpeechState {
    return this.targetId && this.liveRoles.bookId === this.targetId ? this.liveRoles : this.savedRoles;
  }

  private roleSpeaker(id: string): RoleSpeaker | undefined {
    return this.roles().speakers.find((speaker: RoleSpeaker): boolean => speaker.id === id);
  }

  private roleName(id: string): ResourceStr {
    if (id === '@narrator') return $r('app.string.role_narrator');
    if (id === '@dialogue') return $r('app.string.role_unknown');
    return this.roleSpeaker(id)?.name ?? id;
  }

  private roleVoice(id: string): string {
    if (id === '@narrator') return this.roles().narratorVoiceId;
    if (id === '@dialogue') return this.roles().dialogueVoiceId;
    return this.roleSpeaker(id)?.voiceId ?? '';
  }

  private primary(): ResourceStr { return this.embedded ? $r('sys.color.font_primary') : AppTheme.TextPrimary; }
  private secondary(): ResourceStr { return this.embedded ? $r('sys.color.font_secondary') : AppTheme.TextSecondary; }
  private surface(): ResourceStr {
    return this.embedded ? $r('sys.color.comp_background_tertiary') : SecondaryPageTheme.surface();
  }

  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    this.failed = false;
    try {
      await this.service.initialize(sendableContextManager.convertToUIAbilityContext(
        sendableContextManager.convertFromContext(context)));
      await RoleAiService.instance.initialize(context);
      const book = this.service.currentBook();
      this.targetId = this.showBooks ? '' : this.bookId || book?.id || '';
      this.targetTitle = this.showBooks ? '' : this.bookTitle || book?.title || '';
      if (this.showBooks) {
        this.savedBooks = await RoleSpeechService.listBooks(context);
        this.books.setItems(this.savedBooks);
      }
      if (this.targetId) {
        const stored = this.liveRoles.bookId === this.targetId ? RoleSpeechService.getInstance() : new RoleSpeechService();
        await stored.selectBook(context, this.targetId, this.targetTitle);
        if (!this.alive) return;
        this.storedRoles = stored; this.savedRoles = stored.state;
      }
      if (!this.alive) return;
      this.refreshSpeakers(); this.refreshVoices(); this.ready = true;
      if (this.targetId && this.active && !this.editing && !this.saving) await this.refreshInvalidVoices();
    } catch (_error) { if (this.alive) this.failed = true; }
  }

  private async refreshInvalidVoices(): Promise<void> {
    const roles = this.storedRoles;
    roles.setVoices(this.service.roleVoiceCandidates(), this.speech.customTtsId);
    if (!roles.hasInvalidVoices()) return;
    this.saving = true;
    const client = new JianjianAiService();
    this.matchingClient = client;
    const current = this.speech.bookId === this.targetId && this.liveRoles.bookId === this.targetId;
    const ticket = current ? this.service.pauseForPreview() : -1;
    try {
      await roles.refreshInvalidVoices(client, (): boolean => this.alive && this.active && this.matchingClient === client);
      this.service.roleVoiceChanged(roles.state.bookId);
    } finally {
      if (this.matchingClient === client) this.matchingClient = null;
      if (current && this.service.canResumePreview(ticket)) {
        try { await this.service.refreshRoleSpeech(true); }
        catch (_error) { this.toast($r('app.string.role_save_error')); }
      }
      this.saving = false;
    }
  }

  @Monitor('liveRoles.speakers', 'liveRoles.bookId', 'savedRoles.speakers', 'targetId')
  refreshSpeakers(): void { this.speakers.update(this.roles().speakers); }

  @Monitor('voiceQuery', 'speech.customTtsConfigs')
  refreshVoices(): void {
    const query = this.voiceQuery.trim().toLowerCase();
    this.voices.update(this.speech.customTtsConfigs.filter((item: CustomTtsConfig): boolean =>
      item.enabled && (!query || item.name.toLowerCase().includes(query))), false);
  }

  private toast(message: ResourceStr): void { if (this.alive) this.getUIContext().getPromptAction().showToast({ message }); }

  private showDescription(): void {
    this.getUIContext().showAlertDialog({ title: $r('app.string.role_speech_description_title'),
      message: $r('app.string.role_speech_description'),
      confirm: { value: $r('app.string.common_ok'), action: (): void => {} } });
  }

  private async deleteBook(book: RoleSpeechBook): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving) return;
    this.saving = true;
    const current = this.liveRoles.bookId === book.bookId;
    const ticket = current ? this.service.pauseForPreview() : -1;
    try {
      let roles = RoleSpeechService.getInstance();
      if (!current) {
        roles = new RoleSpeechService();
        await roles.selectBook(context, book.bookId, book.bookTitle);
      }
      await roles.deleteBook();
      this.service.roleVoiceChanged(book.bookId);
      this.savedBooks = this.savedBooks.filter((item: RoleSpeechBook): boolean => item.bookId !== book.bookId);
      this.books.setItems(this.savedBooks);
    } catch (_error) { this.toast($r('app.string.role_saved_book_delete_failed')); }
    finally {
      if (current) {
        try { await this.service.refreshRoleSpeech(this.service.canResumePreview(ticket)); }
        catch (_error) { this.toast($r('app.string.role_save_error')); }
      }
      this.saving = false;
    }
  }
  private voiceName(id: string): ResourceStr {
    if (!id) return $r('app.string.role_follow_voice');
    return this.speech.customTtsConfigs.find((item: CustomTtsConfig): boolean => item.id === id && item.enabled)?.name ??
      $r('app.string.role_voice_unavailable');
  }

  private genderLabel(gender: string): Resource {
    return RoleVoiceMetadata.genderLabel(gender);
  }

  private genderOptions(): SelectOption[] {
    return RoleVoiceMetadata.genderOptions();
  }

  private chooseVoice(id: string, name: ResourceStr, voice: string): void {
    if (this.saving) return;
    this.finishPreview();
    this.selectedRole = id; this.selectedName = name; this.selectedVoice = voice; this.voiceQuery = '';
    const speaker = this.roles().speakers.find((item: RoleSpeaker): boolean => item.id === id);
    this.selectedProfile = speaker?.profile ?? ''; this.selectedSource = speaker?.voiceSource ?? 'manual';
    this.selectedGender = RoleAiService.gender(speaker?.gender);
    this.selectedGenderSource = speaker?.genderSource ?? 'ai';
    this.selectedAge = RoleVoiceMetadata.age(speaker?.age);
    this.selectedAgeSource = speaker?.ageSource ?? 'ai';
    this.sampleText = this.liveRoles.bookId === this.targetId ? RoleSpeechService.getInstance().sample(id) : '';
    if (!this.sampleText) {
      this.sampleText = this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.tts_preview_sample').id) ?? '';
    }
    this.refreshVoices(); this.editing = true;
  }

  private async rematchVoice(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    const speaker = this.roles().speakers.find((item: RoleSpeaker): boolean => item.id === this.selectedRole);
    if (!context || !speaker || this.saving || this.matchingVoice) return;
    const request = new RoleVoiceRequest();
    request.speaker.id = speaker.id; request.speaker.name = speaker.name;
    request.speaker.voiceId = this.selectedVoice; request.speaker.profile = this.selectedProfile;
    request.speaker.voiceSource = this.selectedSource;
    request.speaker.gender = this.selectedGender; request.speaker.genderSource = this.selectedGenderSource;
    request.speaker.age = this.selectedAge; request.speaker.ageSource = this.selectedAgeSource;
    request.known = this.roles().speakers;
    request.voices = RoleAiService.voiceOptions(this.service.roleVoiceCandidates(), this.speech.customTtsId);
    request.context = this.liveRoles.bookId === this.targetId ? RoleSpeechService.getInstance().voiceContext(speaker.id) : '';
    if (request.voices.length === 0) { this.toast($r('app.string.role_voice_empty')); return; }
    if (!request.context && !request.speaker.profile) { this.toast($r('app.string.role_ai_context_hint')); return; }
    const client = new JianjianAiService();
    this.matchingClient = client; this.matchingVoice = true;
    try {
      await this.finishPreview();
      await RoleAiService.instance.initialize(context);
      if (this.matchingClient !== client) return;
      const match = await RoleAiService.instance.reassign(request, client);
      if (this.matchingClient !== client) return;
      this.selectedProfile = match.profile;
      if (this.selectedGenderSource !== 'manual' && match.gender !== 'pending') this.selectedGender = match.gender;
      if (this.selectedAgeSource !== 'manual' && match.age !== 'pending') this.selectedAge = match.age;
      if (match.voiceId) {
        this.selectedVoice = match.voiceId; this.selectedSource = 'ai'; this.voiceQuery = '';
        this.refreshVoices(); this.toast($r('app.string.role_ai_match_ready'));
      } else {
        this.toast($r('app.string.role_ai_match_empty'));
      }
    } catch (error) {
      if (this.matchingClient === client) {
        this.toast(JianjianAiService.errorText(error instanceof Error ? error : new Error(String(error))));
      }
    } finally {
      if (this.matchingClient === client) { this.matchingClient = null; this.matchingVoice = false; }
    }
  }

  private async saveVoice(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving || this.matchingVoice || !this.targetId) return;
    if (this.selectedVoice && !this.speech.customTtsConfigs.some((item: CustomTtsConfig): boolean =>
      item.id === this.selectedVoice && item.enabled)) { this.toast($r('app.string.role_voice_unavailable')); return; }
    this.saving = true;
    try {
      await this.finishPreview();
      let roles = RoleSpeechService.getInstance();
      if (roles.state.bookId !== this.targetId) {
        roles = new RoleSpeechService();
        await roles.selectBook(context, this.targetId, this.targetTitle);
      }
      await roles.setVoice(this.selectedRole, this.selectedVoice, this.selectedSource, this.selectedProfile,
        this.selectedGender, this.selectedGenderSource, this.selectedAge, this.selectedAgeSource);
      this.savedRoles = roles.state;
      this.service.roleVoiceChanged(this.targetId);
      if (this.alive) { this.editing = false; this.refreshSpeakers(); this.toast($r('app.string.role_voice_saved')); }
    } catch (_error) { this.toast($r('app.string.role_save_error')); }
    finally { this.saving = false; }
  }

  private async change(action: () => Promise<void>): Promise<void> {
    if (this.saving) return;
    this.saving = true;
    await this.finishPreview();
    const bookId = this.speech.bookId;
    const ticket = this.service.pauseForPreview();
    try { await action(); }
    catch (error) { this.toast(JianjianAiService.errorText(error instanceof Error ? error : new Error(String(error)))); }
    finally {
      if (this.speech.bookId === bookId && !this.speech.playing && !this.speech.loading) {
        try { await this.service.refreshRoleSpeech(this.service.canResumePreview(ticket)); }
        catch (_error) { this.toast($r('app.string.role_save_error')); }
      }
      this.saving = false;
    }
  }

  private canRetryChapter(): boolean {
    return this.ai.configured && this.ai.enabled && this.targetId.length > 0;
  }

  private async retryChapter(): Promise<void> {
    if (this.saving || !this.canRetryChapter()) return;
    this.saving = true;
    const ticket = this.service.pauseForPreview();
    try {
      await this.finishPreview();
      const offset = await this.service.prepareRoleBook(this.targetId, this.storedRoles);
      await this.storedRoles.retryChapter();
      await this.storedRoles.prefetch(offset);
      this.service.roleVoiceChanged(this.targetId);
    } catch (error) {
      this.toast(JianjianAiService.errorText(error instanceof Error ? error : new Error(String(error))));
    } finally {
      this.saving = false;
      try { await this.service.resumeAfterPreview(ticket); }
      catch (_error) { this.toast($r('app.string.role_save_error')); }
    }
  }

  private async audition(): Promise<void> {
    if (this.previewState.active) { await this.finishPreview(); return; }
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving || this.matchingVoice || !this.active) return;
    try {
      let samples: RoleSpeechSample[] = [new RoleSpeechSample(this.sampleText, this.selectedVoice)];
      if (!this.editing) {
        this.saving = true;
        const offset = await this.service.prepareRoleBook(this.targetId, this.storedRoles);
        samples = this.storedRoles.preview(offset);
        this.saving = false;
      }
      if (samples.length === 0) { this.toast($r('app.string.role_preview_empty')); return; }
      const voices = this.service.roleVoiceCandidates();
      for (const sample of samples) {
        if (sample.voiceId && !voices.some((voice: CustomTtsConfig): boolean => voice.id === sample.voiceId)) sample.voiceId = '';
      }
      await this.preview.playSequence(context, this.speech, samples, true);
    }
    catch (_error) { this.toast($r('app.string.tts_preview_error')); }
    finally { this.saving = false; }
    if (this.previewState.error) this.toast($r('app.string.tts_preview_error'));
  }

  @Builder
  roleRow(id: string) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: AppSpace.Sm }) {
        Column({ space: AppSpace.Xxs }) {
          Row({ space: AppSpace.Xs }) {
            Text(this.roleName(id)).fontSize(AppFont.BodyL).fontColor(this.primary()).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
            if (id !== '@narrator' && id !== '@dialogue') {
              Text(this.genderLabel(this.roleSpeaker(id)?.gender ?? 'pending'))
                .fontSize(AppFont.Caption).fontColor(this.secondary()).flexShrink(0)
                .padding({ left: AppSpace.Xs, right: AppSpace.Xs, top: 2, bottom: 2 })
                .backgroundColor(this.embedded ? $r('sys.color.comp_background_secondary') :
                  SecondaryPageTheme.surface(AppTheme.Background))
                .borderRadius(AppRadius.Sm)
              Text(RoleVoiceMetadata.ageLabel(RoleVoiceMetadata.age(this.roleSpeaker(id)?.age)))
                .fontSize(AppFont.Caption).fontColor(this.secondary()).flexShrink(0)
            }
          }.width('100%')
          Text(this.voiceName(this.roleVoice(id))).fontSize(AppFont.Caption).fontColor(this.secondary())
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([this.secondary()])
      }.width('100%')
    }.width('100%').padding({ left: AppSpace.Sm, right: AppSpace.Sm, top: AppSpace.Sm, bottom: AppSpace.Sm })
      .constraintSize({ minHeight: 56 }).borderRadius(AppRadius.Lg)
      .backgroundColor(this.surface()).enabled(!this.saving)
      .onClick((): void => this.chooseVoice(id, this.roleName(id), this.roleVoice(id))).id(`role-voice-${id}`)
  }

  @Builder
  voiceChoice(id: string, label: ResourceStr) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: AppSpace.Sm }) {
        Text(label).layoutWeight(1).fontSize(AppFont.BodyL).fontColor(this.primary())
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([AppColor.Brand])
          .opacity(id === this.selectedVoice ? 1 : 0)
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: 48 })
      .padding({ left: AppSpace.Sm, right: AppSpace.Sm, top: AppSpace.Xs, bottom: AppSpace.Xs }).borderRadius(AppRadius.Lg)
      .backgroundColor(this.surface()).accessibilitySelected(id === this.selectedVoice).enabled(!this.saving && !this.matchingVoice)
      .onClick((): void => { this.finishPreview(); this.selectedVoice = id; this.selectedSource = 'manual'; })
      .id(`role-choice-${id || 'default'}`)
  }

  @Builder
  previewButton() {
    Button(this.previewState.loading ? $r('app.string.role_preview_loading') :
      this.previewState.active ? $r('app.string.tts_preview_stop') :
        this.editing ? $r('app.string.tts_preview') : $r('app.string.role_preview_passage'))
      .fontSize(AppFont.Body).fontColor(AppColor.Brand)
      .backgroundColor(this.editing ? this.surface() : AppColor.BrandSoft)
      .padding({ left: AppSpace.Md, right: AppSpace.Md }).borderRadius(AppRadius.Md)
      .layoutWeight(this.editing ? 0 : 1)
      .flexShrink(0)
      .height(this.editing ? 44 : 36)
      .enabled(!this.saving && !this.matchingVoice && (this.editing || this.targetId.length > 0))
      .onClick((): void => { this.audition(); }).id('role-preview')
  }

  @Builder
  roleList() {
    List({ space: AppSpace.Xs }) {
      if (this.showSettings) {
        ListItem() {
          Column({ space: AppSpace.Xxs }) {
            Row({ space: AppSpace.Sm }) {
              Row({ space: AppSpace.Xxs }) {
                Text($r('app.string.role_speech_enable')).fontSize(AppFont.BodyL).fontColor(this.primary()).flexShrink(1)
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.exclamationmark_circle')).fontSize(18).fontColor([this.secondary()])
                }.width(28).height(32).flexShrink(0).backgroundColor(Color.Transparent)
                  .accessibilityText($r('app.string.role_speech_description_title'))
                  .onClick((): void => this.showDescription()).id('role-speech-info')
              }.layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.ai.enabled }).selectedColor(AppColor.Brand)
                .enabled(this.ai.configured && !this.saving).accessibilityText($r('app.string.role_speech_enable'))
                .onChange((enabled: boolean): void => {
                  if (enabled !== this.ai.enabled) this.change((): Promise<void> => RoleAiService.instance.setEnabled(enabled));
                }).id('role-speech-toggle')
            }.width('100%')
            Button(this.ai.configured ? $r('app.string.role_ai_model', this.ai.model) : $r('app.string.role_ai_configure'))
              .fontSize(AppFont.Caption).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
              .padding(0).height(24)
              .onClick((): void => this.onConfigureAi())
          }.width('100%').alignItems(HorizontalAlign.Start)
            .padding({ left: 12, right: 12, top: AppSpace.Xs, bottom: AppSpace.Xs })
            .borderRadius(AppRadius.Lg).backgroundColor(this.surface())
        }
      }
      if (this.showBooks) {
        ListItem() {
          Text($r('app.string.role_saved_books')).fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium)
            .fontColor(this.primary()).padding({ top: AppSpace.Sm, bottom: AppSpace.Xs, left: AppSpace.Xxs })
        }
        LazyForEach(this.books, (book: RoleSpeechBook): void => {
          ListItem() {
            Row({ space: AppSpace.Xs }) {
              Button({ type: ButtonType.Normal }) {
                Column({ space: AppSpace.Xxs }) {
                  Text(book.bookTitle).fontSize(AppFont.BodyL).fontColor(this.primary())
                    .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text($r('app.string.role_saved_book_count', book.speakerCount)).fontSize(AppFont.Caption)
                    .fontColor(this.secondary())
                }.width('100%').alignItems(HorizontalAlign.Start)
              }.layoutWeight(1).padding(0).constraintSize({ minHeight: 44 })
                .backgroundColor(Color.Transparent).enabled(!this.saving)
                .onClick((): void => this.onOpenBook(book)).id(`role-book-${book.bookId}`)
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.trash')).fontSize(20).fontColor([$r('sys.color.ohos_id_color_warning')])
              }.width(40).height(40).padding(0).backgroundColor(Color.Transparent).enabled(!this.saving)
                .accessibilityText($r('app.string.common_delete'))
                .onClick((): void => { this.deleteBook(book); }).id(`role-book-delete-${book.bookId}`)
            }.width('100%').padding({ left: 12, right: AppSpace.Xs, top: AppSpace.Xs, bottom: AppSpace.Xs })
              .constraintSize({ minHeight: 56 }).borderRadius(AppRadius.Lg).backgroundColor(this.surface())
          }
        }, (book: RoleSpeechBook): string => book.bookId)
        if (this.savedBooks.length === 0) {
          ListItem() {
            Text($r('app.string.role_saved_books_empty')).fontSize(AppFont.Body).fontColor(this.secondary())
              .padding(AppSpace.Md)
          }
        }
      } else if (this.targetId) {
        ListItem() {
          Column({ space: AppSpace.Sm }) {
            Row({ space: AppSpace.Sm }) {
              Text(this.targetTitle).fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium).fontColor(this.primary())
                .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }.width('100%')
            Row({ space: AppSpace.Sm }) {
              Button($r('app.string.role_retry_chapter')).fontSize(AppFont.Body)
                .fontColor(AppColor.Brand).backgroundColor(AppColor.BrandSoft).borderRadius(AppRadius.Md)
                .padding({ left: AppSpace.Md, right: AppSpace.Md }).layoutWeight(1)
                .height(36).enabled(!this.saving && this.canRetryChapter())
                .onClick((): void => { this.retryChapter(); }).id('role-retry-chapter')
              this.previewButton()
            }.width('100%')
            if (this.roles().analysing || this.saving) {
              Row({ space: AppSpace.Xs }) {
                InfinityLoadingIndicator({ indicatorSize: 20 })
                Text($r('app.string.role_analysing')).fontSize(AppFont.Caption).fontColor(this.secondary())
              }
            }
            if (this.roles().error) {
              Text(this.roles().error).fontSize(AppFont.Caption).fontColor(this.secondary())
            }
          }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: AppSpace.Xs, bottom: AppSpace.Xs, left: AppSpace.Xxs })
        }
        ListItem() { this.roleRow('@narrator') }
        ListItem() { this.roleRow('@dialogue') }
        LazyForEach(this.speakers, (speaker: RoleSpeaker): void => {
          ListItem() { this.roleRow(speaker.id) }
        }, (speaker: RoleSpeaker): string => speaker.id)
      } else {
        ListItem() { Text($r('app.string.role_book_empty')).fontSize(AppFont.Body).fontColor(this.secondary()).padding(AppSpace.Md) }
      }
    }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
      // 安全区留白随列表滚动，保持视口延伸到底部。
      .contentStartOffset(this.embedded ? 0 : this.topInset + AppSpace.Xs)
      .contentEndOffset(this.bottomInset + AppSpace.Sm)
  }

  @Builder
  voiceEditor() {
    Text($r('app.string.role_voice_confirm_hint')).fontSize(AppFont.Caption).fontColor(this.secondary()).width('100%')
    if (this.selectedRole !== '@narrator' && this.selectedRole !== '@dialogue') {
      Column({ space: AppSpace.Xs }) {
        Row({ space: AppSpace.Xxs }) {
          Text($r('app.string.role_gender_title')).fontSize(AppFont.Body).fontColor(this.primary()).layoutWeight(1)
          Select(this.genderOptions()).selected(this.selectedGender === 'male' ? 1 : this.selectedGender === 'female' ? 2 : 0)
            .value(this.genderLabel(this.selectedGender)).fontColor(this.primary()).controlSize(ControlSize.SMALL)
            .enabled(!this.saving && !this.matchingVoice)
            .onSelect((index: number): void => {
              this.selectedGender = index === 1 ? 'male' : index === 2 ? 'female' : 'pending';
              this.selectedGenderSource = 'manual';
            }).id('role-gender-select')
        }.width('100%')
        Row({ space: AppSpace.Xxs }) {
          Text($r('app.string.role_age_title')).fontSize(AppFont.Body).fontColor(this.primary()).layoutWeight(1)
          Select(RoleVoiceMetadata.ageOptions()).selected(RoleVoiceMetadata.ages.indexOf(this.selectedAge) + 1)
            .value(RoleVoiceMetadata.ageLabel(this.selectedAge)).fontColor(this.primary()).controlSize(ControlSize.SMALL)
            .enabled(!this.saving && !this.matchingVoice)
            .onSelect((index: number): void => {
              this.selectedAge = index > 0 ? RoleVoiceMetadata.ages[index - 1] : 'pending';
              this.selectedAgeSource = 'manual';
            }).id('role-age-select')
        }.width('100%')
      }.width('100%')
      Button(this.matchingVoice ? $r('app.string.role_ai_matching') : $r('app.string.role_ai_rematch'))
        .fontSize(AppFont.Body).fontColor(AppColor.Brand).backgroundColor(this.surface()).width('100%')
        .height(36).enabled(this.ai.configured && !this.saving && !this.matchingVoice)
        .onClick((): void => { this.rematchVoice(); }).id('role-ai-rematch')
      if (this.selectedProfile) {
        Text(this.selectedProfile).fontSize(AppFont.Caption).fontColor(this.secondary()).width('100%')
          .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    Row({ space: AppSpace.Xs }) {
      Text($r('app.string.role_selected_voice')).fontSize(AppFont.Caption).fontColor(this.secondary())
      Text(this.voiceName(this.selectedVoice)).fontSize(AppFont.Caption).fontColor(AppColor.Brand).layoutWeight(1)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width('100%')
    TextInput({ text: this.voiceQuery, placeholder: $r('app.string.role_voice_search') })
      .fontSize(AppFont.BodyL).height(40).fontColor(this.primary()).backgroundColor(this.surface())
      .onChange((value: string): void => { this.voiceQuery = value; })
    Stack({ alignContent: Alignment.Bottom }) {
      List({ space: AppSpace.Xs }) {
        ListItem() { this.voiceChoice('', $r('app.string.role_follow_voice')) }
        LazyForEach(this.voices, (config: CustomTtsConfig): void => {
          ListItem() { this.voiceChoice(config.id, config.name) }
        }, (config: CustomTtsConfig): string => config.id)
        if (this.voices.totalCount() === 0) {
          ListItem() {
            Text(this.voiceQuery.trim() ? $r('app.string.role_voice_no_results') : $r('app.string.role_voice_empty'))
              .fontSize(AppFont.Caption).fontColor(this.secondary()).padding(AppSpace.Xs)
          }
        }
      }.height('100%').width('100%').scrollBar(BarState.Off)
        .contentEndOffset(this.bottomInset + 44 + AppSpace.Sm * 2)
      Row({ space: AppSpace.Sm }) {
        this.previewButton()
        Button($r('app.string.role_voice_apply')).layoutWeight(1).height(44)
          .fontSize(AppFont.Body).fontColor(AppColor.OnBrand).backgroundColor(AppColor.Brand).enabled(!this.saving && !this.matchingVoice)
          .onClick((): void => { this.saveVoice(); }).id('role-voice-apply')
      }.width('100%').backgroundColor(Color.Transparent).margin({ bottom: this.bottomInset + AppSpace.Sm })
    }.width('100%').layoutWeight(1)
  }

  build() {
    Column({ space: this.editing ? AppSpace.Xs : AppSpace.Sm }) {
      if (this.embedded || this.editing) {
        Row({ space: AppSpace.Xs }) {
          Text(this.editing ? this.selectedName : $r('app.string.role_cast_title'))
            .fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium).fontColor(this.primary()).layoutWeight(1)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Button(this.editing ? $r('app.string.common_cancel') : $r('app.string.common_close'))
            .fontSize(AppFont.Body).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
            .height(36).padding({ left: AppSpace.Sm, right: AppSpace.Sm }).enabled(!this.saving)
            .onClick((): void => {
              if (this.closeEditor()) return;
              this.cancelVoiceMatch(); this.finishPreview(); this.onClose();
            }).id('role-panel-close')
        }.width('100%')
      }
      if (this.ready) {
        if (this.editing) { this.voiceEditor() }
        else { this.roleList() }
      } else if (this.failed) {
        Text($r('app.string.reading_settings_load_error')).fontColor(this.secondary()).fontSize(AppFont.Body)
        Button($r('app.string.common_retry')).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
          .onClick((): void => { this.load(); })
      } else {
        InfinityLoadingIndicator({ indicatorSize: 32 }).margin({ top: AppSpace.Lg })
      }
    }.width('100%').height('100%').constraintSize({ maxWidth: 760 })
      .padding({ left: AppSpace.Md, right: AppSpace.Md,
        top: this.embedded || this.editing || !this.ready ? this.topInset + AppSpace.Xs : 0 })
      .backgroundColor(Color.Transparent).id('role-speech-panel')
  }
}
