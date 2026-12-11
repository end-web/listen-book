import { common, ApplicationStateChangeCallback } from '@kit.AbilityKit';
import { HiddenShelfLockMode, HiddenShelfSecurityService, HiddenShelfSecurityState } from '../service/HiddenShelfSecurityService';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppLocale } from '../utils/AppLocale';
import { ImmersiveOptionTabs } from './ImmersiveOptionTabs';
import { InfinityLoadingIndicator } from './InfinityLoadingIndicator';
import { userAuth } from '@kit.UserAuthenticationKit';
import { HiddenShelfPasswordDialog, HiddenShelfPasswordFormState, hiddenShelfPasswordDialogOptions } from './HiddenShelfPasswordDialog';
import { SettingsHintButton } from './SettingsHintButton';

@ComponentV2
export struct HiddenShelfSecuritySettings {
  @Local security: HiddenShelfSecurityState = HiddenShelfSecurityService.instance.state;
  @Local loaded: boolean = false;
  @Local loadFailed: boolean = false;
  @Local selectedMode: HiddenShelfLockMode = HiddenShelfLockMode.Off;
  @Local editing: boolean = false;
  @Local changingPassword: boolean = false;
  @Local passwordForm: HiddenShelfPasswordFormState = new HiddenShelfPasswordFormState();
  private passwordDialogId: number = -1;
  private alive: boolean = false;
  private foreground: boolean = true;
  private context: common.Context | undefined = undefined;
  private applicationState: ApplicationStateChangeCallback = {
    onApplicationForeground: (): void => { this.foreground = true; },
    onApplicationBackground: (): void => {
      this.foreground = false;
      HiddenShelfSecurityService.instance.cancelFace();
      this.closePasswordDialog();
    }
  };

  aboutToAppear(): void {
    this.alive = true;
    this.context = this.getUIContext().getHostContext();
    this.context?.getApplicationContext().on('applicationStateChange', this.applicationState);
    this.load();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.context?.getApplicationContext().off('applicationStateChange', this.applicationState);
    HiddenShelfSecurityService.instance.cancelFace();
    this.closePasswordDialog();
  }

  private async load(): Promise<void> {
    this.loaded = false;
    this.loadFailed = false;
    try {
      await HiddenShelfSecurityService.instance.initialize();
      if (this.alive) {
        this.selectedMode = this.security.mode;
        this.loaded = true;
      }
    } catch (_error) {
      if (this.alive) this.loadFailed = true;
    }
  }

  private cancelEdit(): void {
    this.passwordForm.clear();
    this.selectedMode = this.security.mode;
    this.editing = false;
    this.changingPassword = false;
  }

  private selectMode(index: number): void {
    this.passwordForm.clear();
    this.selectedMode = index;
    this.editing = this.selectedMode !== this.security.mode;
    this.changingPassword = this.security.mode === HiddenShelfLockMode.Off && index > 0;
    if (this.editing) this.openPasswordDialog();
  }

  private async openPasswordDialog(): Promise<void> {
    const prompt = this.getUIContext().getPromptAction();
    try {
      const dialogId: number = await prompt.openCustomDialog(hiddenShelfPasswordDialogOptions(
        (): void => { this.passwordDialog(); },
        (): boolean => !this.passwordForm.busy,
        (): void => { this.passwordDialogId = -1; this.cancelEdit(); }));
      if (this.alive && this.editing) this.passwordDialogId = dialogId;
      else prompt.closeCustomDialog(dialogId);
    } catch (_error) {
      this.cancelEdit();
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.settings_save_failed') });
    }
  }

  private closePasswordDialog(): void {
    const dialogId: number = this.passwordDialogId;
    this.passwordDialogId = -1;
    this.cancelEdit();
    if (dialogId >= 0) this.getUIContext().getPromptAction().closeCustomDialog(dialogId);
  }

