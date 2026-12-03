import { AppFont, AppMaterial, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { ThemeIconRole } from '../theme/ThemeIcons';
import { ThemeIconComponent } from './ThemeIconComponent';

@ComponentV2
export struct HomeSearchEntry {
  @Event onSearchTap: () => void = () => {};

  build() {
    Row({ space: AppSpace.Xs }) {
      ThemeIconComponent({ role: ThemeIconRole.Search, symbol: $r('sys.symbol.magnifyingglass'),
        iconSize: 17, tint: AppTheme.IconSecondary })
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
