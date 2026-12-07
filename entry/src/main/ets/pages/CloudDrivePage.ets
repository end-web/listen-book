import { CloudDriveFrame } from '../components/CloudDriveFrame';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { CloudDriveMount, CloudDriveRoute, CLOUD_DRIVE_OPTIONS, CloudDriveProviderOption } from '../model/CloudDrive';
import { CloudDriveStore } from '../service/clouddrive/CloudDriveStore';
import { CloudDriveService } from '../service/clouddrive/CloudDriveService';
import { HomeRecommendationDataSource } from '../utils/HomeRecommendationDataSource';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';

@ComponentV2
export struct CloudDrivePage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Local loading: boolean = true;
  @Local count: number = 0;
  @Local message: ResourceStr = '';
  private data: HomeRecommendationDataSource<CloudDriveMount> = new HomeRecommendationDataSource<CloudDriveMount>();

  aboutToAppear(): void { this.load(); }

  private async load(): Promise<void> {
    this.loading = true;
    this.message = '';
    try {
      const mounts = await CloudDriveStore.instance.mounts();
      this.data.setItems(mounts);
      this.count = mounts.length;
    } catch (error) { this.message = error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }
    finally { this.loading = false; }
  }

  private providerName(mount: CloudDriveMount): ResourceStr {
    return CLOUD_DRIVE_OPTIONS.find((item: CloudDriveProviderOption): boolean => item.id === mount.provider)?.title ?? mount.provider;
  }

  private open(mount: CloudDriveMount): void {
    const route = new CloudDriveRoute(); route.mountId = mount.id; route.parent = mount.root;
    this.navStack.pushPathByName('cloudDriveFiles', route, (): void => { this.load(); });
  }

  private remove(mount: CloudDriveMount): void {
    this.getUIContext().showAlertDialog({ title: $r('app.string.drive_remove'), message: $r('app.string.drive_remove_hint'),
      primaryButton: { value: $r('app.string.common_cancel'), action: (): void => {} },
      secondaryButton: { value: $r('app.string.drive_remove'), action: (): void => {
        CloudDriveService.instance.remove(mount.id).then((): void => { this.load(); })
          .catch((error: Error): void => { this.message = error.message; });
      } } });
  }

  @Builder menu(mount: CloudDriveMount) {
    Menu() {
      MenuItem({ content: $r('app.string.drive_reauthorize') }).onClick((): void => {
        this.navStack.pushPathByName('cloudDriveAdd', mount.id, (): void => { this.load(); });
      })
      MenuItem({ content: $r('app.string.drive_remove') }).onClick((): void => { this.remove(mount); })
    }
  }

  build() {
    CloudDriveFrame({ navStack: this.navStack, pageTitle: $r('app.string.drive_title'), actionIcon: $r('sys.symbol.plus'),
      actionLabel: $r('app.string.drive_add'), onAction: (): void => {
        this.navStack.pushPathByName('cloudDriveAdd', '', (): void => { this.load(); });
      } }) {
      if (this.loading) {
        Column() { InfinityLoadingIndicator({ indicatorSize: 32 }) }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.message || this.count === 0) {
        Column({ space: AppSpace.Md }) {
          SymbolGlyph($r('sys.symbol.cloud')).fontSize(52).fontColor([AppColor.Brand])
          Text(this.message || $r('app.string.drive_empty')).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary).textAlign(TextAlign.Center)
          if (this.message) {
            Button($r('app.string.drive_retry')).fontColor(AppColor.Brand).backgroundColor(SecondaryPageTheme.surface())
              .onClick((): void => { this.load(); })
          }
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding(AppSpace.Xl)
      } else {
        List({ space: AppSpace.Sm }) {
          LazyForEach(this.data, (mount: CloudDriveMount): void => {
            ListItem() {
              Row({ space: AppSpace.Md }) {
                SymbolGlyph($r('sys.symbol.cloud')).fontSize(28).fontColor([AppColor.Brand])
                Column({ space: AppSpace.Xs }) {
                  Text(mount.name).fontSize(AppFont.BodyL).fontWeight(FontWeight.Medium).fontColor(AppTheme.TextPrimary).maxLines(1)
                  Text(this.providerName(mount)).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary)
                  Text(mount.root.path).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).maxLines(1)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start).onClick((): void => { this.open(mount); })
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.more')).fontSize(22).fontColor([AppTheme.TextSecondary])
                }.width(40).height(40).backgroundColor(Color.Transparent).accessibilityText($r('app.string.drive_manage'))
                  .bindMenu(this.menu(mount))
              }.width('100%').height(100).padding(AppSpace.Md).backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
            }.onClick((): void => { this.open(mount); })
          }, (mount: CloudDriveMount): string => mount.id)
        }.width('100%').constraintSize({ maxWidth: 760 }).height('100%').scrollBar(BarState.Off)
          .padding({ left: AppSpace.Md, right: AppSpace.Md }).contentStartOffset(AppSpace.Md)
          .contentEndOffset(WindowUtils.getBottomSafeVp() + AppSpace.Xl)
      }
    }
  }
}
