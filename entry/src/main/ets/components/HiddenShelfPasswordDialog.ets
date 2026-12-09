import { promptAction } from '@kit.ArkUI';
import { AppColor, AppFont, AppMaterial, AppRadius, AppSpace } from '../theme/Theme';
import { PlatformCompat } from '../utils/PlatformCompat';
import { WindowUtils } from '../utils/WindowUtils';
import { ImmersiveActionButton } from './ImmersiveActionButton';
import { InfinityLoadingIndicator } from './InfinityLoadingIndicator';

@ObservedV2
export class HiddenShelfPasswordFormState {
  @Trace currentPassword: string = '';
  @Trace newPassword: string = '';
  @Trace confirmPassword: string = '';
  @Trace busy: boolean = false;
  @Trace errorMessage: ResourceStr = '';

  clear(): void {
    this.currentPassword = '';
    this.newPassword = '';
    this.confirmPassword = '';
    this.errorMessage = '';
  }
}

export function hiddenShelfPasswordDialogOptions(content: CustomBuilder, canDismiss: () => boolean,
  onDisappear: () => void): promptAction.CustomDialogOptions {
  const options: promptAction.CustomDialogOptions = {
    builder: content,
    alignment: DialogAlignment.Center,
    width: Math.min(400, WindowUtils.getWindowWidthVp() - 32),
    cornerRadius: AppRadius.Xl,
    autoCancel: true,
    keyboardAvoidMode: KeyboardAvoidMode.DEFAULT,
    onWillDismiss: (action: DismissDialogAction): void => {
      if (canDismiss()) action.dismiss();
    },
    onDidDisappear: onDisappear
  };
  if (PlatformCompat.immersiveMaterial) options.systemMaterial = AppMaterial.DialogUltraThick;
  else options.backgroundBlurStyle = BlurStyle.COMPONENT_ULTRA_THICK;
  return options;
}

@ComponentV2
export struct HiddenShelfPasswordDialog {
  @Param form: HiddenShelfPasswordFormState = new HiddenShelfPasswordFormState();
  @Param title: Resource = $r('app.string.shelf_security_unlock_title');
  @Param confirmLabel: Resource = $r('app.string.shelf_security_unlock');
  @Param currentPlaceholder: Resource = $r('app.string.shelf_security_enter_password');
  @Param requireCurrentPassword: boolean = true;
  @Param setNewPassword: boolean = false;
  @Param idPrefix: string = 'hidden-shelf';
  @Event onConfirm: () => void = (): void => {};
  @Event onCancel: () => void = (): void => {};

  private submit(): void {
    if (this.form.busy) return;
    this.form.errorMessage = '';
    if (this.requireCurrentPassword && this.form.currentPassword.length === 0) {
      this.form.errorMessage = this.currentPlaceholder;
      return;
    }
    if (this.setNewPassword && this.form.newPassword.length === 0) {
      this.form.errorMessage = $r('app.string.shelf_security_new_password');
      return;
    }
    if (this.setNewPassword && this.form.newPassword !== this.form.confirmPassword) {
      this.form.errorMessage = $r('app.string.shelf_security_password_match');
      return;
    }
    this.onConfirm();
  }

  build() {
    Column({ space: AppSpace.Md }) {
      Row({ space: AppSpace.Sm }) {
        SymbolGlyph($r('sys.symbol.lock')).fontSize(22).fontColor([AppColor.Brand])
        Text(this.title).fontSize(AppFont.Title).fontWeight(FontWeight.Bold)
          .fontColor($r('sys.color.font_primary')).layoutWeight(1)
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(16).fontColor([$r('sys.color.font_secondary')])
        }.width(36).height(36).backgroundColor(Color.Transparent)
          .accessibilityText($r('app.string.common_cancel')).enabled(!this.form.busy)
          .onClick((): void => this.onCancel())
      }.width('100%')
      Scroll() {
        Column({ space: AppSpace.Md }) {
          if (this.requireCurrentPassword) {
            TextInput({ text: this.form.currentPassword, placeholder: this.currentPlaceholder })
              .type(InputType.Password).fontColor($r('sys.color.font_primary')).caretColor(AppColor.Brand)
              .backgroundColor($r('sys.color.comp_background_tertiary'))
              .enterKeyType(this.setNewPassword ? EnterKeyType.Next : EnterKeyType.Done)
              .defaultFocus(true).enabled(!this.form.busy)
              .onChange((text: string): void => { this.form.currentPassword = text; this.form.errorMessage = ''; })
              .onSubmit((): void => { if (!this.setNewPassword) this.submit(); })
              .id(this.idPrefix + '-password')
          }
          if (this.setNewPassword) {
            TextInput({ text: this.form.newPassword, placeholder: $r('app.string.shelf_security_new_password') })
              .type(InputType.Password).fontColor($r('sys.color.font_primary')).caretColor(AppColor.Brand)
              .backgroundColor($r('sys.color.comp_background_tertiary')).enterKeyType(EnterKeyType.Next)
              .defaultFocus(!this.requireCurrentPassword).enabled(!this.form.busy)
              .onChange((text: string): void => { this.form.newPassword = text; this.form.errorMessage = ''; })
              .id(this.idPrefix + '-new-password')
            TextInput({ text: this.form.confirmPassword, placeholder: $r('app.string.shelf_security_confirm_password') })
              .type(InputType.Password).fontColor($r('sys.color.font_primary')).caretColor(AppColor.Brand)
              .backgroundColor($r('sys.color.comp_background_tertiary')).enterKeyType(EnterKeyType.Done)
              .enabled(!this.form.busy)
              .onChange((text: string): void => { this.form.confirmPassword = text; this.form.errorMessage = ''; })
              .onSubmit((): void => this.submit()).id(this.idPrefix + '-confirm-password')
          }
          if (this.form.errorMessage !== '') {
            Text(this.form.errorMessage).fontSize(AppFont.Caption).fontColor($r('sys.color.font_secondary'))
              .width('100%')
          }
        }.width('100%')
      }.width('100%').constraintSize({ maxHeight: Math.max(120, WindowUtils.getWindowHeightVp() - 240) })
        .scrollBar(BarState.Auto)
      Row({ space: AppSpace.Sm }) {
        if (this.form.busy) {
          InfinityLoadingIndicator({ indicatorSize: 22 })
        }
        Blank()
        Button($r('app.string.common_cancel'), { buttonStyle: ButtonStyleMode.TEXTUAL })
          .fontColor($r('sys.color.font_secondary')).enabled(!this.form.busy)
          .onClick((): void => this.onCancel())
        ImmersiveActionButton({ label: this.confirmLabel, buttonHeight: 44, textSize: AppFont.Body,
          onPress: (): void => this.submit() }).width(96).enabled(!this.form.busy)
          .id(this.idPrefix + '-confirm')
      }.width('100%')
    }.width('100%').padding(AppSpace.Lg).id(this.idPrefix + '-dialog')
  }
}
