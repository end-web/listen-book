import { CloudDriveCredential, CloudDriveEntry, CloudDriveMount, CloudDrivePageResult, CloudDriveReadSource } from '../../model/CloudDrive';
import { CloudDriveStore } from './CloudDriveStore';
import { CloudDriveHttp, CloudDriveReadError } from './CloudDriveHttp';
import { AppLocale } from '../../utils/AppLocale';

export abstract class CloudDriveProvider {
  mount: CloudDriveMount;
  credential: CloudDriveCredential;
  persistCredential: boolean = false;
  constructor(mount: CloudDriveMount, credential: CloudDriveCredential) {
    this.mount = mount;
    this.credential = credential;
  }
  abstract root(): Promise<CloudDriveEntry>;
  abstract page(parent: CloudDriveEntry, cursor: string): Promise<CloudDrivePageResult>;
  abstract source(entry: CloudDriveEntry): Promise<CloudDriveReadSource>;

  protected async refreshReadCredential(): Promise<void> {
    throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
  }

  async readSource(entry: CloudDriveEntry): Promise<CloudDriveReadSource> {
    for (let attempt = 0; attempt < 2; attempt++) {
      const source = await this.source(entry);
      const usedToken = this.credential.accessToken;
      try { return await CloudDriveHttp.openSource(source); }
      catch (error) {
        if (attempt === 0 && error instanceof CloudDriveReadError && error.authorization) {
          if (usedToken === this.credential.accessToken) await this.refreshReadCredential();
        } else { throw new Error(error instanceof Error ? error.message : String(error)); }
      }
    }
    throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
  }

  async saveCredential(): Promise<void> {
    if (this.persistCredential) await CloudDriveStore.instance.saveCredential(this.mount.id, this.credential);
  }

  async list(parent: CloudDriveEntry): Promise<CloudDriveEntry[]> {
    const result: CloudDriveEntry[] = [];
    const seen = new Set<string>();
    const cursors = new Set<string>();
    let cursor = '';
    for (let page = 0; page < 2000; page++) {
      const response = await this.page(parent, cursor);
      let added = 0;
      for (const entry of response.entries) {
        const key = entry.driveId + ':' + entry.id;
        if (!seen.has(key)) { seen.add(key); result.push(entry); added++; }
      }
      if (!response.cursor) return result;
      if (cursors.has(response.cursor) || added === 0) throw new Error(AppLocale.text($r('app.string.drive_pagination_failed')));
      cursors.add(response.cursor);
      cursor = response.cursor;
    }
    throw new Error(AppLocale.text($r('app.string.drive_pagination_failed')));
  }
}
