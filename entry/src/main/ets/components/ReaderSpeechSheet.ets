import { InfinityLoadingIndicator } from './InfinityLoadingIndicator';
import { ReaderColorPalette } from './ReaderColorPalette';
import { ReaderSpeechStylePreview } from './ReaderSpeechStylePreview';
import { ReaderPalette } from '../model/ReaderTheme';
import { TextToSpeechState, SpeechVoice } from '../model/TextToSpeechState';
import { TextToSpeechService } from '../service/text/TextToSpeechService';
import { AppColor } from '../theme/Theme';
import { ReaderTtsTabs } from './ReaderTtsTabs';
import { CustomTtsConfig } from '../model/CustomTtsConfig';
import { CustomTtsImportService } from '../service/text/CustomTtsImportService';
import { CustomTtsConfigParser } from '../service/text/CustomTtsConfigParser';
import { SpeechSynthesisSettingsPanel } from './SpeechSynthesisSettingsPanel';
import { SpeechSynthesisSettings } from '../model/SpeechSynthesisSettings';

@ComponentV2
export struct ReaderSpeechSheet {
  @Param state: TextToSpeechState = new TextToSpeechState();
  @Param embedded: boolean = false;
  @BuilderParam extraContent: () => void = this.emptyContent;

  @Builder
  emptyContent(): void {}
  @Param speechMark: string = 'color';
  @Param speechMarkColor: string = '';
  @Param speechDefaultColor: string = new ReaderPalette().accent;
  @Param speechPreviewForeground: string = new ReaderPalette().primary;
  @Param speechPreviewBackground: string = new ReaderPalette().background;
  @Local speechColorPreview: string = '';
  @Local speechColorRevision: number = 0;
  @Event onSpeechMarkColorChange: (color: string) => void = () => {};

  @Monitor('speechMarkColor')
  resetSpeechColor(): void {
    this.speechColorPreview = '';
    this.speechColorRevision++;
  }
  @Event onSpeechMarkChange: (value: string) => void = () => {};
  @Param voiceOnly: boolean = false;
  @Param showReadingMode: boolean = false;
  @Param readingOnly: boolean = false;
  @Param speechFollowPage: boolean = true;
  @Event onFollowPageChange: (follow: boolean) => void = (): void => {};
  @Event onClose: () => void = (): void => {};
  @Local importing: boolean = false;
  @Local showPaste: boolean = false;
  @Local importText: string = '';
  @Local importMessage: ResourceStr = '';
  @Local showSynthesis: boolean = true;
  private service: TextToSpeechService = TextToSpeechService.getInstance();

