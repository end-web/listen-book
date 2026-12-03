import { typeNode, UIContext } from '@kit.ArkUI';
import lazy { PiPWindow } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PipSubtitleState, PipSubtitleAppearance } from '../model/PipSubtitle';
import { PipSubtitleNodeController } from '../components/PipSubtitleNode';
import { PlatformCompat } from '../utils/PlatformCompat';
import { PreferenceService } from './PreferenceService';
import { MembershipFeatureLease } from './membership/MembershipFeatureLease';

class PipSubtitleCue {
  positionMs: number = 0;
  text: string = '';
}

export class PipSubtitleService {
  static readonly instance: PipSubtitleService = new PipSubtitleService();
  readonly state: PipSubtitleState = PipSubtitleState.current;
  onVisibilityChanged: () => void = (): void => {};
  onControl: (control: PiPWindow.ControlEventParam) => void = (_control: PiPWindow.ControlEventParam): void => {};
  private controller: PiPWindow.PiPController | null = null;
  private contentNode: typeNode.XComponent | null = null;
  private customNode: PipSubtitleNodeController | null = null;
  private membershipLease: MembershipFeatureLease = new MembershipFeatureLease();
  private lyric: string = '';
  private cues: PipSubtitleCue[] = [];
  private playing: boolean = false;

  supported(): boolean {
    return PlatformCompat.supports(20) && canIUse('SystemCapability.Window.SessionManager') &&
      PiPWindow.isPiPEnabled();
  }

  async loadAppearance(): Promise<void> {
    const appearance = await PreferenceService.getPipSubtitleAppearance();
    this.state.fontSize = appearance.fontSize;
    this.state.textColor = appearance.textColor;
    this.state.backgroundColor = appearance.backgroundColor;
    this.customNode?.update();
  }

  refreshAppearance(): void {
    this.customNode?.update();
  }

  async saveAppearance(): Promise<void> {
    this.refreshAppearance();
    const appearance = new PipSubtitleAppearance();
    appearance.fontSize = this.state.fontSize;
    appearance.textColor = this.state.textColor;
    appearance.backgroundColor = this.state.backgroundColor;
    await PreferenceService.setPipSubtitleAppearance(appearance);
  }

  updateContent(title: string, lyric: string, positionMs: number, speech: boolean): void {
    const previousTitle = this.state.title;
    const previousText = this.state.text;
    this.state.title = title;
    if (this.lyric !== lyric) {
      this.lyric = lyric;
      this.cues = [];
      for (const line of lyric.split('\n')) {
        const match = /^\[(\d+):(\d+)\.(\d+)\](.*)$/.exec(line);
        if (match === null) continue;
        const cue = new PipSubtitleCue();
        cue.positionMs = Number(match[1]) * 60000 + Number(match[2]) * 1000 + Number('0.' + match[3]) * 1000;
        cue.text = match[4].trim();
        this.cues.push(cue);
      }
    }
    let current = '';
    for (const cue of this.cues) {
      if (!speech && cue.positionMs > positionMs) break;
      current = cue.text;
    }
    this.state.text = current;
    if (previousTitle !== title || previousText !== current) this.customNode?.update();
  }

  updatePlaying(playing: boolean): void {
    this.playing = playing;
    if (this.state.visible) this.updateControlStatus();
  }

  private updateControlStatus(): void {
    try {
      this.controller?.updatePiPControlStatus(PiPWindow.PiPControlType.VIDEO_PLAY_PAUSE,
        this.playing ? PiPWindow.PiPControlStatus.PLAY : PiPWindow.PiPControlStatus.PAUSE);
    } catch (error) { this.logError(error); }
  }

  async open(context: UIContext): Promise<boolean> {
    if (this.state.visible) return true;
    if (this.state.busy || !this.supported()) return false;
    const host = context.getHostContext();
    if (!host) return false;
    this.state.busy = true;
    try {
      await this.loadAppearance();
      this.customNode = new PipSubtitleNodeController();
      const componentController = new XComponentController();
      this.contentNode = typeNode.createNode(context, 'XComponent', {
        type: XComponentType.SURFACE, controller: componentController
      });
      const config: PiPWindow.PiPConfiguration = {
        context: host, componentController: componentController,
        templateType: PiPWindow.PiPTemplateType.VIDEO_PLAY,
        contentWidth: 960, contentHeight: 640, defaultWindowSizeType: 2,
        controlGroups: [PiPWindow.VideoPlayControlGroup.VIDEO_PREVIOUS_NEXT],
        customUIController: this.customNode
      };
      this.controller = await PiPWindow.create(config, this.contentNode);
      this.controller.on('stateChange', (state: PiPWindow.PiPState, _reason: string): void => {
        if (state === PiPWindow.PiPState.STARTED) {
          this.state.visible = true;
          this.updateControlStatus();
          this.membershipLease.start((): void => { this.close(); });
          this.onVisibilityChanged();
        } else if (state === PiPWindow.PiPState.STOPPED || state === PiPWindow.PiPState.ERROR) {
          this.release();
        }
      });
      this.controller.on('controlEvent', (control: PiPWindow.ControlEventParam): void => this.onControl(control));
      await this.controller.startPiP();
      return true;
    } catch (error) {
      this.logError(error);
      this.release();
      return false;
    } finally { this.state.busy = false; }
  }

  async close(): Promise<boolean> {
    if (!this.controller) return true;
    if (this.state.busy) return false;
    this.state.busy = true;
    try {
      await this.controller.stopPiP();
      return true;
    } catch (error) {
      this.logError(error);
      return false;
    } finally { this.state.busy = false; }
  }

  private release(): void {
    this.membershipLease.stop();
    this.state.visible = false;
    this.controller?.off('stateChange');
    this.controller?.off('controlEvent');
    this.controller = null;
    this.customNode?.release();
    this.customNode = null;
    this.contentNode?.dispose();
    this.contentNode = null;
    this.onVisibilityChanged();
  }

  private logError(error: Object): void {
    hilog.warn(0xFF00, 'ListenBook_PipSubtitle', '%{public}s', String(error));
  }
}
