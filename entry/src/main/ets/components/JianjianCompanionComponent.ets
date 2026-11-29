import { AppTheme, AppColor, AppMaterial } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';
import { curves, PathShape } from '@kit.ArkUI';
import { HdsTabs } from '@kit.UIDesignKit';
import { HdsCompat } from '../utils/HdsCompat';
import { JianjianAvatarComponent } from './JianjianAvatarComponent';
import { JianjianCompanionService } from '../service/JianjianCompanionService';

/** 根导航上的单实例人物；空白区域透传，路由切换时保留位置。 */
@ComponentV2
export struct JianjianCompanionComponent {
  @Param active: boolean = true;
  @Param carePulse: number = 0;
  @Event onOpen: () => void = (): void => {};
  @Event onHide: () => void = (): void => {};
  @Event onNavigate: (route: string) => void = (_route: string): void => {};
  @Local dragging: boolean = false;
  @Local avatarScale: number = 1;
  @Local viewportWidth: number = 0;
  @Local viewportHeight: number = 0;
  @Local characterX: number = 0;
  @Local characterY: number = 0;
  @Local lookX: number = 48;
  @Local lookY: number = 56;
  // -1 左边、0 自由位置、1 右边；互动展开期间仍保留停靠侧。
  @Local dockSide: number = 0;
  @Local peeking: boolean = false;
  private positioned: boolean = false;
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private suppressClickUntil: number = 0;
  @Local inViewport: boolean = false;
  @Local delighted: boolean = false;
  @Local phraseIndex: number = -1;
  @Local bubbleHeight: number = 0;
  @Local feedback: ResourceStr = $r('app.string.jianjian_reply_company');
  @Local suggestImport: boolean = false;
  @Local suggestSources: boolean = false;
  private resetTimer: number = -1;
  private reactionGeneration: number = 0;
  aboutToDisappear(): void {
    this.clearReaction();
  }

  @Monitor('active', 'dragging')
  onActiveChanged(): void {
    if (!this.active) {
      this.stopReaction();
      this.finishDrag(false);
    }
  }

  @Monitor('carePulse')
  private showNightCare(): void {
    if (!this.active || this.dragging || this.carePulse <= 0) return;
    this.clearReaction();
    this.phraseIndex = 3;
    this.feedback = $r('app.string.jianjian_night_message');
    this.suggestImport = false; this.suggestSources = false;
    if (!this.delighted) this.bubbleHeight = 0;
    this.delighted = true;
    this.positionAtDock(true);
    this.resetTimer = setTimeout((): void => {
      this.resetTimer = -1; this.delighted = false; this.positionAtDock(true);
    }, 8000);
  }

  private clearReaction(): void {
    this.reactionGeneration++;
    if (this.resetTimer !== -1) {
      clearTimeout(this.resetTimer);
      this.resetTimer = -1;
    }
  }

  private stopReaction(): void {
    this.clearReaction();
    this.delighted = false;
    this.positionAtDock(false);
  }

  private clampX(positionX: number): number {
    return Math.max(8, Math.min(positionX, this.viewportWidth - 112));
  }

