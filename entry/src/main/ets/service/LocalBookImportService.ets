import { AppLocale } from '../utils/AppLocale';
import { common } from '@kit.AbilityKit';
import { fileIo, statfs } from '@kit.CoreFileKit';
import { util, taskpool } from '@kit.ArkTS';
import { createTxtImporter, feedTxtImporter, releaseTxtImporter, TxtImportSection } from 'libhsda_core.so';
import { EpubParserService, EpubCatalogItem } from './text/EpubParserService';
import { Book, Chapter } from '../model/Book';
import { EpubCoverService } from './text/EpubCoverService';
import { MobiBookParser, MobiBookInfo } from './text/MobiBookParser';
import { MobiBookImages } from './text/MobiBookImages';
import { FileOpenRouting } from '../utils/FileOpenRouting';
import { DiagnosticLogService } from './DiagnosticLogService';
import { LocalImportTaskQueue } from './LocalImportTaskQueue';
import { LocalTextImage } from './text/LocalTextImage';
import { image } from '@kit.ImageKit';
import { LocalBookCatalog } from './text/LocalBookCatalog';
import { LocalBookHtmlText } from './text/LocalBookHtmlText';
import { cleanLocalBookHtmlBatch, cleanEpubBody } from './text/LocalBookHtmlWorker';
import { EpubContentProfile, EpubImportMode } from './text/EpubContentProfile';
import { EpubBackgroundImages } from './text/EpubBackgroundImages';
import { EpubChapterAssembler } from './text/EpubChapterAssembler';
import { EpubPageStyle, EpubStyleRun } from './text/EpubPageStyle';
import { EpubOriginalPart } from './text/EpubOriginalDocument';
import { EpubOriginalStore } from './text/EpubOriginalStore';

class EpubReadStats {
  openMs: number = 0;
  readMs: number = 0;
  convertMs: number = 0;
  cleanMs: number = 0;
  assembleMs: number = 0;
  reusedPreview: boolean = false;
  imageBytes: number = 0;
  imageCount: number = 0;
  imageFailures: number = 0;
  imageReused: number = 0;
  imageMs: number = 0;
  // 只缓存本次导入成功落盘的路径；不常驻图片内容，也不跨书籍共享。
  imagePaths: Map<string, string> = new Map();
  profile: EpubContentProfile = new EpubContentProfile();
}

class PreparedEpub {
  uri: string = '';
  directory: string = '';
  handler: EpubParserService;

  constructor(handler: EpubParserService) { this.handler = handler; }
}

class EpubTextBatch {
  originals: EpubOriginalPart[] = [];
  styles: EpubPageStyle[] = [];
  titles: string[] = [];
  fallbacks: string[] = [];
  html: string[] = [];
  chars: number = 0;
}

export class LocalImportFile {
  uri: string = '';
  name: string = '';
  ext: string = '';
}

export class LocalBookPreview {
  title: string = '';
  author: string = '';
  cover: string = '';
  directory: string = '';
}

export class LocalBookImportService {
  // 只保留最近一次 EPUB 预览，避免批选文件时常驻数百个解析器。
  private static preparedEpub: PreparedEpub | null = null;

  static async releasePreview(preview: LocalBookPreview): Promise<void> {
    if (LocalBookImportService.preparedEpub?.directory === preview.directory) {
      await LocalBookImportService.preparedEpub.handler.close();
      LocalBookImportService.preparedEpub = null;
    }
    if (preview.directory) await fileIo.rmdir(preview.directory).catch((): void => {});
  }

  private static async flushEpubText(batch: EpubTextBatch, chapters: EpubChapterAssembler,
    stats: EpubReadStats): Promise<void> {
    if (batch.html.length === 0) return;
    const cleanStarted = Date.now();
    let content: string[];
    try { content = JSON.parse(String(await taskpool.execute(cleanLocalBookHtmlBatch, batch.html))); }
    catch (_worker) { content = batch.html.map((html: string): string => LocalBookHtmlText.clean(html)); }
    stats.cleanMs += Date.now() - cleanStarted;
    const assembleStarted = Date.now();
    for (let index = 0; index < content.length; index++) {
      await chapters.add(batch.titles[index], content[index], batch.fallbacks[index], batch.styles[index], batch.originals[index]);
    }
    stats.assembleMs += Date.now() - assembleStarted;
    batch.html = []; batch.titles = []; batch.fallbacks = []; batch.styles = []; batch.originals = []; batch.chars = 0;
  }

