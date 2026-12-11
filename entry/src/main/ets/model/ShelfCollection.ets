import { Book } from './Book';
import { BookPresentation } from './BookPresentation';
import { ShelfSearchEntry } from './ShelfSearchEntry';
import { TextReadingPosition } from './TextReading';
import { PlayHistoryItem } from '../service/PreferenceService';

/** 分组弹层复用书房已准备的书单与展示进度。 */
export class ShelfCollectionInitialData {
  books: Book[] = [];
  pickerBooks: Book[] = [];
  aliases: Map<string, string[]> = new Map<string, string[]>();
  pinnedIds: Set<string> = new Set<string>();
  history: Record<string, PlayHistoryItem> = {};
  chapterIndexes: Record<string, number> = {};
  textProgress: Map<string, TextReadingPosition> = new Map<string, TextReadingPosition>();
  sourceNames: Map<string, string> = new Map<string, string>();
}

export class ShelfCollectionRoute {
  group: string;
  hidden: boolean;
  query: string;
  initialData: ShelfCollectionInitialData | undefined;
  constructor(group: string, hidden: boolean = false, initialData: ShelfCollectionInitialData | undefined = undefined,
    query: string = '') {
    this.group = group;
    this.hidden = hidden;
    this.query = query;
    this.initialData = initialData;
  }
}

export class ShelfCollectionGroup {
  static readonly CUSTOM_TINT_COUNT: number = 18;
  static readonly ALL_TINT: number = ShelfCollectionGroup.CUSTOM_TINT_COUNT;
  static readonly UNGROUPED_TINT: number = ShelfCollectionGroup.ALL_TINT + 1;
  id: string;
  books: Book[] = [];
  tint: number;
  constructor(id: string, tint: number) { this.id = id; this.tint = tint; }
}

export class ShelfRecentBook {
  book: Book;
  updatedAt: number = 0;
  chapterTitle: string = '';
  chapterIndex: number = -1;
  progress: number = 0;
  constructor(book: Book) { this.book = book; }
}

/** 只派生展示数据，不改写分组、筛选或历史。 */
export class ShelfCollectionData {
  static groups(entries: ShelfSearchEntry[], groups: string[], excluded: Set<string>, keyword: string,
    includeAll: boolean = false): ShelfCollectionGroup[] {
    const result: ShelfCollectionGroup[] = groups.map((group: string, index: number): ShelfCollectionGroup =>
      new ShelfCollectionGroup(group, index % ShelfCollectionGroup.CUSTOM_TINT_COUNT));
    result.push(new ShelfCollectionGroup(BookPresentation.UNGROUPED, ShelfCollectionGroup.UNGROUPED_TINT));
    const byGroup = new Map<string, ShelfCollectionGroup>();
    for (const group of result) byGroup.set(group.id, group);
    const query = keyword.trim().toLowerCase();
    const matchingGroups = new Set<string>(result.filter((group: ShelfCollectionGroup): boolean =>
      query.length === 0 || group.id.toLowerCase().includes(query)).map((group: ShelfCollectionGroup): string => group.id));
    const all = new ShelfCollectionGroup('', ShelfCollectionGroup.ALL_TINT);
    for (const entry of entries) {
      const book = entry.book;
      if (excluded.has(book.id)) continue;
      const group = byGroup.get(entry.group) ?? byGroup.get(BookPresentation.UNGROUPED);
      if (!group) continue;
      const matchesBook = entry.matchesKeyword(query);
      if (includeAll && matchesBook) all.books.push(book);
      if (!matchesBook && !matchingGroups.has(group.id)) continue;
      group.books.push(book);
    }
    const filtered = query ? result.filter((group: ShelfCollectionGroup): boolean =>
      group.books.length > 0 || matchingGroups.has(group.id)) : result;
    return includeAll ? [all].concat(filtered) : filtered;
  }

  static ordered(groups: ShelfCollectionGroup[], stored: string): ShelfCollectionGroup[] {
    let ids: string[] = [];
    try { ids = JSON.parse(stored); } catch (_error) { return groups; }
    if (!Array.isArray(ids)) return groups;
    const result: ShelfCollectionGroup[] = [];
    const seen = new Set<string>();
    for (const id of ids) {
      const group = groups.find((item: ShelfCollectionGroup): boolean => item.id === id);
      if (group && !seen.has(group.id)) { result.push(group); seen.add(group.id); }
    }
    for (const group of groups) {
      if (!seen.has(group.id)) result.push(group);
    }
    return result;
  }

  static sameRecent(current: ShelfRecentBook[], next: ShelfRecentBook[]): boolean {
    return current.length === next.length && current.every((item: ShelfRecentBook, index: number): boolean => {
      const other = next[index];
      return item.book.id === other.book.id && item.book.cover === other.book.cover &&
        item.book.title === other.book.title && item.book.author === other.book.author &&
        item.book.contentType === other.book.contentType && item.chapterTitle === other.chapterTitle &&
        item.chapterIndex === other.chapterIndex && Math.floor(item.progress) === Math.floor(other.progress) &&
        item.updatedAt === other.updatedAt;
    });
  }

  static recent(books: Book[], history: PlayHistoryItem[], positions: TextReadingPosition[]): ShelfRecentBook[] {
    const audio = new Map<string, PlayHistoryItem>();
    for (const item of history) {
      if (item.updatedAt > (audio.get(item.bookId)?.updatedAt ?? 0)) audio.set(item.bookId, item);
    }
    const text = new Map<string, TextReadingPosition>();
    for (const position of positions) text.set(position.bookId, position);
    const seen = new Set<string>();
    const result: ShelfRecentBook[] = [];
    for (const book of books) {
      if (seen.has(book.id)) continue;
      seen.add(book.id);
      const item = new ShelfRecentBook(book);
      const count = book.chapters?.length || book.chapterCount || 0;
      if (book.contentType === 'text' || book.contentType === 'comic') {
        const position = text.get(book.id);
        if (!position || position.updatedAt <= 0) continue;
        item.updatedAt = position.updatedAt;
        item.chapterIndex = position.resourceIndex;
        item.chapterTitle = position.chapterTitle;
        item.progress = count > 0 ? (position.resourceIndex + 1) / count * 100 : 0;
      } else {
        const record = audio.get(book.id);
        if (!record) continue;
        item.updatedAt = record.updatedAt;
        item.chapterTitle = record.chapterTitle ?? '';
        item.chapterIndex = book.chapters?.findIndex((chapter): boolean =>
          chapter.id === record.chapterId || (!!record.chapterTitle && chapter.title === record.chapterTitle)) ?? -1;
        const fraction = (record.durationMs ?? 0) > 0 ? record.progressMs / (record.durationMs ?? 1) : 0;
        item.progress = count > 0 && item.chapterIndex >= 0 ?
          (item.chapterIndex + fraction) / count * 100 : fraction * 100;
      }
      item.progress = Math.min(100, Math.max(0, item.progress));
      result.push(item);
    }
    const latest = result.sort((left: ShelfRecentBook, right: ShelfRecentBook): number =>
      right.updatedAt - left.updatedAt);
    const kinds = new Set<string>();
    return latest.filter((item: ShelfRecentBook): boolean => {
      const kind = item.book.contentType === 'text' || item.book.contentType === 'comic' ? item.book.contentType : 'audio';
      if (kinds.has(kind)) return false;
      kinds.add(kind);
      return true;
    });
  }
}
