import { AppLocale } from '../utils/AppLocale';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { MedalService } from '../service/MedalService';
import { HdsCompat } from '../utils/HdsCompat';
import { AppRadius, AppSpace, AppFont, AppTheme } from '../theme/Theme';
import { ThemeBackgroundComponent } from '../components/ThemeBackgroundComponent';
import { AppBackgroundScene } from '../model/AppBackground';
import { AppBackgroundService } from '../service/AppBackgroundService';
import { AppAppearance } from '../model/AppAppearance';
import { HdsNavigation, HdsNavigationTitleMode } from '@kit.UIDesignKit';
import { WindowUtils } from '../utils/WindowUtils';
import { AuthService } from '../service/AuthService';
import { pasteboard } from '@kit.BasicServicesKit';
import { CommunityGroupService } from '../service/CommunityGroupService';
import { AccountAvatar } from '../components/AccountAvatar';
import { MembershipSubscriptionPage, MEMBERSHIP_BACKGROUND_TOP } from './MembershipSubscriptionPage';
import { MembershipState } from '../model/MembershipState';
import { MembershipBadge } from '../components/MembershipBadge';
import { MembershipService } from '../service/MembershipService';
import { VipFeatureBadge } from '../components/VipFeatureBadge';

class ProfileItem {
  icon: Resource;
  label: ResourceStr;
  id: string;
  iconBg: ResourceColor;
  /** 副标题,如公众号说明、群号;空时不占位 */
  subtitle: ResourceStr;

  constructor(icon: Resource, label: ResourceStr, id: string, iconBg: ResourceColor, subtitle: ResourceStr = '') {
    this.icon = icon;
    this.label = label;
    this.id = id;
    this.iconBg = iconBg;
    this.subtitle = subtitle;
  }

}

const SOURCE_ITEMS: ProfileItem[] = [
  new ProfileItem($r('sys.symbol.doc_text_badge_arrow_up'), $r('app.string.profile_local_import'), 'import', '#34C759'),
  new ProfileItem($r('sys.symbol.doc_text_badge_arrow_up'), $r('app.string.booklist_import'), 'bookListImport', '#69977A'),
  new ProfileItem($r('sys.symbol.doc_text'), $r('app.string.booklist_export'), 'bookListExport', '#4E8FC6')
];

const CONTENT_ITEMS: ProfileItem[] = [
  new ProfileItem($r('sys.symbol.medal'), $r('app.string.achievement_title'), 'achievements', '#E6A23C'),
  new ProfileItem($r('sys.symbol.star_fill'), $r('app.string.membership_title'), 'membership', '#AD78B8')
];

const SETTINGS_ITEMS: ProfileItem[] = [
  new ProfileItem($r('sys.symbol.gearshape'), $r('app.string.reader_settings'), 'settings', '#8E8E93'),
  new ProfileItem($r('sys.symbol.book'), $r('app.string.reading_settings_title'), 'readingSettings',
    '#4E8FC6'),
  new ProfileItem($r('sys.symbol.square_grid_2x2'), $r('app.string.plugin_management'), 'pluginManagement',
    '#69977A'),
  new ProfileItem($r('sys.symbol.person_fill'), $r('app.string.jianjian_settings_title'),
    'jianjianSettings', '#D47D96')
];

const SYSTEM_ITEMS: ProfileItem[] = [
  new ProfileItem($r('sys.symbol.bookshelf'), $r('app.string.rule_source_title'), 'ruleSources',
    '#C98B4B'),
  new ProfileItem($r('sys.symbol.doc_text'), $r('app.string.log_title'), 'logs', '#0A84FF'),
  new ProfileItem($r('sys.symbol.info_circle'), $r('app.string.localized_about_page_002'), 'about', '#0A59F7')
];

const SUPPORT_ITEMS: ProfileItem[] = [
  new ProfileItem($r('sys.symbol.qrcode'), $r('app.string.profile_wechat_title'), 'wechat',
    '#07C160', $r('app.string.profile_wechat_desc')),
  new ProfileItem($r('sys.symbol.person_2'), $r('app.string.profile_community_group'), 'community',
    '#D68F5A', $r('app.string.about_community_group_number'))
];
const ROW_INDENT: number = AppSpace.Md;
const MINI_TITLE_BAR_HEIGHT: number = 56;

