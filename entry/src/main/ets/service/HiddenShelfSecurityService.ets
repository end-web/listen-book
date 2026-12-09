import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

export enum HiddenShelfLockMode {
  Off = 0,
  Password = 1,
  Face = 2
}

@ObservedV2
export class HiddenShelfSecurityState {
  @Trace mode: HiddenShelfLockMode = HiddenShelfLockMode.Off;
  @Trace faceAvailable: boolean = false;
}

class HiddenShelfCredential {
  mode: HiddenShelfLockMode = HiddenShelfLockMode.Password;
  password: string = '';
}

/** 隐藏书架口令由系统关键资产服务加密保存，人脸验证使用系统认证控件。 */
export class HiddenShelfSecurityService {
  static readonly instance: HiddenShelfSecurityService = new HiddenShelfSecurityService();
  readonly state: HiddenShelfSecurityState = new HiddenShelfSecurityState();
  private faceAuth: userAuth.UserAuthInstance | null = null;
  private finishFace: ((result: number) => void) | null = null;

  private assetQuery(): asset.AssetMap {
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto('jianting.hidden-shelf.security'));
    return query;
  }

  private async readCredential(): Promise<HiddenShelfCredential | null> {
    const query = this.assetQuery();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const records = await asset.query(query);
      const secret = records[0]?.get(asset.Tag.SECRET);
      if (secret instanceof Uint8Array) {
        const credential: HiddenShelfCredential = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(secret));
        return credential;
      }
      return null;
    } catch (error) {
      const failure: BusinessError = error;
      if (failure.code === 24000002) return null;
      throw new Error(failure.message);
    }
  }

  async initialize(): Promise<void> {
    const credential = await this.readCredential();
    this.state.mode = credential?.mode ?? HiddenShelfLockMode.Off;
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.FACE, userAuth.AuthTrustLevel.ATL2);
      this.state.faceAvailable = true;
    } catch (_error) {
      this.state.faceAvailable = false;
    }
  }

  async verifyPassword(password: string): Promise<boolean> {
    const credential = await this.readCredential();
    return credential !== null && credential.password === password;
  }

  async configure(mode: HiddenShelfLockMode, password: string): Promise<void> {
    if (mode === HiddenShelfLockMode.Off) {
      await asset.remove(this.assetQuery());
    } else {
      const credential = new HiddenShelfCredential();
      credential.mode = mode;
      credential.password = password;
      const attributes = this.assetQuery();
      attributes.set(asset.Tag.SECRET, new util.TextEncoder().encodeInto(JSON.stringify(credential)));
      attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_UNLOCKED);
      attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      await asset.add(attributes);
    }
    this.state.mode = mode;
  }

  authenticateFace(title: string, passwordAction: string): Promise<number> {
    return new Promise<number>((resolve: (result: number) => void): void => {
      this.finishFace = resolve;
      try {
        const authParam: userAuth.AuthParam = {
          challenge: cryptoFramework.createRandom().generateRandomSync(16).data,
          authType: [userAuth.UserAuthType.FACE],
          authTrustLevel: userAuth.AuthTrustLevel.ATL2
        };
        const widgetParam: userAuth.WidgetParam = { title: title, navigationButtonText: passwordAction };
        const auth = userAuth.getUserAuthInstance(authParam, widgetParam);
        this.faceAuth = auth;
        auth.on('result', {
          onResult: (result: userAuth.UserAuthResult): void => {
            this.completeFace(result.result);
          }
        });
        auth.start();
      } catch (error) {
        const failure: BusinessError = error;
        hilog.error(0x0000, 'HiddenShelfSecurity', 'Face authentication failed: %{public}d, %{public}s',
          failure.code, failure.message);
        this.completeFace(failure.code);
      }
    });
  }

  private completeFace(result: number): void {
    const auth = this.faceAuth;
    const finish = this.finishFace;
    this.faceAuth = null;
    this.finishFace = null;
    if (auth !== null) {
      try { auth.off('result'); } catch (_error) {}
    }
    finish?.(result);
  }

  cancelFace(): void {
    const auth = this.faceAuth;
    this.completeFace(userAuth.UserAuthResultCode.CANCELED);
    if (auth !== null) {
      try { auth.cancel(); } catch (_error) {}
    }
  }
}
