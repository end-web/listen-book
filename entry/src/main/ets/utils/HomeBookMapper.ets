import { AppLocale } from './AppLocale';
import { Book, Chapter } from '../model/Book';
import { SearchResult } from '../model/BookSource';
import { BookIdentity } from './BookIdentity';
import { SearchCache } from './SearchCache';

export class HomeBookMapper {
  static id(r: SearchResult): string {
    return r.contentType === 'comic' ? BookIdentity.onlineComicBookId(r.sourceUrl, r.bookUrl) :
      r.contentType === 'text' ? BookIdentity.onlineTextBookId(r.sourceUrl || '', r.bookUrl || r.name) :
      BookIdentity.onlineAudioBookId(r.sourceUrl || '', r.bookUrl || r.name);
  }

  static toCachedBook(r: SearchResult): Book {
    const emptyChapters: Chapter[] = [];
    const book: Book = {
      id: HomeBookMapper.id(r),
      title: r.name,
      author: r.author || AppLocale.text($r('app.string.localized_block_more_page_001')),
      narrator: r.sourceName,
      cover: r.coverUrl || '',
      category: r.kind || '',
      contentType: r.contentType ?? 'audio',
      intro: r.intro || '',
      wordCount: r.wordCount,
      latestChapterTitle: r.lastChapter,
      updateTime: r.updateTime,
      totalDuration: 0,
      chapterCount: 0,
      rating: r.rating ?? 0,
      tags: [r.sourceName],
      chapters: emptyChapters,
      bookUrl: r.bookUrl,
      sourceUrl: r.sourceUrl,
      variables: r.variables,
      completed: r.completed,
    };
    SearchCache.put(book);
    return book;
  }
}
