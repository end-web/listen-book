import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { fileIo, picker } from '@kit.CoreFileKit';
import { Book } from '../model/Book';
import { BookListDocument, BookListGroupRecord, BookListItem, BookListRecord } from '../model/BookList';
import { BookPresentation, BookPresentationEdit } from '../model/BookPresentation';
import { BookSource } from '../model/BookSource';
import { DataService } from './DataService';
import { PreferenceService } from './PreferenceService';
import { SourceDataService } from './SourceDataService';

/** 书单仅迁移书籍元数据，阅读与播放复用现有书源。 */
export class BookListService {
  static async shelf(context: common.Context): Promise<BookListItem[]> {
    const favoriteIds = await PreferenceService.getShelfFavorites();
    const books = await DataService.getBooks(context);
    const sources = await SourceDataService.getSources();
    const byId = new Map<string, Book>();
    for (const book of books) byId.set(book.id, book);
    const result: BookListItem[] = [];
    for (const id of favoriteIds) {
      const book = byId.get(id);
      if (book && !BookPresentation.isHidden(id)) {
        const source = sources.find((entry: BookSource): boolean => entry.bookSourceUrl === book.sourceUrl);
        result.push(new BookListItem(book, BookPresentation.get(id)?.group ?? '', source?.bookSourceName ?? ''));
      }
    }
    return result;
  }

  static async pick(context: common.Context): Promise<BookListItem[] | null> {
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['JSON|.json'];
    const uris = await new picker.DocumentViewPicker(context).select(options);
    if (uris.length === 0) return null;
    const file = await fileIo.open(uris[0], fileIo.OpenMode.READ_ONLY);
    let raw: string;
    try {
      const size = (await fileIo.stat(file.fd)).size;
      const bytes = new Uint8Array(size);
      let offset = 0;
      while (offset < size) {
        const chunk = new ArrayBuffer(Math.min(65536, size - offset));
        const count = await fileIo.read(file.fd, chunk);
        if (count === 0) break;
        bytes.set(new Uint8Array(chunk, 0, count), offset);
        offset += count;
      }
      raw = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(bytes);
    } finally {
      await fileIo.close(file);
    }
    return BookListService.parse(raw);
  }

  static parse(raw: string): BookListItem[] {
    const text = raw.replace(/^\uFEFF/, '').trim();
    let records: BookListRecord[];
    let groups: BookListGroupRecord[] = [];
    if (text.startsWith('[')) {
      records = JSON.parse(text);
    } else {
      const document: BookListDocument = JSON.parse(text);
      records = document.books;
      groups = document.bookGroups ?? [];
    }
    if (!Array.isArray(records)) throw new Error('booklist_invalid');
    const result: BookListItem[] = [];
    const seen = new Set<string>();
    for (const record of records) {
      const title = BookListService.text(record.name) || BookListService.text(record.title);
      if (!title) continue;
      const book: Book = {
        id: `booklist_${util.generateRandomUUID()}`,
        title: title, author: BookListService.text(record.author),
        narrator: BookListService.text(record.narrator),
        contentType: record.contentType ?? ((record.type & 32) !== 0 ? 'audio' :
          (record.type & 64) !== 0 ? 'comic' : 'text'),
        cover: BookListService.portableCover(BookListService.text(record.customCoverUrl)) ||
          BookListService.portableCover(BookListService.text(record.coverUrl)) ||
          BookListService.portableCover(BookListService.text(record.cover)),
        category: BookListService.text(record.kind) || BookListService.text(record.category),
        intro: BookListService.text(record.intro), wordCount: BookListService.text(record.wordCount),
        latestChapterTitle: BookListService.text(record.latestChapterTitle),
        totalDuration: 0, chapterCount: record.totalChapterNum || record.chapterCount || 0,
        rating: 0, tags: [], chapters: [], tocComplete: false,
        bookUrl: BookListService.text(record.bookUrl),
        sourceUrl: BookListService.text(record.origin) || BookListService.text(record.sourceUrl)
      };
      if (book.sourceUrl === 'local') { book.sourceUrl = ''; book.bookUrl = ''; }
      const key = BookListService.identity(book);
      if (seen.has(key)) continue;
      seen.add(key);
      const group = groups.find((entry: BookListGroupRecord): boolean =>
        entry.groupId > 0 && ((record.group ?? 0) & entry.groupId) !== 0);
      result.push(new BookListItem(book, BookListService.text(record.groupName) || group?.groupName || '',
        BookListService.text(record.originName)));
    }
    if (result.length === 0) throw new Error('booklist_invalid');
    return result;
  }

