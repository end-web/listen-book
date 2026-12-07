import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { CloudDriveAppConfig, CloudDriveCredential, CloudDriveMount } from '../../model/CloudDrive';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveStore {
  static readonly instance: CloudDriveStore = new CloudDriveStore();
  private context: common.Context | undefined = undefined;
  private opening: Promise<relationalStore.RdbStore> | undefined = undefined;
  private config: CloudDriveAppConfig | undefined = undefined;

  setContext(context: common.Context): void { this.context = context; }

  getContext(): common.Context {
    if (this.context === undefined) throw new Error(AppLocale.text($r('app.string.drive_storage_pending')));
    return this.context;
  }

  async appConfig(): Promise<CloudDriveAppConfig> {
    if (this.config !== undefined) return this.config;
    const bytes = await this.getContext().resourceManager.getRawFileContent('cloud_drive_apps.json');
    const config: CloudDriveAppConfig = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(bytes));
    this.config = config;
    return config;
  }

  private async open(): Promise<relationalStore.RdbStore> {
    const store = await relationalStore.getRdbStore(this.getContext(), {
      name: 'cloud_drives.db', securityLevel: relationalStore.SecurityLevel.S2, encrypt: true, allowRebuild: false
    });
    await store.executeSql('CREATE TABLE IF NOT EXISTS mounts (id TEXT PRIMARY KEY, config TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS credentials (id TEXT PRIMARY KEY, secret TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS books (mount_id TEXT, remote_id TEXT, book_id TEXT, PRIMARY KEY (mount_id, remote_id))');
    return store;
  }

  private database(): Promise<relationalStore.RdbStore> {
    if (this.opening === undefined) this.opening = this.open();
    return this.opening;
  }

  async mounts(): Promise<CloudDriveMount[]> {
    const rows = await (await this.database()).querySql('SELECT config FROM mounts ORDER BY rowid');
    const mounts: CloudDriveMount[] = [];
    try {
      while (rows.goToNextRow()) { const mount: CloudDriveMount = JSON.parse(rows.getString(0)); mounts.push(mount); }
    } finally { rows.close(); }
    return mounts;
  }

  async mount(id: string): Promise<CloudDriveMount | undefined> {
    return (await this.mounts()).find((item: CloudDriveMount): boolean => item.id === id);
  }

  async credential(id: string): Promise<CloudDriveCredential> {
    const rows = await (await this.database()).querySql('SELECT secret FROM credentials WHERE id = ?', [id]);
    try {
      if (!rows.goToFirstRow()) throw new Error(AppLocale.text($r('app.string.drive_authorize_again')));
      const credential: CloudDriveCredential = JSON.parse(rows.getString(0));
      return credential;
    } finally { rows.close(); }
  }

  async saveCredential(id: string, credential: CloudDriveCredential): Promise<void> {
    await (await this.database()).executeSql('INSERT OR REPLACE INTO credentials (id, secret) VALUES (?, ?)',
      [id, JSON.stringify(credential)]);
  }

  async save(mount: CloudDriveMount, credential: CloudDriveCredential): Promise<void> {
    await this.saveCredential(mount.id, credential);
    await this.saveMount(mount);
  }

  async saveMount(mount: CloudDriveMount): Promise<void> {
    await (await this.database()).executeSql('INSERT OR REPLACE INTO mounts (id, config) VALUES (?, ?)',
      [mount.id, JSON.stringify(mount)]);
  }

  async remove(id: string): Promise<void> {
    const store = await this.database();
    await store.executeSql('DELETE FROM mounts WHERE id = ?', [id]);
    await store.executeSql('DELETE FROM credentials WHERE id = ?', [id]);
  }

  async bookId(mountId: string, remoteId: string): Promise<string> {
    const store = await this.database();
    const rows = await store.querySql('SELECT book_id FROM books WHERE mount_id = ? AND remote_id = ?', [mountId, remoteId]);
    try { if (rows.goToFirstRow()) return rows.getString(0); }
    finally { rows.close(); }
    const id = 'import_drive_' + util.generateRandomUUID(true).replace(new RegExp('-', 'g'), '');
    await store.executeSql('INSERT INTO books (mount_id, remote_id, book_id) VALUES (?, ?, ?)', [mountId, remoteId, id]);
    return id;
  }
}