  private async save(): Promise<void> {
    if (this.passwordForm.busy) return;
    this.passwordForm.errorMessage = '';
    this.passwordForm.busy = true;
    const selectedMode = this.selectedMode;
    const password = this.changingPassword ? this.passwordForm.newPassword : this.passwordForm.currentPassword;
    try {
      const service = HiddenShelfSecurityService.instance;
      if (this.security.mode !== HiddenShelfLockMode.Off && !await service.verifyPassword(this.passwordForm.currentPassword)) {
        if (this.alive && this.foreground) this.passwordForm.errorMessage = $r('app.string.shelf_security_password_error');
        return;
      }
      if (!this.alive || !this.foreground || !this.editing) return;
      if (selectedMode === HiddenShelfLockMode.Face && this.security.mode !== HiddenShelfLockMode.Face) {
        const result = await service.authenticateFace(AppLocale.text($r('app.string.shelf_security_face_setup')),
          AppLocale.text($r('app.string.common_cancel')));
        if (!this.alive || !this.foreground || !this.editing) return;
        if (result !== userAuth.UserAuthResultCode.SUCCESS) {
          this.passwordForm.errorMessage = this.security.faceAvailable ?
            $r('app.string.shelf_security_face_setup_failed') : $r('app.string.shelf_security_face_unavailable');
          return;
        }
      }
      await service.configure(selectedMode, password);
      if (this.alive) {
        this.closePasswordDialog();
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.shelf_security_saved') });
      }
    } catch (_error) {
      if (this.alive && this.foreground) this.passwordForm.errorMessage = $r('app.string.settings_save_failed');
    } finally {
      if (this.alive) this.passwordForm.busy = false;
    }
  }

  @Builder
  passwordDialog() {
    HiddenShelfPasswordDialog({
      form: this.passwordForm,
      title: this.changingPassword ? (this.security.mode === HiddenShelfLockMode.Off ?
        $r('app.string.shelf_security_set_password') : $r('app.string.shelf_security_change_password')) :
        $r('app.string.shelf_security_unlock_method'),
      confirmLabel: $r('app.string.common_save'),
      currentPlaceholder: $r('app.string.shelf_security_current_password'),
      requireCurrentPassword: this.security.mode !== HiddenShelfLockMode.Off,
      setNewPassword: this.changingPassword,
      idPrefix: 'settings-hidden-shelf',
      onConfirm: (): void => { this.save(); },
      onCancel: (): void => this.closePasswordDialog()
    })
  }

  build() {
    Column() {
      Row({ space: 4 }) {
        Text($r('app.string.shelf_security_title')).fontSize(AppFont.Body).fontColor(AppTheme.TextTertiary)
        SettingsHintButton({ title: $r('app.string.shelf_security_title'),
          message: $r('app.string.shelf_security_description') })
      }.padding({ left: AppSpace.Sm, bottom: 6 })
      Column({ space: AppSpace.Sm }) {
        if (!this.loaded) {
          Row({ space: AppSpace.Sm }) {
            if (!this.loadFailed) {
              InfinityLoadingIndicator({ indicatorSize: 20 })
            }
            Text(this.loadFailed ? $r('app.string.settings_load_failed') : $r('app.string.settings_loading'))
              .fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).layoutWeight(1)
            if (this.loadFailed) {
              Button($r('app.string.common_retry'), { buttonStyle: ButtonStyleMode.TEXTUAL })
                .fontColor(AppColor.Brand).onClick((): void => { this.load(); })
            }
          }.width('100%')
        } else {
          Row({ space: AppSpace.Sm }) {
            Row({ space: 4 }) {
              Text($r('app.string.shelf_security_unlock_method')).fontSize(AppFont.BodyL)
                .fontColor(AppTheme.TextPrimary)
              if (this.security.mode !== HiddenShelfLockMode.Off) {
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.key')).fontSize(18).fontColor([AppColor.Brand])
                }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
                  .accessibilityText($r('app.string.shelf_security_change_password'))
                  .enabled(!this.passwordForm.busy && !this.editing).onClick((): void => {
                    this.passwordForm.clear();
                    this.editing = true;
                    this.changingPassword = true;
                    this.openPasswordDialog();
                  }).id('settings-hidden-shelf-change-password')
              }
            }.layoutWeight(1)
            ImmersiveOptionTabs({
              labels: [$r('app.string.shelf_security_off'), $r('app.string.shelf_security_password_mode'),
                $r('app.string.shelf_security_face_mode')],
              selected: this.selectedMode,
              onSelect: (index: number): void => this.selectMode(index)
            }).enabled(!this.passwordForm.busy && !this.editing).id('settings-hidden-shelf-mode')
          }.width('100%').constraintSize({ minHeight: 48 })
        }
      }.width('100%').padding({ left: AppSpace.Md, right: AppSpace.Xs, top: AppSpace.Xs, bottom: AppSpace.Xs })
        .constraintSize({ minHeight: 56 }).alignItems(HorizontalAlign.Start)
        .backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
    }.width('100%').alignItems(HorizontalAlign.Start).id('settings-hidden-shelf-security')
  }
}
