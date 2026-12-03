import { common } from '@kit.AbilityKit';

@ObservedV2
export class ReaderFloatingState {
  @Trace visible: boolean = false;
  @Trace starting: boolean = false;
  @Trace title: string = '';
  @Trace paragraph: string = '';
  @Trace speech: boolean = false;
}

/** 用户打开页内悬浮条后，后台朗读持续更新正文。 */
export class ReaderFloatingService {
  static readonly state: ReaderFloatingState = new ReaderFloatingState();

  static update(title: string, content: string, offset: number, speech: boolean): void {
    const state = ReaderFloatingService.state;
    if (!state.visible && !state.starting) return;
    if (state.speech && !speech) return;
    const position = Math.max(0, Math.min(content.length, offset));
    const start = content.lastIndexOf('\n', Math.max(0, position - 1)) + 1;
    const end = content.indexOf('\n', position);
    state.title = title;
    state.paragraph = content.substring(start, end < 0 ? content.length : end).trim().slice(0, 4000);
  }

  static async open(_context: common.UIAbilityContext, title: string, content: string,
    offset: number, speech: boolean): Promise<boolean> {
    if (ReaderFloatingService.state.starting) return true;
    ReaderFloatingService.state.speech = speech;
    ReaderFloatingService.state.starting = true;
    ReaderFloatingService.update(title, content, offset, speech);
    ReaderFloatingService.state.visible = true;
    ReaderFloatingService.state.starting = false;
    return true;
  }

  static async close(): Promise<void> {
    ReaderFloatingService.state.visible = false;
    ReaderFloatingService.state.starting = false;
  }
}