@ComponentV2
export struct ProfilePage {
  @Local appearance: AppAppearance = AppAppearance.current;
  @Local appBackgrounds: AppBackgroundService = AppBackgroundService.instance;
  @Param navStack: NavPathStack = new NavPathStack();
  @Param active: boolean = true;
  @Event onScrollerReady: (scroller: Scroller) => void = () => {};
  @Event onContentScroll: (offset: number, state: ScrollState) => void = () => {};
  @Local medalService: MedalService = MedalService.instance;
  @Local auth: AuthService = AuthService.instance;
  @Local membership: MembershipState = MembershipState.current;
  @Local showMembership: boolean = false;

  private scrollScroller: Scroller = new Scroller();
  private alive: boolean = false;
  private servicesStarted: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.onScrollerReady(this.scrollScroller);
    this.startServices();
  }

  aboutToDisappear(): void { this.alive = false; }

  @Monitor('active')
  private startServices(): void {
    if (!this.alive || !this.active || this.servicesStarted) return;
    const context = this.getUIContext().getHostContext();
    if (context) {
      this.servicesStarted = true;
      this.auth.restore(context);
      this.medalService.init(context).catch((error: Error): void => {
        console.warn(`[ProfilePage] medals unavailable: ${error.message}`);
      });
    }
  }

  private hasAppBackground(): boolean {
    if (AppTheme.resolve().custom) return AppTheme.pageBackground('profile').mode !== 'theme';
    if (!this.appearance.useLegacyThemeOverrides) return false;
    return this.appBackgrounds.revision >= 0 &&
      this.appBackgrounds.resolve(AppBackgroundScene.Profile).preset !== 'theme';
  }

  private async openJianjianSettings(): Promise<void> {
    const entitled = await MembershipService.instance.hasCurrentEntitlement();
    if (this.alive) {
      if (entitled) {
        this.navStack.pushPathByName('jianjianSettings', '');
      } else {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.membership_feature_required') });
        this.showMembership = true;
      }
    }
  }

  private onItemTap(id: string): void {
    if (id === 'import') {
      this.navStack.pushPathByName('import', '');
    } else if (id === 'bookListImport' || id === 'bookListExport') {
      this.navStack.pushPathByName(id, '');
    } else if (id === 'cloudDrives') {
      this.navStack.pushPathByName('cloudDrives', '');
    } else if (id === 'guide') {
      this.navStack.pushPathByName('guide', '');
    } else if (id === 'logs') {
      this.navStack.pushPathByName('logs', '');
    } else if (id === 'achievements') {
      this.navStack.pushPathByName('achievements', '');
    } else if (id === 'account') {
      this.navStack.pushPathByName('account', '');
    } else if (id === 'settings') {
      this.navStack.pushPathByName('settings', '');

    } else if (id === 'readingSettings') {
      this.navStack.pushPathByName('readingSettings', '');
    } else if (id === 'pluginManagement') {
      this.navStack.pushPathByName('pluginManagement', '');
    } else if (id === 'hicar') {
      this.navStack.pushPathByName('hicar', '');
    } else if (id === 'jianjianSettings') {
      this.openJianjianSettings();
    } else if (id === 'membership') {
      this.navStack.pushPathByName('membership', '');
    } else if (id === 'ruleSources') {
      this.navStack.pushPathByName('ruleSources', '');
    } else if (id === 'about') {
      this.navStack.pushPathByName('about', '');
    } else if (id === 'wechat') {
      this.copyWechatName();
    } else if (id === 'community') {
      this.openCommunityGroup();
    }
  }

  private copyWechatName(): void {
    try {
      const name = this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.profile_wechat_name').id);
      if (!name) return;
      pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, name)).then(() => {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.profile_wechat_copied') });
      }).catch(() => {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.profile_wechat_copy_failed') });
      });
    } catch (_error) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.profile_wechat_copy_failed') });
    }
  }

  private async openCommunityGroup(): Promise<void> {
    const opened = await CommunityGroupService.open(this.getUIContext().getHostContext());
    if (!opened) {
      this.getUIContext().getPromptAction().showToast({
        message: $r('app.string.community_group_open_failed'),
        duration: 2000
      });
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      ThemeBackgroundComponent({ appScene: AppBackgroundScene.Profile })

      HdsNavigation() {
        Scroll(this.scrollScroller) {
          Column({ space: AppSpace.Lg }) {
            this.buildAccountCard()
            this.buildGroup(SOURCE_ITEMS)
            this.buildGroup(SETTINGS_ITEMS)
            this.buildGroup(CONTENT_ITEMS)
            this.buildGroup(SYSTEM_ITEMS)
            this.buildGroup(SUPPORT_ITEMS, AppLocale.text($r('app.string.localized_profile_page_001')))
          }
          .width('100%')
          .padding({
            left: AppSpace.Md,
            right: AppSpace.Md,
            top: WindowUtils.getStatusBarHeightVp() + MINI_TITLE_BAR_HEIGHT + AppSpace.Sm,
            bottom: WindowUtils.getFloatingTabBottomVp()
          })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .onDidScroll((_x: number, y: number, state: ScrollState): void => this.onContentScroll(y, state))
        .edgeEffect(EdgeEffect.Spring)
        .backgroundColor(Color.Transparent)
        .align(Alignment.Top)
      }
      .mode(NavigationMode.Stack)
      .titleBar({
        avoidLayoutSafeArea: true,
        content: {
          title: {
            mainTitle: AppLocale.text($r('app.string.bottom_tab_icon_profile'))
          }
        },
        style: {
          scrollEffectOpts: {
            scrollEffectType: HdsCompat.scrollEffect
          },
          originalStyle: {
            backgroundStyle: {
              backgroundColor: Color.Transparent
            },
            contentStyle: {
              titleStyle: {
                mainTitleColor: AppTheme.TextPrimary
              }
            }
          },
          scrollEffectStyle: {
            backgroundStyle: {
              backgroundColor: Color.Transparent
            },
            contentStyle: {
              titleStyle: {
                mainTitleColor: AppTheme.TextPrimary
              }
            }
          },
          systemMaterialEffect: HdsCompat.material
        }
      })
      .titleMode(HdsNavigationTitleMode.MINI)
      .hideBackButton(true)
      .bindToScrollable([this.scrollScroller])
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

  }

  @Builder
  buildAccountCard() {
    Column() {
      Row({ space: 14 }) {
        AccountAvatar({ uri: this.auth.avatarUri, avatarSize: 56 })
        Column({ space: 4 }) {
          Row({ space: 6 }) {
            Text(this.auth.isLoggedIn ? (this.auth.nickName || $r('app.string.hw_auth_account_title')) :
              $r('app.string.hw_auth_login_title'))
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.auth.isLoggedIn ? this.membership.nameColor : AppTheme.TextPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
            if (this.membership.displayActive) {
              MembershipBadge({ productId: this.membership.displayProductId, badgeHeight: 24, compact: true,
                showLabel: false }).flexShrink(0)
            }
          }.width('100%').alignItems(VerticalAlign.Center)
          if (this.membership.displayActive) {
            Row({ space: 4 }) {
              if (this.auth.isLoggedIn && this.medalService.ready && this.medalService.accountId === this.auth.openID) {
                Text($r('app.string.profile_usage_level', this.medalService.usageLevel()))
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#B88935')
                  .maxLines(1)
                  .flexShrink(0)
                Text(this.medalService.usageLevelName())
                  .fontSize(12)
                  .fontColor('#B88935')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)
              }
            }.alignItems(VerticalAlign.Center).constraintSize({ maxWidth: '100%' })
          }
          if (!this.auth.isLoggedIn) {
            Text($r('app.string.hw_auth_login_desc'))
              .fontSize(AppFont.Caption)
              .fontColor(AppTheme.TextTertiary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .layoutWeight(1)
        .constraintSize({ minHeight: 56 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Start)

        if (this.auth.logging || this.auth.restoring) {
          InfinityLoadingIndicator({ indicatorSize: 24 })
            .accessibilityText($r('app.string.hw_auth_processing'))
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: AppSpace.Sm, right: ROW_INDENT, top: 20, bottom: 20 })
      .enabled(!this.auth.logging && !this.auth.restoring)
      .onClick(() => {
        this.navStack.pushPathByName('account', '');
      })
      if (MembershipState.featureEnabled) {
        Divider().strokeWidth(0.5)
          .color(this.hasAppBackground() ? $r('app.color.profile_background_divider') : AppTheme.Divider)
          .margin({ left: 20, right: 20 })
        Row({ space: 12 }) {
        Text($r('app.string.membership_entry_desc')).fontSize(AppFont.Body)
          .fontColor(AppTheme.TextSecondary).layoutWeight(1).maxLines(2)
        Button($r('app.string.membership_subscription_title'))
          .height(32).fontSize(13).padding({ left: 14, right: 14 }).flexShrink(0).backgroundColor('#D5B887').fontColor('#55432C')
          .fontWeight(FontWeight.Medium).onClick((): void => { this.showMembership = true; })
        }.width('100%').padding({ left: 20, right: 20, top: 14, bottom: 14 })
      }
    }.width('100%')
    // 自选背景仅降低底色不透明度，前景内容与跟随主题时的卡片外观独立保留。
    .backgroundColor(this.hasAppBackground() ? $r('app.color.profile_background_surface') : AppTheme.Surface)
    .backgroundImage(this.hasAppBackground() && !AppTheme.resolve().custom ? undefined :
      AppTheme.resolve(this.appearance.themeBundleId).visual.background.profileCardImage)
    .backgroundImageSize(ImageSize.Cover)
    .backgroundImagePosition(Alignment.Center)
    .borderRadius(AppRadius.Lg).clip(true)
    .bindSheet($$this.showMembership, this.membershipSheet(), {
      height: '90%', detents: ['90%', '45%', SheetSize.LARGE], preferType: SheetType.BOTTOM, showClose: false, dragBar: true,
      backgroundColor: MEMBERSHIP_BACKGROUND_TOP
    })
  }

  @Builder
  membershipSheet() {
    MembershipSubscriptionPage({ navStack: this.navStack, inSheet: true,
      onClose: (): void => { this.showMembership = false; } })
  }

  @Builder
  buildGroup(items: ProfileItem[], title: string = '') {
    Column() {
      if (title.length > 0) {
        Text(title)
          .fontSize(AppFont.Body)
          .fontColor(AppTheme.TextTertiary)
          .padding({ left: AppSpace.Sm, bottom: AppSpace.Xs })
      }

      Column() {
        ForEach(items, (item: ProfileItem, index: number) => {
          this.buildRow(item)
          if (index < items.length - 1) {
            Divider()
              .strokeWidth(0.5)
              .color(this.hasAppBackground() ? $r('app.color.profile_background_divider') : AppTheme.Divider)
              .margin({ left: ROW_INDENT + 28 + AppSpace.Sm })
          }
        }, (item: ProfileItem) => item.id)
      }
      .width('100%')
      .backgroundColor(this.hasAppBackground() ? $r('app.color.profile_background_surface') :
        AppTheme.resolve(this.appearance.themeBundleId).visual.colors.profileMenuSurface ?? AppTheme.Surface)
      .borderRadius(AppRadius.Lg)
      .clip(true)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  buildRow(item: ProfileItem) {
    Row({ space: AppSpace.Sm }) {
      Stack() {
        SymbolGlyph(item.icon)
          .fontSize(18)
          .fontColor([Color.White])
      }
      .width(28)
      .height(28)
      .backgroundColor(item.iconBg)
      .borderRadius(7)

      Column({ space: 2 }) {
        Row({ space: 6 }) {
          Text(item.label)
            .fontSize(AppFont.BodyL)
            .fontColor(AppTheme.TextPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
          if (item.id === 'jianjianSettings') {
            VipFeatureBadge()
          }
          if (item.id === 'achievements' && this.auth.isLoggedIn && this.medalService.ready &&
            this.medalService.selectedMedalId !== '') {
            Image(this.medalService.selected()?.badge)
              .width(20).height(20).objectFit(ImageFit.Contain).flexShrink(0)
              .accessibilityText(this.medalService.selected()?.name ?? $r('app.string.account_medal_list'))
          }
        }.width('100%').alignItems(VerticalAlign.Center)
        if (typeof item.subtitle !== 'string' || item.subtitle.length > 0) {
          Text(item.subtitle)
            .fontSize(AppFont.Caption)
            .fontColor(AppTheme.TextTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(24).fontColor([AppTheme.TextTertiary])
        .width(24).height(24)
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    }
    .width('100%')
    .padding({
      left: ROW_INDENT,
      right: ROW_INDENT,
      top: AppSpace.Sm,
      bottom: AppSpace.Sm
    })
    .constraintSize({ minHeight: 56 })
    .onClick(() => this.onItemTap(item.id))
    .id(`profile-${item.id}`)
  }
}
