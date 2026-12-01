import { DesktopLyricAppearance, DesktopLyricState } from '../model/DesktopLyric';
import { DesktopLyricWindowService } from '../service/DesktopLyricWindowService';
import { AppColor, AppTheme } from '../theme/Theme';

class DesktopLyricColorOption {
  readonly color: string;
  readonly label: Resource;

  constructor(color: string, label: Resource) {
    this.color = color;
    this.label = label;
  }
}

@ComponentV2
export struct DesktopLyricSettings {
  @Event onDone: () => void = (): void => {};
  @Local appearance: DesktopLyricAppearance = DesktopLyricWindowService.instance.appearance;
  @Local state: DesktopLyricState = DesktopLyricWindowService.instance.state;
  private readonly colors: DesktopLyricColorOption[] = [
    new DesktopLyricColorOption('#000000', $r('app.string.desktop_lyric_black')),
    new DesktopLyricColorOption('#FFFFFF', $r('app.string.desktop_lyric_white')),
    new DesktopLyricColorOption('#222226', $r('app.string.desktop_lyric_gray')),
    new DesktopLyricColorOption('#FFF4DB', $r('app.string.desktop_lyric_cream')),
    new DesktopLyricColorOption('#FFC857', $r('app.string.desktop_lyric_gold')),
    new DesktopLyricColorOption('#8AE6C1', $r('app.string.desktop_lyric_mint')),
    new DesktopLyricColorOption('#8DBEFF', $r('app.string.desktop_lyric_blue')),
    new DesktopLyricColorOption('#D4AEFF', $r('app.string.desktop_lyric_purple')),
    new DesktopLyricColorOption('#F6A6BA', $r('app.string.desktop_lyric_pink'))
  ];

  aboutToAppear(): void {
    DesktopLyricWindowService.instance.loadAppearance().catch((): void => { this.showSaveError(); });
  }

  private save(): void {
    DesktopLyricWindowService.instance.saveAppearance().catch((): void => { this.showSaveError(); });
  }

  private showSaveError(): void {
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.desktop_lyric_style_failed') });
  }

  @Builder
  colorChoices(textColor: boolean) {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.colors, (option: DesktopLyricColorOption): void => {
        Button({ type: ButtonType.Circle }) {
          if ((textColor ? this.appearance.textColor : this.appearance.backgroundColor) === option.color) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(14)
              .fontColor([option.color === '#000000' || option.color === '#222226' ? '#FFFFFF' : '#000000'])
          }
        }.width(30).height(30).backgroundColor(option.color)
          .border({ width: 1, color: '#808080' }).margin({ right: 8, bottom: 8 })
          .accessibilityText(option.label)
          .id((textColor ? 'lyric-text-' : 'lyric-background-') + option.color.substring(1))
          .onClick((): void => {
            if (textColor) this.appearance.textColor = option.color;
            else this.appearance.backgroundColor = option.color;
            this.save();
          })
      }, (option: DesktopLyricColorOption): string => option.color)
    }.width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Row() {
          Text($r('app.string.desktop_lyric_style')).fontSize(18).fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.TextPrimary).layoutWeight(1)
          Button($r('app.string.common_ok')).fontSize(14).fontColor(AppColor.Brand)
            .backgroundColor(Color.Transparent).height(36).onClick((): void => { this.onDone(); })
        }.width('100%')
        Column({ space: 6 }) {
          Text($r('app.string.desktop_lyric_preview')).fontSize(12).fontColor(AppTheme.TextSecondary)
            .width('100%')
          Stack() {
            Text(this.state.text || $r('app.string.desktop_lyric_preview_text'))
              .fontSize(19).fontColor(this.appearance.textColor).textAlign(TextAlign.Center)
              .maxLines(3).width('100%').height('100%').padding(12)
              .backgroundColor(this.appearance.background())
          }.width('100%').height(92).backgroundColor('#8998A8').borderRadius(12).clip(true)
        }.width('100%')
        Text($r('app.string.desktop_lyric_adaptive_hint')).fontSize(12)
          .fontColor(AppTheme.TextSecondary).width('100%')
        Column({ space: 4 }) {
          Row() {
            Text($r('app.string.desktop_lyric_background_opacity')).fontSize(14)
              .fontColor(AppTheme.TextPrimary).layoutWeight(1)
            Text(`${this.appearance.backgroundOpacity}%`).fontSize(14).fontColor(AppColor.Brand)
          }.width('100%')
          Slider({ value: this.appearance.backgroundOpacity, min: 0, max: 100, step: 1 })
            .selectedColor(AppColor.Brand).blockColor(AppColor.Brand).width('100%')
            .id('lyric-background-opacity')
            .onChange((value: number, mode: SliderChangeMode): void => {
              this.appearance.backgroundOpacity = Math.round(value);
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.save();
            })
          Text($r('app.string.desktop_lyric_opacity_hint')).fontSize(12)
            .fontColor(AppTheme.TextSecondary).width('100%')
        }.width('100%')
        Column({ space: 8 }) {
          Text($r('app.string.desktop_lyric_text_color')).fontSize(14)
            .fontColor(AppTheme.TextPrimary).width('100%')
          this.colorChoices(true)
          Text($r('app.string.desktop_lyric_background_color')).fontSize(14)
            .fontColor(AppTheme.TextPrimary).width('100%')
          this.colorChoices(false)
        }.width('100%')
      }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 20 })
    }.width('100%').height('100%').scrollBar(BarState.Off).backgroundColor(AppTheme.Surface)
  }
}
