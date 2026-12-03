import { HomeBlockSection, SearchResult } from '../../model/BookSource';
import { LocalRuleSource } from '../../model/LocalRuleSource';
import { BookSourceService } from '../BookSourceService';
import { HomeSourceCategory, HomeSourceService } from './HomeSourceService';

export type AggregateChannel = 'all' | 'text' | 'audio' | 'comic';
export const AGGREGATE_RANK_LIMIT: number = 20;

export function aggregateBookKey(book: SearchResult): string {
  return JSON.stringify([book.sourceUrl, book.bookUrl]);
}

function interleave<T>(lanes: T[][]): T[] {
  const items: T[] = [];
  let active = lanes.filter((lane: T[]): boolean => lane.length > 0);
  for (let index = 0; active.length > 0; index++) {
    const next: T[][] = [];
    for (const lane of active) {
      items.push(lane[index]);
      if (index + 1 < lane.length) next.push(lane);
    }
    active = next;
  }
  return items;
}

export class AggregateHomeService {
  static async load(onBatch: (blocks: HomeBlockSection[]) => void, current: () => boolean): Promise<void> {
    const sources = await HomeSourceService.getSources();
    const ordered = interleave<LocalRuleSource>([
      sources.filter((source: LocalRuleSource): boolean => !source.isComic() && !source.isAudio()),
      sources.filter((source: LocalRuleSource): boolean => source.isAudio()),
      sources.filter((source: LocalRuleSource): boolean => source.isComic())
    ]);
    // 三个书源并行推进，分类完成时发布当前内容。
    const slots: HomeBlockSection[][] = ordered.map((_source: LocalRuleSource): HomeBlockSection[] => []);
    let cursor = 0;
    const publish = (): void => {
      if (current()) onBatch(interleave<HomeBlockSection>(slots));
    };
    const worker = async (): Promise<void> => {
      while (cursor < ordered.length && current()) {
        const index = cursor++;
        slots[index] = await AggregateHomeService.loadSource(ordered[index], (blocks: HomeBlockSection[]): void => {
          slots[index] = blocks;
          publish();
        });
        publish();
      }
    };
    await Promise.all([worker(), worker(), worker()]);
  }

  private static async loadSource(source: LocalRuleSource,
    onUpdate: (blocks: HomeBlockSection[]) => void): Promise<HomeBlockSection[]> {
    try {
      const categories = (await HomeSourceService.getCategories(source)).filter((category: HomeSourceCategory): boolean =>
        HomeSourceService.isSupportedChannel(category.group));
      const update = (blocks: HomeBlockSection[]): void => {
        AggregateHomeService.setContentType(source, blocks);
        onUpdate(blocks);
      };
      const blocks = await HomeSourceService.getHomeBlocks(source, categories, update, AggregateHomeService.loadRankBooks);
      AggregateHomeService.setContentType(source, blocks);
      return blocks;
    } catch (_error) {
      return [];
    }
  }

  private static setContentType(source: LocalRuleSource, blocks: HomeBlockSection[]): void {
    for (const block of blocks) {
      for (const book of block.books) {
        if (book.contentType === undefined) book.contentType = source.isComic() ? 'comic' : source.isAudio() ? 'audio' : 'text';
      }
    }
  }

  private static async loadRankBooks(source: LocalRuleSource, url: string): Promise<SearchResult[]> {
    const books: SearchResult[] = [];
    const seen = new Set<string>();
    let page = 1;
    let next = url;
    while (next && books.length < AGGREGATE_RANK_LIMIT) {
      const count = books.length;
      try {
        const result = await BookSourceService.getExploreBooksByUrl(source, next, page, AGGREGATE_RANK_LIMIT);
        for (const book of result.books) {
          const key = aggregateBookKey(book);
          if (seen.has(key)) continue;
          seen.add(key);
          books.push(book);
          if (books.length === AGGREGATE_RANK_LIMIT) break;
        }
        next = result.nextUrl;
        page = result.nextPage ?? page + 1;
      } catch (error) {
        if (count === 0) throw new Error(error instanceof Error ? error.message : String(error));
        break;
      }
      if (books.length === count) break;
    }
    return books;
  }

  static books(blocks: HomeBlockSection[], channel: AggregateChannel): SearchResult[] {
    const seen = new Set<string>();
    const text: SearchResult[] = [];
    const audio: SearchResult[] = [];
    const comic: SearchResult[] = [];
    for (const book of interleave<SearchResult>(blocks.map((block: HomeBlockSection): SearchResult[] => block.books))) {
      if (channel !== 'all' && book.contentType !== channel) continue;
      const key = aggregateBookKey(book);
      if (seen.has(key)) continue;
      seen.add(key);
      if (book.contentType === 'comic') comic.push(book);
      else if (book.contentType === 'audio') audio.push(book);
      else text.push(book);
    }
    return interleave<SearchResult>([text, audio, comic]);
  }
}