  private static async epubBody(context: common.Context, handler: EpubParserService,
    index: number, html: string, directory: string, stats: EpubReadStats): Promise<string> {
    html = EpubContentProfile.body(html);
    const tags = /<(?:img|image)\b[^>]*>/gi;
    const images: string[] = [];
    const prefix = `HSDAEPUBIMAGE${index}X`;
    let marked = '';
    let start = 0;
    let match = tags.exec(html);
    while (match !== null) {
      marked += html.substring(start, match.index);
      const attr = /\s(?:src|(?:xlink:)?href)\s*=\s*["']([^"']+)["']/i.exec(match[0]);
      let token = '';
      if (attr !== null && !/^(?:[a-z]+:|\/\/)/i.test(attr[1])) {
        const imageStarted = Date.now();
        try {
          const resource = LocalBookHtmlText.decodeEntities(attr[1]).split('#')[0];
          const path = await LocalBookImportService.epubImage(context, handler, index, resource, directory, stats);
          if (path) {
            token = `${prefix}${images.length}END`;
            images.push(LocalTextImage.token(path));
          }
        } catch (error) {
          if (error instanceof Error && error.message === 'import_epub_images_limit') {
            throw new Error(context.resourceManager.getStringByNameSync(error.message));
          }
          // 普通小说可保留正文；漫画必须在结束前报告缺页，不能保存残缺书籍。
        } finally { stats.imageMs += Date.now() - imageStarted; }
      }
      if (!token) stats.imageFailures = (stats.imageFailures ?? 0) + 1;
      marked += token ? `\n${token}\n` : '\n';
      start = tags.lastIndex;
      match = tags.exec(html);
    }
    marked += html.substring(start);
    return String(await taskpool.execute(cleanEpubBody, marked, prefix, images));
  }

