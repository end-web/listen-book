import { url } from '@kit.ArkTS';
import { list, mount, unmount, SmbConnection, SmbDirectoryEntry } from 'libcloud_smb.so';
import { CloudDriveEntry, CloudDrivePageResult, CloudDriveReadSource } from '../../model/CloudDrive';
import { CloudDriveProvider } from './CloudDriveProvider';
import { CloudDriveHttp } from './CloudDriveHttp';
import { AppLocale } from '../../utils/AppLocale';

class CloudSmbConnection implements SmbConnection {
  server: string = '';
  share: string = '';
  username: string = '';
  password: string = '';
  domain: string = '';
}

export class CloudDriveSmbProvider extends CloudDriveProvider {
  private connection(): CloudSmbConnection {
    const value = this.mount.endpoint.trim();
    const address = new url.URL(value.startsWith('smb://') ? value : 'smb://' + value);
    const connection = new CloudSmbConnection();
    connection.server = address.host;
    connection.share = decodeURIComponent(address.pathname.split('/').filter((part: string): boolean => part.length > 0)[0] ?? '');
    connection.username = this.credential.username || 'guest';
    connection.password = this.credential.password;
    connection.domain = this.credential.domain;
    if (!connection.server || !connection.share) throw new Error(AppLocale.text($r('app.string.drive_smb_address_hint')));
    return connection;
  }

  async root(): Promise<CloudDriveEntry> {
    this.connection();
    const entry = CloudDriveEntry.root(this.mount.rootPath, this.mount.name);
    entry.path = this.mount.rootPath;
    return entry;
  }

  async page(parent: CloudDriveEntry, _cursor: string): Promise<CloudDrivePageResult> {
    try {
      const entries = await list(this.connection(), parent.path.replace(new RegExp('^/+'), ''));
      const result = new CloudDrivePageResult();
      result.entries = entries.map((item: SmbDirectoryEntry): CloudDriveEntry => {
        const entry = new CloudDriveEntry();
        entry.name = item.name;
        entry.path = CloudDriveHttp.join(parent.path, item.name);
        entry.id = entry.path;
        entry.directory = item.directory;
        entry.size = item.size;
        entry.modified = item.modified > 0 ? new Date(item.modified * 1000).toISOString() : '';
        return entry;
      });
      return result;
    } catch (error) {
      const message = error instanceof Error ? error.message : '';
      throw new Error(AppLocale.text(message === 'drive_authorize_again' ? $r('app.string.drive_authorize_again') :
        message === 'drive_permission' ? $r('app.string.drive_permission') : $r('app.string.drive_smb_connect_failed')));
    }
  }

  async source(entry: CloudDriveEntry): Promise<CloudDriveReadSource> {
    const port = mount(this.mount.id, this.connection());
    const result = new CloudDriveReadSource();
    result.url = 'http://127.0.0.1:' + port + '/' + this.mount.id + '/' +
      encodeURIComponent(entry.path.replace(new RegExp('^/+'), ''));
    return result;
  }

  release(): void { unmount(this.mount.id); }
}
