import { taskpool } from '@kit.ArkTS';
import { scanReaderTextBatch } from './RustTextWorker';

export class ReaderSearchMatch {
  chapterIndex: number;
  offset: number;
  preview: string;

  constructor(chapterIndex: number, offset: number, preview: string) {
    this.chapterIndex = chapterIndex;
    this.offset = offset;
    this.preview = preview;
  }
}

export class ReaderSearchProgress {
  matches: ReaderSearchMatch[] = [];
  completed: number = 0;
  failed: number = 0;
  limited: boolean = false;
}

/** 按有界批次后台扫描，保留章节顺序与 UTF-16 位置。 */
export class ReaderFullTextSearch {
  static readonly MAX_RESULTS: number = 500;

  static async search(query: string, chapterCount: number,
    read: (index: number) => Promise<string>, cancelled: () => boolean,
    update: (progress: ReaderSearchProgress) => void, batchSize: number = 1): Promise<void> {
    const keyword = query.trim();
    const progress = new ReaderSearchProgress();
    if (!keyword) { update(progress); return; }
    let index = 0;
    while (index < chapterCount && !cancelled()) {
      const contents: string[] = [];
      const chapters: number[] = [];
      let units = 0;
      while (index < chapterCount && contents.length < batchSize && units < 128 * 1024) {
        try {
          const content = await read(index);
          if (cancelled()) return;
          chapters.push(index);
          contents.push(content);
          units += content.length;
        } catch (_error) { progress.failed++; }
        index++;
        if (cancelled()) return;
      }
      try {
        const result = await taskpool.execute(scanReaderTextBatch, contents, keyword,
          ReaderFullTextSearch.MAX_RESULTS - progress.matches.length);
        if (!(result instanceof ArrayBuffer)) throw new Error('reader_search_result');
        const offsets = new Uint32Array(result);
        if (cancelled()) return;
        for (let match = 0; match < offsets.length; match += 2) {
          const chapter = offsets[match];
          const offset = offsets[match + 1];
          const content = contents[chapter];
          progress.matches.push(new ReaderSearchMatch(chapters[chapter], offset,
            content.substring(Math.max(0, offset - 28), Math.min(content.length, offset + keyword.length + 60))
              .replace(/\s+/g, ' ')));
        }
        if (progress.matches.length >= ReaderFullTextSearch.MAX_RESULTS) {
          progress.completed = chapters[offsets[offsets.length - 2]] + 1;
          progress.limited = true;
          update(progress);
          return;
        }
      } catch (_error) { progress.failed += contents.length; }
      if (cancelled()) return;
      progress.completed = index;
      update(progress);
    }
  }
}
