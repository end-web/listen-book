import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { SettingsHintButton } from '../components/SettingsHintButton';
import { JianjianAiConfig, JianjianAiConfigRoute } from '../model/JianjianAi';
import { JianjianAiService } from '../service/JianjianAiService';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';
import { ListDataSource } from '../utils/ListDataSource';
import { WindowUtils } from '../utils/WindowUtils';

@ComponentV2
export struct JianjianAiSettingsPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param active: boolean = true;
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  @Local viewportWidth: number = 0;
  @Local selectedId: number = 0;
  @Local configCount: number = 0;
  @Local ready: boolean = false;
  @Local saving: boolean = false;
  @Local message: ResourceStr = '';
  private configSource: ListDataSource<JianjianAiConfig> = new ListDataSource<JianjianAiConfig>();
  private alive: boolean = false;

  aboutToAppear(): void { this.alive = true; this.load(); }
  aboutToDisappear(): void { this.alive = false; }

  @Monitor('active')
  onActiveChanged(): void { if (this.active && this.alive) this.load(); }

  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    this.message = '';
    try {
      const settings = await JianjianAiService.loadSettings(context);
      if (!this.alive) return;
      this.selectedId = settings.selectedId;
      this.configCount = settings.configs.length;
      this.configSource.setItems(settings.configs);
      this.ready = true;
    } catch (_error) { if (this.alive) this.message = $r('app.string.settings_load_failed'); }
  }

  private openConfig(id: number): void {
    this.navStack.pushPath({ name: 'jianjianAiConfig', param: new JianjianAiConfigRoute(id) });
  }

  private async selectConfig(config: JianjianAiConfig): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.saving) return;
    this.saving = true;
    this.message = '';
    try {
      await JianjianAiService.selectConfig(context, config.id);
      if (!this.alive) return;
      this.selectedId = config.id;
    } catch (_error) { if (this.alive) this.message = $r('app.string.settings_save_failed'); }
    finally { if (this.alive) this.saving = false; }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      List({ space: AppSpace.Sm }) {
        if (this.ready) {
          ListItem() {
            Row({ space: AppSpace.Xxs }) {
              Text($r('app.string.jianjian_ai_configs', this.configCount)).fontSize(AppFont.Body)
                .fontWeight(FontWeight.Medium).fontColor(AppTheme.TextSecondary)
              SettingsHintButton({ title: $r('app.string.jianjian_ai_current'),
                message: $r('app.string.jianjian_ai_failover_hint') })
              if (this.saving) {
                Blank()
                InfinityLoadingIndicator({ indicatorSize: 20 })
              }
            }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
          }
          LazyForEach(this.configSource, (config: JianjianAiConfig) => {
            ListItem() {
              Row({ space: AppSpace.Xs }) {
                Button({ type: ButtonType.Normal }) {
                  Row({ space: AppSpace.Sm }) {
                    Row() {
                      if (config.id === this.selectedId) {
                        SymbolGlyph($r('sys.symbol.checkmark')).fontSize(20).fontColor([AppColor.Brand])
                      } else {
                        Row().width(18).height(18).borderRadius(9)
                          .border({ width: 1.5, color: AppTheme.TextTertiary })
                      }
                    }.width(20).justifyContent(FlexAlign.Center)
                    Column({ space: AppSpace.Xxs }) {
                      Text(config.name).fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium)
                        .fontColor(AppTheme.TextPrimary).width('100%').textAlign(TextAlign.Start).maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(config.model).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary)
                        .width('100%').textAlign(TextAlign.Start).maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (config.id === this.selectedId) {
                        Text($r('app.string.jianjian_ai_current')).fontSize(AppFont.Caption)
                          .fontColor(AppColor.Brand)
                      }
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  }.width('100%')
                }.layoutWeight(1).constraintSize({ minHeight: 88 }).padding(AppSpace.Md)
                  .backgroundColor(Color.Transparent).borderRadius(AppRadius.Lg)
                  .onClick((): void => { this.selectConfig(config); })
                  .id('jianjian-ai-select-' + config.id.toString())
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.square_and_pencil')).fontSize(20).fontColor([AppColor.Brand])
                }.width(40).height(40).backgroundColor(Color.Transparent).margin({ right: AppSpace.Sm })
                  .accessibilityText($r('app.string.jianjian_ai_edit'))
                  .onClick((): void => { this.openConfig(config.id); })
                  .id('jianjian-ai-edit-' + config.id.toString())
              }.width('100%').borderRadius(AppRadius.Lg).enabled(!this.saving)
                .backgroundColor(config.id === this.selectedId ? AppColor.BrandSoft : SecondaryPageTheme.surface())
            }
          }, (config: JianjianAiConfig): string => config.id.toString())
          if (this.configCount === 0) {
            ListItem() {
              Text($r('app.string.jianjian_ai_configs_empty')).fontSize(AppFont.BodyL)
                .fontColor(AppTheme.TextSecondary).width('100%').textAlign(TextAlign.Center)
                .padding({ top: AppSpace.Xl, bottom: AppSpace.Xl })
            }
          }
        } else if (!this.message) {
          ListItem() {
            Row() { InfinityLoadingIndicator({ indicatorSize: 32 }) }
              .width('100%').justifyContent(FlexAlign.Center)
          }
        }
        if (this.message) {
          ListItem() {
            Column({ space: AppSpace.Sm }) {
              Text(this.message).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary).width('100%')
              if (!this.ready) {
                Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                  .fontColor(AppColor.Brand).onClick((): void => { this.load(); })
              }
            }.width('100%').padding({ left: AppSpace.Xxs, right: AppSpace.Xxs })
          }
        }
      }.width('100%').height('100%').constraintSize({ maxWidth: 760 }).scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring).contentStartOffset(this.headerHeight + AppSpace.Sm)
        .contentEndOffset(WindowUtils.getBottomSafeVp() + AppSpace.Lg)
        .padding({ left: this.viewportWidth >= AdaptiveLayout.MEDIUM_WIDTH ? AppSpace.Lg : AppSpace.Md,
          right: this.viewportWidth >= AdaptiveLayout.MEDIUM_WIDTH ? AppSpace.Lg : AppSpace.Md })
        .id('jianjian-ai-configs')
      FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
        Row({ space: AppSpace.Sm }) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor([AppTheme.TextPrimary])
          }.width(40).height(40).backgroundColor(Color.Transparent)
            .accessibilityText($r('app.string.common_back')).onClick((): void => { this.navStack.pop(); })
          Text($r('app.string.jianjian_ai_settings')).fontSize(AppFont.Title)
            .fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary).layoutWeight(1)
          Button({ type: ButtonType.Capsule }) {
            Row({ space: AppSpace.Xxs }) {
              SymbolGlyph($r('sys.symbol.plus')).fontSize(14).fontColor([AppColor.Brand])
              Text($r('app.string.jianjian_ai_add')).fontSize(AppFont.Body)
                .fontWeight(FontWeight.Medium).fontColor(AppColor.Brand)
            }
          }.height(36).padding({ left: AppSpace.Sm, right: AppSpace.Sm })
            .backgroundColor(AppColor.BrandSoft).enabled(this.ready && !this.saving)
            .accessibilityText($r('app.string.jianjian_ai_add'))
            .onClick((): void => { this.openConfig(0); }).id('jianjian-ai-add')
        }.width('100%').padding({ left: AppSpace.Sm, right: AppSpace.Md,
          top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm, bottom: AppSpace.Sm })
      }
    }.width('100%').height('100%').backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onSizeChange((_oldSize: SizeOptions, size: SizeOptions): void => {
        this.viewportWidth = Number(size.width);
      })
  }
}
