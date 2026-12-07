import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import { CloudDriveCredential, CloudDriveEntry, CloudDriveMount, CloudDriveReadSource, CloudDriveLocator } from '../../model/CloudDrive';
import { Book, Chapter } from '../../model/Book';
import { BookInfo, BookSource, TocItem } from '../../model/BookSource';
import { CloudDriveStore } from './CloudDriveStore';
import { CloudDriveProvider } from './CloudDriveProvider';
import { CloudDriveCloudProvider } from './CloudDriveCloudProvider';
import { CloudDriveFileServer } from './CloudDriveFileServer';
import { CloudDriveSmbProvider } from './CloudDriveSmbProvider';
import { CloudDriveHttp } from './CloudDriveHttp';
import { LocalBookImportService, LocalImportFile } from '../LocalBookImportService';
import { DataService } from '../DataService';
import { PreferenceService } from '../PreferenceService';
import { SearchCache } from '../../utils/SearchCache';
import { AppLocale } from '../../utils/AppLocale';

export class CloudDriveService {
  static readonly instance: CloudDriveService = new CloudDriveService();
  static readonly scheme: string = 'clouddrive://';
  private providers: Map<string, CloudDriveProvider> = new Map<string, CloudDriveProvider>();

  private create(mount: CloudDriveMount, credential: CloudDriveCredential): CloudDriveProvider {
    if (mount.provider === 'smb') return new CloudDriveSmbProvider(mount, credential);
    return ['alist', 'openlist', 'webdav'].includes(mount.provider) ?
      new CloudDriveFileServer(mount, credential) : new CloudDriveCloudProvider(mount, credential);
  }

  async connect(mount: CloudDriveMount, credential: CloudDriveCredential,
    isCancelled: () => boolean = (): boolean => false): Promise<void> {
    const previous = mount.id ? await CloudDriveStore.instance.mount(mount.id) : undefined;
    if (!mount.id) mount.id = util.generateRandomUUID(true);
    mount.endpoint = mount.endpoint.trim().replace(new RegExp('/+$'), '');
    mount.rootPath = '/' + mount.rootPath.trim().replace(new RegExp('^/+|/+$', 'g'), '');
    const provider = this.create(mount, credential);
    const accountRoot = await provider.root();
    mount.root = previous?.root ?? accountRoot;
    await provider.list(mount.root);
    if (isCancelled()) return;
    await CloudDriveStore.instance.save(mount, credential);
    provider.persistCredential = true;
    const active = this.providers.get(mount.id);
    if (active instanceof CloudDriveSmbProvider) active.release();
    this.providers.set(mount.id, provider);
  }

  async provider(id: string): Promise<CloudDriveProvider> {
    const cached = this.providers.get(id);
    if (cached !== undefined) return cached;
    const mount = await CloudDriveStore.instance.mount(id);
    if (mount === undefined) throw new Error(AppLocale.text($r('app.string.drive_mount_missing')));
    const credential = await CloudDriveStore.instance.credential(id);
    const active = this.providers.get(id);
    if (active !== undefined) return active;
    const provider = this.create(mount, credential);
    provider.persistCredential = true;
    this.providers.set(id, provider);
    return provider;
  }

  async remove(id: string): Promise<void> {
    const provider = this.providers.get(id);
    if (provider !== undefined) provider.persistCredential = false;
    if (provider instanceof CloudDriveSmbProvider) provider.release();
    await CloudDriveStore.instance.remove(id);
    this.providers.delete(id);
  }

  async setRoot(id: string, root: CloudDriveEntry): Promise<void> {
    const provider = await this.provider(id);
    provider.mount.root = root;
    await CloudDriveStore.instance.saveMount(provider.mount);
  }

  async list(id: string, parent: CloudDriveEntry): Promise<CloudDriveEntry[]> {
    const items = await (await this.provider(id)).list(parent);
    return items.sort((left: CloudDriveEntry, right: CloudDriveEntry): number => {
      if (left.directory !== right.directory) return left.directory ? -1 : 1;
      return left.name.localeCompare(right.name, 'zh-CN', { numeric: true });
    });
  }

  async sourceDescriptor(address: string): Promise<BookSource | undefined> {
    const mount = await CloudDriveStore.instance.mount(address.substring(CloudDriveService.scheme.length));
    if (mount === undefined) return undefined;
    return { bookSourceUrl: address, bookSourceName: mount.name, bookSourceType: 1, enabled: false };
  }

  locator(entry: CloudDriveEntry): string {
    const locator = new CloudDriveLocator();
    locator.id = entry.id; locator.driveId = entry.driveId; locator.path = entry.path;
    locator.directory = entry.directory; locator.name = entry.directory ? entry.name : '';
    return CloudDriveService.scheme + encodeURIComponent(JSON.stringify(locator));
  }

  async resolve(address: string, locator: string): Promise<CloudDriveReadSource> {
    const entry: CloudDriveEntry = JSON.parse(decodeURIComponent(locator.substring(CloudDriveService.scheme.length)));
    return (await this.provider(address.substring(CloudDriveService.scheme.length))).readSource(entry);
  }

