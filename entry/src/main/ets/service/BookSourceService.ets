import { AppLocale } from '../utils/AppLocale';
import { BookCoverPolicy } from '../utils/BookCoverPolicy';
import { DataService } from './DataService';
import { CloudDriveService } from './clouddrive/CloudDriveService';
/** 用户导入规则源的统一内容门面。 */
import { AudioSource, Book, Chapter } from '../model/Book';
import { BookInfo, BookSource, SearchResult, TocItem } from '../model/BookSource';
import { LocalRuleSource, LocalRuleSourceHealth, LocalRuleSourceStatus } from '../model/LocalRuleSource';
import { TextChapterContent, TextSourceError } from '../model/TextReading';
import { ReaderCommentContent } from './text/ReaderCommentContent';
import { ChapterTitleFormatter } from '../utils/ChapterTitleFormatter';
import { DownloadPolicy } from './DownloadPolicy';
import { LocalRuleContentResult, LocalRuleReaderActionResult } from './rulesource/LocalRuleRuntimeTypes';
import { LocalRuleDispatcher } from './rulesource/LocalRuleDispatcher';
import { LocalRuleBrowserLoginCoordinator } from './rulesource/LocalRuleBrowserLoginCoordinator';
import { LightSourceRequest } from './rulesource/light/LightSourceRequestPolicy';
import { LocalRuleSourceRepository } from './rulesource/LocalRuleSourceRepository';
import { LocalRulePanelService } from './rulesource/LocalRulePanelService';
import { LocalRuleDiagnostics } from './rulesource/LocalRuleDiagnostics';
import { SearchCache } from '../utils/SearchCache';

class BookCatalogLoad {
  book: Book;
  listeners: Array<(book: Book) => void> = [];
  promise: Promise<Book>;
  invalidated: boolean = false;

  constructor(book: Book) {
    this.book = book;
    this.promise = Promise.resolve(book);
  }
}

export interface ExploreFetchResult {
  books: SearchResult[];
  nextUrl: string;
  nextPage?: number;
}

export interface AudioRequestInfo {
  url: string;
  headers: Record<string, string>;
  expiresAt?: number;
  /** 由导入源明确解析出的地址，允许与无后缀章节直链相同。 */
  resolved?: boolean;
}

const HEALTH_MAX_BOOK_CANDIDATES: number = 4;
const HEALTH_MAX_CHAPTER_CANDIDATES: number = 3;
const HEALTH_TIMEOUT_MS: number = 30000;
const HEALTH_RATE_WAIT_MS: number = 20000;
export class BookSourceService {
  private static audioLoads: Map<string, BookCatalogLoad> = new Map();
  private static textLoads: Map<string, BookCatalogLoad> = new Map();
  private static audioTocRefreshes: Map<string, Promise<TocItem[]>> = new Map();
  private static audioTocRevision: Map<string, number> = new Map();

  static invalidateAudioTocs(sourceUrls: Set<string>): void {
    for (const url of sourceUrls) {
      BookSourceService.audioTocRevision.set(url, (BookSourceService.audioTocRevision.get(url) ?? 0) + 1);
    }
    for (const task of BookSourceService.audioLoads.values()) {
      if (!sourceUrls.has(task.book.sourceUrl)) continue;
      task.invalidated = true;
      BookSourceService.audioLoads.delete(task.book.id);
    }
    for (const task of BookSourceService.textLoads.values()) {
      if (!sourceUrls.has(task.book.sourceUrl)) continue;
      task.invalidated = true;
      BookSourceService.textLoads.delete(task.book.id);
    }
  }

  private static audioTocDefinition(source: LocalRuleSource): string {
    // Invalidate catalogs produced by the removed rule engine even when the source is unchanged.
    return JSON.stringify(['light-source-toc-v1', source.rawSourceJson, source.variable]);
  }

