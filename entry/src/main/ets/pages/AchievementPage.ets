import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { MEDALS, MedalAward, MedalDefinition } from '../model/Medal';
import { MedalService } from '../service/MedalService';
import { AuthService } from '../service/AuthService';
import { ProfileMenuDestination } from '../components/ProfileMenuDestination';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { AppTheme, AppColor, AppFont, AppRadius, AppSpace } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';
import { common, sendableContextManager } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { ReadingJourneyService, ReadingJourneySummary } from '../service/ReadingJourneyService';
import { StatsService } from '../service/StatsService';
import { ReadingExcerptService } from '../service/text/ReadingExcerptService';
import { ReadingExcerptSummary } from '../model/ReadingExcerpt';
import { ReadingExcerptShareService, ReadingPaperShareContent } from '../service/text/ReadingExcerptShareService';
import { ReadingPaper } from '../theme/ReadingPaper';

@ComponentV2
export struct AchievementPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  @Local auth: AuthService = AuthService.instance;
  @Local medalService: MedalService = MedalService.instance;
  @Local medalBusy: boolean = false;
  @Local journey: ReadingJourneySummary = new ReadingJourneySummary();
  @Local excerptSummary: ReadingExcerptSummary = new ReadingExcerptSummary();
  @Local journeyReady: boolean = false;
  @Local journeyFailed: boolean = false;
  @Local focusedMedal: MedalDefinition | undefined = undefined;
  @Local celebrationOpacity: number = 0;
  @Local celebrationScale: number = 0.92;
  private alive: boolean = false;
  private shareController: systemShare.ShareController | undefined = undefined;
  private dismissShare = (): void => {
    if (this.shareController) this.shareController.off('dismiss', this.dismissShare);
    this.shareController = undefined;
    if (this.alive) this.medalBusy = false;
  };
  private readonly medals: MedalDefinition[] = MEDALS;

  private awardDateLabel(id: string): ResourceStr {
    const award = this.medalService.awards.find((value: MedalAward): boolean => value.medalId === id);
    if (award === undefined) return $r('app.string.medal_locked');
    if (award.historical || award.unlockedAt <= 0) return $r('app.string.medal_historical_date');
    const date = new Date(award.unlockedAt);
    const formatted = `${date.getFullYear()}.${String(date.getMonth() + 1).padStart(2, '0')}.${String(date.getDate()).padStart(2, '0')}`;
    return $r('app.string.medal_obtained_date', formatted);
  }

  private async loadMedals(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.medalBusy) return;
    this.medalBusy = true;
    try {
      await this.medalService.init(context);
      await this.medalService.refreshUnlocks(true);
    } catch (_error) {
      this.toast($r('app.string.medal_load_failed'));
    } finally {
      this.medalBusy = false;
    }
  }

  private async chooseMedal(item: MedalDefinition): Promise<void> {
    if (!this.auth.isLoggedIn || !this.medalService.ready || this.medalBusy) return;
    this.focusedMedal = item;
    const unlocked = this.medalService.isUnlocked(item.id);
    const wearing = this.medalService.selectedMedalId === item.id;
    const award = this.medalService.awards.find((value: MedalAward): boolean => value.medalId === item.id);
    let message: ResourceStr = $r('app.string.account_national_day_medal_date');
    if (item.hours > 0) {
      if (!unlocked) {
        const minutes = Math.max(1, Math.ceil((item.hours * 3600 - this.medalService.totalSeconds) / 60));
        message = $r('app.string.medal_remaining', item.hours, Math.floor(minutes / 60), minutes % 60);
      } else if (award?.historical) {
        message = $r('app.string.medal_historical', item.hours);
      } else if (award !== undefined) {
        const date = new Date(award.unlockedAt);
        message = $r('app.string.medal_awarded_date', item.hours,
          `${date.getFullYear()}.${String(date.getMonth() + 1).padStart(2, '0')}.${String(date.getDate()).padStart(2, '0')}`);
      }
    }
    this.medalBusy = true;
    try {
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: item.name,
        message,
        buttons: unlocked ? [
          { text: $r('app.string.medal_close'), color: AppTheme.TextSecondary },
          { text: wearing ? $r('app.string.medal_unequip') : $r('app.string.medal_equip'), color: AppColor.Brand }
        ] : [{ text: $r('app.string.medal_close'), color: AppColor.Brand }]
      });
      if (unlocked && result.index === 1 && this.auth.isLoggedIn) {
        await this.medalService.equipMedal(wearing ? '' : item.id);
        this.toast(wearing ? $r('app.string.medal_unequipped') : $r('app.string.medal_equipped'));
      }
    } catch (_error) {
      this.toast($r('app.string.medal_save_failed'));
    } finally {
      this.medalBusy = false;
    }
  }

  aboutToAppear(): void {
    this.alive = true;
    const context = this.getUIContext().getHostContext();
    if (context) this.auth.restore(context);
    this.loadMedals();
    this.loadJourney();
  }

  aboutToDisappear(): void { this.alive = false; this.dismissShare(); }

  private async loadJourney(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    this.journeyFailed = false;
    try {
      await StatsService.init(context);
      const stats = await StatsService.getStatsBundle(7, ReadingJourneyService.hiddenBooks());
      const excerpts = await ReadingExcerptService.summary(context);
      if (!this.alive) return;
      this.journey = ReadingJourneyService.summarize(stats);
      this.excerptSummary = excerpts;
      this.journeyReady = true;
    } catch (_error) { if (this.alive) this.journeyFailed = true; }
  }

  private heroMedal(): MedalDefinition {
    if (this.focusedMedal) return this.focusedMedal;
    const earned = this.medals.filter((medal: MedalDefinition): boolean => this.medalService.isUnlocked(medal.id));
    return earned.length > 0 ? earned[earned.length - 1] : this.medals[0];
  }

  private nextMedal(): MedalDefinition | undefined {
    return this.medals.find((medal: MedalDefinition): boolean => !this.medalService.isUnlocked(medal.id));
  }

  private celebrate(): void {
    this.getUIContext().animateTo({ duration: 650, curve: Curve.EaseOut }, (): void => {
      this.celebrationOpacity = 1;
      this.celebrationScale = 1;
    });
  }

  private async shareMedal(): Promise<void> {
    const medal = this.heroMedal();
    const award = this.medalService.awards.find((item: MedalAward): boolean => item.medalId === medal.id);
    const host = this.getUIContext().getHostContext();
    if (!host || !award || this.medalBusy) return;
    const context: common.UIAbilityContext = sendableContextManager.convertToUIAbilityContext(
      sendableContextManager.convertFromContext(host));
    const card = new ReadingPaperShareContent();
    card.heading = context.resourceManager.getStringSync($r('app.string.journey_share_heading').id);
    card.date = award.historical || award.unlockedAt <= 0 ?
      context.resourceManager.getStringSync($r('app.string.medal_historical_date').id) : ReadingPaper.date(award.unlockedAt);
    card.title = context.resourceManager.getStringSync(medal.name.id);
    card.author = context.resourceManager.getStringSync($r('app.string.journey_medal_hours').id, medal.hours);
    card.text = context.resourceManager.getStringSync(ReadingJourneyService.medalStory(medal.hours).id);
    card.art = medal.image;
    this.medalBusy = true;
    try {
      const paths = await ReadingExcerptShareService.paperCards(context, card, (): boolean => !this.alive);
      if (!this.alive) return;
      this.shareController = ReadingExcerptShareService.imageController(paths, card.title);
      this.shareController.on('dismiss', this.dismissShare);
      await this.shareController.show(context, { selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DETAIL });
    } catch (_error) {
      this.dismissShare();
      if (this.alive) this.toast($r('app.string.reader_excerpt_share_failed'));
    }
  }

  @Builder
  private journeyHero() {
    Column({ space: 16 }) {
      Text($r('app.string.journey_gallery_heading')).fontSize(13).letterSpacing(2).fontColor(AppTheme.TextSecondary)
      Image(this.heroMedal().image).width(120).height(120).objectFit(ImageFit.Contain)
        .grayscale(this.medalService.isUnlocked(this.heroMedal().id) ? 0 : 1)
        .opacity(this.medalService.isUnlocked(this.heroMedal().id) ?
          (this.medalService.newAwardCount > 0 ? this.celebrationOpacity : 1) : 0.45)
        .scale({ x: this.medalService.newAwardCount > 0 ? this.celebrationScale : 1,
          y: this.medalService.newAwardCount > 0 ? this.celebrationScale : 1 })
      Text(this.medalService.isUnlocked(this.heroMedal().id) ? this.heroMedal().name : $r('app.string.journey_first_medal'))
        .fontSize(25).fontWeight(FontWeight.Medium).fontColor(AppTheme.TextPrimary).textAlign(TextAlign.Center)
      Text(this.medalService.isUnlocked(this.heroMedal().id) ? ReadingJourneyService.medalStory(this.heroMedal().hours) :
        $r('app.string.journey_beginning')).fontSize(16).lineHeight(27).fontColor(AppTheme.TextSecondary)
        .textAlign(TextAlign.Center).width('100%')
      if (this.medalService.newAwardCount > 0) {
        Text($r('app.string.journey_new_medal')).fontSize(14).fontColor(AppColor.Brand)
          .opacity(this.celebrationOpacity).scale({ x: this.celebrationScale, y: this.celebrationScale })
          .onAppear((): void => this.celebrate())
      }
      if (this.medalService.isUnlocked(this.heroMedal().id)) {
        Text(this.awardDateLabel(this.heroMedal().id)).fontSize(12).fontColor(AppTheme.TextTertiary)
        Button($r('app.string.journey_share_card')).fontSize(14).fontColor(AppColor.Brand)
          .backgroundColor(AppColor.BrandSoft).enabled(!this.medalBusy).onClick((): void => { this.shareMedal(); })
      }
      if (this.nextMedal()) { this.nextMilestone(this.nextMedal()!) }
      else {
        Text($r('app.string.journey_all_medals')).fontSize(13).lineHeight(23).fontColor(AppTheme.TextSecondary)
          .textAlign(TextAlign.Center)
      }
    }.width('100%').padding(24).backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
  }

  @Builder
  private nextMilestone(medal: MedalDefinition) {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text($r('app.string.journey_next')).fontSize(12).fontColor(AppTheme.TextSecondary)
        Text(medal.name).fontSize(13).fontColor(AppTheme.TextPrimary).layoutWeight(1).textAlign(TextAlign.End)
      }.width('100%')
      Progress({ value: Math.min(this.medalService.totalSeconds, medal.hours * 3600), total: medal.hours * 3600,
        type: ProgressType.Linear }).color(AppColor.Brand).backgroundColor(AppColor.BrandSoft).height(4).width('100%')
      Text($r('app.string.journey_progress', (this.medalService.totalSeconds / 3600).toFixed(1), medal.hours))
        .fontSize(12).fontColor(AppTheme.TextSecondary).width('100%')
      Text($r('app.string.journey_own_pace')).fontSize(12).fontColor(AppTheme.TextTertiary)
    }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 12 })
  }

  @Builder
  private footprint(title: ResourceStr, description: ResourceStr, reached: boolean, icon: Resource) {
    Row({ space: 14 }) {
      SymbolGlyph(icon).fontSize(25).fontColor([reached ? AppColor.Brand : AppTheme.TextTertiary]).width(36)
      Column({ space: 5 }) {
        Text(title).fontSize(15).fontColor(AppTheme.TextPrimary)
        Text(description).fontSize(12).lineHeight(21).fontColor(AppTheme.TextSecondary)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (reached) { SymbolGlyph($r('sys.symbol.checkmark')).fontSize(15).fontColor([AppColor.Brand]) }
    }.width('100%').padding({ top: 10, bottom: 10 })
  }

  @Builder
  private dailyFootprints() {
    Column({ space: 8 }) {
      Text($r('app.string.journey_footprints')).fontSize(18).fontWeight(FontWeight.Medium).fontColor(AppTheme.TextPrimary)
      Text($r('app.string.journey_footprints_scope')).fontSize(12).lineHeight(21).fontColor(AppTheme.TextSecondary)
      if (this.journeyReady) {
        this.footprint($r('app.string.journey_footprint_first'), this.journey.firstDay ?
          $r('app.string.journey_footprint_first_date', this.journey.firstDay) : $r('app.string.journey_first_page'),
          this.journey.activeDays > 0, $r('sys.symbol.book'))
        this.footprint($r('app.string.journey_footprint_excerpt'), this.excerptSummary.count > 0 ?
          $r('app.string.journey_footprint_excerpt_date', ReadingPaper.date(this.excerptSummary.firstAt)) :
          $r('app.string.journey_footprint_excerpt_hint'), this.excerptSummary.count > 0, $r('sys.symbol.bookmark'))
        this.footprint($r('app.string.journey_footprint_days', 7),
          $r('app.string.journey_footprint_days_progress', this.journey.activeDays, 7),
          this.journey.activeDays >= 7, $r('sys.symbol.calendar'))
        this.footprint($r('app.string.journey_footprint_days', 30),
          $r('app.string.journey_footprint_days_progress', this.journey.activeDays, 30),
          this.journey.activeDays >= 30, $r('sys.symbol.medal'))
      } else if (this.journeyFailed) {
        Button($r('app.string.common_retry')).fontColor(AppColor.Brand).backgroundColor(Color.Transparent)
          .onClick((): void => { this.loadJourney(); })
      } else { InfinityLoadingIndicator({ indicatorSize: 24 }) }
    }.width('100%').padding(20).alignItems(HorizontalAlign.Start)
      .backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
  }

  private toast(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message });
  }

  build() {
    ProfileMenuDestination({ pageBackground: AppTheme.SettingsBackground }) {
      Stack({ alignContent: Alignment.Top }) {
        // 两个方向均使用原生弹簧反馈；横向内容与视口等宽，仅作边界回弹。
        Scroll() {
          Scroll() {
            Column({ space: AppSpace.Lg }) {
              if (this.auth.isLoggedIn) {
                if (this.medalService.ready) { this.journeyHero() }
                this.medalCard()
              } else {
                Column({ space: AppSpace.Md }) {
                  Text($r('app.string.achievement_login_hint'))
                    .fontSize(AppFont.Body)
                    .fontColor(AppTheme.TextSecondary)
                  Button($r('app.string.hw_auth_login_title'))
                    .fontColor(AppColor.OnBrand)
                    .backgroundColor(AppColor.Brand)
                    .enabled(!this.auth.logging && !this.auth.restoring)
                    .onClick(() => this.navStack.pushPathByName('account', ''))
                }
                .width('100%')
                .padding(AppSpace.Lg)
                .backgroundColor(SecondaryPageTheme.surface())
                .borderRadius(AppRadius.Lg)
              }
              this.dailyFootprints()
            }
            .width('100%')
            .padding({ left: AppSpace.Md, right: AppSpace.Md, top: this.headerHeight + AppSpace.Sm,
              bottom: WindowUtils.getBottomSafeVp() + AppSpace.Xl })
          }
          .width('100%')
          .height('100%')
          .scrollable(ScrollDirection.Vertical)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        }
        .width('100%')
        .height('100%')
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
          Row({ space: AppSpace.Sm }) {
            SymbolGlyph($r('sys.symbol.chevron_left'))
              .fontSize(24).fontColor([AppTheme.TextPrimary]).width(44).height(44)
              .onClick(() => this.navStack.pop()).accessibilityText($r('app.string.account_back'))
            Text($r('app.string.achievement_title')).fontSize(AppFont.Title)
              .fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary)
          }.width('100%')
            .padding({ top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm,
              left: AppSpace.Sm, right: AppSpace.Md, bottom: AppSpace.Sm })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }

  @Builder
  medalCard() {
    Column({ space: AppSpace.Md }) {
      Text($r('app.string.account_medal_list'))
        .fontSize(AppFont.BodyL)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.TextPrimary)
      if (this.medalService.failed) {
        Button($r('app.string.medal_load_failed'))
          .fontColor(AppColor.Brand)
          .backgroundColor(Color.Transparent)
          .enabled(!this.medalBusy)
          .onClick(() => this.loadMedals())
      }
      if (this.medalService.ready) {
        Text($r('app.string.medal_summary', this.medalService.awards.length, this.medals.length,
          (Math.floor(this.medalService.totalSeconds / 360) / 10).toFixed(1)))
          .fontSize(AppFont.Caption)
          .fontColor(AppTheme.TextSecondary)
        if (this.medalService.newAwardCount > 0) {
          Text($r('app.string.medal_new_awards', this.medalService.newAwardCount))
            .fontSize(AppFont.Caption)
            .fontColor(AppColor.Brand)
        }
        Grid() {
          ForEach(this.medals, (item: MedalDefinition) => {
            GridItem() {
              Column({ space: 4 }) {
                Image(item.image)
                  .width(64)
                  .height(64)
                  .objectFit(ImageFit.Contain)
                  .interpolation(ImageInterpolation.Medium)
                  .grayscale(this.medalService.isUnlocked(item.id) ? 0 : 1)
                  .opacity(this.medalService.isUnlocked(item.id) ? 1 : 0.4)
                  .accessibilityText(item.name)
                Text(item.name)
                  .fontSize(AppFont.Caption)
                  .fontColor(AppTheme.TextPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.awardDateLabel(item.id))
                  .fontSize(11)
                  .fontColor(AppTheme.TextSecondary)
                  .textAlign(TextAlign.Center)
                if (this.medalService.selectedMedalId === item.id) {
                  Text($r('app.string.medal_wearing'))
                    .fontSize(11)
                    .fontColor(AppColor.Brand)
                }
              }
              .width('100%')
              .padding({ top: AppSpace.Sm, bottom: AppSpace.Sm })
              .borderRadius(AppRadius.Md)
              .border({ width: 1, color: this.medalService.selectedMedalId === item.id ? AppColor.Brand : Color.Transparent })
              .alignItems(HorizontalAlign.Center)
              .onClick(() => this.chooseMedal(item))
              .enabled(!this.medalBusy)
            }
          }, (item: MedalDefinition) => item.id)
        }
        .columnsTemplate('1fr 1fr 1fr')
        .columnsGap(AppSpace.Sm)
        .rowsGap(AppSpace.Sm)
        .width('100%')
        Text($r('app.string.medal_scope_hint'))
          .fontSize(11)
          .fontColor(AppTheme.TextTertiary)
      } else if (!this.medalService.failed) {
        InfinityLoadingIndicator({ indicatorSize: 24 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(AppSpace.Md)
    .backgroundColor(SecondaryPageTheme.surface())
    .borderRadius(AppRadius.Lg)
  }

}