  static async importItems(context: common.Context, items: BookListItem[], targetGroup: string): Promise<number> {
    const current = await DataService.getBooks(context);
    const byIdentity = new Map<string, Book>();
    for (const book of current) byIdentity.set(BookListService.identity(book), book);
    const additions: Book[] = [];
    const covers: BookPresentationEdit[] = [];
    const ids: string[] = [];
    const grouped = new Map<string, string[]>();
    for (const item of items) {
      const previous = byIdentity.get(BookListService.identity(item.book));
      const book = previous ?? item.book;
      if (previous === undefined) {
        additions.push(book);
        byIdentity.set(BookListService.identity(book), book);
      } else if (item.book.cover && !BookPresentation.get(book.id)?.cover) {
        const presentation = BookPresentation.get(book.id);
        const edit = new BookPresentationEdit();
        edit.bookId = book.id;
        edit.title = presentation?.title ?? '';
        edit.cover = item.book.cover;
        edit.group = presentation?.group ?? '';
        edit.hidden = presentation?.hidden === true;
        covers.push(edit);
      }
      ids.push(book.id);
      const group = targetGroup.trim() || item.group;
      if (group) grouped.set(group, (grouped.get(group) ?? []).concat(book.id));
    }
    await DataService.restoreBackupBookShells(additions, true);
    if (covers.length > 0) {
      const coverIds = new Set<string>(covers.map((edit: BookPresentationEdit): string => edit.bookId));
      const edits = BookPresentation.edits.filter((edit: BookPresentationEdit): boolean => !coverIds.has(edit.bookId));
      await PreferenceService.saveBookPresentation(edits.concat(covers), BookPresentation.groups.slice());
    }
    for (const group of grouped.keys()) {
      await PreferenceService.setBookGroup(grouped.get(group) ?? [], group);
    }
    await PreferenceService.addFavorites(ids);
    return ids.length;
  }

  static async save(context: common.Context, items: BookListItem[]): Promise<boolean> {
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = ['bookshelf.json'];
    options.fileSuffixChoices = ['.json'];
    const uris = await new picker.DocumentViewPicker(context).save(options);
    if (uris.length === 0) return false;
    const records = items.map((item: BookListItem): BookListRecord => BookListService.exportRecord(item));
    const file = await fileIo.open(uris[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try { await fileIo.write(file.fd, JSON.stringify(records, null, 2)); }
    finally { await fileIo.close(file); }
    return true;
  }

  private static exportRecord(item: BookListItem): BookListRecord {
    const book = item.book;
    const record = new BookListRecord();
    record.name = book.title;
    record.author = book.author;
    record.bookUrl = book.bookUrl;
    record.origin = book.sourceUrl;
    record.originName = item.sourceName;
    record.coverUrl = BookListService.portableCover(book.cover);
    record.intro = book.intro;
    record.kind = book.category;
    record.type = book.contentType === 'comic' ? 64 : book.contentType === 'text' ? 8 : 32;
    record.groupName = item.group;
    record.latestChapterTitle = book.latestChapterTitle ?? '';
    record.totalChapterNum = book.chapterCount;
    record.wordCount = book.wordCount ?? '';
    record.narrator = book.narrator;
    return record;
  }

  private static identity(book: Book): string {
    return book.bookUrl ? JSON.stringify([book.sourceUrl, book.bookUrl]) :
      JSON.stringify([book.contentType ?? 'audio', book.title, book.author]);
  }

  private static text(value: string | undefined): string { return typeof value === 'string' ? value.trim() : ''; }
  private static portableCover(value: string): string { return /^https?:\/\//i.test(value) ? value : ''; }
}
