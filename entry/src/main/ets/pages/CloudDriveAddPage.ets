import { webview } from '@kit.ArkWeb';
import { CloudDriveFrame } from '../components/CloudDriveFrame';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { CloudDriveAuthSession, CloudDriveCredential, CloudDriveMount, CloudDriveProviderOption, CLOUD_DRIVE_OPTIONS } from '../model/CloudDrive';
import { CloudDriveAuth } from '../service/clouddrive/CloudDriveAuth';
import { CloudDriveService } from '../service/clouddrive/CloudDriveService';
import { CloudDriveStore } from '../service/clouddrive/CloudDriveStore';
import { LocalRuleWebSession } from '../service/rulesource/LocalRuleWebSession';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';
import { AppLocale } from '../utils/AppLocale';

@ComponentV2
export struct CloudDriveAddPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param mountId: string = '';
  @Local selected: number = 0;
  @Local mountName: string = '';
  @Local endpoint: string = '';
  @Local rootPath: string = '/';
  @Local username: string = '';
  @Local password: string = '';
  @Local domain: string = '';
  @Local token: string = '';
  @Local busy: boolean = false;
  @Local showingWeb: boolean = false;
  @Local qrAddress: string = '';
  @Local qrImage: string = '';
  @Local userCode: string = '';
  @Local message: ResourceStr = '';
  private session: CloudDriveAuthSession | undefined = undefined;
  private controller: webview.WebviewController = new webview.WebviewController();
  private lease: number = 0;
  private timer: number = -1;
  private alive: boolean = false;
  private completing: boolean = false;
  private authorizationAttempt: number = 0;

  aboutToAppear(): void { this.alive = true; if (this.mountId) this.loadMount(); }
  aboutToDisappear(): void { this.alive = false; this.cancel(); }

  private async loadMount(): Promise<void> {
    this.busy = true;
    try {
      const mount = await CloudDriveStore.instance.mount(this.mountId);
      if (mount === undefined) return;
      const credential = await CloudDriveStore.instance.credential(this.mountId);
      this.selected = CLOUD_DRIVE_OPTIONS.findIndex((item: CloudDriveProviderOption): boolean => item.id === mount.provider);
      this.mountName = mount.name; this.endpoint = mount.endpoint; this.rootPath = mount.rootPath;
      this.username = credential.username; this.password = credential.password;
      this.domain = credential.domain;
      this.token = credential.accessToken;
    } catch (error) { this.message = this.errorMessage(error); }
    finally { this.busy = false; }
  }

  private provider(): CloudDriveProviderOption { return CLOUD_DRIVE_OPTIONS[this.selected]; }
  private fileServer(): boolean { return ['alist', 'openlist', 'webdav', 'smb'].includes(this.provider().id); }
  private choices(): SelectOption[] {
    return CLOUD_DRIVE_OPTIONS.map((item: CloudDriveProviderOption): SelectOption => ({ value: item.title }));
  }
  private errorMessage(error: Object): ResourceStr { return error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }

  private closeWeb(): void {
    if (this.lease > 0) {
      try { this.controller.stop(); webview.WebCookieManager.clearAllCookiesSync(true); } catch (_error) { /* 页面释放 Web 会话。 */ }
      LocalRuleWebSession.release(this.lease); this.lease = 0;
    }
    this.showingWeb = false;
  }

  private cancel(): void {
    this.authorizationAttempt++;
    if (this.session !== undefined) this.session.cancelled = true;
    if (this.timer >= 0) clearTimeout(this.timer);
    this.timer = -1;
    this.closeWeb(); this.qrAddress = ''; this.qrImage = ''; this.userCode = '';
    this.busy = false;
  }

  private async save(credential: CloudDriveCredential): Promise<void> {
    const attempt = this.authorizationAttempt;
    this.message = $r('app.string.drive_connecting');
    const mount = new CloudDriveMount();
    mount.id = this.mountId;
    mount.provider = this.provider().id;
    mount.name = this.mountName.trim() || AppLocale.text(this.provider().title);
    mount.endpoint = this.endpoint;
    mount.rootPath = this.rootPath.trim() || '/';
    await CloudDriveService.instance.connect(mount, credential,
      (): boolean => !this.alive || attempt !== this.authorizationAttempt);
    if (this.alive && attempt === this.authorizationAttempt) this.navStack.pop();
  }

  private async begin(): Promise<void> {
    this.cancel(); this.busy = true; this.message = '';
    const attempt = this.authorizationAttempt;
    try {
      if (this.fileServer()) {
        const credential = new CloudDriveCredential();
        credential.username = this.username.trim(); credential.password = this.password; credential.accessToken = this.token.trim();
        credential.domain = this.domain.trim();
        await this.save(credential); return;
      }
      const session = await CloudDriveAuth.begin(this.provider().id);
      if (!this.alive || attempt !== this.authorizationAttempt) { session.cancelled = true; return; }
      this.session = session;
      if (session.browser) {
        const lease = await LocalRuleWebSession.acquire(60000);
        if (!this.alive || session.cancelled) { LocalRuleWebSession.release(lease); return; }
        this.lease = lease; this.showingWeb = true;
      } else {
        this.qrImage = session.imageUrl; this.qrAddress = session.address; this.userCode = session.oauthState;
        this.message = $r('app.string.drive_scan_hint');
        this.schedule(session);
      }
    } catch (error) {
      if (this.alive && attempt === this.authorizationAttempt) {
        this.message = this.errorMessage(error); this.busy = false; this.closeWeb();
      }
    } finally { if (this.fileServer() && attempt === this.authorizationAttempt) this.busy = false; }
  }

  private schedule(session: CloudDriveAuthSession): void {
    this.timer = setTimeout((): void => { this.poll(session); }, session.interval);
  }

  private async poll(session: CloudDriveAuthSession): Promise<void> {
    if (!this.alive || this.session !== session || session.cancelled) return;
    try {
      const ready = await CloudDriveAuth.poll(session);
      if (!this.alive || session.cancelled) return;
      if (ready) { await this.save(session.credential); return; }
      if (CloudDriveAuth.active(session)) {
        this.message = session.state === 'scanned' ? $r('app.string.drive_confirm_phone') : $r('app.string.drive_scan_hint');
        this.schedule(session);
      } else { this.busy = false; this.message = $r('app.string.drive_auth_expired'); }
    } catch (error) {
      if (this.alive && this.session === session && !session.cancelled) {
        this.busy = false; this.message = this.errorMessage(error);
      }
    }
  }

  private async complete(address: string): Promise<void> {
    const session = this.session;
    if (session === undefined || this.completing) return;
    this.completing = true;
    try {
      await CloudDriveAuth.complete(session, address);
      this.closeWeb();
      if (this.alive) await this.save(session.credential);
    } catch (error) { this.message = this.errorMessage(error); }
    finally { this.completing = false; this.busy = false; this.closeWeb(); }
  }

  @Builder form() {
    Column({ space: AppSpace.Md }) {
      Select(this.choices()).selected(this.selected).value(this.provider().title).fontColor(AppTheme.TextPrimary)
        .selectedOptionFontColor(AppColor.Brand).enabled(!this.busy && !this.mountId)
        .onSelect((index: number): void => { this.cancel(); this.selected = index; this.message = ''; this.token = ''; })
      TextInput({ text: this.mountName, placeholder: $r('app.string.drive_name') }).fontColor(AppTheme.TextPrimary)
        .onChange((value: string): void => { this.mountName = value; }).enabled(!this.busy)
      if (this.fileServer()) {
        TextInput({ text: this.endpoint, placeholder: this.provider().id === 'smb' ?
          $r('app.string.drive_smb_endpoint') : $r('app.string.drive_endpoint') }).fontColor(AppTheme.TextPrimary)
          .onChange((value: string): void => { this.endpoint = value; }).enabled(!this.busy)
        TextInput({ text: this.rootPath, placeholder: $r('app.string.drive_root_path') }).fontColor(AppTheme.TextPrimary)
          .onChange((value: string): void => { this.rootPath = value; }).enabled(!this.busy)
        TextInput({ text: this.username, placeholder: $r('app.string.drive_username') }).fontColor(AppTheme.TextPrimary)
          .onChange((value: string): void => { this.username = value; }).enabled(!this.busy)
        TextInput({ text: this.password, placeholder: $r('app.string.drive_password') }).type(InputType.Password).fontColor(AppTheme.TextPrimary)
          .onChange((value: string): void => { this.password = value; }).enabled(!this.busy)
        if (this.provider().id === 'smb') {
          TextInput({ text: this.domain, placeholder: $r('app.string.drive_smb_domain') }).fontColor(AppTheme.TextPrimary)
            .onChange((value: string): void => { this.domain = value; }).enabled(!this.busy)
        }
        if (['alist', 'openlist'].includes(this.provider().id)) {
          TextInput({ text: this.token, placeholder: $r('app.string.drive_token') }).type(InputType.Password).fontColor(AppTheme.TextPrimary)
            .onChange((value: string): void => { this.token = value; }).enabled(!this.busy)
        }
      }
      Text(this.provider().ready ? (this.provider().id === 'smb' ? $r('app.string.drive_smb_hint') :
        this.fileServer() ? $r('app.string.drive_server_hint') : $r('app.string.drive_auth_hint')) :
        $r('app.string.drive_service_pending')).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary)
      if (this.qrImage) {
        Image(this.qrImage).width(220).height(220).objectFit(ImageFit.Contain).backgroundColor(Color.White).borderRadius(AppRadius.Md)
      } else if (this.qrAddress) {
        QRCode(this.qrAddress).width(220).height(220).color(Color.Black).backgroundColor(Color.White)
      }
      if (this.userCode) { Text(this.userCode).fontSize(AppFont.Title).fontColor(AppTheme.TextPrimary).copyOption(CopyOptions.InApp) }
      if (this.busy) { InfinityLoadingIndicator({ indicatorSize: 24 }) }
      if (this.message) { Text(this.message).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary) }
      if (this.busy) {
        Button($r('app.string.common_cancel')).width('100%').fontColor(AppColor.Brand).backgroundColor(SecondaryPageTheme.surface())
          .enabled(!this.completing).onClick((): void => { this.cancel(); })
      } else {
        Button(this.fileServer() ? $r('app.string.drive_connect') : $r('app.string.drive_authorize')).width('100%')
          .fontColor(AppColor.OnBrand).backgroundColor(AppColor.Brand)
          .enabled(this.provider().ready && (!this.fileServer() || this.endpoint.trim().length > 0))
          .onClick((): void => { this.begin(); })
      }
    }.width('100%').padding(AppSpace.Md).backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
  }

  build() {
    CloudDriveFrame({ navStack: this.navStack, pageTitle: this.mountId ? $r('app.string.drive_reauthorize') : $r('app.string.drive_add') }) {
      if (this.showingWeb) {
        Web({ src: '', controller: this.controller, incognitoMode: true }).width('100%').layoutWeight(1)
          .javaScriptAccess(true).domStorageAccess(true).fileAccess(false).databaseAccess(false)
          .geolocationAccess(false).mixedMode(MixedMode.None)
          .onControllerAttached((): void => {
            webview.WebCookieManager.clearAllCookiesSync(true);
            this.controller.loadUrl(this.session?.address ?? '');
          })
          .onLoadIntercept((event: OnLoadInterceptEvent): boolean => {
            const address = event.data.getRequestUrl();
            if (this.session !== undefined && CloudDriveAuth.matchesCallback(this.session, address)) {
              this.complete(address); return true;
            }
            return !address.startsWith('https://');
          })
      } else {
        Scroll() {
          Column() { this.form() }.width('100%').constraintSize({ maxWidth: 760 })
            .padding({ left: AppSpace.Md, right: AppSpace.Md, top: AppSpace.Md,
              bottom: WindowUtils.getBottomSafeVp() + AppSpace.Xl })
        }.width('100%').height('100%').scrollBar(BarState.Off)
      }
    }
  }
}
