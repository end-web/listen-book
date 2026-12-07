import { url, util } from '@kit.ArkTS';
import { xml } from '@kit.ArkTS';
import { CloudDriveEntry, CloudDrivePageResult, CloudDriveReadSource } from '../../model/CloudDrive';
import { CloudDriveProvider } from './CloudDriveProvider';
import { CloudDriveHttp } from './CloudDriveHttp';
import { JsonObj } from '../builtin/JsonValue';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveFileServer extends CloudDriveProvider {
  protected async refreshReadCredential(): Promise<void> {
    if (this.mount.provider !== 'webdav' && this.credential.username) await this.login();
    else throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
  }
  async root(): Promise<CloudDriveEntry> {
    if (this.mount.provider !== 'webdav' && this.credential.username && !this.credential.accessToken) await this.login();
    const root = CloudDriveEntry.root(this.mount.rootPath, this.mount.name);
    root.path = this.mount.rootPath;
    return root;
  }

  private async login(): Promise<void> {
    const body: Record<string, string> = { 'username': this.credential.username, 'password': this.credential.password };
    const response = await CloudDriveHttp.send(this.mount.endpoint + '/api/auth/login', 'POST',
      { 'Content-Type': 'application/json' }, JSON.stringify(body));
    CloudDriveHttp.requireSuccess(response);
    const data = response.object();
    if (data.getInt('code') !== 200 || !data.getObj('data').getString('token')) {
      throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
    }
    this.credential.accessToken = data.getObj('data').getString('token');
    await this.saveCredential();
  }

  private async api(route: string, body: Object): Promise<JsonObj> {
    for (let attempt = 0; attempt < 2; attempt++) {
      const headers: Record<string, string> = { 'Content-Type': 'application/json' };
      if (this.credential.accessToken) headers['Authorization'] = this.credential.accessToken;
      if (this.mount.provider === 'alist') headers['Client-Id'] = 'jianting_' + this.mount.id;
      const response = await CloudDriveHttp.send(this.mount.endpoint + route, 'POST', headers, JSON.stringify(body));
      const data = response.object();
      if ((response.status === 401 || data.getInt('code') === 401) && attempt === 0 && this.credential.username) {
        await this.login();
        continue;
      }
      CloudDriveHttp.requireSuccess(response);
      if (data.getInt('code') !== 200) throw new Error(data.getString('message', AppLocale.text($r('app.string.drive_request_failed'))));
      return data.getObj('data');
    }
    throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
  }

  async page(parent: CloudDriveEntry, cursor: string): Promise<CloudDrivePageResult> {
    if (this.mount.provider === 'webdav') return this.webdavList(parent);
    const page = cursor ? Number(cursor) : 1;
    const body: Record<string, Object> = { 'path': parent.path, 'password': '', 'page': page, 'per_page': 200, 'refresh': false };
    const data = await this.api('/api/fs/list', body);
    const list = data.getArr('content');
    const result = new CloudDrivePageResult();
    for (let index = 0; index < list.length(); index++) {
      const item = list.getObj(index);
      const entry = new CloudDriveEntry();
      entry.name = item.getString('name');
      entry.path = CloudDriveHttp.join(parent.path, entry.name);
      entry.id = entry.path;
      entry.directory = item.getString('is_dir', item.getString('isDir')) === 'true';
      entry.size = item.getInt('size');
      entry.modified = item.getString('modified', item.getString('updated'));
      result.entries.push(entry);
    }
    const total = data.getInt('total', -1);
    if (list.length() > 0 && (total < 0 || page * 200 < total)) result.cursor = String(page + 1);
    return result;
  }

  async source(entry: CloudDriveEntry): Promise<CloudDriveReadSource> {
    const source = new CloudDriveReadSource();
    if (this.mount.provider === 'webdav') {
      source.url = CloudDriveHttp.fileUrl(this.mount.endpoint, entry.path);
      if (this.credential.username) source.headers['Authorization'] = CloudDriveHttp.basic(this.credential);
      return source;
    }
    const body: Record<string, string> = { 'path': entry.path, 'password': '' };
    const data = await this.api('/api/fs/get', body);
    const raw = data.getString('raw_url');
    if (raw) {
      const address = new url.URL(raw);
      if (['http:', 'https:'].includes(address.protocol) && !['localhost', '127.0.0.1'].includes(address.hostname)) {
        source.url = address.href;
        return source;
      }
    }
    source.url = CloudDriveHttp.fileUrl(this.mount.endpoint + '/d', entry.path) + '?sign=' + encodeURIComponent(data.getString('sign'));
    if (this.credential.accessToken) source.headers['Authorization'] = this.credential.accessToken;
    return source;
  }

  private async webdavList(parent: CloudDriveEntry): Promise<CloudDrivePageResult> {
    const address = CloudDriveHttp.fileUrl(this.mount.endpoint, parent.path).replace(new RegExp('/+$'), '') + '/';
    const headers: Record<string, string> = { 'Depth': '1', 'Content-Type': 'application/xml; charset=utf-8' };
    if (this.credential.username) headers['Authorization'] = CloudDriveHttp.basic(this.credential);
    const response = await CloudDriveHttp.send(address, 'PROPFIND', headers,
      '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop><d:displayname/><d:resourcetype/><d:getcontentlength/><d:getlastmodified/></d:prop></d:propfind>');
    CloudDriveHttp.requireSuccess(response);
    const result = new CloudDrivePageResult();
    const bytes = new util.TextEncoder().encodeInto(response.text);
    const buffer = new ArrayBuffer(bytes.byteLength);
    new Uint8Array(buffer).set(bytes);
    const parser = new xml.XmlPullParser(buffer, 'UTF-8');
    let current = new CloudDriveEntry();
    let properties = new CloudDriveEntry();
    let field = '';
    let content = '';
    let status = '';
    let accepted = false;
    const ownPath = new url.URL(address).pathname.replace(new RegExp('/+$'), '');
    parser.parse({ supportDoctype: false, ignoreNameSpace: false,
      tokenValueCallbackFunction: (event: xml.EventType, info: xml.ParseInfo): boolean => {
        if (event === xml.EventType.START_TAG && info.getNamespace() === 'DAV:') {
          field = info.getName(); content = '';
          if (field === 'response') { current = new CloudDriveEntry(); accepted = false; }
          if (field === 'propstat') { properties = new CloudDriveEntry(); status = ''; }
          if (field === 'collection') properties.directory = true;
        } else if (event === xml.EventType.TEXT) { content += info.getText(); }
        else if (event === xml.EventType.END_TAG && info.getNamespace() === 'DAV:') {
          const name = info.getName();
          if (name === 'href') {
            const target = new url.URL(content, new url.URL(address.endsWith('/') ? address : address + '/'));
            current.path = decodeURIComponent(target.pathname);
            const basePath = decodeURIComponent(new url.URL(this.mount.endpoint).pathname).replace(new RegExp('/+$'), '');
            if (basePath && current.path.startsWith(basePath + '/')) current.path = current.path.substring(basePath.length);
            current.path = current.path.replace(new RegExp('/+$'), '') || '/';
            current.id = current.path;
            if (target.pathname.replace(new RegExp('/+$'), '') === ownPath) current.id = '';
          }
          if (name === 'displayname') properties.name = content;
          if (name === 'getcontentlength') properties.size = Number(content) || 0;
          if (name === 'getlastmodified') properties.modified = content;
          if (name === 'status') status = content;
          if (name === 'propstat' && status.includes(' 200 ')) {
            if (properties.name) current.name = properties.name;
            if (properties.size > 0) current.size = properties.size;
            if (properties.directory) current.directory = true;
            if (properties.modified) current.modified = properties.modified;
            accepted = true;
          }
          if (name === 'response' && current.id && accepted) {
            if (!current.name) current.name = current.path.substring(current.path.lastIndexOf('/') + 1);
            result.entries.push(current);
          }
          field = ''; content = '';
        }
        return true;
      }
    });
    return result;
  }
}
