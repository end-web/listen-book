import { HdsTabs } from '@kit.UIDesignKit';
import { SliderGestureModifier } from '../utils/SliderGestureModifier';
import { HdsCompat } from '../utils/HdsCompat';
import { PlatformCompat } from '../utils/PlatformCompat';
import { AppColor, AppMaterial } from '../theme/Theme';

class ReaderBrightnessClip implements AttributeModifier<CommonAttribute> {
  applyNormalAttribute(node: CommonAttribute): void {
    if (PlatformCompat.floatingTabs) node.borderRadius(20, RenderStrategy.OFFSCREEN);
    else node.borderRadius(20);
    node.clip(true);
  }
}

@ComponentV2
export struct ReaderBrightnessBar {
  @Param value: number = -1;
  @Param barHeight: number = 280;
  @Param foreground: ResourceColor = $r('sys.color.font_primary');
  @Event onChange: (value: number, commit: boolean) => void = (): void => {};

  @Builder
  materialContent() {
    Stack().width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Stack() {
        if (HdsCompat.materialSupported) {
          HdsTabs({ barPosition: BarPosition.End, index: 0 }) {
            TabContent() { Column() }.height(this.barHeight).tabBar(this.materialContent())
          }
          .barMode(BarMode.Fixed).barHeight(this.barHeight).barOverlap(true)
          .barFloatingStyle({
            barWidth: { smallWidth: 40, mediumWidth: 40, largeWidth: 40 },
            systemMaterialEffect: HdsCompat.material,
            barSideMargin: 0, barBottomMargin: 0,
            gradientMask: { maskColor: '#00000000', maskHeight: this.barHeight },
            adaptToHandedness: false, thermoCtrl: true, barOpacity: 1
          })
          .scrollable(false).onContentWillChange((): boolean => false)
          .width(40).height(this.barHeight)
        } else {
          Row().width(40).height(this.barHeight).borderRadius(20)
            .attributeModifier(AppMaterial.modifier(AppMaterial.FloatingControl, AppColor.GlassSheetFallback))
        }
      }.width(40).height(this.barHeight)
        .attributeModifier(new ReaderBrightnessClip())
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      Column({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.sun_max')).fontSize(20).fontColor([this.foreground])
        Text(this.value < 0 ? $r('app.string.reader_brightness_auto') : `${Math.round(this.value * 100)}%`)
          .fontSize(10).height(16).fontColor(this.foreground).maxLines(1)
        Slider({ value: this.value < 0 ? 50 : this.value * 100,
          min: 0, max: 100, step: 1, direction: Axis.Vertical, reverse: true })
          .attributeModifier(new SliderGestureModifier(0, 100))
          .layoutWeight(1).width(48).blockSize({ width: 18, height: 18 }).trackThickness(4)
          .blockColor(AppColor.Brand).selectedColor(AppColor.Brand)
          .accessibilityText($r('app.string.reader_brightness'))
          .onChange((value: number, mode: SliderChangeMode): void => {
            this.onChange(value / 100, mode === SliderChangeMode.End || mode === SliderChangeMode.Click);
          })
        Button($r('app.string.reader_brightness_auto')).fontSize(11).height(32).width(44).padding(0)
          .fontColor(this.value < 0 ? AppColor.Brand : this.foreground)
          .backgroundColor(Color.Transparent).onClick((): void => this.onChange(-1, true))
      }.width(48).height(this.barHeight).padding({ top: 12, bottom: 4 })
    }.width(48).height(this.barHeight)
      .onTouch((event: TouchEvent): void => { event.stopPropagation(); })
  }
}
