import { FrostedPageHeader } from './FrostedPageHeader';
import { ImmersiveCircleButton } from './ImmersiveCircleButton';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppFont, AppSpace, AppTheme } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';
import { AdaptiveLayout } from '../utils/AdaptiveLayout';

@ComponentV2
export struct CloudDriveFrame {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param pageTitle: ResourceStr = '';
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  @Local contentWidth: number = 0;
  @BuilderParam content: () => void = this.empty;
  @Param actionIcon: Resource | undefined = undefined;
  @Param actionLabel: Resource = $r('app.string.drive_manage');
  @Event onAction: () => void = (): void => {};
  @Builder empty() {}

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column() { this.content() }.width('100%').height('100%').padding({ top: this.headerHeight,
        left: AdaptiveLayout.readerGutter(this.contentWidth, 0, 0), right: AdaptiveLayout.readerGutter(this.contentWidth, 0, 0) })
      FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
        Row({ space: AppSpace.Sm }) {
          ImmersiveCircleButton({ icon: $r('sys.symbol.chevron_left'), label: $r('app.string.common_back'),
            diameter: 40, iconSize: 24, useMaterial: false, onPress: (): void => { this.navStack.pop(); } })
          Text(this.pageTitle).fontSize(AppFont.Title).fontWeight(FontWeight.Bold)
            .fontColor(AppTheme.TextPrimary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          if (this.actionIcon !== undefined) {
            ImmersiveCircleButton({ icon: this.actionIcon, label: this.actionLabel,
              diameter: 40, iconSize: 24, useMaterial: false, onPress: (): void => { this.onAction(); } })
          }
        }.width('100%').padding({ left: AdaptiveLayout.readerGutter(this.contentWidth, 0, 0) + AppSpace.Sm,
          right: AdaptiveLayout.readerGutter(this.contentWidth, 0, 0) + AppSpace.Md,
          top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm, bottom: AppSpace.Sm })
      }
    }.width('100%').height('100%').backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
      .onSizeChange((_old: SizeOptions, current: SizeOptions): void => { this.contentWidth = Number(current.width); })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
