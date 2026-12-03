import { BuilderNode, FrameNode, NodeController, UIContext } from '@kit.ArkUI';
import { PipSubtitleState } from '../model/PipSubtitle';

class PipSubtitleNodeData {
  title: string;
  text: string;
  fontSize: number;
  textColor: string;
  backgroundColor: string;

  constructor(state: PipSubtitleState) {
    this.title = state.title;
    this.text = state.text;
    this.fontSize = state.fontSize;
    this.textColor = state.textColor;
    this.backgroundColor = state.backgroundColor;
  }
}

@ComponentV2
struct PipSubtitleContent {
  @Param subtitleTitle: string = '';
  @Param subtitleText: string = '';
  @Param subtitleFontSize: number = 20;
  @Param subtitleTextColor: string = '#A8E6CF';
  @Param subtitleBackgroundColor: string = '#000000';

  build() {
    Column({ space: 8 }) {
      Text(this.subtitleTitle).fontSize(12).fontColor(this.subtitleTextColor).opacity(0.7)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
      Text(this.subtitleText || $r('app.string.desktop_lyric_preparing'))
        .fontSize(this.subtitleFontSize).fontColor(this.subtitleTextColor)
        .lineHeight(this.subtitleFontSize * 1.4).textAlign(TextAlign.Center)
        .maxLines(8).textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%').layoutWeight(1)
    }
    .width('100%').height('100%').padding({ left: 14, right: 14, top: 28, bottom: 34 })
    .backgroundColor(this.subtitleBackgroundColor)
  }
}

@Builder
function pipSubtitleContentBuilder(data: PipSubtitleNodeData) {
  PipSubtitleContent({
    subtitleTitle: data.title,
    subtitleText: data.text,
    subtitleFontSize: data.fontSize,
    subtitleTextColor: data.textColor,
    subtitleBackgroundColor: data.backgroundColor
  })
}

export class PipSubtitleNodeController extends NodeController {
  private content: BuilderNode<[PipSubtitleNodeData]> | null = null;
  private uiContext: UIContext | null = null;

  makeNode(context: UIContext): FrameNode | null {
    this.uiContext = context;
    this.content = new BuilderNode<[PipSubtitleNodeData]>(context);
    this.content.build(wrapBuilder<[PipSubtitleNodeData]>(pipSubtitleContentBuilder),
      new PipSubtitleNodeData(PipSubtitleState.current));
    return this.content.getFrameNode();
  }

  update(): void {
    this.uiContext?.runScopedTask((): void => {
      this.content?.update(new PipSubtitleNodeData(PipSubtitleState.current));
    });
  }

  release(): void {
    this.content?.dispose();
    this.content = null;
    this.uiContext = null;
  }
}
