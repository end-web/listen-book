import { PipSubtitleState } from '../model/PipSubtitle';
import { PipSubtitleService } from '../service/PipSubtitleService';
import { AVSessionService } from '../service/AVSessionService';
import { MembershipService } from '../service/MembershipService';
import { AppColor, AppTheme } from '../theme/Theme';

class PipSubtitleColor {
  color: string;
  label: Resource;

  constructor(color: string, label: Resource) {
    this.color = color;
    this.label = label;
  }
}

@ComponentV2
export struct PipSubtitleSettings {
  @Param available: boolean = true;
  @Local state: PipSubtitleState = PipSubtitleState.current;
  @Event onOpened: () => void = (): void => {};
  private readonly textColors: PipSubtitleColor[] = [
    new PipSubtitleColor('#FFFFFF', $r('app.string.desktop_lyric_white')),
    new PipSubtitleColor('#A8E6CF', $r('app.string.desktop_lyric_mint')),
    new PipSubtitleColor('#FFF4DB', $r('app.string.desktop_lyric_cream')),
    new PipSubtitleColor('#FFD166', $r('app.string.desktop_lyric_gold')),
    new PipSubtitleColor('#000000', $r('app.string.desktop_lyric_black'))
  ];
  private readonly backgroundColors: PipSubtitleColor[] = [
    new PipSubtitleColor('#000000', $r('app.string.desktop_lyric_black')),
    new PipSubtitleColor('#222226', $r('app.string.desktop_lyric_gray')),
    new PipSubtitleColor('#FFF4DB', $r('app.string.desktop_lyric_cream')),
    new PipSubtitleColor('#FFFFFF', $r('app.string.desktop_lyric_white'))
  ];

  aboutToAppear(): void {
    PipSubtitleService.instance.loadAppearance().catch((): void => this.showSaveError());
  }

  private showSaveError(): void {
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
  }

  private save(): void {
    PipSubtitleService.instance.saveAppearance().catch((): void => this.showSaveError());
  }

  private async toggle(): Promise<void> {
    const visible = !this.state.visible;
    if (visible && !await MembershipService.instance.hasCurrentEntitlement()) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.desktop_lyric_vip_required') });
      return;
    }
    const success = await AVSessionService.getInstance().setPipSubtitleVisible(this.getUIContext(), visible);
    if (success && visible) this.onOpened();
    else if (!success) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.pip_subtitle_failed') });
    }
  }

  @Builder
  colorOptions(colors: PipSubtitleColor[], foreground: boolean) {
    Row({ space: 12 }) {
      ForEach(colors, (option: PipSubtitleColor) => {
        Button({ type: ButtonType.Circle }) {
          if ((foreground ? this.state.textColor : this.state.backgroundColor) === option.color) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(16)
              .fontColor([option.color === '#000000' || option.color === '#222226' ? '#FFFFFF' : '#000000'])
          }
        }
        .width(36).height(36).backgroundColor(option.color)
        .border({ width: 1, color: AppTheme.TextTertiary }).accessibilityText(option.label)
        .onClick((): void => {
          if (foreground) this.state.textColor = option.color;
          else this.state.backgroundColor = option.color;
          this.save();
        })
      }, (option: PipSubtitleColor): string => option.color)
    }.width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Text($r('app.string.pip_subtitle_title')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.TextPrimary).width('100%')
        Text(PipSubtitleService.instance.supported() ? $r('app.string.pip_subtitle_hint') :
          $r('app.string.pip_subtitle_unsupported')).fontSize(13).fontColor(AppTheme.TextSecondary).width('100%')
        Column({ space: 8 }) {
          Text(this.state.title || $r('app.string.pip_subtitle_title')).fontSize(12)
            .fontColor(this.state.textColor).opacity(0.7).maxLines(1)
          Text(this.state.text || $r('app.string.desktop_lyric_preview_text'))
            .fontSize(this.state.fontSize).lineHeight(this.state.fontSize * 1.4)
            .fontColor(this.state.textColor).textAlign(TextAlign.Center).maxLines(4)
        }.width('100%').constraintSize({ minHeight: 130 }).padding(16)
          .backgroundColor(this.state.backgroundColor).borderRadius(16).clip(true)
        Row() {
          Text($r('app.string.reader_font_size')).fontSize(15).fontColor(AppTheme.TextPrimary).layoutWeight(1)
          Text(this.state.fontSize.toString()).fontSize(14).fontColor(AppTheme.TextSecondary)
        }.width('100%')
        Slider({ value: this.state.fontSize, min: 14, max: 32, step: 1 })
          .selectedColor(AppColor.Brand).blockColor(AppColor.Brand).width('100%')
          .onChange((size: number, mode: SliderChangeMode): void => {
            this.state.fontSize = size;
            if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.save();
            else PipSubtitleService.instance.refreshAppearance();
          })
        Text($r('app.string.desktop_lyric_text_color')).fontSize(15).fontColor(AppTheme.TextPrimary).width('100%')
        this.colorOptions(this.textColors, true)
        Text($r('app.string.desktop_lyric_background_color')).fontSize(15).fontColor(AppTheme.TextPrimary).width('100%')
        this.colorOptions(this.backgroundColors, false)
        Button(this.state.visible ? $r('app.string.pip_subtitle_hide') : $r('app.string.pip_subtitle_show'))
          .width('100%').height(44).fontColor('#FFFFFF').backgroundColor(AppColor.Brand)
          .enabled(PipSubtitleService.instance.supported() && !this.state.busy && (this.available || this.state.visible))
          .onClick((): void => { this.toggle(); }).id('pip-subtitle-toggle')
      }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 32 })
    }.width('100%').height('100%').scrollBar(BarState.Off)
  }
}
