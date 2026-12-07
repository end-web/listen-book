import lazy { cloudFunction } from '@kit.CloudFoundationKit';
import { PlatformCompat } from '../../utils/PlatformCompat';
import { AppLocale } from '../../utils/AppLocale';
import { JsonObj } from '../builtin/JsonValue';

export class CloudDriveAuthClient {
  static async exchange(code: string): Promise<JsonObj> {
    return CloudDriveAuthClient.request({ 'grantType': 'authorization_code', 'code': code });
  }

  static async refresh(refreshToken: string): Promise<JsonObj> {
    return CloudDriveAuthClient.request({ 'grantType': 'refresh_token', 'refreshToken': refreshToken });
  }

  private static async request(data: Record<string, string>): Promise<JsonObj> {
    if (!canIUse('SystemCapability.DeviceCloudGateway.CloudFoundation') ||
      (PlatformCompat.desktopWindow && !PlatformCompat.supports(23))) {
      throw new Error(AppLocale.text($r('app.string.drive_service_pending')));
    }
    try {
      const response = await cloudFunction.call({
        name: 'cloud-drive-auth', version: '1', timeout: 10000, data: JSON.stringify(data)
      });
      const raw = typeof response.result === 'string' ? response.result : JSON.stringify(response.result);
      const token = new JsonObj(JSON.parse(raw));
      if (!token.getString('access_token')) throw new Error('AUTHORIZATION_REQUIRED');
      return token;
    } catch (_error) {
      throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
    }
  }
}
