import { DesktopLyricSettings } from '../components/DesktopLyricSettings';
import { DesktopLyricAppearance, DesktopLyricState } from '../model/DesktopLyric';
import { DesktopLyricWindowService } from '../service/DesktopLyricWindowService';

@Entry
@ComponentV2
struct DesktopLyricPage {
  @Local state: DesktopLyricState = DesktopLyricWindowService.instance.state;
  @Local appearance: DesktopLyricAppearance = DesktopLyricWindowService.instance.appearance;

  aboutToAppear(): void {
    DesktopLyricWindowService.instance.attachUIContext(this.getUIContext());
  }

  aboutToDisappear(): void {
    DesktopLyricWindowService.instance.detachUIContext();
  }

  private settings(show: boolean): void {
    DesktopLyricWindowService.instance.showSettings(show).catch((): void => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.desktop_lyric_failed') });
    });
  }

  build() {
    Stack() {
      if (this.state.settingsOpen) {
        DesktopLyricSettings({ onDone: (): void => { this.settings(false); } })
      } else {
        Row({ space: 6 }) {
            Text(this.state.text || this.state.title).fontSize(18).fontWeight(FontWeight.Medium)
              .fontColor(this.appearance.textColor).maxLines(1)
              .textOverflow({ overflow: TextOverflow.MARQUEE }).layoutWeight(1)
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph(this.state.playing ? $r('sys.symbol.pause_fill') : $r('sys.symbol.play_fill'))
                .fontSize(18).fontColor([this.appearance.textColor])
            }.width(30).height(30).backgroundColor(Color.Transparent)
              .accessibilityText($r('app.string.desktop_lyric_play_pause'))
              .onClick((): void => { DesktopLyricWindowService.instance.onTogglePlayback?.(); })
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph($r('sys.symbol.gearshape')).fontSize(18).fontColor([this.appearance.textColor])
            }.width(30).height(30).backgroundColor(Color.Transparent)
              .id('desktop-lyric-settings').accessibilityText($r('app.string.desktop_lyric_style'))
              .onClick((): void => { this.settings(true); })
        }.width('100%').height('100%')
      }
    }.width('100%').height('100%')
      .padding({ left: this.state.insetLeft, right: this.state.insetRight,
        top: this.state.insetTop, bottom: this.state.insetBottom })
      .backgroundColor(this.appearance.background())
  }
}
