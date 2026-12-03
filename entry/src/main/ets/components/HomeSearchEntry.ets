import { AppFont, AppMaterial, AppRadius, AppSpace, AppTheme } from '../theme/Theme';

@ComponentV2
export struct HomeSearchEntry {
  @Event onSearchTap: () => void = () => {};

  build() {
    Row({ space: AppSpace.Xs }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(17)
        .fontColor([AppTheme.IconSecondary])
        .width(17)
        .height(17)
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no')
      Text($r('app.string.search_placeholder'))
        .fontSize(AppFont.Body)
        .fontColor(AppTheme.TextTertiary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .width('100%')
    .height(40)
    .padding({ left: AppSpace.Sm, right: AppSpace.Sm })
    .borderRadius(AppRadius.Pill)
    .backgroundColor(Color.Transparent)
    .attributeModifier(AppMaterial.modifier(AppMaterial.InteractiveClean))
    .onClick(() => this.onSearchTap())
  }
}
