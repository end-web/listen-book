export interface SmbConnection {
  server: string;
  share: string;
  username: string;
  password: string;
  domain: string;
}

export interface SmbDirectoryEntry {
  name: string;
  directory: boolean;
  size: number;
  modified: number;
}

export const list: (connection: SmbConnection, path: string) => Promise<SmbDirectoryEntry[]>;
export const mount: (key: string, connection: SmbConnection) => number;
export const unmount: (key: string) => void;