  private followTouch(event: TouchEvent): void {
    if (!this.active) return;
    if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.lookX = 48;
      this.lookY = 56;
      return;
    }
    const touch: TouchObject | undefined = event.changedTouches[0];
    if (!touch) return;
    // 将窗口触点还原到缩放、贴边倾斜前的猫咪局部坐标。
    const offsetX: number = (touch.windowX - this.characterX - 52) / this.avatarScale -
      (this.peeking ? 40 * this.dockSide : 0);
    const offsetY: number = (touch.windowY - this.characterY - 62) / this.avatarScale - 56;
    const angle: number = this.peeking ? -42 * this.dockSide * Math.PI / 180 : 0;
    this.lookX = Math.cos(angle) * offsetX + Math.sin(angle) * offsetY + 48;
    this.lookY = -Math.sin(angle) * offsetX + Math.cos(angle) * offsetY + 112;
  }

  private positionAtDock(animated: boolean): void {
    if (this.dockSide === 0 || this.viewportWidth <= 0) return;
    // 热区仍露出 52vp；人物另向外平移并绕脚底倾斜，只让头部探进窗口。
    const target: number = this.delighted ? this.clampX(this.dockSide < 0 ? 8 : this.viewportWidth - 112) :
      (this.dockSide < 0 ? -52 : this.viewportWidth - 52);
    if (animated && this.active && this.inViewport) {
      this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, (): void => {
        this.characterX = target;
        this.peeking = !this.delighted;
      });
    } else {
      this.characterX = target;
      this.peeking = !this.delighted;
    }
  }

  private clampY(positionY: number): number {
    const top: number = WindowUtils.getStatusBarHeightVp() + 8;
    const bottom: number = Math.max(top, this.viewportHeight - 124 - WindowUtils.getBottomSafeVp() - 8);
    return Math.max(top, Math.min(positionY, bottom));
  }

  private resize(newSize: SizeOptions): void {
    const nextWidth: number = Number(newSize.width);
    const nextHeight: number = Number(newSize.height);
    if (!Number.isFinite(nextWidth) || !Number.isFinite(nextHeight) || nextWidth <= 0 || nextHeight <= 0) return;
    this.viewportWidth = nextWidth;
    this.viewportHeight = nextHeight;
    if (!this.positioned) {
      this.characterX = nextWidth - 116;
      this.characterY = nextHeight - 124 - WindowUtils.getFloatingTabBottomVp() - 16;
      this.positioned = true;
    }
    this.finishDrag(false);
    if (this.dockSide === 0) {
      this.characterX = this.clampX(this.characterX);
    } else {
      this.positionAtDock(false);
    }
    this.characterY = this.clampY(this.characterY);
  }

  private beginDrag(): void {
    // 从当前显示位置拉出；不要先收起展开中的人物，避免按下时跳回边缘。
    this.clearReaction();
    this.delighted = false;
    this.peeking = false;
    this.dockSide = 0;
    this.dragStartX = this.characterX;
    this.dragStartY = this.characterY;
    this.dragging = true;
    this.getUIContext().animateTo({ duration: 160, curve: Curve.EaseOut }, (): void => {
      this.avatarScale = 1.06;
    });
  }

  private moveDrag(event: GestureEvent): void {
    if (!this.dragging) return;
    this.characterX = Math.max(-52, Math.min(this.dragStartX + event.offsetX, this.viewportWidth - 52));
    this.characterY = this.clampY(this.dragStartY + event.offsetY);
  }

  private finishDrag(animated: boolean = true): void {
    if (!this.dragging) return;
    this.suppressClickUntil = Date.now() + 300;
    this.dragging = false;
    if (animated) {
      this.getUIContext().animateTo({ duration: 420, curve: curves.springCurve(0, 1, 260, 18) }, (): void => {
        this.avatarScale = 1;
      });
    } else {
      this.avatarScale = 1;
    }
    const center: number = this.characterX + 52;
    // 距完整显示边界 24vp 内松手才吸附；中间区域保留自由放置。
    if (center <= Math.min(76, this.viewportWidth / 2)) {
      this.dockSide = -1;
    } else if (center >= Math.max(this.viewportWidth - 76, this.viewportWidth / 2)) {
      this.dockSide = 1;
    } else {
      this.dockSide = 0;
      this.characterX = this.clampX(this.characterX);
    }
    this.positionAtDock(animated);
  }

  private bubbleX(): number {
    return Math.max(8, Math.min(this.characterX + 52 - this.bubbleWidth() / 2,
      this.viewportWidth - this.bubbleWidth() - 8));
  }

  private bubbleWidth(): number {
    return Math.min(264, Math.max(128, this.viewportWidth - 16));
  }

  private bubbleY(): number {
    const top: number = WindowUtils.getStatusBarHeightVp() + 8;
    const desired: number = this.bubbleAbove() ? this.characterY - this.bubbleHeight - 16 : this.characterY + 140;
    return Math.max(top, Math.min(desired, this.viewportHeight - this.bubbleHeight - WindowUtils.getBottomSafeVp() - 8));
  }

  private bubbleAbove(): boolean {
    return this.characterY - this.bubbleHeight - 16 >= WindowUtils.getStatusBarHeightVp() + 8;
  }

  private bubbleTailX(): number {
    return Math.max(40, Math.min(this.characterX + 52 - this.bubbleX(), this.bubbleWidth() - 40));
  }

  private bubblePoint(x: number, y: number): string {
    const ui = this.getUIContext();
    return `${ui.vp2px(x)} ${ui.vp2px(y)} `;
  }

  /** 正文和尾尖共用闭合轮廓，让整片玻璃连续取景。 */
  private bubbleOutline(): string {
    const top: number = this.bubbleAbove() ? 0 : 8;
    const bottom: number = top + this.bubbleHeight;
    const right: number = this.bubbleWidth();
    const tail: number = this.bubbleTailX();
    let outline: string = 'M ' + this.bubblePoint(24, top);
    if (!this.bubbleAbove()) {
      outline += 'L ' + this.bubblePoint(tail - 14, top) +
        'Q ' + this.bubblePoint(tail - 9, top) + this.bubblePoint(tail - 5, top - 5) +
        'Q ' + this.bubblePoint(tail, top - 11) + this.bubblePoint(tail + 5, top - 5) +
        'Q ' + this.bubblePoint(tail + 9, top) + this.bubblePoint(tail + 14, top);
    }
    outline += 'L ' + this.bubblePoint(right - 24, top) +
      'Q ' + this.bubblePoint(right, top) + this.bubblePoint(right, top + 24) +
      'L ' + this.bubblePoint(right, bottom - 24) +
      'Q ' + this.bubblePoint(right, bottom) + this.bubblePoint(right - 24, bottom);
    if (this.bubbleAbove()) {
      outline += 'L ' + this.bubblePoint(tail + 14, bottom) +
        'Q ' + this.bubblePoint(tail + 9, bottom) + this.bubblePoint(tail + 5, bottom + 5) +
        'Q ' + this.bubblePoint(tail, bottom + 11) + this.bubblePoint(tail - 5, bottom + 5) +
        'Q ' + this.bubblePoint(tail - 9, bottom) + this.bubblePoint(tail - 14, bottom);
    }
    return outline + 'L ' + this.bubblePoint(24, bottom) +
      'Q ' + this.bubblePoint(0, bottom) + this.bubblePoint(0, bottom - 24) +
      'L ' + this.bubblePoint(0, top + 24) +
      'Q ' + this.bubblePoint(0, top) + this.bubblePoint(24, top) + 'Z';
  }

  private interact(): void {
    if (!this.active || this.dragging || Date.now() < this.suppressClickUntil) return;
    this.clearReaction();
    this.refreshFeedback(this.reactionGeneration);
  }

  private async refreshFeedback(generation: number): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    const info = await JianjianCompanionService.feedback(context);
    if (generation !== this.reactionGeneration || !this.active) return;
    this.feedback = info.greeting;
    this.phraseIndex = info.expression;
    this.suggestImport = info.suggestImport;
    this.suggestSources = info.suggestSources;
    // 实际反馈准备完成后展开；首次布局先确定整片玻璃的尺寸。
    if (!this.delighted) this.bubbleHeight = 0;
    this.delighted = true;
    this.positionAtDock(true);
    this.resetTimer = setTimeout((): void => {
      this.resetTimer = -1;
      this.delighted = false;
      this.positionAtDock(true);
    }, 8000);
  }

  private openCompanion(): void { this.stopReaction(); this.onOpen(); }
  private hideCompanion(): void { this.stopReaction(); this.onHide(); }
  private navigate(route: string): void { this.stopReaction(); this.onNavigate(route); }

  @Builder
  bubbleMaterialContent() {
    Stack().width('100%').height('100%')
  }

  @Builder
  bubbleBackdrop() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack() {
        if (HdsCompat.materialSupported) {
          HdsTabs({ barPosition: BarPosition.End, index: 0 }) {
            TabContent() { Column() }.height(this.bubbleHeight + 8).tabBar(this.bubbleMaterialContent())
          }
          .barMode(BarMode.Fixed).barHeight(this.bubbleHeight + 8).barOverlap(true)
          .barFloatingStyle({
            barWidth: { smallWidth: this.bubbleWidth() + this.bubbleHeight + 8,
              mediumWidth: this.bubbleWidth() + this.bubbleHeight + 8,
              largeWidth: this.bubbleWidth() + this.bubbleHeight + 8 },
            systemMaterialEffect: HdsCompat.material,
            barSideMargin: 0, barBottomMargin: 0,
            gradientMask: { maskColor: '#00000000', maskHeight: this.bubbleHeight + 8 },
            adaptToHandedness: false, thermoCtrl: true, barOpacity: 1
          })
          .scrollable(false).onContentWillChange((): boolean => false)
          .width(this.bubbleWidth() + this.bubbleHeight + 8).height(this.bubbleHeight + 8)
        } else {
          Row().width('100%').height('100%')
            .attributeModifier(AppMaterial.modifier(AppMaterial.SurfaceClean))
        }
      }
      .width(this.bubbleWidth()).height(this.bubbleHeight + 8)
      .clipShape(new PathShape().commands(this.bubbleOutline()))
      Path().commands(this.bubbleOutline())
        .width(this.bubbleWidth()).height(this.bubbleHeight + 8)
        .fill(Color.Transparent).stroke(AppColor.GlassSheetStroke).strokeWidth(0.75)
    }
    .width(this.bubbleWidth()).height(this.bubbleHeight + 8)
    .position({ x: 0, y: this.bubbleAbove() ? 0 : -8 })
    .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.delighted) {
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.bubbleHeight > 0) {
            this.bubbleBackdrop()
          }
          Column({ space: 8 }) {
            Text(this.feedback)
              .fontSize(15).lineHeight(22).fontColor(AppTheme.TextPrimary)
              .maxLines(5).width('100%').textAlign(TextAlign.Start)
            if (this.suggestImport || this.suggestSources) {
              Flex({ wrap: FlexWrap.Wrap }) {
                if (this.suggestImport) {
                  Button($r('app.string.jianjian_import_book'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                    .fontSize(12).fontColor(AppColor.Brand).height(32)
                    .padding({ left: 10, right: 10 }).backgroundColor(AppColor.BrandSoft)
                    .margin({ right: 8 })
                    .onClick((): void => this.navigate('import'))
                }
                if (this.suggestSources) {
                  Button($r('app.string.jianjian_add_source'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                    .fontSize(12).fontColor(AppColor.Brand).height(32)
                    .padding({ left: 10, right: 10 }).backgroundColor(AppColor.BrandSoft)
                    .onClick((): void => this.navigate('ruleSources'))
                }
              }.width('100%')
            }
            Row() {
              Button($r('app.string.jianjian_open_chat'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                .fontSize(12).fontWeight(FontWeight.Medium).fontColor(AppColor.Brand)
                .height(36).padding({ left: 0, right: 8 }).backgroundColor(Color.Transparent)
                .onClick((): void => this.openCompanion()).id('jianjian-open-chat')
              Blank()
              Button($r('app.string.jianjian_hide_session'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                .fontSize(12).fontColor(AppTheme.TextSecondary)
                .height(36).padding({ left: 8, right: 0 }).backgroundColor(Color.Transparent)
                .onClick((): void => this.hideCompanion())
            }.width('100%')
          }
          .padding({ left: 18, right: 18, top: 18, bottom: 10 })
          .width(this.bubbleWidth()).constraintSize({ minHeight: 96 })
          .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions): void => {
            const height: number = Number(newSize.height);
            if (Number.isFinite(height) && height > 0 && Math.abs(height - this.bubbleHeight) > 0.5) {
              this.bubbleHeight = height;
            }
          })
        }
        .width(this.bubbleWidth())
        .position({ x: this.bubbleX(), y: this.bubbleY() })
        .visibility(this.bubbleHeight > 0 ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(HitTestMode.Default)
      }
      Button({ type: ButtonType.Normal }) {
        Stack() {
          JianjianAvatarComponent({
            running: this.active && this.inViewport,
            reacting: this.delighted,
            reactionIndex: this.phraseIndex,
            dragging: this.dragging,
            lookX: this.lookX,
            lookY: this.lookY
          })
            .rotate({ angle: this.peeking ? -42 * this.dockSide : 0,
              centerX: '50%', centerY: '100%' })
            .translate({ x: this.peeking ? 40 * this.dockSide : 0 })
        }
        .scale({ x: this.avatarScale, y: this.avatarScale })
      }
      .width(104).height(124).padding(0).backgroundColor(Color.Transparent)
      .stateEffect(false)
      .position({ x: this.characterX, y: this.characterY })
      .visibility(this.viewportWidth > 0 ? Visibility.Visible : Visibility.Hidden)
      .accessibilityText($r('app.string.jianjian_interact'))
      .id('jianjian-companion')
      .onClick((): void => this.interact())
      .priorityGesture(
        PanGesture({ direction: PanDirection.All, distance: 5 })
          .onActionStart((event: GestureEvent): void => {
            this.beginDrag();
            this.moveDrag(event);
          })
          .onActionUpdate((event: GestureEvent): void => this.moveDrag(event))
          .onActionEnd((event: GestureEvent): void => {
            this.moveDrag(event);
            this.finishDrag();
          })
          .onActionCancel((): void => this.finishDrag(false))
      )
      .onTouch((event: TouchEvent): void => {
        // Up 由 PanGesture 的最终 offset 收尾，避免原始 Touch 提前结束拖动。
        if (event.type === TouchType.Cancel) this.finishDrag(false);
      })
    }
    .width('100%').height('100%')
    .clip(true)
    .hitTestBehavior(HitTestMode.Transparent)
    .onTouch((event: TouchEvent): void => this.followTouch(event))
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions): void => this.resize(newSize))
    .onVisibleAreaChange([0, 1], (visible: boolean): void => {
      this.inViewport = visible;
      if (!visible) {
        this.stopReaction();
        this.finishDrag(false);
      }
    })
  }
}
