import { util, url } from '@kit.ArkTS';
import { CloudDriveEntry, CloudDrivePageResult, CloudDriveReadSource } from '../../model/CloudDrive';
import { CloudDriveProvider } from './CloudDriveProvider';
import { CloudDriveAuth } from './CloudDriveAuth';
import { CloudDriveAuthClient } from './CloudDriveAuthClient';
import { CloudDriveHttp } from './CloudDriveHttp';
import { CloudDriveStore } from './CloudDriveStore';
import { JsonObj } from '../builtin/JsonValue';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveCloudProvider extends CloudDriveProvider {
  private refreshing: Promise<void> | undefined = undefined;
  private huaweiFiles: CloudDriveEntry[] = [];
  private huaweiLoadedAt: number = 0;
  private lastGuangyaRequest: number = 0;

  protected async refreshReadCredential(): Promise<void> { await this.refresh(); }

  private async refresh(): Promise<void> {
    if (this.refreshing !== undefined) return this.refreshing;
    const task = this.refreshToken();
    this.refreshing = task;
    try { await task; } finally { if (this.refreshing === task) this.refreshing = undefined; }
  }

  private async refreshToken(): Promise<void> {
    if (!this.credential.refreshToken) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
    let data = new JsonObj(undefined);
    if (this.mount.provider === 'aliyun' || this.mount.provider === 'baidu') {
      const ali = this.mount.provider === 'aliyun';
      const response = await CloudDriveHttp.send(CloudDriveAuth.proxy + (ali ? '/alicloud/renewapi?' : '/baiduyun/renewapi?') +
        CloudDriveHttp.query({ 'refresh_ui': this.credential.refreshToken, 'server_use': 'true', 'driver_txt': ali ? 'alicloud_qr' : 'baiduyun_go' }));
      CloudDriveHttp.requireSuccess(response); data = response.object();
    } else if (this.mount.provider === 'huawei') {
      data = await CloudDriveAuthClient.refresh(this.credential.refreshToken);
    } else if (this.mount.provider === 'guangya') {
      const config = await CloudDriveStore.instance.appConfig();
      const body: Record<string, string> = { 'grant_type': 'refresh_token', 'client_id': config.guangyaClientId, 'refresh_token': this.credential.refreshToken };
      const response = await CloudDriveHttp.send('https://account.guangyapan.com/v1/auth/token', 'POST',
        await CloudDriveAuth.guangyaHeaders(this.credential), JSON.stringify(body));
      CloudDriveHttp.requireSuccess(response);
      const root = response.object(); data = root.has('data') ? root.getObj('data') : root;
    }
    CloudDriveAuth.token(data, this.credential);
    if (!this.credential.accessToken) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
    await this.saveCredential();
  }

  private async headers(): Promise<Record<string, string>> {
    const headers: Record<string, string> = { 'Accept': 'application/json', 'Content-Type': 'application/json' };
    if (this.mount.provider === 'baidu') headers['User-Agent'] = 'pan.baidu.com';
    else if (this.mount.provider === 'quark') {
      headers['User-Agent'] = CloudDriveAuth.quarkUA;
      headers['Referer'] = 'https://pan.quark.cn/'; headers['Origin'] = 'https://pan.quark.cn';
    } else {
      headers['Authorization'] = this.credential.tokenType + ' ' + this.credential.accessToken;
      if (this.mount.provider === 'guangya') {
        headers['dt'] = '4'; headers['did'] = this.credential.deviceId;
        const trace = util.generateRandomUUID(true).replace(new RegExp('-', 'g'), '');
        headers['traceparent'] = '00-' + trace + '-' + trace.substring(0, 16) + '-01';
      }
    }
    return headers;
  }

  private async api(address: string, method: string = 'GET', body?: Object): Promise<JsonObj> {
    if (this.mount.provider !== 'quark' && this.credential.expiresAt > 0 && this.credential.expiresAt < Date.now() + 300000) await this.refresh();
    for (let attempt = 0; attempt < 2; attempt++) {
      const usedToken = this.credential.accessToken;
      let target = address;
      if (this.mount.provider === 'baidu') target += (target.includes('?') ? '&' : '?') + 'access_token=' + encodeURIComponent(usedToken);
      if (this.mount.provider === 'guangya') {
        const delay = 210 - (Date.now() - this.lastGuangyaRequest);
        if (delay > 0) await new Promise<void>((resolve): void => { setTimeout(resolve, delay); });
        this.lastGuangyaRequest = Date.now();
      }
      const response = await CloudDriveHttp.send(target, method, await this.headers(), body === undefined ? '' : JSON.stringify(body),
        this.mount.provider === 'quark' ? this.credential : undefined);
      if (this.mount.provider === 'quark' && response.cookies.length > 0) await this.saveCredential();
      let data = new JsonObj(undefined);
      if (response.text.trim().startsWith('{')) data = response.object();
      const provider = this.mount.provider;
      const authFailed = response.status === 401 || (provider === 'baidu' && [-6, 2, 110, 111, 401].includes(data.getInt('errno'))) ||
        (provider === 'guangya' && data.getInt('code') === 117) || (provider === 'quark' && data.getInt('status') === 401);
      if (authFailed && attempt === 0 && provider !== 'quark') {
        if (usedToken === this.credential.accessToken) await this.refresh();
        continue;
      }
      CloudDriveHttp.requireSuccess(response);
      if (authFailed) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
      const failed = (provider === 'baidu' && data.getInt('errno') !== 0) ||
        (provider === 'quark' && data.getInt('code') !== 0) ||
        (provider === 'guangya' && ![0, 200].includes(data.getInt('code', data.getInt('status')))) ||
        ((provider === 'aliyun' || provider === 'huawei') && data.has('code'));
      if (failed) throw new Error(data.getString('message', data.getString('msg', AppLocale.text($r('app.string.drive_request_failed')))));
      return data;
    }
    throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
  }

  async root(): Promise<CloudDriveEntry> {
    if (this.mount.provider === 'huawei') {
      const account = await this.api('https://driveapis.cloud.huawei.com.cn/drive/v1/about?fields=user(permissionId,displayName),domain');
      this.credential.userId = account.getObj('user').getString('permissionId');
      await this.saveCredential();
      const data = await this.api('https://driveapis.cloud.huawei.com.cn/drive/v1/files/root?fields=id,fileName,mimeType,parentFolder');
      return CloudDriveEntry.root(data.getString('id'), this.mount.name);
    }
    const root = CloudDriveEntry.root(this.mount.provider === 'aliyun' ? 'virtual' : this.mount.provider === 'guangya' ? '' : '0', this.mount.name);
    return root;
  }

  async page(parent: CloudDriveEntry, cursor: string): Promise<CloudDrivePageResult> {
    if (this.mount.provider === 'aliyun') return this.aliPage(parent, cursor);
    if (this.mount.provider === 'huawei') return this.huaweiPage(parent);
    const result = new CloudDrivePageResult();
    const page = cursor ? Number(cursor) : (this.mount.provider === 'guangya' ? 0 : 1);
    let data = new JsonObj(undefined);
    if (this.mount.provider === 'baidu') {
      data = await this.api('https://pan.baidu.com/rest/2.0/xpan/file?' + CloudDriveHttp.query({ 'method': 'list',
        'dir': parent.path, 'order': 'name', 'desc': '0', 'start': String((page - 1) * 100), 'limit': '100' }));
    } else if (this.mount.provider === 'quark') {
      data = await this.api('https://drive.quark.cn/1/clouddrive/file/sort?' + CloudDriveHttp.query({ 'pr': 'ucpro', 'fr': 'pc',
        'pdir_fid': parent.id, '_page': String(page), '_size': '200', '_fetch_total': '1', 'fetch_all_file': '1', 'fetch_risk_file_name': '1' }));
    } else {
      const body: Record<string, Object> = { 'page': page, 'pageSize': 100, 'parentId': parent.id,
        'orderBy': 0, 'sortType': 0, 'needSubFolderStat': true };
      data = await this.api('https://api.guangyapan.com/userres/v1/file/get_file_list', 'POST', body);
    }
    let list = this.mount.provider === 'baidu' ? data.getArr('list') : data.getObj('data').getArr('list');
    if (this.mount.provider === 'guangya' && list.length() === 0) {
      list = data.getArr('data');
      for (const key of ['items', 'records', 'fileList', 'files', 'list']) {
        if (list.length() === 0) list = data.getObj('data').getArr(key);
        if (list.length() === 0) list = data.getArr(key);
      }
    }
    for (let index = 0; index < list.length(); index++) {
      const item = list.getObj(index);
      const entry = new CloudDriveEntry();
      if (this.mount.provider === 'baidu') {
        entry.id = item.getString('fs_id'); entry.name = item.getString('server_filename');
        entry.path = item.getString('path'); entry.directory = item.getInt('isdir') === 1;
        entry.modified = item.getString('server_mtime');
      } else if (this.mount.provider === 'quark') {
        entry.id = item.getString('fid'); entry.name = item.getString('file_name');
        entry.path = CloudDriveHttp.join(parent.path, entry.name);
        entry.directory = item.getString('dir') === 'true' || item.getInt('file_type', -1) === 0;
        entry.modified = item.getString('updated_at');
      } else {
        entry.id = item.getString('fileId', item.getString('file_id', item.getString('id')));
        entry.name = item.getString('name', item.getString('fileName', item.getString('file_name')));
        entry.path = CloudDriveHttp.join(parent.path, entry.name);
        entry.directory = item.getInt('resType') === 2 || ['isFolder', 'isDir', 'dir'].some((key: string): boolean =>
          ['true', '1'].includes(item.getString(key))) || ['folder', 'directory'].includes(item.getString('fileType', item.getString('mimeType')));
      }
      entry.size = item.getInt('size', item.getInt('fileSize'));
      result.entries.push(entry);
    }
    const pageSize = this.mount.provider === 'quark' ? 200 : 100;
    const total = this.mount.provider === 'quark' ? data.getObj('metadata').getInt('_total', -1) : data.getObj('data').getInt('total', -1);
    const consumed = (this.mount.provider === 'guangya' ? page + 1 : page) * pageSize;
    if (list.length() > 0 && (total < 0 || consumed < total)) result.cursor = String(page + 1);
    return result;
  }

  private async aliPage(parent: CloudDriveEntry, cursor: string): Promise<CloudDrivePageResult> {
    const result = new CloudDrivePageResult();
    if (parent.id === 'virtual') {
      const body: Record<string, string> = {};
      const data = await this.api('https://openapi.alipan.com/adrive/v1.0/user/getDriveInfo', 'POST', body);
      const resource = data.getString('resource_drive_id', data.getString('default_drive_id'));
      const backup = data.getString('backup_drive_id');
      if (resource) {
        const entry = CloudDriveEntry.root('root', AppLocale.text($r('app.string.drive_resource_library')));
        entry.driveId = resource; entry.path = '/' + entry.name; result.entries.push(entry);
      }
      if (backup) {
        const entry = CloudDriveEntry.root('root', AppLocale.text($r('app.string.drive_backup_library')));
        entry.driveId = backup; entry.path = '/' + entry.name; result.entries.push(entry);
      }
      return result;
    }
    const body: Record<string, Object> = { 'drive_id': parent.driveId, 'parent_file_id': parent.id, 'limit': 100, 'marker': cursor, 'fields': '*' };
    const data = await this.api('https://openapi.alipan.com/adrive/v1.0/openFile/list', 'POST', body);
    const list = data.getArr('items');
    for (let index = 0; index < list.length(); index++) {
      const item = list.getObj(index); const entry = new CloudDriveEntry();
      entry.id = item.getString('file_id'); entry.name = item.getString('name');
      entry.path = CloudDriveHttp.join(parent.path, entry.name); entry.driveId = parent.driveId;
      entry.size = item.getInt('size'); entry.modified = item.getString('updated_at'); entry.directory = item.getString('type') === 'folder';
      result.entries.push(entry);
    }
    result.cursor = data.getString('next_marker');
    return result;
  }

  private async huaweiPage(parent: CloudDriveEntry): Promise<CloudDrivePageResult> {
    if (Date.now() - this.huaweiLoadedAt > 30000) {
      const entries: CloudDriveEntry[] = []; const cursors = new Set<string>(); let cursor = '';
      for (let page = 0; page < 2000; page++) {
        const query: Record<string, string> = { 'fields': 'nextCursor,files(id,fileName,mimeType,parentFolder,recycled,size,editedTime,createdTime)',
          'containers': 'drive', 'pageSize': '100' };
        if (cursor) query['cursor'] = cursor;
        const data = await this.api('https://driveapis.cloud.huawei.com.cn/drive/v1/files?' + CloudDriveHttp.query(query));
        const list = data.getArr('files');
        for (let index = 0; index < list.length(); index++) {
          const item = list.getObj(index); if (item.getString('recycled') === 'true') continue;
          const entry = new CloudDriveEntry(); entry.id = item.getString('id'); entry.name = item.getString('fileName');
          entry.mimeType = item.getString('mimeType'); entry.directory = entry.mimeType === 'application/vnd.huawei-apps.folder';
          entry.size = item.getInt('size'); entry.modified = item.getString('editedTime', item.getString('createdTime'));
          const parents = item.getArr('parentFolder');
          for (let p = 0; p < parents.length(); p++) entry.parentIds.push(parents.getString(p));
          entries.push(entry);
        }
        cursor = data.getString('nextCursor');
        if (!cursor || cursor === '0') { this.huaweiFiles = entries; this.huaweiLoadedAt = Date.now(); break; }
        if (cursors.has(cursor) || page === 1999) throw new Error(AppLocale.text($r('app.string.drive_pagination_failed')));
        cursors.add(cursor);
      }
    }
    const result = new CloudDrivePageResult();
    result.entries = this.huaweiFiles.filter((item: CloudDriveEntry): boolean => item.parentIds.includes(parent.id));
    for (const entry of result.entries) entry.path = CloudDriveHttp.join(parent.path, entry.name);
    return result;
  }

  async source(entry: CloudDriveEntry): Promise<CloudDriveReadSource> {
    const result = new CloudDriveReadSource();
    if (this.mount.provider === 'aliyun') {
      const body: Record<string, Object> = { 'drive_id': entry.driveId, 'file_id': entry.id, 'expire_sec': 900 };
      const data = await this.api('https://openapi.alipan.com/adrive/v1.0/openFile/getDownloadUrl', 'POST', body);
      result.url = data.getString('url'); result.expiresAt = Date.now() + 300000;
    } else if (this.mount.provider === 'baidu') {
      if (this.credential.expiresAt > 0 && this.credential.expiresAt < Date.now() + 300000) await this.refresh();
      result.url = 'https://pan.baidu.com/rest/2.0/xpan/file?' + CloudDriveHttp.query({ 'method': 'download',
        'path': entry.path, 'access_token': this.credential.accessToken });
      result.headers['User-Agent'] = 'pan.baidu.com';
      result.expiresAt = this.credential.expiresAt;
    } else if (this.mount.provider === 'quark') {
      const body: Record<string, string[]> = { 'fids': [entry.id] };
      const data = await this.api('https://drive.quark.cn/1/clouddrive/file/download?pr=ucpro&fr=pc', 'POST', body);
      result.url = data.getArr('data').getObj(0).getString('download_url');
      result.headers = { 'User-Agent': CloudDriveAuth.quarkUA, 'Referer': 'https://pan.quark.cn/' };
      const cookies = CloudDriveHttp.cookies(this.credential, result.url);
      if (cookies) result.headers['Cookie'] = cookies;
      result.expiresAt = Date.now() + 300000;
    } else if (this.mount.provider === 'huawei') {
      if (this.credential.expiresAt > 0 && this.credential.expiresAt < Date.now() + 300000) await this.refresh();
      result.url = 'https://driveapis.cloud.huawei.com.cn/drive/v1/files/' + encodeURIComponent(entry.id) + '?form=content';
      result.headers['Authorization'] = 'Bearer ' + this.credential.accessToken;
      result.expiresAt = this.credential.expiresAt;
    } else {
      const body: Record<string, string> = { 'fileId': entry.id };
      const data = await this.api('https://api.guangyapan.com/userres/v1/get_res_download_url', 'POST', body);
      const item = data.getObj('data');
      result.url = item.getString('signedURL', item.getString('signedUrl', item.getString('url', item.getString('downloadUrl'))));
    }
    const target = new url.URL(result.url);
    if (!['http:', 'https:'].includes(target.protocol)) throw new Error(AppLocale.text($r('app.string.drive_invalid_source')));
    return result;
  }
}
