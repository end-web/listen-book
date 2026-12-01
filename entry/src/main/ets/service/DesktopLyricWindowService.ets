import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { UIContext, window } from '@kit.ArkUI';
import lazy { floatView } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DesktopLyricAppearance, DesktopLyricState } from '../model/DesktopLyric';
import { PlatformCompat } from '../utils/PlatformCompat';
import lazy { PreferenceService } from './PreferenceService';
import { WindowUtils } from '../utils/WindowUtils';

export class DesktopLyricWindowService {
  static readonly instance: DesktopLyricWindowService = new DesktopLyricWindowService();
  readonly state: DesktopLyricState = new DesktopLyricState();
  readonly appearance: DesktopLyricAppearance = new DesktopLyricAppearance();
  onVisibilityChanged: ((visible: boolean) => void) | null = null;
  onTogglePlayback: (() => void) | null = null;
  onPrevious: (() => void) | null = null;
  onNext: (() => void) | null = null;
  private controller: floatView.FloatViewController | null = null;
  private uiContext: UIContext | null = null;
  private appearanceLoaded: boolean = false;

  supported(): boolean {
    return PlatformCompat.supports(26) && !PlatformCompat.wearable &&
      canIUse('SystemCapability.Window.SessionManager') && floatView.isFloatViewEnabled();
  }

  async loadAppearance(): Promise<void> {
    if (this.appearanceLoaded) return;
    await PreferenceService.loadDesktopLyricAppearance(this.appearance);
    this.appearanceLoaded = true;
  }

  saveAppearance(): Promise<void> {
    return PreferenceService.saveDesktopLyricAppearance(this.appearance);
  }

  async open(context: common.UIAbilityContext): Promise<boolean> {
    if (this.state.visible || this.state.starting) return true;
    const grant = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,
      ['ohos.permission.FLOAT_VIEW']);
    if (grant.authResults[0] !== 0) return false;
    await this.loadAppearance();
    this.state.starting = true;
    this.state.settingsOpen = false;
    try {
      if (this.controller === null) {
        const controller = await floatView.create({
          context: context, templateType: floatView.FloatViewTemplateType.HORIZONTAL_BAR
        });
        this.controller = controller;
        controller.onStateChange(this.stateChanged);
        controller.onRectChange(this.rectChanged);
        controller.onLimitsChange(this.limitsChanged);
        await controller.setUIContext('pages/DesktopLyricPage');
      }
      await this.controller.start();
      return true;
    } catch (error) {
      this.state.starting = false;
      throw new Error(String(error));
    }
  }

  attachUIContext(context: UIContext): void {
    this.uiContext = context;
    const name = context.getWindowName();
    if (name !== undefined) {
      try { window.findWindow(name).setWindowBackgroundColor('#00000000'); }
      catch (error) { this.log('background', error); }
    }
    if (this.state.visible) this.updateInsets();
  }

  detachUIContext(): void {
    this.uiContext = null;
  }

  async showSettings(show: boolean): Promise<void> {
    const controller = this.controller;
    if (controller === null || !this.state.visible) return;
    this.state.settingsOpen = show;
    const template = show ? floatView.FloatViewTemplateType.ROUNDED_RECTANGLE :
      floatView.FloatViewTemplateType.HORIZONTAL_BAR;
    await controller.switchTemplate({ templateType: template, size: this.sizeFor(template) });
    this.updateInsets();
  }

  private sizeFor(template: floatView.FloatViewTemplateType): window.Size {
    const limits = floatView.getFloatViewLimits(template);
    const width = limits.maxSize.width;
    const desiredHeight = this.uiContext?.vp2px(this.state.settingsOpen ? 400 : 112) ??
      WindowUtils.vpToPx(this.state.settingsOpen ? 400 : 112);
    let height = Math.max(limits.minSize.height, Math.min(limits.maxSize.height, desiredHeight));
    const ratio = limits.ratioLimits[0];
    if (ratio !== undefined) {
      height = Math.max(limits.minSize.height, width / ratio.maxRatio,
        Math.min(height, limits.maxSize.height, width / ratio.minRatio));
    }
    return { width: Math.round(width), height: Math.round(height) };
  }

  private async resize(): Promise<void> {
    const controller = this.controller;
    if (controller === null || !this.state.visible) return;
    const template = this.state.settingsOpen ? floatView.FloatViewTemplateType.ROUNDED_RECTANGLE :
      floatView.FloatViewTemplateType.HORIZONTAL_BAR;
    await controller.setWindowSize(this.sizeFor(template));
    this.updateInsets();
  }

  private updateInsets(): void {
    if (this.controller === null || this.uiContext === null) return;
    const area = this.controller.getWindowProperties().avoidArea;
    this.state.insetTop = this.uiContext.px2vp(area.topRect.height);
    this.state.insetRight = Math.max(12, this.uiContext.px2vp(area.rightRect.width));
    this.state.insetBottom = this.uiContext.px2vp(area.bottomRect.height);
    this.state.insetLeft = Math.max(12, this.uiContext.px2vp(area.leftRect.width));
  }

  private readonly stateChanged = (info: floatView.FloatViewStateChangeInfo): void => {
    if (info.state === floatView.FloatViewState.STARTED) {
      this.state.starting = false;
      this.state.visible = true;
      if (this.uiContext !== null) this.attachUIContext(this.uiContext);
      this.onVisibilityChanged?.(true);
      this.resize().catch((error: Error): void => { this.log('resize', error); });
    } else if (info.state === floatView.FloatViewState.STOPPED) {
      this.state.starting = false;
      this.state.visible = false;
      this.state.settingsOpen = false;
      this.onVisibilityChanged?.(false);
    }
  };

  private readonly rectChanged = (_info: floatView.FloatViewRectChangeInfo): void => {
    try { this.updateInsets(); } catch (error) { this.log('insets', error); }
  };

  private readonly limitsChanged = (_limits: floatView.FloatViewLimits): void => {
    this.resize().catch((error: Error): void => { this.log('resize', error); });
  };

  async close(): Promise<void> {
    if (this.controller !== null && (this.state.visible || this.state.starting)) await this.controller.stop();
  }

  async destroy(): Promise<void> {
    await this.close();
    const controller = this.controller;
    if (controller !== null) {
      controller.offStateChange(this.stateChanged);
      controller.offRectChange(this.rectChanged);
      controller.offLimitsChange(this.limitsChanged);
    }
    this.controller = null;
    this.uiContext = null;
  }

  private log(operation: string, error: Error): void {
    hilog.warn(0xFF00, 'ListenBook_DesktopLyric', '%{public}s: %{public}s', operation, String(error));
  }
}
