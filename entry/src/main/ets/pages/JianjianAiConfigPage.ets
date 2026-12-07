import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { SettingsHintButton } from '../components/SettingsHintButton';
import { JianjianAiConfig } from '../model/JianjianAi';
import { JianjianAiService } from '../service/JianjianAiService';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { ListDataSource } from '../utils/ListDataSource';
import { WindowUtils } from '../utils/WindowUtils';

class JianjianAiPreset {
  id: string;
  label: Resource;
  address: string;

  constructor(id: string, label: Resource, address: string) {
    this.id = id;
    this.label = label;
    this.address = address;
  }
}

@ComponentV2
export struct JianjianAiConfigPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param active: boolean = true;
  @Param configId: number = 0;
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  @Local viewportWidth: number = 0;
  @Local editingId: number = 0;
  @Local configName: string = '';
  @Local address: string = '';
  @Local apiKey: string = '';
  @Local model: string = '';
  @Local reasoningEffort: string = 'high';
  @Local ready: boolean = false;
  @Local busy: boolean = false;
  @Local saving: boolean = false;
  @Local message: ResourceStr = '';
  @Local showModels: boolean = false;
  @Local modelCount: number = 0;
  @Local filter: string = '';
  @Local presetIndex: number = 0;
  private presets: JianjianAiPreset[] = [
    new JianjianAiPreset('custom', $r('app.string.jianjian_ai_preset_custom'), ''),
    new JianjianAiPreset('deepseek', $r('app.string.jianjian_ai_preset_deepseek'), 'https://api.deepseek.com'),
    new JianjianAiPreset('gpt', $r('app.string.jianjian_ai_preset_gpt'), 'https://api.openai.com/v1'),
    new JianjianAiPreset('claude', $r('app.string.jianjian_ai_preset_claude'), 'https://api.anthropic.com/v1'),
    new JianjianAiPreset('kimi', $r('app.string.jianjian_ai_preset_kimi'), 'https://api.moonshot.cn/v1'),
    new JianjianAiPreset('qwen', $r('app.string.jianjian_ai_preset_qwen'), 'https://dashscope.aliyuncs.com/compatible-mode/v1')
  ];
  private presetDrafts: Map<number, JianjianAiConfig> = new Map<number, JianjianAiConfig>();
  private presetModels: Map<number, string[]> = new Map<number, string[]>();
  private readonly reasoningOptions: string[] = ['none', 'low', 'high', 'max'];
  private readonly reasoningLabels: Resource[] = [$r('app.string.jianjian_ai_thinking_off'),
    $r('app.string.jianjian_ai_thinking_low'), $r('app.string.jianjian_ai_thinking_high'),
    $r('app.string.jianjian_ai_thinking_max')];
  private models: string[] = [];
  private modelSource: ListDataSource<string> = new ListDataSource<string>();
  private client: JianjianAiService = new JianjianAiService();
  private alive: boolean = false;
  private generation: number = 0;

  aboutToAppear(): void { this.alive = true; this.load(); }
  aboutToDisappear(): void {
    this.alive = false;
    this.generation++;
    this.client.cancel();
    this.apiKey = '';
  }

  @Monitor('active')
  onActiveChanged(): void { if (!this.active && this.busy) this.cancel(); }

  private async load(): Promise<boolean> {
    const context = this.getUIContext().getHostContext();
    if (!context) return false;
    this.message = '';
    try {
      const settings = await JianjianAiService.loadSettings(context);
      const config = settings.configs.find((item: JianjianAiConfig): boolean => item.id === this.configId) ??
        new JianjianAiConfig();
      let models: string[] = [];
      try { models = await JianjianAiService.loadCachedModels(context, config); } catch (_error) { /* 缓存失败仍可编辑配置 */ }
      if (!this.alive) return false;
      const address = config.address.trim().replace(/\/+$/, '');
      const presetIndex = this.presets.findIndex((preset: JianjianAiPreset): boolean => preset.address === address);
      this.presetIndex = presetIndex >= 0 ? presetIndex : 0;
      if (!address) config.address = this.presets[this.presetIndex].address;
      this.applyConfig(config, models);
      this.ready = true;
      return true;
    } catch (_error) { if (this.alive) this.message = $r('app.string.settings_load_failed'); }
    return false;
  }

  private applyConfig(config: JianjianAiConfig, models: string[]): void {
    this.editingId = config.id;
    this.configName = config.name;
    this.address = config.address;
    this.apiKey = config.apiKey;
    this.model = config.model;
    this.reasoningEffort = config.reasoningEffort;
    this.models = models;
    this.modelCount = models.length;
    this.filter = '';
    this.modelSource.setItems(models);
  }

  private config(): JianjianAiConfig {
    const config = new JianjianAiConfig();
    config.id = this.editingId;
    config.name = this.configName;
    config.address = this.address;
    config.apiKey = this.apiKey;
    config.model = this.model;
    config.reasoningEffort = this.reasoningEffort;
    return config;
  }

  private selectPreset(index: number): void {
    if (index === this.presetIndex) return;
    this.presetDrafts.set(this.presetIndex, this.config());
    this.presetModels.set(this.presetIndex, this.models);
    this.invalidateModels();
    this.presetIndex = index;
    let config = this.presetDrafts.get(index);
    if (!config) {
      config = new JianjianAiConfig();
      config.id = this.editingId;
      config.address = this.presets[index].address;
      config.name = this.presets[index].id === 'custom' ? '' : this.getUIContext().getHostContext()?.resourceManager
        .getStringSync(this.presets[index].label.id) ?? '';
    }
    this.applyConfig(config, this.presetModels.get(index) ?? []);
  }

  @Builder
  private presetTabs() {
    Scroll() {
      Row({ space: AppSpace.Xs }) {
        ForEach(this.presets, (preset: JianjianAiPreset, index: number) => {
          Button(preset.label, { type: ButtonType.Capsule })
            .height(40).fontSize(AppFont.Body).fontWeight(FontWeight.Medium)
            .fontColor(this.presetIndex === index ? AppColor.OnBrand : AppTheme.TextSecondary)
            .backgroundColor(this.presetIndex === index ? AppColor.Brand : SecondaryPageTheme.surface())
            .padding({ left: AppSpace.Md, right: AppSpace.Md })
            .enabled(!this.saving && !this.busy)
            .accessibilitySelected(this.presetIndex === index)
            .id('jianjian-ai-preset-' + preset.id)
            .onClick((): void => this.selectPreset(index))
        }, (preset: JianjianAiPreset): string => preset.id)
      }
    }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
  }

  private invalidateModels(): void {
    this.generation++;
    this.client.cancel();
    this.busy = false;
    this.models = [];
    this.modelSource.setItems([]);
    this.modelCount = 0;
    this.showModels = false;
    this.filter = '';
    this.model = '';
    this.message = '';
  }

  private async fetchModels(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.busy || this.saving) return;
    const generation = ++this.generation;
    this.busy = true;
    this.message = '';
    try {
      const config = JianjianAiService.normalize(this.config());
      const models = await this.client.listModels(config);
      if (!this.alive || generation !== this.generation) return;
      try { if (config.id > 0) await JianjianAiService.saveCachedModels(context, config, models); }
      catch (_error) {
        if (this.alive && generation === this.generation) this.message = $r('app.string.settings_save_failed');
        return;
      }
      if (!this.alive || generation !== this.generation) return;
      this.address = config.address;
      this.models = models;
      this.modelCount = models.length;
      if (!models.includes(this.model)) this.model = '';
      this.filter = '';
      this.modelSource.setItems(models);
      if (models.length) this.showModels = true;
      else this.message = $r('app.string.jianjian_ai_models_empty');
    } catch (error) {
      if (this.alive && generation === this.generation) this.message = JianjianAiService.errorText(error);
    } finally { if (this.alive && generation === this.generation) this.busy = false; }
  }

  private cancel(): void {
    this.generation++;
    this.client.cancel();
    this.busy = false;
    this.message = $r('app.string.jianjian_ai_cancelled');
  }

  private async save(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving || this.busy) return;
    let config: JianjianAiConfig;
    try { config = JianjianAiService.normalize(this.config(), true); }
    catch (error) { this.message = JianjianAiService.errorText(error); return; }
    this.saving = true;
    try {
      const saved = await JianjianAiService.saveConfig(context, config);
      if (this.alive) this.editingId = saved.id;
      await JianjianAiService.saveCachedModels(context, saved, this.models);
      if (!this.alive) return;
      this.navStack.pop();
    } catch (_error) { if (this.alive) this.message = $r('app.string.settings_save_failed'); }
    finally { if (this.alive) this.saving = false; }
  }

  private async deleteConfig(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving || this.busy) return;
    const result = await this.getUIContext().getPromptAction().showDialog({
      title: $r('app.string.jianjian_ai_delete'),
      message: $r('app.string.jianjian_ai_delete_confirm', this.configName || this.model),
      buttons: [{ text: $r('app.string.common_cancel'), color: AppTheme.TextSecondary },
        { text: $r('app.string.common_delete'), color: AppColor.Brand }] });
    if (result.index !== 1 || !this.alive) return;
    this.saving = true;
    try {
      await JianjianAiService.deleteConfig(context, this.editingId);
      if (!this.alive) return;
      this.navStack.pop();
    } catch (_error) { if (this.alive) this.message = $r('app.string.settings_save_failed'); }
    finally { if (this.alive) this.saving = false; }
  }

  @Builder
  private modelsSheet() {
    Column({ space: AppSpace.Md }) {
      Text($r('app.string.jianjian_ai_choose_model')).fontSize(AppFont.Title).fontWeight(FontWeight.Bold)
        .fontColor(AppTheme.TextPrimary).width('100%').padding({ right: AppSpace.Xl })
      Search({ value: this.filter, placeholder: $r('app.string.jianjian_ai_model_search') })
        .height(48).backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground)).borderRadius(AppRadius.Md)
        .fontColor(AppTheme.TextPrimary).placeholderColor(AppTheme.TextTertiary)
        .caretStyle({ color: AppColor.Brand }).textFont({ size: AppFont.BodyL })
        .onChange((value: string): void => {
          this.filter = value;
          this.modelSource.setItems(this.models.filter((id: string): boolean => id.toLowerCase().includes(value.toLowerCase())));
        })
      List({ space: AppSpace.Xs }) {
        LazyForEach(this.modelSource, (id: string) => {
          ListItem() {
            Button({ type: ButtonType.Normal }) {
              Row({ space: AppSpace.Sm }) {
                Text(id).fontSize(AppFont.BodyL).fontColor(this.model === id ? AppColor.Brand : AppTheme.TextPrimary)
                  .fontWeight(this.model === id ? FontWeight.Medium : FontWeight.Normal)
                  .layoutWeight(1).textAlign(TextAlign.Start).maxLines(3)
                if (this.model === id) {
                  SymbolGlyph($r('sys.symbol.checkmark')).fontSize(20).fontColor([AppColor.Brand])
                }
              }.width('100%')
            }.width('100%').constraintSize({ minHeight: 56 }).padding(AppSpace.Md)
              .backgroundColor(this.model === id ? AppColor.BrandSoft : SecondaryPageTheme.surface(AppTheme.SettingsBackground))
              .borderRadius(AppRadius.Md)
              .onClick((): void => { this.model = id; this.showModels = false; this.message = ''; })
          }
        }, (id: string): string => id)
      }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
    }.width('100%').height('100%').padding({ left: AppSpace.Md, right: AppSpace.Md,
      top: AppSpace.Md, bottom: WindowUtils.getBottomSafeVp() + AppSpace.Md })
  }

  @Builder
  private modelField() {
    Column({ space: AppSpace.Xs }) {
      Row({ space: AppSpace.Xs }) {
        Text($r('app.string.jianjian_ai_model')).fontSize(AppFont.Body)
          .fontWeight(FontWeight.Medium).fontColor(AppTheme.TextSecondary).layoutWeight(1)
        if (this.busy) {
          InfinityLoadingIndicator({ indicatorSize: 20 })
          Button($r('app.string.common_cancel'), { buttonStyle: ButtonStyleMode.TEXTUAL })
            .height(36).fontSize(AppFont.Body).fontColor(AppColor.Brand)
            .onClick((): void => this.cancel())
        } else {
          Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.TEXTUAL }) {
            Row({ space: AppSpace.Xxs }) {
              SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(16).fontColor([AppColor.Brand])
              Text(this.modelCount > 0 ? $r('app.string.jianjian_ai_refresh_models') : $r('app.string.jianjian_ai_fetch_models'))
                .fontSize(AppFont.Body).fontWeight(FontWeight.Medium).fontColor(AppColor.Brand)
            }
          }.height(36).padding({ left: AppSpace.Xs, right: AppSpace.Xs }).backgroundColor(Color.Transparent)
            .enabled(!this.saving).onClick((): void => { this.fetchModels(); }).id('jianjian-ai-fetch-models')
        }
      }.width('100%')
      Button({ type: ButtonType.Normal }) {
        Row({ space: AppSpace.Sm }) {
          Column({ space: AppSpace.Xxs }) {
            Text(this.model || $r('app.string.jianjian_ai_choose_model')).fontSize(AppFont.BodyL)
              .fontColor(this.model ? AppTheme.TextPrimary : AppTheme.TextTertiary)
              .width('100%').textAlign(TextAlign.Start).maxLines(3)
            if (this.modelCount > 0) {
              Text($r('app.string.jianjian_ai_model_count', this.modelCount)).fontSize(AppFont.Caption)
                .fontColor(AppTheme.TextSecondary).width('100%').textAlign(TextAlign.Start)
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(18).fontColor([AppTheme.TextTertiary])
        }.width('100%')
      }.width('100%').constraintSize({ minHeight: 48 }).padding(AppSpace.Sm)
        .backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground)).borderRadius(AppRadius.Md)
        .enabled(!this.busy && !this.saving && this.modelCount > 0)
        .onClick((): void => { this.filter = ''; this.modelSource.setItems(this.models); this.showModels = true; })
        .id('jianjian-ai-selected-model')
    }.width('100%')
  }

  @Builder
  private reasoningTabs() {
    Column({ space: AppSpace.Xs }) {
      Text($r('app.string.jianjian_ai_thinking')).fontSize(AppFont.Body)
        .fontWeight(FontWeight.Medium).fontColor(AppTheme.TextSecondary)
      Row({ space: AppSpace.Xxs }) {
        ForEach(this.reasoningOptions, (effort: string, index: number) => {
          Button(this.reasoningLabels[index], { type: ButtonType.Capsule })
            .layoutWeight(1).height(36).fontSize(AppFont.Body).fontWeight(FontWeight.Medium)
            .fontColor(this.reasoningEffort === effort ? AppColor.OnBrand : AppTheme.TextSecondary)
            .backgroundColor(this.reasoningEffort === effort ? AppColor.Brand : Color.Transparent)
            .padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
            .enabled(!this.saving && !this.busy).accessibilitySelected(this.reasoningEffort === effort)
            .id('jianjian-ai-thinking-' + effort)
            .onClick((): void => { this.reasoningEffort = effort; })
        }, (effort: string): string => effort)
      }.width('100%').padding(4).borderRadius(AppRadius.Lg)
        .backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private configForm() {
    Column({ space: AppSpace.Md }) {
      Column({ space: AppSpace.Sm }) {
        Column({ space: AppSpace.Xxs }) {
          Text($r('app.string.jianjian_ai_config_name')).fontSize(AppFont.Body).fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.TextSecondary).height(32)
          TextInput({ text: this.configName, placeholder: $r('app.string.jianjian_ai_config_name_hint') })
            .id('jianjian-ai-name').height(48).fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary)
            .placeholderColor(AppTheme.TextTertiary).placeholderFont({ size: AppFont.Body })
            .caretColor(AppColor.Brand).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
            .backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground)).borderRadius(AppRadius.Md)
            .onChange((value: string): void => { this.configName = value; })
        }.width('100%').alignItems(HorizontalAlign.Start)
        Column({ space: AppSpace.Xxs }) {
          Row({ space: AppSpace.Xxs }) {
            Text($r('app.string.jianjian_ai_address')).fontSize(AppFont.Body)
              .fontWeight(FontWeight.Medium).fontColor(AppTheme.TextSecondary)
            SettingsHintButton({ title: $r('app.string.jianjian_ai_address'),
              message: $r('app.string.jianjian_ai_protocol_hint') })
          }.width('100%').height(32)
          TextInput({ text: this.address, placeholder: $r('app.string.jianjian_ai_address_hint') })
            .id('jianjian-ai-address').type(InputType.URL).maxLength(2048).height(48)
            .enabled(this.presets[this.presetIndex].id === 'custom')
            .fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary)
            .placeholderColor(AppTheme.TextTertiary).placeholderFont({ size: AppFont.Body })
            .caretColor(AppColor.Brand).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
            .backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground)).borderRadius(AppRadius.Md)
            .onChange((value: string): void => { if (value !== this.address) { this.address = value; this.invalidateModels(); } })
        }.width('100%').alignItems(HorizontalAlign.Start)
        Column({ space: AppSpace.Xxs }) {
          Row({ space: AppSpace.Xxs }) {
            Text($r('app.string.jianjian_ai_key')).fontSize(AppFont.Body)
              .fontWeight(FontWeight.Medium).fontColor(AppTheme.TextSecondary)
            SettingsHintButton({ title: $r('app.string.jianjian_ai_key'),
              message: $r('app.string.jianjian_ai_privacy') })
          }.width('100%').height(32)
          TextInput({ text: this.apiKey, placeholder: $r('app.string.jianjian_ai_key_hint') })
            .id('jianjian-ai-key').type(InputType.Password).maxLength(4096).height(48)
            .fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary)
            .placeholderColor(AppTheme.TextTertiary).placeholderFont({ size: AppFont.Body })
            .caretColor(AppColor.Brand).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
            .backgroundColor(SecondaryPageTheme.surface(AppTheme.SettingsBackground)).borderRadius(AppRadius.Md)
            .onChange((value: string): void => { if (value !== this.apiKey) { this.apiKey = value; this.invalidateModels(); } })
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').enabled(!this.saving && !this.busy)
      Divider().strokeWidth(0.5).color(AppTheme.Divider)
      this.modelField()
      if (JianjianAiService.isDeepSeek(this.address)) {
        this.reasoningTabs()
      }
    }.width('100%').padding(AppSpace.Md).alignItems(HorizontalAlign.Start)
      .backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
  }

  @Builder
  private saveActions() {
    Column({ space: AppSpace.Xs }) {
      Row({ space: AppSpace.Sm }) {
        Button($r('app.string.common_save'), { type: ButtonType.Normal })
          .layoutWeight(1).height(52).fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium)
          .backgroundColor(AppColor.Brand).fontColor(AppColor.OnBrand).borderRadius(AppRadius.Lg)
          .enabled(!this.saving && !this.busy && !!this.model)
          .onClick((): void => { this.save(); }).id('jianjian-ai-save')
        if (this.saving) { InfinityLoadingIndicator({ indicatorSize: 24 }) }
      }.width('100%')
      if (this.editingId > 0 && !this.busy) {
        Button($r('app.string.jianjian_ai_delete'), { buttonStyle: ButtonStyleMode.TEXTUAL })
          .height(40).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary)
          .enabled(!this.saving).onClick((): void => { this.deleteConfig(); }).id('jianjian-ai-delete')
      }
    }.width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column({ space: AppSpace.Md }) {
          if (this.ready) {
            this.presetTabs()
            this.configForm()
          } else if (!this.message) { InfinityLoadingIndicator({ indicatorSize: 32 }) }
          if (this.message) {
            Text(this.message).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary).width('100%')
              .padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
          }
          if (this.ready) {
            this.saveActions()
          } else if (this.message) {
            Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL }).fontColor(AppColor.Brand)
              .onClick((): void => { this.load(); })
          }
        }.width('100%').constraintSize({ maxWidth: 760 })
          .padding({ top: this.headerHeight + AppSpace.Sm,
            left: this.viewportWidth >= AdaptiveLayout.MEDIUM_WIDTH ? AppSpace.Lg : AppSpace.Md,
            right: this.viewportWidth >= AdaptiveLayout.MEDIUM_WIDTH ? AppSpace.Lg : AppSpace.Md,
            bottom: WindowUtils.getBottomSafeVp() + AppSpace.Lg })
      }.width('100%').height('100%').scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring).align(Alignment.Top)
      FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
        Row({ space: AppSpace.Sm }) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor([AppTheme.TextPrimary])
          }.width(40).height(40).backgroundColor(Color.Transparent)
            .accessibilityText($r('app.string.common_back')).onClick((): void => { this.navStack.pop(); })
          Text(this.configId > 0 ? $r('app.string.jianjian_ai_edit') : $r('app.string.jianjian_ai_add')).fontSize(AppFont.Title)
            .fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary)
        }.width('100%').padding({ left: AppSpace.Sm, right: AppSpace.Md,
          top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm, bottom: AppSpace.Sm })
      }
    }.width('100%').height('100%').backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => {
        this.viewportWidth = Number(size.width);
      })
      .bindSheet($$this.showModels, this.modelsSheet(), { height: SheetSize.LARGE, showClose: true,
        dragBar: true, backgroundColor: AppTheme.Surface })
  }
}