  private async pickTts(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.importing) return;
    this.importing = true;
    this.importMessage = '';
    try {
      const result = await CustomTtsImportService.pick(context);
      await this.service.importCustomTts(result.configs);
      if (result.failedFiles > 0) {
        this.importMessage = $r('app.string.tts_custom_import_partial', result.configs.length, result.failedFiles);
      } else if (result.configs.length > 0) {
        this.importMessage = $r('app.string.tts_custom_import_success', result.configs.length);
      }
    } catch (_error) { this.importMessage = $r('app.string.tts_custom_import_error'); }
    finally { this.importing = false; }
  }

  private async pasteTts(): Promise<void> {
    if (this.importing) return;
    this.importing = true;
    try {
      const configs = CustomTtsConfigParser.parse(this.importText);
      await this.service.importCustomTts(configs);
      this.importText = '';
      this.showPaste = false;
      this.importMessage = $r('app.string.tts_custom_import_success', configs.length);
    } catch (_error) { this.importMessage = $r('app.string.tts_custom_import_error'); }
    finally { this.importing = false; }
  }

  private async deleteTts(config: CustomTtsConfig): Promise<void> {
    if (this.importing) return;
    this.importing = true;
    try { await this.service.removeCustomTts(config.id); }
    catch (_error) { this.importMessage = $r('app.string.tts_save_error'); }
    finally { this.importing = false; }
  }

  private async setTtsEnabled(config: CustomTtsConfig, enabled: boolean): Promise<void> {
    if (this.importing) return;
    this.importing = true;
    try { await this.service.setCustomTtsEnabled(config.id, enabled); }
    catch (_error) { this.importMessage = $r('app.string.tts_save_error'); }
    finally { this.importing = false; }
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        this.extraContent()
        if (!this.readingOnly) {
          Text($r('app.string.ai_synthesized_audio_notice')).fontSize(13).fontColor($r('sys.color.font_primary'))
            .width('100%').id('reader-speech-ai-content-label')
        }
        if (!this.embedded) {
        Row() {
          Text(this.readingOnly ? $r('app.string.reader_speech_display') :
            this.voiceOnly ? $r('app.string.player_source_voice_label') : $r('app.string.tts_settings_title'))
            .fontColor($r('sys.color.font_primary')).fontSize(22).fontWeight(FontWeight.Bold).layoutWeight(1)
          Button($r('app.string.tts_close')).onClick((): void => this.onClose())
            .fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
        }.width('100%')
        }

        if (this.showReadingMode) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text($r('app.string.reader_speech_follow_page')).fontSize(16).fontColor($r('sys.color.font_primary'))
              Text($r('app.string.reader_speech_follow_page_hint')).fontSize(12)
                .fontColor($r('sys.color.font_secondary'))
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Toggle({ type: ToggleType.Switch, isOn: this.speechFollowPage }).selectedColor(AppColor.Brand)
              .onChange((value: boolean): void => this.onFollowPageChange(value)).id('reader-speech-follow-page')
          }.width('100%')
          Text($r('app.string.reader_speech_mark')).fontColor($r('sys.color.font_primary')).fontSize(16)
          Row({ space: 6 }) {
            ForEach(['color', 'highlight', 'underline'], (mark: string) => {
              Button(mark === 'color' ? $r('app.string.reader_mark_color') : mark === 'highlight' ?
                $r('app.string.reader_mark_highlight') : $r('app.string.reader_mark_underline'))
                .layoutWeight(1).fontSize(14)
                .fontColor(this.speechMark === mark ? AppColor.Brand : $r('sys.color.font_primary'))
                .backgroundColor($r('sys.color.comp_background_tertiary'))
                .accessibilitySelected(this.speechMark === mark)
                .onClick((): void => this.onSpeechMarkChange(mark))
            }, (mark: string): string => mark)
          }.width('100%')
            Row({ space: 8 }) {
              Text($r('app.string.reader_speech_color')).fontSize(16)
                .fontColor($r('sys.color.font_primary')).layoutWeight(1)
              Button($r('app.string.reader_dialogue_color_auto')).fontColor(AppColor.Brand)
                .backgroundColor(Color.Transparent)
                .onClick((): void => {
                  this.speechColorPreview = '';
                  this.speechColorRevision++;
                  this.onSpeechMarkColorChange('');
                })
            }.width('100%')
            ReaderColorPalette({ color: this.speechColorPreview || this.speechMarkColor || this.speechDefaultColor,
              resetRevision: this.speechColorRevision,
              onChange: (color: string, commit: boolean): void => {
                this.speechColorPreview = color;
                if (commit) this.onSpeechMarkColorChange(color);
              } }).id('reader-speech-color')
          ReaderSpeechStylePreview({ color: this.speechColorPreview || this.speechMarkColor || this.speechDefaultColor,
            foreground: this.speechPreviewForeground, paperColor: this.speechPreviewBackground })
        }
        if (!this.readingOnly) {
        if (this.state.error) {
          Text(this.state.error).fontColor($r('sys.color.font_secondary')).fontSize(14).width('100%')
        }
        Row({ space: 12 }) {
          Text($r('app.string.tts_custom_title')).fontColor($r('sys.color.font_primary'))
            .fontWeight(FontWeight.Medium).layoutWeight(1)
          ReaderTtsTabs({ configs: this.voiceOnly ?
            this.state.customTtsConfigs.filter((config: CustomTtsConfig): boolean => config.enabled) : this.state.customTtsConfigs,
            selectedId: this.state.customTtsId, management: !this.voiceOnly,
            busy: this.importing || this.state.downloadingVoice.length > 0,
            onEnabledChange: (config: CustomTtsConfig, enabled: boolean): void => { this.setTtsEnabled(config, enabled); },
            onSelect: (config: CustomTtsConfig): void => { this.service.selectCustomTts(config.id); },
            onDelete: (config: CustomTtsConfig): void => { this.deleteTts(config); } })
            .constraintSize({ maxWidth: '72%' })
            .id('tts-custom-select')
        }.width('100%')
        if (!this.voiceOnly) {
        Row({ space: 8 }) {
          Button($r('app.string.tts_custom_import')).fontSize(13).fontColor(AppColor.Brand)
            .backgroundColor($r('sys.color.comp_background_tertiary')).enabled(!this.importing)
            .onClick((): void => { this.pickTts(); }).id('tts-custom-import')
          Button($r('app.string.tts_custom_paste')).fontSize(13).fontColor(AppColor.Brand)
            .backgroundColor($r('sys.color.comp_background_tertiary')).enabled(!this.importing)
            .onClick((): void => { this.showPaste = !this.showPaste; })
          if (this.importing) { InfinityLoadingIndicator({ indicatorSize: 24 }) }
        }
        if (this.showPaste) {
          TextArea({ text: this.importText, placeholder: $r('app.string.tts_custom_paste_hint') })
            .height(120).maxLength(1024 * 1024).onChange((value: string): void => { this.importText = value; })
          Button($r('app.string.tts_custom_confirm')).fontColor(AppColor.Brand)
            .backgroundColor($r('sys.color.comp_background_tertiary')).enabled(!this.importing && this.importText.trim().length > 0)
            .onClick((): void => { this.pasteTts(); })
        }
        Text($r('app.string.tts_custom_hint')).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
        Text($r('app.string.tts_custom_enabled_hint')).fontSize(12).fontColor($r('sys.color.font_secondary')).width('100%')
        if (this.importMessage !== '') {
          Text(this.importMessage).fontSize(13).fontColor(AppColor.Brand).width('100%')
        }

        }

        if (!this.state.customTtsId) {
        Row() {
          Text($r('app.string.tts_voice')).fontColor($r('sys.color.font_primary')).layoutWeight(1)
          Button($r('app.string.tts_refresh')).fontSize(13).fontColor(AppColor.Brand)
            .backgroundColor(Color.Transparent).onClick((): void => { this.service.refreshVoices(); })
        }.width('100%')
        ForEach(this.voiceOnly ? this.state.voices.filter((voice: SpeechVoice): boolean => voice.installed) : this.state.voices, (voice: SpeechVoice) => {
          Row({ space: 8 }) {
            Column({ space: 3 }) {
              Text(voice.label).fontColor($r('sys.color.font_primary')).fontSize(15).maxLines(1)
                .width('100%').textOverflow({ overflow: TextOverflow.MARQUEE })
                .marqueeOptions({ start: true, step: 0.5, loop: -1 }).clip(true)
              Text(voice.language).fontSize(12).fontColor($r('sys.color.font_secondary'))
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            if (this.state.downloadingVoice === voice.id) {
              InfinityLoadingIndicator({ indicatorSize: 24 })
            } else if (voice.installed && this.state.isVoiceSelected(voice)) {
              SymbolGlyph($r('sys.symbol.checkmark')).fontSize(20).fontColor([AppColor.Brand])
                .width(40).accessibilityText($r('app.string.tts_selected'))
            } else {
              Button(!voice.installed ? $r('app.string.tts_download') :
                (this.state.isVoiceSelected(voice)
                  ? $r('app.string.tts_selected') : $r('app.string.tts_select')))
                .fontSize(13).fontColor($r('sys.color.font_primary'))
                .backgroundColor($r('sys.color.comp_background_secondary'))
                .enabled(!this.state.downloadingVoice)
                .onClick((): void => { this.service.selectVoice(voice); })
            }
          }.width('100%').padding(10).borderRadius(12)
            .backgroundColor($r('sys.color.comp_background_tertiary'))
        }, (voice: SpeechVoice): string => voice.id)
        }

        Button($r('app.string.tts_synthesis_title')).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
          .onClick((): void => { this.showSynthesis = !this.showSynthesis; }).id('tts-synthesis-settings')
        if (this.showSynthesis) {
          SpeechSynthesisSettingsPanel({ settings: this.state.synthesis,
            onSave: (value: SpeechSynthesisSettings): Promise<void> => this.service.setSynthesisSettings(value) })
        }
        }
      }.width('100%').padding({ left: 20, right: 20, top: 12, bottom: 32 })
        .alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').scrollBar(BarState.Off)
  }
}