  /** Reimported rules must use fresh chapter requests while retaining saved chapter identities. */
  static async prepareAudioChapter(source: BookSource, book: Book, chapter: Chapter,
    request?: LightSourceRequest): Promise<void> {
    if (request?.isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_009')));
    if (!book.bookUrl) return;
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (request?.isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_009')));
    if (localSource === undefined) return;
    const definition = BookSourceService.audioTocDefinition(localSource);
    const revision = BookSourceService.audioTocRevision.get(book.sourceUrl) ?? 0;
    if (book.variables?.['__audioTocDefinition'] === definition &&
      chapter.variables?.['__genericTocFallback'] !== 'true') return;
    const key = `${book.id}:${revision}:${definition}`;
    // 后台缓存独立持有可取消请求，不把前台目录任务随网络策略一起取消。
    let pending = request === undefined ? BookSourceService.audioTocRefreshes.get(key) : undefined;
    if (pending === undefined) {
      pending = BookSourceService.fetchCurrentAudioToc(localSource, book, request);
      if (request === undefined) {
        pending = pending.finally((): void => { BookSourceService.audioTocRefreshes.delete(key); });
        BookSourceService.audioTocRefreshes.set(key, pending);
      }
    }
    const items = await pending;
    if (request?.isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_009')));
    if (revision !== (BookSourceService.audioTocRevision.get(book.sourceUrl) ?? 0)) {
      throw new Error(AppLocale.text($r('app.string.localized_book_source_service_010')));
    }
    const titleKey = (title: string): string =>
      ChapterTitleFormatter.stripBookPrefix(title, book.title).replace(/\s+/g, '');
    const names = new Map<string, TocItem[]>();
    for (const item of items) {
      const name = titleKey(item.name);
      const matches = names.get(name) ?? [];
      matches.push(item);
      names.set(name, matches);
    }
    const find = (saved: Chapter): TocItem | undefined => {
      const name = titleKey(saved.title);
      const indexed = items[saved.index - 1];
      if (indexed !== undefined && titleKey(indexed.name) === name) return indexed;
      const matches = names.get(name);
      return matches?.length === 1 ? matches[0] : undefined;
    };
    if (find(chapter) === undefined) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_011')));
    const update = (saved: Chapter): void => {
      const item = find(saved);
      if (item === undefined) return;
      saved.originSourceValue = item.url;
      saved.variables = BookSourceService.copyVariables(item.variables);
      if (saved.source.type === 'url') saved.source = { type: 'url', value: item.url };
    };
    if (book.chapters.length === 0) {
      for (let index = 0; index < items.length; index++) {
        const item = items[index];
        const restored: Chapter = {
          id: `${book.id}-c${index}`,
          index: index + 1, title: item.name, duration: item.duration || 0,
          source: { type: 'url', value: item.url }, originSourceValue: item.url, variables: item.variables
        };
        book.chapters.push(restored);
      }
      book.chapterCount = items.length;
      book.tocComplete = true;
    }
    for (const saved of book.chapters) update(saved);
    update(chapter);
    book.variables = BookSourceService.copyVariables(book.variables);
    book.variables['__audioTocDefinition'] = definition;
    SearchCache.put(book);
    await DataService.upsertCachedBook(book);
    console.info(`[BookSourceService] refreshed chapter requests ${localSource.bookSourceName}: ${items.length}`);
  }

  private static async fetchCurrentAudioToc(source: LocalRuleSource, book: Book,
    request?: LightSourceRequest): Promise<TocItem[]> {
    const variables = BookSourceService.copyVariables(book.variables);
    variables['__audioTocDefinition'] = '';
    const info = await BookSourceService.getBookInfo(source, book.bookUrl, variables, request);
    if (request?.isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_009')));
    if (info === null) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_012')));
    const scoped = BookSourceService.mergeVariables(variables, info.variables);
    // A batch callback makes incomplete or failed catalogs propagate their error.
    return BookSourceService.getBookToc(source, info.tocUrl || book.bookUrl, scoped, book.title,
      (_items: TocItem[]): void => {}, request);
  }

  static pendingAudioBook(bookId: string): Promise<Book> | undefined {
    return BookSourceService.audioLoads.get(bookId)?.promise;
  }

  /** 目录任务独立于页面生命周期；重进详情复用任务，播放时继续补全同一份章节数组。 */
  static async loadAudioBook(book: Book, onUpdate: (book: Book) => void): Promise<Book> {
    if (book.sourceUrl.startsWith(CloudDriveService.scheme)) {
      const value = await CloudDriveService.instance.reloadAudio(book);
      onUpdate(value);
      return value;
    }
    const active = BookSourceService.audioLoads.get(book.id);
    if (active !== undefined) {
      active.listeners.push(onUpdate);
      onUpdate(active.book);
      return active.promise;
    }
    const value = BookSourceService.copyBook(book);
    value.variables = BookSourceService.copyVariables(book.variables);
    value.variables['__audioTocDefinition'] = '';
    value.chapters = [];
    value.tocComplete = false;
    const task = new BookCatalogLoad(value);
    task.listeners.push(onUpdate);
    BookSourceService.audioLoads.set(book.id, task);
    SearchCache.put(value);
    task.promise = BookSourceService.fetchAudioBook(task).finally((): void => {
      task.listeners = [];
      if (BookSourceService.audioLoads.get(book.id) === task) BookSourceService.audioLoads.delete(book.id);
    });
    return task.promise;
  }

  private static notifyAudioBook(task: BookCatalogLoad): void {
    if (task.invalidated) return;
    for (const listener of task.listeners) listener(task.book);
  }

  private static async fetchAudioBook(task: BookCatalogLoad): Promise<Book> {
    const startedAt = Date.now();
    const book = task.book;
    const source = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (source === undefined) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_013')));
    let info: BookInfo | null = null;
    try { info = await BookSourceService.getBookInfo(source, book.bookUrl, book.variables); }
    catch (_) {
      // Detail and catalog may use independent endpoints. Preserve the selected book's
      // context and let the catalog rule decide whether it can run without fresh metadata.
      console.warn('[BookSourceService] audio detail failed; trying the independent catalog rule');
    }
    let tocUrl = book.variables?.['tocUrl'] || book.bookUrl;
    if (info !== null) {
      tocUrl = info.tocUrl || tocUrl;
      // Audio discovery may use an edition title while detail returns the original novel title.
      // Keep the selected edition's display name; parsed metadata still drives the rule chain.
      if (!book.title.trim() && info.name.trim()) book.title = info.name;
      if (info.author.trim()) book.author = info.author;
      BookCoverPolicy.setDetail(book, info.coverUrl);
      if (info.intro.trim()) book.intro = info.intro;
      else if (['=.=','==', '暂无', '暂无简介', '暂无介绍', '无'].includes(book.intro.replace(/\s+/g, ''))) book.intro = '';
      if (info.kind.trim()) book.category = info.kind;
      if (info.rating !== undefined && info.rating > 0) book.rating = info.rating;
      book.completed = info.completed;
      if (info.wordCount.trim()) book.wordCount = info.wordCount;
      if (info.lastChapter.trim()) book.latestChapterTitle = info.lastChapter;
      if (info.updateTime?.trim()) book.updateTime = info.updateTime;
      book.variables = BookSourceService.mergeVariables(BookSourceService.copyVariables(book.variables), info.variables);
    }
    // 首批章节已使用当前规则生成；起播时不能再为校验规则等待另一轮完整目录。
    book.variables = BookSourceService.copyVariables(book.variables);
    book.variables['__audioTocDefinition'] = BookSourceService.audioTocDefinition(source);
    BookSourceService.notifyAudioBook(task);
    const append = (items: TocItem[]): void => {
      if (task.invalidated) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_010')));
      const first = book.chapters.length === 0;
      for (const item of items) {
        const index = book.chapters.length;
        const chapter: Chapter = {
          id: `${book.id}-c${index}`,
          index: index + 1, title: item.name, duration: item.duration || 0,
          source: { type: 'url', value: item.url }, originSourceValue: item.url, variables: item.variables
        };
        book.chapters.push(chapter);
      }
      book.chapterCount = Math.max(book.chapterCount, book.chapters.length);
      if (first && items.length > 0) {
        console.info(`[BookSourceService] toc first ${source.bookSourceName}: ` +
          `chapters=${book.chapters.length}, elapsedMs=${Date.now() - startedAt}`);
      }
      BookSourceService.notifyAudioBook(task);
    };
    await BookSourceService.getBookToc(source, tocUrl, book.variables, book.title, append);
    if (task.invalidated) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_010')));
    if (book.chapters.length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_014')));
    book.tocComplete = true;
    book.variables = BookSourceService.copyVariables(book.variables);
    book.variables['__audioTocDefinition'] = BookSourceService.audioTocDefinition(source);
    SearchCache.put(book);
    BookSourceService.notifyAudioBook(task);
    console.info(`[BookSourceService] toc complete ${source.bookSourceName}: ` +
      `chapters=${book.chapters.length}, elapsedMs=${Date.now() - startedAt}`);
    // 仅完整目录进入现有有界持久缓存，重进详情不再重复解析几千章。
    await DataService.upsertCachedBook(book);
    return book;
  }

  static getAudioResolveTimeoutMs(source: BookSource, fallbackMs: number): number {
    if (source instanceof LocalRuleSource) {
      return Math.max(3000, Math.min(60000, source.respondTime));
    }
    return fallbackMs;
  }

  static async searchBooks(source: BookSource, keyword: string, page: number = 1,
    request?: LightSourceRequest, searchSimplifiedTraditional: boolean = false): Promise<SearchResult[]> {
    if (request?.isCancelled()) return [];
    if (source instanceof LocalRuleSource && !source.isSearchEnabled()) return [];
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (request?.isCancelled()) return [];
    return localSource === undefined ? [] :
      LocalRuleDispatcher.search(localSource, keyword, page, request, searchSimplifiedTraditional);
  }

  static async testLocalSource(source: LocalRuleSource, keyword: string,
    isCancelled: () => boolean = (): boolean => false): Promise<LocalRuleSourceHealth> {
    return BookSourceService.runHealthCheck(source, isCancelled,
      async (request: LightSourceRequest): Promise<LocalRuleSourceHealth> => {
        const health = await BookSourceService.testLocalSourceSearchChain(source, keyword, request);
        return BookSourceService.completeSourceHealth(source, health, request);
      });
  }

  private static async testLocalSourceSearchChain(source: LocalRuleSource,
    keyword: string, request: LightSourceRequest): Promise<LocalRuleSourceHealth> {
    const isCancelled = (): boolean => request.isCancelled();
    const health = new LocalRuleSourceHealth();
    health.sourceUrl = source.bookSourceUrl;
    health.checkedAt = Date.now();
    const startedAt = Date.now();
    if (!source.canExecute()) {
      health.status = LocalRuleSourceStatus.UNSUPPORTED;
      health.message = source.validationMessage || AppLocale.text($r('app.string.localized_app_backup_service_001'));
      return health;
    }

    const cleanKeyword = keyword.trim();
    if (cleanKeyword.length === 0) {
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = AppLocale.text($r('app.string.localized_book_source_service_015'));
      return health;
    }

    try {
      BookSourceService.requireSearchCapability(source);
      BookSourceService.checkHealthCancellation(isCancelled);
      health.message = await BookSourceService.testRuleSource(source, cleanKeyword, isCancelled, request);
      health.status = LocalRuleSourceStatus.READY;
    } catch (error) {
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = error instanceof Error ? error.message : String(error);
      console.warn(`[BookSourceService] testLocalSource ${source.bookSourceName} failed: ${health.message}`);
    }
    health.responseTimeMs = Date.now() - startedAt;
    return health;
  }

  /** 搜索校验允许无匹配结果；发现/阅读校验必须取得实际内容。 */
  static async testLocalSourceAvailability(source: LocalRuleSource,
    keyword: string, isCancelled: () => boolean = (): boolean => false): Promise<LocalRuleSourceHealth> {
    return BookSourceService.runHealthCheck(source, isCancelled,
      (request: LightSourceRequest): Promise<LocalRuleSourceHealth> =>
        BookSourceService.testLocalSourceAvailabilityChain(source, keyword, request));
  }

  private static async testLocalSourceAvailabilityChain(source: LocalRuleSource,
    keyword: string, request: LightSourceRequest): Promise<LocalRuleSourceHealth> {
    const isCancelled = (): boolean => request.isCancelled();
    const health = new LocalRuleSourceHealth();
    health.sourceUrl = source.bookSourceUrl;
    health.checkedAt = Date.now();
    const startedAt = Date.now();
    if (!source.canExecute()) {
      health.status = LocalRuleSourceStatus.UNSUPPORTED;
      health.message = source.validationMessage || AppLocale.text($r('app.string.localized_app_backup_service_001'));
      return health;
    }

    const cleanKeyword = keyword.trim();
    if (cleanKeyword.length === 0) {
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = AppLocale.text($r('app.string.localized_book_source_service_015'));
      return health;
    }

    try {
      BookSourceService.checkHealthCancellation(isCancelled);
      BookSourceService.requireSearchCapability(source);
      const results = await LocalRuleDispatcher.searchForHealthCheck(source, cleanKeyword, 1, {}, request, true);
      BookSourceService.checkHealthCancellation(isCancelled);
      health.status = LocalRuleSourceStatus.READY;
      health.message = results.length > 0 ? AppLocale.text($r('app.string.localized_book_source_service_001'), String(results.length)) :
        AppLocale.text($r('app.string.localized_book_source_service_016'));
    } catch (error) {
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = error instanceof Error ? error.message : String(error);
      console.warn(`[BookSourceService] availability ${source.bookSourceName} failed: ${health.message}`);
    }
    health.responseTimeMs = Date.now() - startedAt;
    return BookSourceService.completeSourceHealth(source, health, request);
  }

  private static requireSearchCapability(source: LocalRuleSource): void {
    if (!source.hasSearchCapability()) {
      throw new Error(AppLocale.text($r('app.string.localized_book_source_service_017')));
    }
  }

  /** 搜索链路失败只说明该入口不可用；发现取得实际内容后仍可判定部分可用。 */
  private static async completeSourceHealth(source: LocalRuleSource, health: LocalRuleSourceHealth,
    request: LightSourceRequest): Promise<LocalRuleSourceHealth> {
    const isCancelled = (): boolean => request.isCancelled();
    BookSourceService.checkHealthCancellation(isCancelled);
    if (health.status !== LocalRuleSourceStatus.FAILED || !source.canExecute() ||
      !source.enabledExplore || !source.exploreUrl.trim()) return health;
    const discovery = await BookSourceService.testLocalSourceExploreChain(source, request);
    BookSourceService.checkHealthCancellation(isCancelled);
    const searchMessage = health.message;
    health.status = discovery.status;
    health.message = discovery.status === LocalRuleSourceStatus.READY
      ? AppLocale.text($r('app.string.localized_book_source_service_002'), String(discovery.message), String(searchMessage))
      : AppLocale.text($r('app.string.localized_book_source_service_003'), String(searchMessage), String(discovery.message));
    health.responseTimeMs = Date.now() - health.checkedAt;
    return health;
  }

  private static async testRuleSource(source: LocalRuleSource, keyword: string,
    isCancelled: () => boolean, request: LightSourceRequest): Promise<string> {
    const results = await LocalRuleDispatcher.searchForHealthCheck(source, keyword, 1, {}, request, true);
    BookSourceService.checkHealthCancellation(isCancelled);
    if (results.length === 0) {
      return AppLocale.text($r('app.string.localized_book_source_service_018'));
    }

    const contentType: 'audio' | 'text' | 'comic' = results[0].contentType ?? (source.isComic() ? 'comic' : source.isAudio() ? 'audio' : 'text');
    await BookSourceService.validateCandidate(source, results[0], contentType, isCancelled, false, request);
    const bookName: string = results[0].name;
    return contentType === 'audio'
      ? AppLocale.text($r('app.string.localized_book_source_service_004'), String(bookName))
      : AppLocale.text($r('app.string.localized_book_source_service_005'), String(bookName));
  }

  static async testLocalSourceExploreReading(source: LocalRuleSource,
    isCancelled: () => boolean = (): boolean => false): Promise<LocalRuleSourceHealth> {
    return BookSourceService.runHealthCheck(source, isCancelled,
      (request: LightSourceRequest): Promise<LocalRuleSourceHealth> =>
        BookSourceService.testLocalSourceExploreChain(source, request));
  }

  private static async testLocalSourceExploreChain(source: LocalRuleSource,
    request: LightSourceRequest): Promise<LocalRuleSourceHealth> {
    const isCancelled = (): boolean => request.isCancelled();
    const health = new LocalRuleSourceHealth();
    health.sourceUrl = source.bookSourceUrl;
    health.checkedAt = Date.now();
    const variables = LocalRuleDiagnostics.open((): void => {});
    try {
      if (!source.enabledExplore || !source.exploreUrl.trim()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_019')));
      if (!source.canExecute()) throw new Error(source.validationMessage || AppLocale.text($r('app.string.localized_book_source_service_020')));
      BookSourceService.checkHealthCancellation(isCancelled);
      const panel = await LocalRulePanelService.load(source, false, variables, request);
      const entries = panel.entries.filter((entry): boolean => entry.url.trim().length > 0).slice(0, 8);
      if (entries.length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_021')));
      const seen = new Set<string>();
      let lastError = '';
      for (const entry of entries) {
        BookSourceService.checkHealthCancellation(isCancelled);
        try {
          const result = await LocalRuleDispatcher.explore(source, entry.url, 1, variables,
            HEALTH_MAX_BOOK_CANDIDATES, request);
          for (const book of result.books) {
            if (seen.has(book.bookUrl)) continue;
            seen.add(book.bookUrl);
            BookSourceService.checkHealthCancellation(isCancelled);
            try {
              // 验证通过即结束，避免先收集候选而等待其他分类请求。
              await BookSourceService.validateCandidate(source, book,
                source.isAudio() ? 'audio' : 'text', isCancelled, true, request);
              BookSourceService.checkHealthCancellation(isCancelled);
              health.status = LocalRuleSourceStatus.READY;
              health.message = AppLocale.text($r('app.string.localized_book_source_service_006'), String((book.contentType ?? (source.isComic() ? 'comic' : source.isAudio() ? 'audio' : 'text')) === 'audio' ? AppLocale.text($r('app.string.rule_source_debug_audio')) : AppLocale.text($r('app.string.rule_source_debug_content'))), String(book.name));
              return health;
            } catch (error) {
              BookSourceService.checkHealthCancellation(isCancelled);
              lastError = error instanceof Error ? error.message : String(error);
            }
            if (seen.size >= HEALTH_MAX_BOOK_CANDIDATES) break;
          }
        } catch (error) {
          BookSourceService.checkHealthCancellation(isCancelled);
          lastError = error instanceof Error ? error.message : String(error);
        }
        if (seen.size >= HEALTH_MAX_BOOK_CANDIDATES) break;
      }
      if (seen.size === 0) throw new Error(lastError || AppLocale.text($r('app.string.localized_book_source_service_022')));
      throw new Error(lastError || AppLocale.text($r('app.string.localized_book_source_service_023')));
    } catch (error) {
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = error instanceof Error ? error.message : String(error);
      return health;
    } finally {
      health.responseTimeMs = Date.now() - health.checkedAt;
      LocalRuleDiagnostics.close(variables);
    }
  }

  private static checkHealthCancellation(isCancelled: () => boolean): void {
    if (isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_024')));
  }

  private static healthRequest(isCancelled: () => boolean): LightSourceRequest {
    const request = new LightSourceRequest(0);
    request.cancelCheck = isCancelled;
    request.healthCheck = true;
    return request;
  }

  /** 各阶段共用单源时限，到期同时停止请求、脚本和浏览器等待。 */
  private static async runHealthCheck(source: LocalRuleSource, isCancelled: () => boolean,
    execute: (request: LightSourceRequest) => Promise<LocalRuleSourceHealth>): Promise<LocalRuleSourceHealth> {
    const request = BookSourceService.healthRequest(isCancelled);
    const startedAt = Date.now();
    const budgetMs = HEALTH_TIMEOUT_MS + (source.concurrentRate.trim() ? HEALTH_RATE_WAIT_MS : 0);
    let timer: number = -1;
    const timeout = new Promise<LocalRuleSourceHealth>((resolve: (health: LocalRuleSourceHealth) => void): void => {
      timer = setTimeout((): void => {
        request.cancel();
        const health = new LocalRuleSourceHealth();
        health.sourceUrl = source.bookSourceUrl;
        health.checkedAt = startedAt;
        health.responseTimeMs = Date.now() - startedAt;
        health.status = LocalRuleSourceStatus.FAILED;
        health.message = AppLocale.text($r('app.string.rule_source_test_timeout'), String(budgetMs / 1000));
        LocalRuleBrowserLoginCoordinator.cancelForSource(source.bookSourceUrl, health.message);
        console.warn(`[BookSourceService] health deadline ${source.bookSourceName}: elapsedMs=${health.responseTimeMs}`);
        resolve(health);
      }, budgetMs);
    });
    try {
      return await Promise.race<LocalRuleSourceHealth>([execute(request), timeout]);
    } finally {
      clearTimeout(timer);
    }
  }

  private static async validateCandidate(source: LocalRuleSource, result: SearchResult,
    contentType: 'audio' | 'text' | 'comic', isCancelled: () => boolean,
    publicOnly: boolean, request: LightSourceRequest): Promise<void> {
    BookSourceService.checkHealthCancellation(isCancelled);
    const searchVariables = BookSourceService.copyVariables(result.variables);
    const info = await BookSourceService.getBookInfo(source, result.bookUrl, searchVariables, request);
    BookSourceService.checkHealthCancellation(isCancelled);
    if (info === null) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_007'), String(result.name)));

    const variables = BookSourceService.mergeVariables(searchVariables, info.variables);
    const resolvedType = result.contentType ?? contentType;
    variables['__bookContentType'] = resolvedType;
    const tocUrl = info.tocUrl.trim().length > 0 ? info.tocUrl : result.bookUrl;
    const toc = await BookSourceService.getBookToc(source, tocUrl, variables, result.name, undefined, request);
    BookSourceService.checkHealthCancellation(isCancelled);
    if (toc.length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_008'), String(result.name)));
    const chapters = publicOnly ? toc.filter((chapter: TocItem): boolean =>
      !chapter.isVolume && !chapter.isVip && !chapter.isPay) : toc;
    if (chapters.length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_025')));
    await BookSourceService.validateChapterCandidates(source, chapters, variables, resolvedType, isCancelled, request);
  }

  private static async validateChapterCandidates(source: LocalRuleSource, toc: TocItem[],
    variables: Record<string, string>, contentType: 'audio' | 'text' | 'comic',
    isCancelled: () => boolean, request: LightSourceRequest): Promise<void> {
    const candidates = BookSourceService.preferredChapterCandidates(toc);
    let attempted = 0;
    let lastError = '';
    for (const chapter of candidates) {
      BookSourceService.checkHealthCancellation(isCancelled);
      if (attempted >= HEALTH_MAX_CHAPTER_CANDIDATES) break;
      attempted++;
      try {
        if (contentType === 'audio') {
          const audioRequest = await BookSourceService.resolveAudioRequest(
            source, chapter.url, variables, chapter.variables, request);
          if (!DownloadPolicy.isResolvedAudioUrl(chapter.url, audioRequest.url, audioRequest.resolved)) {
            throw new Error(AppLocale.text($r('app.string.localized_book_source_service_026')));
          }
        } else {
          const scopedVariables = BookSourceService.mergeVariables(variables, chapter.variables);
          const content = await LocalRuleDispatcher.resolveContent(source, chapter.url, scopedVariables, request);
          if (contentType === 'comic') {
            if (content.imageUrls.length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_027')));
          } else if (content.content.trim().length === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_028')));
        }
        BookSourceService.checkHealthCancellation(isCancelled);
        return;
      } catch (error) {
        BookSourceService.checkHealthCancellation(isCancelled);
        lastError = error instanceof Error ? error.message : String(error);
      }
    }
    if (attempted === 0) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_029')));
    throw new Error(lastError || AppLocale.text($r('app.string.localized_book_source_service_030')));
  }

  private static preferredChapterCandidates(toc: TocItem[]): TocItem[] {
    const output: TocItem[] = [];
    const seen = new Set<string>();
    for (const item of toc) {
      if (item.isVolume || item.isPay || item.isVip) continue;
      BookSourceService.appendChapter(output, seen, item);
    }
    for (const item of toc) {
      if (item.isVolume) continue;
      BookSourceService.appendChapter(output, seen, item);
    }
    for (const item of toc) BookSourceService.appendChapter(output, seen, item);
    return output;
  }

  private static appendChapter(output: TocItem[], seen: Set<string>, item: TocItem): void {
    if (item.url.trim().length === 0 || seen.has(item.url)) return;
    seen.add(item.url);
    output.push(item);
  }

  private static hasContentType(results: SearchResult[], contentType: 'audio' | 'text' | 'comic'): boolean {
    for (const result of results) {
      if (result.contentType === contentType) return true;
    }
    return false;
  }

  private static appendUnique(values: string[], value: string): void {
    const clean = value.trim();
    if (clean.length > 0 && !values.includes(clean)) values.push(clean);
  }

  static async getBookInfo(source: BookSource, bookUrl: string,
    _variables?: Record<string, string>, request?: LightSourceRequest): Promise<BookInfo | null> {
    if (request?.isCancelled()) return null;
    if (source.bookSourceUrl.startsWith(CloudDriveService.scheme)) return CloudDriveService.instance.bookInfo(source.bookSourceUrl, bookUrl);
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (request?.isCancelled()) return null;
    return localSource === undefined ? null : LocalRuleDispatcher.getBookInfo(
      localSource, bookUrl, BookSourceService.copyVariables(_variables), request);
  }

  static async getBookToc(source: BookSource, tocUrl: string,
    _variables?: Record<string, string>, bookName?: string,
    onBatch?: (items: TocItem[]) => void, request?: LightSourceRequest): Promise<TocItem[]> {
    if (request?.isCancelled()) return [];
    if (source.bookSourceUrl.startsWith(CloudDriveService.scheme)) {
      const items = await CloudDriveService.instance.bookToc(source.bookSourceUrl, tocUrl);
      if (onBatch !== undefined) onBatch(items);
      return items;
    }
    const seen = new Set<string>();
    const unique: TocItem[] = [];
    const append = (batch: TocItem[]): void => {
      const added: TocItem[] = [];
      for (const item of batch) {
        if (!item.url || seen.has(item.url)) continue;
        seen.add(item.url);
        if (bookName) item.name = ChapterTitleFormatter.stripBookPrefix(item.name, bookName);
        unique.push(item);
        added.push(item);
      }
      if (added.length > 0 && onBatch !== undefined) onBatch(added);
    };
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (request?.isCancelled()) return [];
    const items: TocItem[] = localSource === undefined ? [] : await LocalRuleDispatcher.getBookToc(
      localSource, tocUrl, BookSourceService.copyVariables(_variables), onBatch === undefined ? undefined : append, request);
    append(items);
    return unique;
  }

  static async getAudioUrl(source: BookSource, chapterUrl: string,
    _variables?: Record<string, string>): Promise<string> {
    if (source.bookSourceUrl.startsWith(CloudDriveService.scheme)) {
      return (await CloudDriveService.instance.resolve(source.bookSourceUrl, chapterUrl)).url;
    }
    const localSource = await BookSourceService.resolveLocalSource(source);
    return localSource === undefined
      ? chapterUrl : LocalRuleDispatcher.getAudioUrl(
        localSource, chapterUrl, BookSourceService.copyVariables(_variables));
  }

  static async resolveAudioRequest(source: BookSource, chapterUrl: string,
    variables?: Record<string, string>, chapterVariables?: Record<string, string>,
    request?: LightSourceRequest): Promise<AudioRequestInfo> {
    if (source.bookSourceUrl.startsWith(CloudDriveService.scheme)) {
      const result = await CloudDriveService.instance.resolve(source.bookSourceUrl, chapterUrl);
      return { url: result.url, headers: result.headers, expiresAt: result.expiresAt, resolved: true };
    }
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (localSource !== undefined) {
      const scopedVariables = BookSourceService.mergeVariables(
        BookSourceService.copyVariables(variables), chapterVariables);
      if (variables !== undefined && variables['__audioSourceVoice'] !== undefined) {
        scopedVariables['custom'] = variables['__audioSourceVoice'];
      }
      const result: LocalRuleContentResult = await LocalRuleDispatcher.resolveContent(
        localSource, chapterUrl, scopedVariables, request);
      const localUrl = result.audioUrl;
      if (!DownloadPolicy.isHttpUrl(localUrl)) throw new Error(AppLocale.text($r('app.string.localized_audio_service_010')));
      return { url: localUrl, headers: result.requestHeaders, resolved: true };
    }
    throw new Error(AppLocale.text($r('app.string.localized_audio_service_009')));
  }

  static async loadTextBook(book: Book, onMetadata?: (book: Book) => void,
    metadataOnly: boolean = false): Promise<Book> {
    if (metadataOnly) return BookSourceService.fetchTextBook(new BookCatalogLoad(BookSourceService.copyBook(book)), true);
    const active = BookSourceService.textLoads.get(book.id);
    if (active !== undefined) {
      if (onMetadata !== undefined) {
        active.listeners.push(onMetadata);
        onMetadata(BookSourceService.copyBook(active.book));
      }
      return active.promise;
    }
    const value = BookSourceService.copyBook(book);
    value.chapters = [];
    value.tocComplete = false;
    const task = new BookCatalogLoad(value);
    if (onMetadata !== undefined) task.listeners.push(onMetadata);
    BookSourceService.textLoads.set(book.id, task);
    SearchCache.put(value);
    task.promise = BookSourceService.fetchTextBook(task).finally((): void => {
      task.listeners = [];
      if (BookSourceService.textLoads.get(book.id) === task) BookSourceService.textLoads.delete(book.id);
    });
    return task.promise;
  }

  static pendingTextBook(bookId: string): Promise<Book> | undefined {
    return BookSourceService.textLoads.get(bookId)?.promise;
  }

  private static notifyTextBook(task: BookCatalogLoad): void {
    if (task.invalidated) return;
    for (const listener of task.listeners) listener(BookSourceService.copyBook(task.book));
  }

  private static async fetchTextBook(task: BookCatalogLoad, metadataOnly: boolean = false): Promise<Book> {
    const book = task.book;
    const localSource = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (localSource === undefined || (!localSource.isText() && book.contentType !== 'text') ||
      !localSource.canExecute()) {
      throw new TextSourceError('SOURCE_NOT_FOUND', AppLocale.text($r('app.string.localized_book_source_service_031')));
    }

    const variables = BookSourceService.copyVariables(book.variables);
    variables['__bookContentType'] = book.contentType ?? 'text';
    const info = await LocalRuleDispatcher.getBookInfo(localSource, book.bookUrl, variables);
    let tocUrl = book.bookUrl;
    let resolvedVariables = variables;
    if (info !== null) {
      if (info.tocUrl.length > 0) tocUrl = info.tocUrl;
      resolvedVariables = BookSourceService.mergeVariables(variables, info.variables);
    }
    const value = book;
    if (info !== null) {
      if (info.name.length > 0) value.title = info.name;
      if (info.author.length > 0) value.author = info.author;
      BookCoverPolicy.setDetail(value, info.coverUrl);
      if (info.intro.length > 0) value.intro = info.intro;
      if (info.kind.length > 0) value.category = info.kind;
      if (info.rating !== undefined && info.rating > 0) value.rating = info.rating;
      value.completed = info.completed;
      if (info.wordCount.trim()) value.wordCount = info.wordCount;
      if (info.lastChapter.trim()) value.latestChapterTitle = info.lastChapter;
      if (info.updateTime?.trim()) value.updateTime = info.updateTime;
      value.variables = resolvedVariables;
    }
    if (metadataOnly) return value;
    value.variables = resolvedVariables;
    BookSourceService.notifyTextBook(task);
    await BookSourceService.getBookToc(localSource, tocUrl, resolvedVariables, value.title,
      (items: TocItem[]): void => {
        if (task.invalidated) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_010')));
        for (const item of items) {
          const index = value.chapters.length;
          const audioSource: AudioSource = { type: 'url', value: item.url };
          const chapter: Chapter = {
            id: `${value.id}-c${index}`, index: index + 1, title: item.name,
            duration: item.duration ?? 0, source: audioSource,
            originSourceValue: item.url, variables: item.variables
          };
          value.chapters.push(chapter);
        }
        value.chapterCount = Math.max(value.chapterCount, value.chapters.length);
        BookSourceService.notifyTextBook(task);
      });
    if (task.invalidated) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_010')));
    value.chapterCount = value.chapters.length;
    value.tocComplete = true;
    SearchCache.put(value);
    BookSourceService.notifyTextBook(task);
    await DataService.upsertCachedBook(value);
    return value;
  }

  static async getParagraphComment(book: Book, chapterIndex: number, address: string,
    request?: LightSourceRequest): Promise<LocalRuleReaderActionResult> {
    const chapter = book.chapters[chapterIndex];
    const source = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (!chapter || !source || !source.canExecute()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_032')));
    const variables = BookSourceService.mergeVariables(BookSourceService.copyVariables(book.variables), chapter.variables);
    // 与正文请求保持相同变量，避免新增宿主字段改变轻页内联评论的上下文指纹。
    variables['__bookContentType'] = 'text';
    return LocalRuleDispatcher.readerAction(source, address, variables, request,
      chapter.originSourceValue ?? chapter.source.value);
  }

  static async getTextChapterContent(book: Book, chapterUrl: string,
    title: string, chapterVariables?: Record<string, string>): Promise<TextChapterContent> {
    if (book.id.startsWith('import_') && book.contentType === 'text' && book.sourceUrl.length === 0) {
      const content = await DataService.readImportedText(book, chapterUrl);
      return TextChapterContent.of(title, content, chapterUrl);
    }
    const localSource = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (localSource === undefined || (!localSource.isText() && book.contentType !== 'text') ||
      !localSource.canExecute()) {
      throw new TextSourceError('SOURCE_NOT_FOUND', AppLocale.text($r('app.string.localized_book_source_service_031')));
    }
    const scopedVariables = BookSourceService.mergeVariables(
      BookSourceService.copyVariables(book.variables), chapterVariables);
    scopedVariables['__bookContentType'] = 'text';
    const result = await LocalRuleDispatcher.resolveContent(localSource, chapterUrl, scopedVariables);
    const comments = ReaderCommentContent.parse(result.content, result.richContent);
    if (comments.content.trim().length === 0) {
      throw new TextSourceError('EMPTY_CONTENT', AppLocale.text($r('app.string.localized_book_source_service_028')));
    }
    const value = TextChapterContent.of(result.title || title, comments.content, chapterUrl);
    value.comments = comments.comments;
    value.commentsLoaded = true;
    return value;
  }

  /** Lossless rule output for media and paragraph actions; existing reader/player contracts remain intact. */
  static async cacheComicImages(book: Book, urls: string[], request?: LightSourceRequest): Promise<string[]> {
    const source = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (source === undefined || !source.canExecute()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_031')));
    return LocalRuleDispatcher.cacheComicImages(source, urls, request);
  }

  static async getSourceChapterContent(book: Book, chapterUrl: string,
    chapterVariables?: Record<string, string>, request?: LightSourceRequest,
    deferReaderImages: boolean = false): Promise<LocalRuleContentResult> {
    const source = await LocalRuleSourceRepository.getByUrl(book.sourceUrl);
    if (source === undefined || !source.canExecute()) throw new Error(AppLocale.text($r('app.string.localized_book_source_service_031')));
    return LocalRuleDispatcher.resolveContent(source,chapterUrl,
      BookSourceService.mergeVariables(BookSourceService.copyVariables(book.variables),chapterVariables), request,
      deferReaderImages);
  }

  static async getExploreBooksByUrl(source: BookSource, categoryUrl: string,
    _page: number = 1, resultLimit: number = 50): Promise<ExploreFetchResult> {
    const localSource = await BookSourceService.resolveLocalSource(source);
    if (localSource !== undefined) {
      const result = await LocalRuleDispatcher.explore(localSource, categoryUrl, _page, {}, resultLimit);
      return { books: result.books, nextUrl: result.nextUrl, nextPage: _page + 1 };
    }
    return { books: [], nextUrl: '' };
  }

  private static async resolveLocalSource(source: BookSource): Promise<LocalRuleSource | undefined> {
    if (source instanceof LocalRuleSource) return source;
    try {
      return await LocalRuleSourceRepository.getByUrl(source.bookSourceUrl);
    } catch (_error) {
      return undefined;
    }
  }

  private static copyVariables(input: Record<string, string> | undefined): Record<string, string> {
    const output: Record<string, string> = {};
    if (input === undefined) return output;
    const keys = Object.keys(input);
    for (const key of keys) output[key] = input[key] ?? '';
    return output;
  }

  private static mergeVariables(left: Record<string, string>,
    right: Record<string, string> | undefined): Record<string, string> {
    const output = BookSourceService.copyVariables(left);
    if (right === undefined) return output;
    const keys = Object.keys(right);
    for (const key of keys) output[key] = right[key] ?? '';
    return output;
  }

  private static copyBook(book: Book): Book {
    const value: Book = {
      id: book.id,
      contentType: book.contentType,
      title: book.title,
      author: book.author,
      narrator: book.narrator,
      cover: book.cover,
      coverFromDetail: book.coverFromDetail,
      coverFallback: book.coverFallback,
      category: book.category,
      intro: book.intro,
      wordCount: book.wordCount,
      latestChapterTitle: book.latestChapterTitle,
      updateTime: book.updateTime,
      totalDuration: book.totalDuration,
      chapterCount: book.chapterCount,
      rating: book.rating,
      tags: book.tags.slice(),
      chapters: book.chapters.slice(),
      tocComplete: book.tocComplete,
      bookUrl: book.bookUrl,
      sourceUrl: book.sourceUrl,
      variables: book.variables,
      skipIntro: book.skipIntro,
      skipOutro: book.skipOutro,
      chaptersDescending: book.chaptersDescending,
      completed: book.completed
    };
    return value;
  }
}
