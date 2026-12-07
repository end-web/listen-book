import { url, util } from '@kit.ArkTS';
import { CloudDriveAuthSession, CloudDriveCredential } from '../../model/CloudDrive';
import { CloudDriveHttp } from './CloudDriveHttp';
import { CloudDriveStore } from './CloudDriveStore';
import { CloudDriveAuthClient } from './CloudDriveAuthClient';
import { JsonObj } from '../builtin/JsonValue';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveAuth {
  static readonly proxy: string = 'https://api.oplist.org';
  static readonly quarkUA: string = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) quark-cloud-drive/2.5.20 Chrome/100.0.4896.160 Electron/18.3.5.4-b478491100 Safari/537.36 Channel/pckk_other_ch';

  static token(data: JsonObj, credential: CloudDriveCredential): void {
    credential.accessToken = data.getString('access_token', data.getString('accessToken', data.getString('AccessToken')));
    credential.refreshToken = data.getString('refresh_token', data.getString('refreshToken', data.getString('RefreshToken', credential.refreshToken)));
    const seconds = data.getInt('expires_in');
    const absolute = data.getInt('expires_at');
    credential.expiresAt = absolute > 0 ? (absolute < 100000000000 ? absolute * 1000 : absolute) : seconds > 0 ? Date.now() + seconds * 1000 : 0;
    credential.tokenType = data.getString('token_type', credential.tokenType);
    credential.userId = data.getString('sub', data.getString('user_id', data.getString('userId', credential.userId)));
  }

  static async begin(provider: string): Promise<CloudDriveAuthSession> {
    const session = new CloudDriveAuthSession();
    session.id = util.generateRandomUUID(true);
    session.provider = provider;
    session.expiresAt = Date.now() + 300000;
    session.credential.deviceId = util.generateRandomUUID(true).replace(new RegExp('-', 'g'), '');
    if (provider === 'aliyun' || provider === 'baidu') {
      const route = provider === 'aliyun' ? '/alicloud/requests?client_uid=&client_key=&driver_txt=alicloud_qr&server_use=true' :
        '/baiduyun/requests?client_uid=&client_key=&secret_key=&driver_txt=baiduyun_go&server_use=true';
      const response = await CloudDriveHttp.send(CloudDriveAuth.proxy + route, 'GET', {}, '', session.credential);
      CloudDriveHttp.requireSuccess(response);
      const data = response.object();
      const address = new url.URL(data.getString('text'));
      if (address.protocol !== 'https:' || address.username || address.password) throw CloudDriveAuth.invalid();
      if (provider === 'aliyun') {
        if (!['alipan.com', 'aliyundrive.com'].some((host: string): boolean => address.hostname === host || address.hostname.endsWith('.' + host))) throw CloudDriveAuth.invalid();
        session.imageUrl = address.href;
        session.code = data.getString('sid');
        if (!session.code || !CloudDriveHttp.cookies(session.credential, CloudDriveAuth.proxy)) throw CloudDriveAuth.invalid();
      } else {
        if (address.origin !== 'https://openapi.baidu.com' || address.pathname !== '/oauth/2.0/authorize' ||
          address.params.get('response_type') !== 'code' || !address.params.get('client_id') ||
          address.params.get('redirect_uri') !== CloudDriveAuth.proxy + '/baiduyun/callback') throw CloudDriveAuth.invalid();
        session.address = address.href;
        session.browser = true;
        session.callbackAddress = CloudDriveAuth.proxy + '/baiduyun/callback';
        session.oauthState = address.params.get('state') ?? '';
        session.expiresAt = Date.now() + 600000;
      }
    } else if (provider === 'quark') {
      const response = await CloudDriveHttp.send('https://uop.quark.cn/cas/ajax/getTokenForQrcodeLogin?' + CloudDriveHttp.query({
        'client_id': '532', 'v': '1.2', 'request_id': session.credential.deviceId
      }), 'GET', CloudDriveAuth.quarkHeaders(), '', session.credential);
      CloudDriveHttp.requireSuccess(response);
      const data = response.object();
      if (data.getInt('status') !== 2000000) throw CloudDriveAuth.invalid();
      session.code = data.getObj('data').getObj('members').getString('token',
        data.getObj('members').getString('token', data.getObj('data').getString('token')));
      if (!session.code) throw CloudDriveAuth.invalid();
      session.address = 'https://su.quark.cn/4_eMHBJ?' + CloudDriveHttp.query({ 'token': session.code,
        'client_id': '532', 'ssb': 'weblogin', 'uc_param_str': '', 'uc_biz_str': 'S:custom|OPT:SAREA@0|OPT:IMMERSIVE@1|OPT:BACK_BTN_STYLE@0' });
    } else if (provider === 'guangya') {
      const config = await CloudDriveStore.instance.appConfig();
      const body: Record<string, string> = { 'scope': 'user', 'client_id': config.guangyaClientId };
      const response = await CloudDriveHttp.send('https://account.guangyapan.com/v1/auth/device/code', 'POST',
        await CloudDriveAuth.guangyaHeaders(session.credential), JSON.stringify(body));
      CloudDriveHttp.requireSuccess(response);
      const root = response.object();
      const data = root.has('data') ? root.getObj('data') : root;
      session.code = data.getString('device_code');
      session.address = data.getString('verification_uri_complete', data.getString('verification_uri'));
      session.oauthState = data.getString('user_code');
      session.expiresAt = Date.now() + data.getInt('expires_in', 600) * 1000;
      session.interval = data.getInt('interval', 3) * 1000;
      if (!session.code || !session.address) throw CloudDriveAuth.invalid();
    } else if (provider === 'huawei') {
      const config = await CloudDriveStore.instance.appConfig();
      if (!config.huaweiClientId || !config.huaweiRedirectUri) {
        throw new Error(AppLocale.text($r('app.string.drive_app_config_pending')));
      }
      session.oauthState = util.generateRandomUUID(true);
      session.browser = true;
      session.callbackAddress = config.huaweiRedirectUri;
      session.address = 'https://oauth-login.cloud.huawei.com/oauth2/v3/authorize?' + CloudDriveHttp.query({
        'client_id': config.huaweiClientId, 'response_type': 'code', 'redirect_uri': config.huaweiRedirectUri,
        'scope': config.huaweiScope, 'state': session.oauthState, 'access_type': 'offline', 'display': 'page'
      });
    } else { throw new Error(AppLocale.text($r('app.string.drive_service_pending'))); }
    return session;
  }

  static active(session: CloudDriveAuthSession): boolean {
    if (session.cancelled || session.completed || ['expired', 'cancelled'].includes(session.state)) return false;
    if (Date.now() >= session.expiresAt) { session.state = 'expired'; return false; }
    return true;
  }

  static async poll(session: CloudDriveAuthSession): Promise<boolean> {
    if (!CloudDriveAuth.active(session)) return false;
    if (session.provider === 'aliyun') {
      const response = await CloudDriveHttp.send('https://openapi.aliyundrive.com/oauth/qrcode/' + encodeURIComponent(session.code) + '/status');
      CloudDriveHttp.requireSuccess(response);
      const root = response.object();
      const state = root.getObj('data').getString('status', root.getString('status')).toLowerCase().replace(new RegExp('_', 'g'), '');
      if (['qrcodeexpired', 'expired'].includes(state)) session.state = 'expired';
      else if (['cancelled', 'canceled', 'denied'].includes(state)) session.state = 'cancelled';
      else if (['scansuccess', 'scanned'].includes(state)) session.state = 'scanned';
      else if (['loginsuccess', 'confirmed', 'success'].includes(state)) {
        if (!CloudDriveAuth.active(session)) return false;
        const token = await CloudDriveHttp.send(CloudDriveAuth.proxy + '/alicloud/callback?' + CloudDriveHttp.query({
          'code': session.code, 'server_use': 'true', 'grant_type': 'authorization_code'
        }), 'GET', {}, '', session.credential);
        CloudDriveHttp.requireSuccess(token);
        CloudDriveAuth.token(token.object(), session.credential);
        return CloudDriveAuth.finish(session);
      }
    } else if (session.provider === 'quark') {
      const response = await CloudDriveHttp.send('https://uop.quark.cn/cas/ajax/getServiceTicketByQrcodeToken?' + CloudDriveHttp.query({
        'client_id': '532', 'v': '1.2', 'token': session.code, 'request_id': util.generateRandomUUID(true).replace(new RegExp('-', 'g'), '')
      }), 'GET', CloudDriveAuth.quarkHeaders(), '', session.credential);
      CloudDriveHttp.requireSuccess(response);
      const data = response.object();
      const status = data.getInt('status');
      if ([50004002, 50004003, 50004004].includes(status)) session.state = 'expired';
      const ticket = data.getObj('data').getObj('members').getString('service_ticket',
        data.getObj('data').getString('service_ticket', data.getObj('members').getString('service_ticket')));
      if (status === 2000000 && ticket) {
        await CloudDriveAuth.quarkNavigate('https://pan.quark.cn/account/info?st=' + encodeURIComponent(ticket) + '&lw=scan', session.credential);
        await CloudDriveAuth.quarkNavigate('https://pan.quark.cn/', session.credential);
        const check = await CloudDriveHttp.send('https://drive.quark.cn/1/clouddrive/file/sort?pr=ucpro&fr=pc&pdir_fid=0&_page=1&_size=1&_fetch_total=1',
          'GET', CloudDriveAuth.quarkHeaders(), '', session.credential);
        CloudDriveHttp.requireSuccess(check);
        if (check.object().getInt('code', -1) !== 0 || !CloudDriveHttp.cookies(session.credential, 'https://drive.quark.cn/')) throw CloudDriveAuth.invalid();
        return CloudDriveAuth.finish(session);
      }
    } else if (session.provider === 'guangya') {
      const config = await CloudDriveStore.instance.appConfig();
      const body: Record<string, string> = { 'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
        'device_code': session.code, 'client_id': config.guangyaClientId };
      const response = await CloudDriveHttp.send('https://account.guangyapan.com/v1/auth/token', 'POST',
        await CloudDriveAuth.guangyaHeaders(session.credential), JSON.stringify(body));
      const root = response.object();
      const data = root.has('data') ? root.getObj('data') : root;
      if (data.getString('access_token')) {
        CloudDriveAuth.token(data, session.credential);
        return CloudDriveAuth.finish(session);
      }
      const code = root.getString('code', root.getString('error'));
      if (code && !['0', '200', '4050', 'authorization_pending'].includes(code)) throw CloudDriveAuth.invalid();
    }
    return false;
  }

  static async isCallback(session: CloudDriveAuthSession, address: string): Promise<boolean> {
    const expected = session.provider === 'baidu' ? CloudDriveAuth.proxy + '/baiduyun/callback' :
      (await CloudDriveStore.instance.appConfig()).huaweiRedirectUri;
    const target = new url.URL(address);
    const callback = new url.URL(expected);
    return target.protocol === callback.protocol && target.host === callback.host && target.pathname === callback.pathname;
  }

  static matchesCallback(session: CloudDriveAuthSession, address: string): boolean {
    if (!session.callbackAddress) return false;
    const target = new url.URL(address);
    const expected = new url.URL(session.callbackAddress);
    return target.protocol === expected.protocol && target.host === expected.host && target.pathname === expected.pathname;
  }

  static async complete(session: CloudDriveAuthSession, address: string): Promise<void> {
    if (!CloudDriveAuth.active(session) || !await CloudDriveAuth.isCallback(session, address)) throw CloudDriveAuth.invalid();
    const callback = new url.URL(address);
    const code = callback.params.get('code') ?? '';
    if (!code || callback.params.get('error') || (callback.params.get('state') ?? '') !== session.oauthState) throw CloudDriveAuth.invalid();
    if (session.provider === 'baidu') {
      const response = await CloudDriveHttp.send(address, 'GET', {}, '', session.credential);
      if (response.status < 300 || response.status >= 400) throw CloudDriveAuth.invalid();
      const target = new url.URL(response.location, new url.URL(address));
      if (target.origin !== CloudDriveAuth.proxy || target.pathname !== '/' || !target.hash || target.hash.length > 65536) throw CloudDriveAuth.invalid();
      let encoded = decodeURIComponent(target.hash.substring(1));
      encoded = encoded.replace(new RegExp('-', 'g'), '+').replace(new RegExp('_', 'g'), '/');
      while (encoded.length % 4) encoded += '=';
      const raw = util.TextDecoder.create('utf-8').decodeToString(new util.Base64Helper().decodeSync(encoded));
      CloudDriveAuth.token(new JsonObj(JSON.parse(raw)), session.credential);
    } else {
      CloudDriveAuth.token(await CloudDriveAuthClient.exchange(code), session.credential);
    }
    if (!CloudDriveAuth.finish(session)) throw CloudDriveAuth.invalid();
  }

  private static finish(session: CloudDriveAuthSession): boolean {
    if (!CloudDriveAuth.active(session)) return false;
    if (session.provider !== 'quark' && (!session.credential.accessToken || !session.credential.refreshToken)) throw CloudDriveAuth.invalid();
    session.completed = true;
    session.state = 'authorized';
    if (session.provider !== 'quark') session.credential.cookies = [];
    return true;
  }

  static quarkHeaders(): Record<string, string> {
    return { 'User-Agent': CloudDriveHttp.desktopUA, 'Referer': 'https://pan.quark.cn/',
      'Origin': 'https://pan.quark.cn', 'Accept-Language': 'zh-CN,zh;q=0.9', 'Accept': 'application/json, text/plain, */*' };
  }

  static async guangyaHeaders(credential: CloudDriveCredential): Promise<Record<string, string>> {
    const config = await CloudDriveStore.instance.appConfig();
    return { 'Content-Type': 'application/json', 'x-client-id': config.guangyaClientId,
      'x-project-id': config.guangyaProjectId, 'x-device-id': credential.deviceId };
  }

  private static async quarkNavigate(address: string, credential: CloudDriveCredential): Promise<void> {
    for (let index = 0; index < 5; index++) {
      const target = new url.URL(address);
      if (target.protocol !== 'https:' || !(target.hostname === 'quark.cn' || target.hostname.endsWith('.quark.cn'))) throw CloudDriveAuth.invalid();
      const response = await CloudDriveHttp.send(address, 'GET', CloudDriveAuth.quarkHeaders(), '', credential);
      if (response.status >= 300 && response.status < 400 && response.location) {
        address = new url.URL(response.location, target).href;
      } else { CloudDriveHttp.requireSuccess(response); return; }
    }
    throw CloudDriveAuth.invalid();
  }

  private static invalid(): Error { return new Error(AppLocale.text($r('app.string.drive_auth_failed'))); }
}
