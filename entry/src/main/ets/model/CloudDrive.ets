export class CloudDriveCookie {
  name: string = '';
  value: string = '';
  domain: string = '';
  path: string = '/';
  expiresAt: number = 0;
  secure: boolean = true;
  hostOnly: boolean = true;
}

export class CloudDriveCredential {
  accessToken: string = '';
  tokenType: string = 'Bearer';
  refreshToken: string = '';
  expiresAt: number = 0;
  username: string = '';
  password: string = '';
  domain: string = '';
  userId: string = '';
  deviceId: string = '';
  deviceType: string = 'M2012K11AC';
  osVersion: string = 'Android_12';
  cookies: CloudDriveCookie[] = [];
}

export class CloudDriveEntry {
  id: string = '';
  name: string = '';
  path: string = '/';
  directory: boolean = false;
  size: number = 0;
  modified: string = '';
  driveId: string = '';
  pickCode: string = '';
  s3KeyFlag: string = '';
  fileType: number = 0;
  mimeType: string = '';
  parentIds: string[] = [];

  static root(id: string = '0', name: string = '/'): CloudDriveEntry {
    const entry = new CloudDriveEntry();
    entry.id = id;
    entry.name = name;
    entry.directory = true;
    return entry;
  }
}

export class CloudDriveMount {
  id: string = '';
  provider: string = '';
  name: string = '';
  endpoint: string = '';
  rootPath: string = '/';
  root: CloudDriveEntry = CloudDriveEntry.root();
}

export class CloudDriveReadSource {
  url: string = '';
  headers: Record<string, string> = {};
  expiresAt: number = 0;
}

export class CloudDriveLocator {
  id: string = '';
  driveId: string = '';
  path: string = '/';
  name: string = '';
  directory: boolean = false;
}

export class CloudDrivePageResult {
  entries: CloudDriveEntry[] = [];
  cursor: string = '';
}

export class CloudDriveAuthSession {
  id: string = '';
  provider: string = '';
  address: string = '';
  imageUrl: string = '';
  browser: boolean = false;
  callbackAddress: string = '';
  expiresAt: number = 0;
  interval: number = 2000;
  state: string = 'waiting';
  code: string = '';
  oauthState: string = '';
  cancelled: boolean = false;
  completed: boolean = false;
  credential: CloudDriveCredential = new CloudDriveCredential();
}

export class CloudDriveAppConfig {
  huaweiClientId: string = '';
  huaweiRedirectUri: string = '';
  huaweiScope: string = 'openid profile https://www.huawei.com/auth/drive.readonly';
  guangyaClientId: string = 'aMe-8VSlkrbQXpUR';
  guangyaProjectId: string = '356jld6jjlbjvygi5v9';
}

export class CloudDriveRoute {
  mountId: string = '';
  parent: CloudDriveEntry = CloudDriveEntry.root();
}

export class CloudDriveProviderOption {
  id: string;
  title: Resource;
  ready: boolean;
  constructor(id: string, title: Resource, ready: boolean = true) {
    this.id = id;
    this.title = title;
    this.ready = ready;
  }
}

export const CLOUD_DRIVE_OPTIONS: CloudDriveProviderOption[] = [
  new CloudDriveProviderOption('aliyun', $r('app.string.drive_aliyun')),
  new CloudDriveProviderOption('baidu', $r('app.string.drive_baidu')),
  new CloudDriveProviderOption('115', $r('app.string.drive_115'), false),
  new CloudDriveProviderOption('123', $r('app.string.drive_123'), false),
  new CloudDriveProviderOption('quark', $r('app.string.drive_quark')),
  new CloudDriveProviderOption('189', $r('app.string.drive_189'), false),
  new CloudDriveProviderOption('huawei', $r('app.string.drive_huawei')),
  new CloudDriveProviderOption('guangya', $r('app.string.drive_guangya')),
  new CloudDriveProviderOption('alist', $r('app.string.drive_alist')),
  new CloudDriveProviderOption('openlist', $r('app.string.drive_openlist')),
  new CloudDriveProviderOption('webdav', $r('app.string.drive_webdav')),
  new CloudDriveProviderOption('smb', $r('app.string.drive_smb'))
];
