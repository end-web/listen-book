import { Book } from './Book';

/** 阅读兼容书单字段，同时接收简听书籍字段。 */
export class BookListRecord {
  name: string = '';
  author: string = '';
  bookUrl: string = '';
  origin: string = '';
  originName: string = '';
  coverUrl: string = '';
  customCoverUrl?: string;
  intro: string = '';
  kind: string = '';
  type: number = 0;
  group: number = 0;
  groupName: string = '';
  latestChapterTitle: string = '';
  totalChapterNum: number = 0;
  wordCount: string = '';
  title?: string;
  sourceUrl?: string;
  cover?: string;
  category?: string;
  contentType?: 'audio' | 'text' | 'comic';
  narrator?: string;
  chapterCount?: number;
}

export class BookListGroupRecord {
  groupId: number = 0;
  groupName: string = '';
}

export class BookListDocument {
  books: BookListRecord[] = [];
  bookGroups: BookListGroupRecord[] = [];
}

export class BookListItem {
  book: Book;
  group: string;
  sourceName: string;

  constructor(book: Book, group: string = '', sourceName: string = '') {
    this.book = book;
    this.group = group;
    this.sourceName = sourceName;
  }
}

export class BookListDataSource implements IDataSource {
  private items: BookListItem[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number { return this.items.length; }
  getData(index: number): BookListItem { return this.items[index]; }
  setItems(items: BookListItem[]): void {
    this.items = items;
    this.listeners.forEach((listener: DataChangeListener): void => listener.onDataReloaded());
  }
  registerDataChangeListener(listener: DataChangeListener): void { this.listeners.push(listener); }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    this.listeners = this.listeners.filter((entry: DataChangeListener): boolean => entry !== listener);
  }
}