  async bookInfo(address: string, locator: string): Promise<BookInfo> {
    const parent: CloudDriveEntry = JSON.parse(decodeURIComponent(locator.substring(CloudDriveService.scheme.length)));
    const provider = await this.provider(address.substring(CloudDriveService.scheme.length));
    return { name: parent.name || provider.mount.name, author: provider.mount.name, coverUrl: '', intro: '',
      kind: '', wordCount: '', lastChapter: '', tocUrl: locator };
  }

  async bookToc(address: string, locator: string): Promise<TocItem[]> {
    const parent: CloudDriveEntry = JSON.parse(decodeURIComponent(locator.substring(CloudDriveService.scheme.length)));
    const entries = await this.list(address.substring(CloudDriveService.scheme.length), parent);
    return entries.filter((entry: CloudDriveEntry): boolean => CloudDriveService.isAudio(entry))
      .map((entry: CloudDriveEntry): TocItem => ({ name: entry.name, url: this.locator(entry) }));
  }

  static extension(entry: CloudDriveEntry): string {
    const dot = entry.name.lastIndexOf('.');
    return dot >= 0 ? entry.name.substring(dot).toLowerCase() : '';
  }

  static isAudio(entry: CloudDriveEntry): boolean {
    return !entry.directory && LocalBookImportService.AUDIO_EXTS.includes(CloudDriveService.extension(entry));
  }

  static canRead(entry: CloudDriveEntry): boolean {
    return LocalBookImportService.TEXT_EXTS.includes(CloudDriveService.extension(entry)) || CloudDriveService.extension(entry) === '.zip';
  }

  async audioBook(id: string, parent: CloudDriveEntry, items: CloudDriveEntry[]): Promise<Book> {
    const provider = await this.provider(id);
    const bookId = await CloudDriveStore.instance.bookId(id, 'audio:' + parent.driveId + ':' + parent.id);
    const audio = items.filter((entry: CloudDriveEntry): boolean => CloudDriveService.isAudio(entry));
    const chapters: Chapter[] = audio.map((entry: CloudDriveEntry, index: number): Chapter => {
      const locator = this.locator(entry);
      return { id: bookId + ':' + entry.driveId + ':' + entry.id, index: index + 1, title: entry.name,
        duration: 0, source: { type: 'url', value: locator }, originSourceValue: locator };
    });
    const saved = await DataService.getBookById(CloudDriveStore.instance.getContext(), bookId);
    const book: Book = saved ?? { id: bookId, title: parent.name || provider.mount.name,
      author: provider.mount.name, narrator: '', cover: '', category: '', intro: '', totalDuration: 0,
      chapterCount: chapters.length, rating: 0, tags: [], chapters: [], bookUrl: '', sourceUrl: '' };
    book.contentType = 'audio';
    book.sourceUrl = CloudDriveService.scheme + id;
    book.bookUrl = this.locator(parent);
    book.chapters = chapters;
    book.chapterCount = chapters.length;
    book.tocComplete = true;
    await this.saveBook(book);
    return book;
  }

  async reloadAudio(book: Book): Promise<Book> {
    const id = book.sourceUrl.substring(CloudDriveService.scheme.length);
    const parent: CloudDriveEntry = JSON.parse(decodeURIComponent(book.bookUrl.substring(CloudDriveService.scheme.length)));
    return this.audioBook(id, parent, await this.list(id, parent));
  }

  async downloadFile(id: string, entry: CloudDriveEntry): Promise<LocalImportFile> {
    const context = CloudDriveStore.instance.getContext();
    const directory = context.cacheDir + '/cloud_drive_' + util.generateRandomUUID(true);
    await fileIo.mkdir(directory, true);
    const file = new LocalImportFile();
    file.ext = CloudDriveService.extension(entry);
    file.name = entry.name.substring(0, entry.name.length - file.ext.length);
    file.uri = directory + '/resource' + file.ext;
    try {
      await CloudDriveHttp.download(await (await this.provider(id)).readSource(entry), file.uri);
      return file;
    } catch (error) { await fileIo.rmdir(directory); throw new Error(error instanceof Error ? error.message : String(error)); }
  }

  async releaseFile(file: LocalImportFile): Promise<void> {
    await fileIo.rmdir(file.uri.substring(0, file.uri.lastIndexOf('/')));
  }

  async readBook(id: string, entry: CloudDriveEntry, progress: (message: string) => void): Promise<Book> {
    const context = CloudDriveStore.instance.getContext();
    const bookId = await CloudDriveStore.instance.bookId(id, 'text:' + entry.driveId + ':' + entry.id);
    const saved = await DataService.getBookById(context, bookId);
    if (saved !== undefined) { await this.favorite(saved); return saved; }
    progress(AppLocale.text($r('app.string.drive_downloading')));
    const file = await this.downloadFile(id, entry);
    try {
      const preview = await LocalBookImportService.preview(context, file);
      try {
        const book = await LocalBookImportService.importBook(context, file, bookId,
          preview.title || file.name, preview.author, preview.cover, progress);
        await this.saveBook(book);
        return book;
      } finally { await LocalBookImportService.releasePreview(preview); }
    } finally { await this.releaseFile(file); }
  }

  private async favorite(book: Book): Promise<void> {
    if (!await PreferenceService.isFavorite(book.id)) await PreferenceService.toggleFavorite(book.id);
    SearchCache.put(book);
  }

  private async saveBook(book: Book): Promise<void> {
    await DataService.addImportedBook(book);
    await this.favorite(book);
  }
}
