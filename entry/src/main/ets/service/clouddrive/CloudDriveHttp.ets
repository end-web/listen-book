import { rcp } from '@kit.RemoteCommunicationKit';
import { JSON as ArkJson, url, util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import { CloudDriveCookie, CloudDriveCredential, CloudDriveReadSource } from '../../model/CloudDrive';
import { JsonObj } from '../builtin/JsonValue';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveResponse {
  status: number = 0;
  text: string = '';
  location: string = '';
  contentType: string = '';
  cookies: rcp.ResponseCookie[] = [];
  object(): JsonObj {
    return new JsonObj(ArkJson.parse(this.text, undefined, { bigIntMode: ArkJson.BigIntMode.PARSE_AS_BIGINT }));
  }
}

export class CloudDriveReadError extends Error {
  authorization: boolean;
  constructor(message: string, authorization: boolean) {
    super(message);
    this.authorization = authorization;
  }
}

export class CloudDriveHttp {
  static readonly desktopUA: string = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

  static query(values: Record<string, string>): string {
    return Object.keys(values).map((key: string): string => encodeURIComponent(key) + '=' + encodeURIComponent(values[key])).join('&');
  }

  static join(path: string, name: string): string { return (path === '/' ? '' : path.replace(new RegExp('/+$'), '')) + '/' + name; }

  static fileUrl(endpoint: string, path: string): string {
    return endpoint.replace(new RegExp('/+$'), '') + '/' + path.split('/').filter((part: string): boolean => part.length > 0)
      .map((part: string): string => encodeURIComponent(part)).join('/');
  }

  static basic(credential: CloudDriveCredential): string {
    return 'Basic ' + new util.Base64Helper().encodeToStringSync(new util.TextEncoder().encodeInto(credential.username + ':' + credential.password));
  }

  static cookies(credential: CloudDriveCredential, address: string): string {
    const target = new url.URL(address);
    return credential.cookies.filter((cookie: CloudDriveCookie): boolean => {
      const host = target.hostname.toLowerCase();
      const domain = cookie.domain.toLowerCase();
      const domainMatch = cookie.hostOnly ? host === domain : host === domain || host.endsWith('.' + domain);
      const pathMatch = target.pathname === cookie.path || target.pathname.startsWith(cookie.path.endsWith('/') ? cookie.path : cookie.path + '/');
      return domainMatch && pathMatch && (!cookie.secure || target.protocol === 'https:') &&
        (cookie.expiresAt === 0 || cookie.expiresAt > Date.now());
    }).map((cookie: CloudDriveCookie): string => cookie.name + '=' + cookie.value).join('; ');
  }

  static mergeCookies(credential: CloudDriveCredential, address: string, incoming: rcp.ResponseCookie[]): boolean {
    const target = new url.URL(address);
    let changed = false;
    for (const item of incoming) {
      const cookie = new CloudDriveCookie();
      cookie.name = item.name;
      cookie.value = item.value ?? '';
      cookie.hostOnly = !item.domain;
      cookie.domain = (item.domain ?? target.hostname).replace(new RegExp('^\\.'), '').toLowerCase();
      if (target.hostname !== cookie.domain && !target.hostname.endsWith('.' + cookie.domain)) continue;
      cookie.path = item.path ?? (target.pathname.substring(0, target.pathname.lastIndexOf('/') + 1) || '/');
      cookie.secure = item.isSecure === true;
      cookie.expiresAt = item.maxAge === undefined ? (item.expires ? Date.parse(item.expires) : 0) : Date.now() + item.maxAge * 1000;
      credential.cookies = credential.cookies.filter((saved: CloudDriveCookie): boolean =>
        saved.name !== cookie.name || saved.domain !== cookie.domain || saved.path !== cookie.path);
      if (cookie.expiresAt === 0 || cookie.expiresAt > Date.now()) credential.cookies.push(cookie);
      changed = true;
    }
    return changed;
  }

  static async send(address: string, method: string = 'GET', headers: Record<string, string> = {},
    body: string = '', credential?: CloudDriveCredential): Promise<CloudDriveResponse> {
    const requestHeaders: Record<string, string> = {};
    for (const key of Object.keys(headers)) requestHeaders[key] = headers[key];
    if (credential !== undefined) {
      const cookie = CloudDriveHttp.cookies(credential, address);
      if (cookie) requestHeaders['Cookie'] = cookie;
    }
    const request = new rcp.Request(address, method, requestHeaders, body || undefined);
    request.configuration = { transfer: { autoRedirect: false, timeout: { connectMs: 10000, transferMs: 30000 } },
      security: { remoteValidation: 'system' } };
    const session = rcp.createSession();
    try {
      const response = await session.fetch(request);
      const result = new CloudDriveResponse();
      result.status = response.statusCode;
      result.text = response.toString() ?? '';
      result.location = response.headers.location ?? '';
      result.contentType = response.headers['content-type'] ?? '';
      result.cookies = response.cookies ?? [];
      if (credential !== undefined) CloudDriveHttp.mergeCookies(credential, address, result.cookies);
      return result;
    } finally { session.close(); }
  }

  static requireSuccess(response: CloudDriveResponse): void {
    if (response.status === 401) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
    if (response.status === 403) throw new Error(AppLocale.text($r('app.string.drive_permission')));
    if (response.status === 429) throw new Error(AppLocale.text($r('app.string.drive_rate_limit')));
    if (response.status < 200 || response.status >= 300) throw new Error(AppLocale.text($r('app.string.drive_http_error'), String(response.status)));
  }

  static redirectedHeaders(headers: Record<string, string>, before: string, after: string): Record<string, string> {
    const result: Record<string, string> = {};
    const sameOrigin = new url.URL(before).origin === new url.URL(after).origin;
    for (const key of Object.keys(headers)) {
      if (sameOrigin || !['authorization', 'cookie', 'proxy-authorization', 'host'].includes(key.toLowerCase())) result[key] = headers[key];
    }
    return result;
  }

  static async openSource(source: CloudDriveReadSource): Promise<CloudDriveReadSource> {
    let address = source.url;
    let headers = source.headers;
    for (let step = 0; step < 6; step++) {
      const session = rcp.createSession();
      const requestHeaders: Record<string, string> = {};
      for (const key of Object.keys(headers)) requestHeaders[key] = headers[key];
      requestHeaders['Range'] = 'bytes=0-0';
      const request = new rcp.Request(address, 'GET', requestHeaders);
      let status = 0;
      let contentType = '';
      let location = '';
      let contentStarted = false;
      let responseText = '';
      request.configuration = {
        transfer: { autoRedirect: false, timeout: { connectMs: 10000, transferMs: 30000 } },
        security: { remoteValidation: 'system' },
        tracing: { httpEventsHandler: {
          onStatusCodeReceive: (code: number): void => { status = code; },
          onHeaderReceive: (received: rcp.ResponseHeaders): void => {
            contentType = received['content-type'] ?? '';
            location = received.location ?? '';
          }
        } }
      };
      request.destination = (chunk: ArrayBuffer): void => {
        if ([200, 206].includes(status) && !contentType.includes('json')) {
          contentStarted = true;
          session.cancel(request);
        } else {
          responseText += util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(chunk));
        }
      };
      try {
        try { await session.fetch(request); }
        catch (error) { if (!contentStarted) throw new Error(error instanceof Error ? error.message : String(error)); }
        if ([301, 302, 303, 307, 308].includes(status) && location) {
          const next = new url.URL(location, new url.URL(address));
          if (!['http:', 'https:'].includes(next.protocol)) throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
          headers = CloudDriveHttp.redirectedHeaders(headers, address, next.href);
          address = next.href;
          continue;
        }
        if (contentStarted) {
          const result = new CloudDriveReadSource();
          result.url = address; result.headers = headers; result.expiresAt = source.expiresAt;
          return result;
        }
        let authFailed = status === 401;
        if (responseText.trim().startsWith('{')) {
          const data = new JsonObj(ArkJson.parse(responseText));
          authFailed = authFailed || [-6, 2, 110, 111, 401].includes(data.getInt('errno')) || data.getInt('code') === 117;
        }
        throw new CloudDriveReadError(AppLocale.text(authFailed ? $r('app.string.drive_authorize_again') :
          $r('app.string.drive_invalid_source')), authFailed);
      } finally { session.close(); }
    }
    throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
  }

  static async download(source: CloudDriveReadSource, path: string): Promise<void> {
    let address = source.url;
    let headers = source.headers;
    for (let step = 0; step < 6; step++) {
      const session = rcp.createSession();
      try {
        const request = new rcp.Request(address, 'GET', headers);
        request.configuration = { transfer: { autoRedirect: false, timeout: { connectMs: 10000, transferMs: 300000 } },
          security: { remoteValidation: 'system' } };
        request.destination = { kind: 'file', file: path };
        const response = await session.fetch(request);
        const location = response.headers.location ?? '';
        if ([301, 302, 303, 307, 308].includes(response.statusCode) && location) {
          const next = new url.URL(location, new url.URL(address));
          if (!['http:', 'https:'].includes(next.protocol)) throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
          headers = CloudDriveHttp.redirectedHeaders(headers, address, next.href);
          address = next.href;
          continue;
        }
        if (response.statusCode === 401) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
        if (response.statusCode !== 200 || (response.headers['content-type'] ?? '').includes('application/json')) {
          if (await fileIo.access(path)) await fileIo.unlink(path);
          throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
        }
        return;
      } finally { session.close(); }
    }
    throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
  }
}
