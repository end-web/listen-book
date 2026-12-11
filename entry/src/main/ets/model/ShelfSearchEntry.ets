import { Book } from './Book';
import { BookPresentation, BookPresentationEdit } from './BookPresentation';

/** 随书单整理检索字段，供书架筛选与书房分组共用。 */
export class ShelfSearchEntry {
  book: Book;
  group: string;
  hidden: boolean;
  private title: string;
  private author: string;
  private narrator: string;

  constructor(book: Book, edit: BookPresentationEdit | undefined) {
    this.book = book;
    this.group = edit?.group ?? '';
    this.hidden = edit?.hidden === true;
    this.title = book.title || '';
    this.author = book.author || '';
    this.narrator = book.narrator || '';
  }

  static fromBooks(books: Book[], edits: BookPresentationEdit[]): ShelfSearchEntry[] {
    const byId: Map<string, BookPresentationEdit> = new Map<string, BookPresentationEdit>();
    for (const edit of edits) byId.set(edit.bookId, edit);
    return books.map((book: Book): ShelfSearchEntry => new ShelfSearchEntry(book, byId.get(book.id)));
  }

  matchesKeyword(keyword: string): boolean {
    return keyword.length === 0 || this.title.toLowerCase().includes(keyword) ||
      this.author.toLowerCase().includes(keyword) || this.narrator.toLowerCase().includes(keyword);
  }

  matchesGroup(group: string): boolean {
    return group.length === 0 || (group === BookPresentation.UNGROUPED ?
      this.group.length === 0 : this.group === group);
  }
}