  private static async epubImage(context: common.Context, handler: EpubParserService,
    index: number, resource: string, directory: string, stats: EpubReadStats): Promise<string> {
    // 按 ZIP 中解析后的完整路径去重：不同目录的同名图片不能互相覆盖。
    const key = handler.getResourcePath(index, resource);
    if (!key) return '';
    const saved = stats.imagePaths.get(key);
    if (saved !== undefined) { stats.imageReused++; return saved; }
    const bytes = await handler.getResourceContent(index, resource);
    if (stats.imageBytes + bytes.byteLength > LocalBookImportService.MAX_EPUB_EXPANDED_BYTES) {
      throw new Error('import_epub_images_limit');
    }
    if (bytes.byteLength === 0 || bytes.byteLength > 20 * 1024 * 1024) return '';
    const source = image.createImageSource(bytes);
    try {
      const info = await source.getImageInfo();
      if (info.size.width <= 0 || info.size.height <= 0 || info.size.width * info.size.height > 32 * 1024 * 1024) return '';
      const path = `${directory}/image_${index}_${stats.imageCount}.img`;
      await LocalBookImportService.requireSpace(context, bytes.byteLength);
      const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        let offset = 0;
        while (offset < bytes.byteLength) {
          const written = await fileIo.write(file.fd, offset === 0 ? bytes : bytes.slice(offset));
          if (written <= 0) throw new Error('Incomplete EPUB image');
          offset += written;
        }
      } finally { await fileIo.close(file); }
      stats.imageBytes += bytes.byteLength;
      stats.imageCount++;
      stats.imagePaths.set(key, path);
      return path;
    } finally { await source.release(); }
  }
  static readonly MAX_CHAPTERS: number = 50000;
  static readonly MAX_EPUB_BYTES: number = 3 * 1024 * 1024 * 1024;
  // 解压内容和落盘图片共用容量上限，逐章/逐图处理的内存预算保持不变。
  static readonly MAX_EPUB_EXPANDED_BYTES: number = 6 * 1024 * 1024 * 1024;
  static readonly MAX_ARCHIVE_BYTES: number = 32 * 1024 * 1024 * 1024;
  static readonly MAX_EXPANDED_BYTES: number = 64 * 1024 * 1024 * 1024;
  static readonly TEXT_EXTS: string[] = FileOpenRouting.TEXT_EXTS;
  static readonly AUDIO_EXTS: string[] = ['.mp3', '.m4a', '.flac', '.wav', '.ogg', '.aac'];

  private static async openEpub(context: common.Context, path: string): Promise<EpubParserService> {
    let parser: EpubParserService | null = null;
    try {
      parser = await EpubParserService.open(path);
      await LocalBookImportService.requireSpace(context, parser.expandedSize * 2);
      return parser;
    } catch (error) {
      await parser?.close();
      const message = error instanceof Error ? error.message : String(error);
      if (message === 'EPUB_SIZE_LIMIT' || message === 'EPUB_EXPANDED_LIMIT') {
        throw new Error(context.resourceManager.getStringByNameSync(message === 'EPUB_SIZE_LIMIT' ?
          'import_epub_size_limit' : 'import_epub_expanded_limit'));
      }
      throw new Error(message);
    }
  }

  /** 选文件后预解析，不写入书架；临时封面在正式导入时复制到书籍目录。 */
  static async preview(context: common.Context, file: LocalImportFile): Promise<LocalBookPreview> {
    const result = new LocalBookPreview();
    result.title = file.name;
    if ((file.ext === '.mobi' || file.ext === '.azw3')) {
      result.directory = `${context.cacheDir}/book_preview_${Date.now()}_${Math.floor(Math.random() * 1000000)}`;
      await fileIo.mkdir(result.directory, true);
      try {
        const info = await LocalBookImportService.readMobi(context, file.uri, undefined, result.directory);
        result.title = info.title || file.name;
        result.author = info.author;
        result.cover = info.cover;
        if (!result.cover) {
          await fileIo.rmdir(result.directory);
          result.directory = '';
        }
        return result;
      } catch (error) {
        await fileIo.rmdir(result.directory).catch((): void => {});
        throw new Error(error instanceof Error ? error.message : String(error));
      }
    }
    if (file.ext === '.txt' || file.ext === '.html' || file.ext === '.htm') {
      const source = await fileIo.open(file.uri, fileIo.OpenMode.READ_ONLY);
      try {
        const buffer = new ArrayBuffer(16384);
        const length = await fileIo.read(source.fd, buffer);
        const sample = new Uint8Array(buffer, 0, length);
        const content = util.TextDecoder.create(LocalBookImportService.detectEncoding(sample))
          .decodeToString(sample, { stream: true });
        // TXT 没有标准书名元数据，正文中的简称或提及作品不能覆盖用户选择的文件名。
        const title = file.ext === '.txt' ? null : /<title[^>]*>([^<]{1,120})<\/title\s*>/i.exec(content);
        const author = /(?:^|\n)\s*作者[：:]\s*([^\r\n]{1,80})/.exec(content);
        if (title !== null) result.title = title[1].trim();
        if (author !== null) result.author = author[1].trim();
      } finally { await fileIo.close(source); }
      return result;
    }
    if (file.ext !== '.epub') return result;
    await LocalBookImportService.preparedEpub?.handler.close();
    LocalBookImportService.preparedEpub = null;
    result.directory = `${context.cacheDir}/book_preview_${Date.now()}_${Math.floor(Math.random() * 1000000)}`;
    await fileIo.mkdir(result.directory, true);
    let previewParser: EpubParserService | null = null;
    try {
      const size = await LocalBookImportService.fileSize(file.uri);
      if (size <= 0) throw new Error('Invalid EPUB size');
      if (size > LocalBookImportService.MAX_EPUB_BYTES) {
        throw new Error(context.resourceManager.getStringSync($r('app.string.import_epub_size_limit').id));
      }
      await LocalBookImportService.requireSpace(context, size * 3);
      // ZIP 支持通过已授权 URI 的 fd 随机读取，预览只读取目录、元数据和封面。
      const handler = await LocalBookImportService.openEpub(context, file.uri);
      previewParser = handler;
      const info = handler.getBookInfo();
      result.title = info.bookTitle || file.name;
      result.author = info.bookCreator;
      result.cover = await EpubCoverService.extract(handler, result.directory);
      const prepared = new PreparedEpub(handler);
      prepared.uri = file.uri; prepared.directory = result.directory;
      LocalBookImportService.preparedEpub = prepared;
      return result;
    } catch (error) {
      await previewParser?.close();
      await fileIo.rmdir(result.directory).catch((): void => {});
      throw new Error(error instanceof Error ? error.message : 'EPUB preview failed');
    }
  }

  static async requireSpace(context: common.Context, bytes: number): Promise<void> {
    const free = await statfs.getFreeSize(context.filesDir);
    if (!Number.isSafeInteger(bytes) || bytes < 0 || free < bytes + 256 * 1024 * 1024) {
      throw new Error(AppLocale.text($r('app.string.localized_local_book_import_service_002')));
    }
  }

  static async copyFile(uri: string, destination: string): Promise<void> {
    const source = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    let target: fileIo.File | null = null;
    try {
      target = await fileIo.open(destination, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      await fileIo.copyFile(source.fd, target.fd);
    } finally {
      if (target !== null) await fileIo.close(target);
      await fileIo.close(source);
    }
  }

  static async fileSize(uri: string): Promise<number> {
    const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    try { return (await fileIo.stat(file.fd)).size; }
    finally { await fileIo.close(file); }
  }

  static async writeText(path: string, text: string): Promise<void> {
    const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try { await fileIo.write(file.fd, text); }
    finally { await fileIo.close(file); }
  }

  /** ZIP 中的音频直接移动；普通文件每批预留总空间，再执行最多四路复制。 */
  static async importAudioChapters(context: common.Context, bookId: string, directory: string,
    files: LocalImportFile[], extractRoot: string, probe: (path: string) => Promise<number>,
    progress: (completed: number, total: number) => void): Promise<Chapter[]> {
    const started = Date.now();
    const queue = new LocalImportTaskQueue();
    const chapters: Chapter[] = [];
    let completed = 0;
    let lastProgressAt = 0;
    try {
      for (let offset = 0; offset < files.length; offset += 4) {
        const batch = files.slice(offset, offset + 4);
        const sizes = await Promise.all(batch.map((file: LocalImportFile): Promise<number> =>
          file.uri.startsWith(extractRoot + '/') ? Promise.resolve(0) : LocalBookImportService.fileSize(file.uri)));
        const needed = sizes.reduce((sum: number, size: number): number => sum + size, 0);
        if (needed > 0) await LocalBookImportService.requireSpace(context, needed);
        for (let position = 0; position < batch.length; position++) {
          const index = offset + position;
          const file = batch[position];
          const destination = `${directory}/${index + 1}${file.ext}`;
          await queue.add(async (): Promise<void> => {
            if (file.uri.startsWith(extractRoot + '/')) await fileIo.moveFile(file.uri, destination);
            else await LocalBookImportService.copyFile(file.uri, destination);
            const duration = files.length <= 500 ? await probe(destination) : 0;
            const chapter: Chapter = {
              id: `${bookId}-c${index + 1}`, index: index + 1, title: file.name, duration: duration,
              source: { type: 'file', value: destination }
            };
            chapters[index] = chapter;
            completed++;
            const now = Date.now();
            if (now - lastProgressAt >= 150 || completed === files.length) {
              lastProgressAt = now;
              progress(completed, files.length);
            }
          });
        }
        await queue.finish();
      }
      DiagnosticLogService.info('import.timing', `format=audio; chapters=${chapters.length}; ` +
        `copyAndProbeMs=${queue.busyMs}; totalMs=${Date.now() - started}`);
      return chapters;
    } catch (error) {
      await queue.settle();
      throw new Error(DiagnosticLogService.describe(error));
    }
  }

  /** 有上限的单章节文件，正文读取不需要在线书源。 */
  static async appendText(book: Book, directory: string, title: string, text: string,
    writes?: LocalImportTaskQueue, preserveChapter: boolean = false): Promise<void> {
    // 已有目录或 TXT 标题边界时保留整章；正文读取仍有单章内存上限。
    if (preserveChapter && text.length > 8 * 1024 * 1024) throw new Error('EPUB_CHAPTER_TOO_LARGE');
    let offset = 0;
    while (offset < text.length) {
      let end = preserveChapter ? text.length : Math.min(text.length, offset + 32000);
      if (end < text.length) {
        const newline = text.lastIndexOf('\n', end);
        if (newline > offset + 16000) end = newline;
        const code = text.charCodeAt(end - 1);
        if (code >= 0xD800 && code <= 0xDBFF) end--;
        const imageStart = text.lastIndexOf('\uFFF9', end - 1);
        if (imageStart >= offset && text.indexOf('\uFFFB', imageStart) >= end) end = imageStart;
      }
      const content = text.substring(offset, end).trim();
      if (content.length > 0) {
        if (book.chapters.length >= LocalBookImportService.MAX_CHAPTERS) throw new Error(AppLocale.text($r('app.string.localized_local_book_import_service_003')));
        const index = book.chapters.length;
        const path = `${directory}/${index}.txt`;
        if (writes) {
          await writes.writeText(path, content);
        } else {
          await LocalBookImportService.writeText(path, content);
        }
        const chapter: Chapter = {
          id: `${book.id}-c${index}`, index: index + 1,
          title: offset === 0 ? title : AppLocale.text($r('app.string.localized_local_book_import_service_001'), String(title)), duration: 0,
          source: { type: 'file', value: path }
        };
        book.chapters.push(chapter);
      }
      offset = end;
    }
  }

  static htmlText(html: string): string {
    return LocalBookHtmlText.clean(html);
  }

  static detectEncoding(sample: Uint8Array): string {
    if (sample[0] === 0xFF && sample[1] === 0xFE) return 'utf-16le';
    if (sample[0] === 0xFE && sample[1] === 0xFF) return 'utf-16be';
    if (sample[0] === 0xEF && sample[1] === 0xBB && sample[2] === 0xBF) return 'utf-8';
    try {
      util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(sample, { stream: true });
      return 'utf-8';
    } catch (_error) { return 'gb18030'; }
  }

  /** 64 KiB 流式读取 TXT；章节标题分段，无标题的长文按 32000 字符分段。 */
  private static async importText(book: Book, directory: string, uri: string,
    html: boolean, progress: (text: string) => void, writes: LocalImportTaskQueue): Promise<void> {
    const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    let txtParser: Object | undefined = undefined;
    try {
      const size = (await fileIo.stat(file.fd)).size;
      const max = (html ? 32 : 256) * 1024 * 1024;
      if (size <= 0 || size > max) throw new Error(html ? AppLocale.text($r('app.string.localized_local_book_import_service_004')) : AppLocale.text($r('app.string.localized_local_book_import_service_005')));
      const buffer = new ArrayBuffer(65536);
      const firstLength = await fileIo.read(file.fd, buffer, { offset: 0, length: Math.min(buffer.byteLength, size) });
      const decoder = util.TextDecoder.create(LocalBookImportService.detectEncoding(new Uint8Array(buffer, 0, firstLength)));
      let offset = 0;
      if (!html) txtParser = createTxtImporter(book.title);
      let htmlContent = '';
      while (offset < size) {
        const count = await fileIo.read(file.fd, buffer, { offset: offset, length: Math.min(buffer.byteLength, size - offset) });
        if (count <= 0) throw new Error(AppLocale.text($r('app.string.localized_local_book_import_service_006')));
        offset += count;
        const decoded = decoder.decodeToString(new Uint8Array(buffer, 0, count), { stream: offset < size });
        if (html) { htmlContent += decoded; continue; }
        if (txtParser !== undefined) {
          const sections: TxtImportSection[] = await feedTxtImporter(txtParser, decoded, offset === size);
          for (const section of sections) {
            await LocalBookImportService.appendText(book, directory, section.title, section.content,
              writes, section.preserveChapter);
          }
        }
        progress(`${book.title} ${Math.floor(offset * 100 / size)}%`);
      }
      if (html) {
        const original = new EpubOriginalStore(directory, writes);
        const href = 'source.html';
        await original.capture(0, href, htmlContent, async (relative: string): Promise<ArrayBuffer | undefined> => {
          // 只读取同目录及子目录的配套资源；文档提供方未授权的资源正常回退。
          if (relative.startsWith('/') || relative.split('/').includes('..') || /[:\\\u0000-\u001f]/.test(relative)) return undefined;
          const resource = await fileIo.open(uri.substring(0, uri.lastIndexOf('/') + 1) + relative, fileIo.OpenMode.READ_ONLY);
          try {
            const length = (await fileIo.stat(resource.fd)).size;
            if (length <= 0 || length > EpubOriginalStore.MAX_RESOURCE) return undefined;
            const bytes = new ArrayBuffer(length);
            let read = 0;
            while (read < length) {
              const chunk = new ArrayBuffer(Math.min(65536, length - read));
              const count = await fileIo.read(resource.fd, chunk, { offset: read, length: chunk.byteLength });
              if (count <= 0) return undefined;
              new Uint8Array(bytes).set(new Uint8Array(chunk, 0, count), read);
              read += count;
            }
            return bytes;
          } finally { await fileIo.close(resource); }
        });
        for (const part of LocalBookCatalog.htmlLayout(htmlContent, book.title, uri.substring(uri.lastIndexOf('/') + 1))) {
          const content = LocalBookImportService.htmlText(htmlContent.substring(part.start, part.end));
          const index = book.chapters.length;
          await LocalBookImportService.appendText(book, directory, part.title, content, writes, true);
          if (book.chapters.length > index) {
            const mapping = new EpubOriginalPart(0, href, part.start, part.end);
            mapping.length = content.trim().length;
            await original.saveChapter(index, [mapping]);
          }
        }
        await original.finish(book.id, book.chapters.length);
      }
    } finally {
      if (txtParser !== undefined) releaseTxtImporter(txtParser);
      await fileIo.close(file);
    }
  }

  private static async readMobi(context: common.Context, uri: string,
    consume?: (text: string, info: MobiBookInfo, percent: number) => Promise<void>,
    coverDirectory: string = ''): Promise<MobiBookInfo> {
    try { return await MobiBookParser.read(uri, consume, coverDirectory); }
    catch (error) {
      if (error instanceof Error && error.message.startsWith('import_mobi_')) {
        throw new Error(context.resourceManager.getStringByNameSync(error.message));
      }
      throw new Error(error instanceof Error ? error.message : String(error));
    }
  }

  private static async importMobi(context: common.Context, book: Book, directory: string,
    file: LocalImportFile, title: string, author: string, progress: (text: string) => void,
    writes: LocalImportTaskQueue, mode: EpubImportMode, profile: EpubContentProfile): Promise<void> {
    const chunks: string[] = [];
    const info = await LocalBookImportService.readMobi(context, file.uri,
      async (text: string, metadata: MobiBookInfo, percent: number): Promise<void> => {
        if (!title && metadata.title) book.title = metadata.title;
        chunks.push(text);
        progress(`${book.title} ${percent}%`);
      }, book.cover.length === 0 ? directory : '');
    if (!book.cover) book.cover = info.cover;
    if (!author && info.author) book.author = info.author;
    const html = chunks.join('');
    chunks.length = 0;
    const images = new MobiBookImages();
    const source = await fileIo.open(file.uri, fileIo.OpenMode.READ_ONLY);
    try {
      const parts = LocalBookCatalog.html(html, book.title, file.name, info.encoding);
      for (let index = 0; index < parts.length; index++) {
        const part = parts[index];
        const section = html.substring(part.start, part.end);
        if (mode === 'auto') profile.observe(section);
        await LocalBookImportService.appendText(book, directory, part.title,
          await images.body(context, source.fd, info, section, directory), writes);
        progress(`${book.title} ${index + 1}/${parts.length}`);
      }
    } catch (error) {
      if (error instanceof Error && error.message.startsWith('import_mobi_')) {
        throw new Error(context.resourceManager.getStringByNameSync(error.message));
      }
      throw new Error(error instanceof Error ? error.message : String(error));
    } finally { await fileIo.close(source); }
  }

  private static async importPdf(context: common.Context, book: Book, directory: string,
    file: LocalImportFile, size: number, progress: (text: string) => void,
    writes: LocalImportTaskQueue): Promise<void> {
    if (!canIUse('SystemCapability.OfficeService.PDFService.Core')) {
      throw new Error(context.resourceManager.getStringSync($r('app.string.import_pdf_unsupported').id));
    }
    if (size <= 0 || size > 1024 * 1024 * 1024) {
      throw new Error(context.resourceManager.getStringSync($r('app.string.import_pdf_limit').id));
    }
    try {
      const path = `${directory}/source.pdf`;
      await LocalBookImportService.copyFile(file.uri, path);
      const pdf = await import('./text/PdfImportService');
      const pages = await pdf.PdfImportService.render(path, directory, (completed: number, total: number): void => {
        progress(context.resourceManager.getStringSync($r('app.string.import_pdf_progress').id, completed, total));
      });
      // 每 50 页一节，复用漫画连续阅读、翻页、目录和逐页进度。
      for (let start = 0; start < pages; start += 50) {
        const end = Math.min(pages, start + 50);
        const tokens: string[] = [];
        for (let index = start; index < end; index++) {
          tokens.push(LocalTextImage.token(`${directory}/image_${index}_0.img`));
        }
        await LocalBookImportService.appendText(book, directory,
          context.resourceManager.getStringSync($r('app.string.import_pdf_section').id, start + 1, end),
          tokens.join('\n'), writes);
      }
      // 未上传封面时保留空值，让书架与导入预览使用同一默认书名封面。
      book.contentType = 'comic';
      book.intro = context.resourceManager.getStringSync($r('app.string.import_pdf_intro').id);
    } catch (error) {
      const code = error instanceof Error ? error.message : '';
      let message: Resource = $r('app.string.import_pdf_invalid');
      if (code === 'import_pdf_password') message = $r('app.string.import_pdf_password');
      else if (code === 'import_pdf_limit') message = $r('app.string.import_pdf_limit');
      else if (code === 'import_pdf_space') message = $r('app.string.import_pdf_space');
      else if (code === 'import_pdf_write_failed') message = $r('app.string.import_pdf_write_failed');
      throw new Error(context.resourceManager.getStringSync(message.id));
    }
  }

  private static async importCba(context: common.Context, book: Book, directory: string,
    file: LocalImportFile, progress: (text: string) => void, writes: LocalImportTaskQueue): Promise<void> {
    try {
      const cba = await import('./text/CbaImportService');
      const pages = await cba.CbaImportService.extract(file.uri, directory, (completed: number, total: number): void => {
        progress(context.resourceManager.getStringSync($r('app.string.import_cba_progress').id, completed, total));
      });
      for (let start = 0; start < pages; start += 50) {
        const end = Math.min(pages, start + 50);
        const tokens: string[] = [];
        for (let index = start; index < end; index++) {
          tokens.push(LocalTextImage.token(`${directory}/image_${index}_0.img`));
        }
        await LocalBookImportService.appendText(book, directory,
          context.resourceManager.getStringSync($r('app.string.import_pdf_section').id, start + 1, end),
          tokens.join('\n'), writes);
      }
      if (!book.cover) {
        const cover = await import('./text/BookCoverImageService');
        book.cover = await cover.BookCoverImageService.decode(`${directory}/image_0_0.img`, directory);
      }
      book.contentType = 'comic';
      book.intro = context.resourceManager.getStringSync($r('app.string.import_local_comic').id);
    } catch (error) {
      const code = error instanceof Error ? error.message : '';
      const known = ['import_cba_invalid', 'import_cba_limit', 'import_cba_password', 'import_cba_volume',
        'import_cba_method', 'import_cba_space', 'import_cba_write', 'import_cba_no_images', 'import_cba_image'];
      throw new Error(context.resourceManager.getStringByNameSync(known.includes(code) ? code : 'import_cba_invalid'));
    }
  }

  static async importBook(context: common.Context, file: LocalImportFile, id: string,
    title: string, author: string, cover: string, progress: (text: string) => void,
    epubMode: EpubImportMode = 'auto'): Promise<Book> {
    const started = Date.now();
    const writes = new LocalImportTaskQueue();
    const epubStats = new EpubReadStats();
    let lastProgressAt = 0;
    let latestProgress = '';
    let shownProgress = '';
    const report = (text: string): void => {
      latestProgress = text;
      const now = Date.now();
      if (now - lastProgressAt >= 150 && shownProgress !== text) {
        lastProgressAt = now;
        shownProgress = text;
        progress(text);
      }
    };
    const directory = `${context.filesDir}/ebooks/${id}`;
    const book: Book = {
      id: id, contentType: 'text', title: title || file.name, author: author || AppLocale.text($r('app.string.localized_block_more_page_001')),
      narrator: '', cover: cover, category: 'import', intro: '本地电子书', totalDuration: 0,
      chapterCount: 0, rating: 0, tags: ['本地导入'], chapters: [],
      bookUrl: `local-text://${id}`, sourceUrl: ''
    };
    await fileIo.mkdir(directory, true);
    let stage = 'prepare';
    let parseStarted = started;
    let prepareMs = 0;
    let activeEpub: EpubParserService | null = null;
    try {
      if (cover.length > 0) {
        const localCover = `${directory}/cover${cover.toLowerCase().endsWith('.png') ? '.png' : '.jpg'}`;
        await LocalBookImportService.copyFile(cover, localCover);
        book.cover = localCover;
      }
      const size = await LocalBookImportService.fileSize(file.uri);
      stage = 'space';
      await LocalBookImportService.requireSpace(context, size * 3);
      DiagnosticLogService.info('import.file', `format=${file.ext}; bytes=${size}`);
      stage = 'parse';
      parseStarted = Date.now();
      prepareMs = parseStarted - started;
      if (file.ext === '.cba') {
        await LocalBookImportService.importCba(context, book, directory, file, report, writes);
        if (epubMode === 'text') book.contentType = 'text';
      } else if (file.ext === '.pdf') {
        await LocalBookImportService.importPdf(context, book, directory, file, size, report, writes);
        if (epubMode === 'text') book.contentType = 'text';
      } else if ((file.ext === '.mobi' || file.ext === '.azw3')) {
        await LocalBookImportService.importMobi(context, book, directory, file, title, author, report, writes,
          epubMode, epubStats.profile);
      } else if (file.ext === '.epub') {
        if (size > LocalBookImportService.MAX_EPUB_BYTES) {
          throw new Error(context.resourceManager.getStringSync($r('app.string.import_epub_size_limit').id));
        }
        const openStarted = Date.now();
        const prepared = LocalBookImportService.preparedEpub;
        let handler: EpubParserService;
        if (prepared !== null && prepared.uri === file.uri) {
          handler = prepared.handler;
          LocalBookImportService.preparedEpub = null;
          epubStats.reusedPreview = true;
        } else {
          handler = await LocalBookImportService.openEpub(context, file.uri);
        }
        activeEpub = handler;
        epubStats.openMs = Date.now() - openStarted;
        const info = handler.getBookInfo();
        if (book.cover.length === 0) book.cover = await EpubCoverService.extract(handler, directory);
        if (!title && info.bookTitle) book.title = info.bookTitle;
        if (!author) book.author = info.bookCreator || book.author;
        const spine = handler.getSpineList();
        const catalog = handler.getCatalogList();
        const catalogIndex = LocalBookCatalog.epubIndex(spine, catalog);
        const hasCatalog = Array.from(catalogIndex.values()).some((items: EpubCatalogItem[]): boolean =>
          items.some((item: EpubCatalogItem): boolean => item.catalogName.trim().length > 0));
        DiagnosticLogService.info('import.epub_index', `spines=${spine.length}; catalog=${catalog.length}; ` +
          `buckets=${catalogIndex.size}; emptyIds=${spine.filter((item): boolean => !item.idRef).length}`);
        const batch = new EpubTextBatch();
        const original = new EpubOriginalStore(directory, writes);
        const chapters = new EpubChapterAssembler(async (title: string, content: string, styles: EpubStyleRun[],
          originals: EpubOriginalPart[]): Promise<void> => {
          const index = book.chapters.length;
          await LocalBookImportService.appendText(book, directory, title, content, writes, true);
          if (epubMode !== 'comic') await original.saveChapter(index, originals);
          if (styles.some((run: EpubStyleRun): boolean => run.style.visible())) {
            const json = JSON.stringify(styles);
            await writes.writeText(`${directory}/${index}.style.json`, json);
          }
        });
        const savedBackgrounds: Map<string, string> = new Map();
        const backgrounds = new EpubBackgroundImages();
        let spineBatch: string[] = [];
        let batchStart = 0;
        let nextSpineFailure = '';
        const prefetch = (start: number): Promise<string[]> => handler.getSpineBatch(start)
          .catch((error: Error): string[] => { nextSpineFailure = error.message || String(error); return []; });
        let nextSpineBatch: Promise<string[]> | null = spine.length > 0 ? prefetch(0) : null;
        if (spine.length > LocalBookImportService.MAX_CHAPTERS) throw new Error(AppLocale.text($r('app.string.localized_local_book_import_service_007')));
        for (let index = 0; index < spine.length; index++) {
          report(`${book.title} ${index + 1}/${spine.length}`);
          const readStarted = Date.now();
          if (index >= batchStart + spineBatch.length) {
            batchStart = index;
            if (nextSpineBatch !== null) spineBatch = await nextSpineBatch;
            if (nextSpineFailure) throw new Error(nextSpineFailure);
            const nextStart = index + spineBatch.length;
            nextSpineBatch = nextStart < spine.length ? prefetch(nextStart) : null;
          }
          const rawHtml = spineBatch[index - batchStart];
          if (epubMode !== 'comic') {
            await original.capture(index, spine[index].href, rawHtml, (path: string): Promise<ArrayBuffer> =>
              handler.getResourceContent(index, path), (paths: string[]): Promise<Array<ArrayBuffer | undefined>> =>
                handler.getResourceBatch(index, paths));
          }
          const readStyle = async (path: string): Promise<string> => {
            const bytes = await handler.getResourceContent(index, path);
            if (bytes.byteLength > 512 * 1024) return '';
            return util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(bytes));
          };
          const pageStyle = epubMode === 'comic' ? new EpubPageStyle() :
            await backgrounds.inspect(rawHtml, spine[index].href, readStyle);
          const html = epubMode === 'comic' ? await backgrounds.expand(rawHtml, spine[index].href, readStyle) : rawHtml;
          if (pageStyle.image) {
            const resource = pageStyle.image;
            let saved = savedBackgrounds.get(resource);
            if (saved === undefined) {
              const relative = EpubBackgroundImages.relative(spine[index].href, resource)
                .replace(/&/g, '&amp;').replace(/"/g, '&quot;');
              const marker = await LocalBookImportService.epubBody(context, handler, index,
                `<img src="${relative}"/>`, directory, epubStats);
              const match = LocalTextImage.pattern().exec(marker);
              saved = match ? match[1].substring(directory.length + 1) : '';
              savedBackgrounds.set(resource, saved);
            }
            pageStyle.image = saved;
          }
          epubStats.readMs += Date.now() - readStarted;
          const convertStarted = Date.now();
          const previousWait = writes.waitMs;
          const fallback = `${book.title} ${index + 1}`;
          for (const part of LocalBookCatalog.epub(html, spine[index],
            catalogIndex.get(LocalBookCatalog.spineKey(spine[index])) ?? [], fallback, hasCatalog)) {
            const section = html.substring(part.start, part.end);
            const originalPart = new EpubOriginalPart(index, spine[index].href, part.start, part.end);
            if (epubMode === 'auto') epubStats.profile.observe(section);
            if (/<(?:img|image)\b/i.test(section) || section.length > 512 * 1024) {
              await LocalBookImportService.flushEpubText(batch, chapters, epubStats);
              await chapters.add(part.title,
                await LocalBookImportService.epubBody(context, handler, index, section, directory, epubStats), fallback, pageStyle, originalPart);
            } else {
              if (batch.chars + section.length > 512 * 1024) {
                await LocalBookImportService.flushEpubText(batch, chapters, epubStats);
              }
              batch.html.push(section); batch.titles.push(part.title); batch.fallbacks.push(fallback); batch.styles.push(pageStyle);
              batch.originals.push(originalPart);
              batch.chars += section.length;
              if (batch.html.length >= 64 || batch.chars >= 512 * 1024) {
                await LocalBookImportService.flushEpubText(batch, chapters, epubStats);
              }
            }
          }
          epubStats.convertMs += Date.now() - convertStarted - (writes.waitMs - previousWait);
          if ((index + 1) % 500 === 0) DiagnosticLogService.info('import.epub_progress',
            `completed=${index + 1}; readMs=${epubStats.readMs}; convertMs=${epubStats.convertMs}; ` +
            `writeWaitMs=${writes.waitMs}`);
        }
        const flushStarted = Date.now();
        const previousWait = writes.waitMs;
        await LocalBookImportService.flushEpubText(batch, chapters, epubStats);
        await chapters.finish();
        if (epubMode !== 'comic' && !(epubMode === 'auto' && epubStats.profile.isComic())) {
          await original.finish(id, book.chapters.length);
        }
        epubStats.convertMs += Date.now() - flushStarted - (writes.waitMs - previousWait);
      } else {
        await LocalBookImportService.importText(book, directory, file.uri, file.ext !== '.txt', report, writes);
      }
      stage = 'write';
      await writes.finish();
      if ((file.ext === '.epub' || (file.ext === '.mobi' || file.ext === '.azw3')) && (epubMode === 'comic' ||
        (epubMode === 'auto' && epubStats.profile.isComic()))) {
        if (epubStats.imageFailures > 0) {
          throw new Error(context.resourceManager.getStringSync($r('app.string.import_epub_images_failed').id,
            epubStats.imageFailures));
        }
        await LocalBookImportService.finishComic(context, book);
      }
      if (book.chapters.length === 0) throw new Error(AppLocale.text($r('app.string.localized_local_book_import_service_008')));
      if (latestProgress && latestProgress !== shownProgress) progress(latestProgress);
      book.chapterCount = book.chapters.length;
      DiagnosticLogService.info('import.parsed', `format=${file.ext}; chapters=${book.chapterCount}`);
      // I/O 与解析重叠，writeBusyMs 不能与 parseReadMs 相加；writeWaitMs 为实际阻塞解析的时间。
      DiagnosticLogService.info('import.timing', `format=${file.ext}; chapters=${book.chapterCount}; ` +
        `prepareMs=${prepareMs}; parseReadMs=${Date.now() - parseStarted - writes.waitMs}; ` +
        `writeWaitMs=${writes.waitMs}; writeBusyMs=${writes.busyMs}; totalMs=${Date.now() - started}; ` +
        `epubOpenMs=${epubStats.openMs}; epubReadMs=${epubStats.readMs}; epubConvertMs=${epubStats.convertMs}; ` +
        `epubCleanMs=${epubStats.cleanMs}; epubAssembleMs=${epubStats.assembleMs}; ` +
        `epubImageMs=${epubStats.imageMs}; epubImages=${epubStats.imageCount}; epubImageReused=${epubStats.imageReused}; ` +
        `epubReusedPreview=${epubStats.reusedPreview}`);
      return book;
    } catch (error) {
      await writes.settle();
      await activeEpub?.close();
      DiagnosticLogService.failure(`import.${stage}`, error, `format=${file.ext}`);
      try { await fileIo.rmdir(directory); } catch (_cleanup) { /* 保留原始错误 */ }
      const message = error instanceof Error ? error.message : String(error);
      if (message === 'TXT_CHAPTER_TOO_LARGE') {
        throw new Error(context.resourceManager.getStringSync($r('app.string.import_txt_chapter_limit').id));
      }
      throw new Error(message === 'EPUB_CHAPTER_TOO_LARGE' ?
        context.resourceManager.getStringSync($r('app.string.import_epub_chapter_limit').id) : message);
    } finally { await activeEpub?.close(); }
  }

  private static async finishComic(context: common.Context, book: Book): Promise<void> {
    const chapters: Chapter[] = [];
    for (const chapter of book.chapters) {
      const content = await fileIo.readText(chapter.source.value);
      const pages = content.match(LocalTextImage.pattern()) ?? [];
      if (pages.length === 0) { await fileIo.unlink(chapter.source.value); continue; }
      await LocalBookImportService.writeText(chapter.source.value, pages.join('\n'));
      chapter.index = chapters.length + 1;
      chapters.push(chapter);
    }
    if (chapters.length === 0) {
      throw new Error(context.resourceManager.getStringSync($r('app.string.import_epub_no_images').id));
    }
    book.contentType = 'comic';
    book.intro = context.resourceManager.getStringSync($r('app.string.import_local_comic').id);
    book.chapters = chapters;
  }
}
