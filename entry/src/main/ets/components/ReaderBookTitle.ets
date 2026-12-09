import { HdsTabs } from '@kit.UIDesignKit';
import { HdsCompat } from '../utils/HdsCompat';
import { PlatformCompat } from '../utils/PlatformCompat';

const BOOK_TITLE_CAPSULE_HEIGHT: number = 40;

class ReaderBookTitleClip implements AttributeModifier<CommonAttribute> {
  applyNormalAttribute(node: CommonAttribute): void {
    const radius = BOOK_TITLE_CAPSULE_HEIGHT / 2;
    if (PlatformCompat.floatingTabs) node.borderRadius(radius, RenderStrategy.OFFSCREEN);
    else node.borderRadius(radius);
    node.clip(true);
  }
}

@ComponentV2
export struct ReaderBookTitle {
  @Param title: string = '';
  @Local capsuleWidth: number = 0;

  @Builder
  private materialContent(): void {
    Stack().width('100%').height('100%')
  }

  @Builder
  private materialBackground(): void {
    if (HdsCompat.materialSupported) {
      HdsTabs({ barPosition: BarPosition.End, index: 0 }) {
        TabContent() { Column() }.height(BOOK_TITLE_CAPSULE_HEIGHT).tabBar(this.materialContent())
      }
      .barMode(BarMode.Fixed).barHeight(BOOK_TITLE_CAPSULE_HEIGHT).barOverlap(true)
      .barFloatingStyle({
        barWidth: { smallWidth: this.capsuleWidth, mediumWidth: this.capsuleWidth, largeWidth: this.capsuleWidth },
        systemMaterialEffect: HdsCompat.material,
        barSideMargin: 0, barBottomMargin: 0,
        gradientMask: { maskColor: '#00000000', maskHeight: BOOK_TITLE_CAPSULE_HEIGHT },
        adaptToHandedness: false, thermoCtrl: true, barOpacity: 1
      })
      .scrollable(false).onContentWillChange((): boolean => false)
      .width(this.capsuleWidth).height(BOOK_TITLE_CAPSULE_HEIGHT).position({ x: 0, y: 0 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
    } else {
      Row().width(this.capsuleWidth).height(BOOK_TITLE_CAPSULE_HEIGHT).position({ x: 0, y: 0 })
        .backgroundColor($r('sys.color.comp_background_primary')).backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
        .border({ width: 0.5, color: $r('sys.color.comp_divider'), radius: BOOK_TITLE_CAPSULE_HEIGHT / 2 })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    }
  }

  build() {
    Row() {
      if (this.title.length > 0) {
        Row() {
          if (this.capsuleWidth > 0) {
            this.materialBackground()
          }
          Text(this.title)
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding({ left: 14, right: 14 })
        }
        .height(BOOK_TITLE_CAPSULE_HEIGHT).constraintSize({ maxWidth: '100%' })
        .attributeModifier(new ReaderBookTitleClip())
        .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions): void => {
          this.capsuleWidth = Number(newSize.width);
        })
      }
    }
    .hitTestBehavior(HitTestMode.None)
  }
}
