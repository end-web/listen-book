import { NativeSourceService } from '../nativesource/NativeSourceService';
import { BookSource, SearchBook } from '../../model/data/Book';
import { HttpClient, HttpResponse } from '../http/HttpClient';
import { AnalyzeUrl } from '../rule/AnalyzeUrl';
import { AnalyzeRule } from '../rule/AnalyzeRule';
import { RuleContext } from '../rule/RuleContext';
import { ScriptCompatibility } from '../rule/ScriptCompatibility';
import { JsRuntime } from '../rule/JsRuntime';
import { VerificationSupport } from '../http/VerificationSupport';
import { EncodedSourceUrl } from './EncodedSourceUrl';
import { BookUrlResolver } from './BookUrlResolver';
import { PageCandidateUrl } from '../rule/PageCandidateUrl';
import { BookFieldSanitizer } from '../../utils/BookFieldSanitizer';
import { BookTypeSupport } from './BookTypeSupport';
import { BookSourceRuntimeRouter, SourceRuntimeStage } from './BookSourceRuntimeRouter';
import { BookSourceStageWebRuntime, StageWebRuntimeRequest } from './BookSourceStageWebRuntime';
import { RuleExecutionService } from '../rule/RuleExecutionService';
import { RuleBatchExecutionRequest, RuleFieldRequest } from '../rule/RuleExecutionModels';
import { CooperativeScheduler } from '../concurrency/CooperativeScheduler';
import { RuleExecutionTarget, RuleValue } from '../rule/RuleValue';
import { BookSourceDebugContext } from './BookSourceDebugModels';
import { LogText } from '../../utils/LogText';
import { NetworkErrorText } from '../http/NetworkErrorText';
import { appDb } from '../../model/data/AppDatabase';
import { BookSourceDataUrlSupport } from './BookSourceDataUrlSupport';
import { BookSourceMetadataSupport } from './BookSourceMetadataSupport';
import { BookSourceStageRuleSupport } from './BookSourceStageRuleSupport';
import { SearchChineseScript, SearchKeywordVariants, SearchSourcePlan } from './SearchChineseScript';
import { SourceHostQueue } from './SourceHostQueue';

export interface SearchProgress {
  done: number;
  total: number;
  results: SearchBook[];
  /** 当前已返回结果的完整相关度排序快照；搜索过程中也可直接展示。 */
  sortedResults?: SearchBook[];
  deltaResults?: SearchBook[];
  finished: boolean;
  status: string;
  needVerification?: boolean;
  verificationUrl?: string;
  verificationTitle?: string;
  verificationContextToken?: string;
}

export type SearchCallback = (progress: SearchProgress) => void;

export interface SearchSourceResult {
  books: SearchBook[];
  validationStatus: number;
  reason: string;
}

const MAX_SEARCH_CONCURRENCY = 12;
// A search does not queue longer than this behind one source's own rate limit; the source is reported as
// rate-limited and the worker moves on.
const SEARCH_RATE_LIMIT_MAX_WAIT_MS = 60000;
// Overall budget for one source: request, scripts and result parsing together.
const SEARCH_SOURCE_TIMEOUT_MS = 60000;
// 批量校验只需判断书源能不能用，死站不必等满搜索的时限；限速排队也给得更短。
const VALIDATION_SOURCE_TIMEOUT_MS = 30000;
const VALIDATION_RATE_LIMIT_MAX_WAIT_MS = 20000;
// 校验找到一本合格的书就算通过：只看列表前面这些条目，只算书名、作者、详情地址。
const VALIDATION_CANDIDATES_PER_SOURCE = 30;
// The result-list rule runs synchronously on the main thread and cannot yield midway. Past this budget its remaining
// per-element JS is skipped and the source fails, well before the 6-second freeze kill (AnalyzeRule.setDeadline).
const SEARCH_LIST_RULE_DEADLINE_MS = 2000;

/** Tells an abandoned source run that its result is no longer wanted. */
class SearchSourceAbort {
  timedOut: boolean = false;
  /** Last time the source handed something over; a source still producing batches is slow, not dead. */
  activityAt: number = Date.now();
}

interface PartialSearchBody {
  body: string;
  baseUrl: string;
  variables: Record<string, string>;
}

interface ParsedSearchBooks {
  books: SearchBook[];
  itemCount: number;
  cancelled: boolean;
  /** The list rule ran out of its main-thread budget; the partial list was dropped. */
  listRuleTimedOut: boolean;
}

/**
 * How many results one source may add. When the search caps each media type separately, a source that aggregates
 * novels, audio and comics gets the cap for each type, so its novels (usually listed first) cannot crowd out the rest.
 */
class SourceResultBudget {
  private readonly limit: number;
  private readonly perCategory: boolean;
  private readonly counts: Map<string, number> = new Map<string, number>();
  private total: number = 0;
  /** 标了分站的结果已经收了多少；有这类结果的书源按分站分别计上限。 */
  private sited: number = 0;

  constructor(limit: number, perCategory: boolean) {
    this.limit = limit;
    this.perCategory = perCategory;
  }

  /** Takes a slot for the book; false when its type (or the whole source) is already full. */
  take(book: SearchBook): boolean {
    // 聚合书源给结果标了分站：每个分站各有一份上限（分类型计时再按类型分），整个书源不超过总上限。
    const site = NativeSourceService.siteOf(book);
    if (site) {
      if (this.sited >= MAX_TOTAL_SEARCH_RESULTS) return false;
      const key = this.perCategory ? `site:${site}:${book.mediaCategory || BookTypeSupport.mediaCategoryOf(book)}` :
        `site:${site}`;
      const taken = this.counts.get(key) || 0;
      if (taken >= this.limit) return false;
      this.counts.set(key, taken + 1);
      this.sited++;
      return true;
    }
    if (!this.perCategory) {
      if (this.total >= this.limit) return false;
      this.total++;
      return true;
    }
    const category = book.mediaCategory || BookTypeSupport.mediaCategoryOf(book);
    const count = this.counts.get(category) || 0;
    if (count >= this.limit) return false;
    this.counts.set(category, count + 1);
    return true;
  }

  /** True once no further book can be taken. Per-type budgets never count as full: a later book may be another type. */
  get full(): boolean {
    // 按分站计的书源不算满：后面的结果可能属于另一个分站，收够总上限为止。
    if (this.sited > 0) return this.sited >= MAX_TOTAL_SEARCH_RESULTS;
    return !this.perCategory && this.total >= this.limit;
  }
}

/**
 * Books a search script hands over while it is still running (java.emitSearch / ui.emitSearch). Batches are parsed
 * one after another and given to the listener as they settle; the final result is merged behind them.
 */
class PartialSearchSink {
  readonly listener: ((books: SearchBook[]) => void) | null;
  readonly seenBookKeys: Set<string> = new Set<string>();
  readonly emitted: SearchBook[] = [];
  private chain: Promise<void> = Promise.resolve();

  constructor(listener: ((books: SearchBook[]) => void) | null) {
    this.listener = listener;
  }

  enqueue(parse: () => Promise<SearchBook[]>, sourceName: string, debugContext: BookSourceDebugContext | null): void {
    const listener = this.listener;
    if (!listener) return;
    this.chain = this.chain.then(async (): Promise<void> => {
      const books = await parse();
      if (books.length === 0) return;
      this.emitted.push(...books);
      if (debugContext) debugContext.addLog('info', `脚本分批返回：本批 ${books.length} 本`);
      listener(books);
    }).catch((e: Error): void => {
      console.warn('[SC] partial search batch failed:', sourceName, e);
    });
  }

  /** Waits for the queued batches to be parsed. */
  async settle(): Promise<void> {
    await this.chain;
  }

  /** The source's complete result: the batches already handed over, then what the final result adds. */
  async merge(result: SearchSourceResult): Promise<SearchSourceResult> {
    await this.chain;
    if (this.emitted.length === 0) return result;
    return { books: this.emitted.concat(result.books), validationStatus: BookSource.VALIDATION_PASSED, reason: '' };
  }
}
// 校验时间几乎都花在等网络上，并发几个书源可以重叠等待；同一站点最多同时 2 个，免得撞上站点限流。
// 每个书源的主线程解析已有分片让出和列表规则时限，并发不会拉长单次阻塞。
const MAX_VALIDATION_CONCURRENCY = 4;
const MAX_VALIDATION_PER_HOST = 2;
// Batch source results so background searching does not continuously interrupt list gestures.
const SEARCH_PROGRESS_EMIT_INTERVAL_MS = 500;
const MAX_SEARCH_RESPONSE_BYTES = 2 * 1024 * 1024;
const MAX_VALIDATION_RESPONSE_BYTES = 512 * 1024;
const MAX_VALIDATION_STAGE_RESPONSE_BYTES = 512 * 1024;
const MAX_VALIDATION_STAGE_TOTAL_RESPONSE_BYTES = 2 * 1024 * 1024;
const MAX_RESULTS_PER_SOURCE = 50;
const MAX_TOTAL_SEARCH_RESULTS = 300;
const MAX_VALIDATION_RULE_CHARS = 32 * 1024;
// Keep preflight validation aligned with ScriptEngine's executable script ceiling. Aggregated
// sources commonly share a 100-300 KiB jsLib even when each search rule itself remains small.
const MAX_VALIDATION_CONFIG_CHARS = 512 * 1024;
const ENABLE_SEARCH_DEBUG_LOG = false;

export interface SearchOptions {
  page?: number;
  exactMatch?: boolean;
  exactMatchAuthor?: boolean;
  sourceGroups?: string[];
  targetSources?: BookSource[];
  onSourceComplete?: (source: BookSource, result: SearchSourceResult) => Promise<void>;
  validationOnly?: boolean;
  healthCheck?: boolean;
  leanResult?: boolean;
  excludeSourceUrls?: string[];
  maxResultsPerSource?: number;
  maxTotalResults?: number;
  /**
   * Caps each media type (novel, comic, audio, video) separately instead of sharing maxTotalResults, so the many
   * fast novel sources cannot use up the budget before a comic or audio source answers.
   * stopAfterResults is ignored in this mode: the search ends early only once every type is full.
   */
  maxResultsPerCategory?: number;
  /** Keeps only results of this media category (novel, comic, audio, video), e.g. when changing a book's source. */
  mediaCategory?: string;
  /**
   * Keeps results of any of these media categories; takes precedence over mediaCategory. With maxResultsPerCategory
   * the search ends early once each of these categories is full, not all four.
   */
  mediaCategories?: string[];
  stopAfterResults?: number;
  maxCandidatesPerSource?: number;
  debugContext?: BookSourceDebugContext;
  /**
   * 简繁同搜：按书源用字发对应写法的关键词（未知书源没有相关结果时补搜另一种），相关度、排序、精准搜索都折成简体比对。
   * 不传时逐字比较，与以前一样。
   */
  chineseScript?: SearchChineseScript;
}

interface ScoredSearchBook {
  book: SearchBook;
  index: number;
  titleTier: number;
  titleQuality: number;
  authorTier: number;
  authorQuality: number;
  metadataQuality: number;
}

class SearchTextMatch {
  tier: number = 0;
  quality: number = 0;
}

export class SearchCoordinator {
  private static stageRuntimeOwnerSerial: number = 0;
  private http: HttpClient;
  private concurrency: number;
  private cancelled: boolean = false;
  // Distinguishes one search run from the next: `cancelled` is cleared when a new search starts, which must not
  // revive requests of the previous run that are still queued behind a source's rate limit.
  private searchSerial: number = 0;
  private currentPage: number = 1;
  private stageRuntimeOwnerId: string = '';
  private lastFailureReason: string = '';
  private chineseScript: SearchChineseScript | null = null;
  private keywordVariants: SearchKeywordVariants | null = null;

  getLastFailureReason(): string {
    return this.lastFailureReason;
  }

  constructor(concurrency: number = 8) {
    this.http = new HttpClient(8000);
    this.concurrency = Math.max(1, Math.min(Math.floor(concurrency), MAX_SEARCH_CONCURRENCY));
  }

  cancel(): void {
    this.cancelled = true;
    this.http.cancelAll();
    if (this.stageRuntimeOwnerId) {
      RuleExecutionService.get().cancelOwner(this.stageRuntimeOwnerId);
    }
  }

  async search(keyword: string, callback: SearchCallback, options: SearchOptions = {}): Promise<SearchBook[]> {
    this.cancelled = false;
    this.searchSerial++;
    this.currentPage = Math.max(1, Math.floor(options.page || 1));
    this.lastFailureReason = '';
    this.chineseScript = options.validationOnly === true ? null : (options.chineseScript || null);
    this.keywordVariants = this.chineseScript ? this.chineseScript.variants(keyword) : null;
    VerificationSupport.clearVerification();
    const safeCallback = (progress: SearchProgress): void => {
      try {
        callback(progress);
      } catch (e) {
        console.error('[SC] search progress callback failed:', e);
      }
    };
    let enabledSources: BookSource[];
    if (options.targetSources && options.targetSources.length > 0) {
      enabledSources = options.targetSources.slice();
    } else {
      enabledSources = await appDb.getEnabledBookSourcesForSearch();
    }
    const selectedGroups = this.normalizeSelectedGroups(options.sourceGroups || []);
    const groupedSources = selectedGroups.length > 0 ?
      enabledSources.filter((source: BookSource) => selectedGroups.includes(this.normalizeGroupName(source.bookSourceGroup))) :
      enabledSources;
    const excludedSourceUrls = new Set<string>((options.excludeSourceUrls || [])
      .map((value: string): string => (value || '').trim()).filter((value: string): boolean => !!value));
    const sources = excludedSourceUrls.size > 0 ?
      groupedSources.filter((source: BookSource): boolean => !excludedSourceUrls.has(source.bookSourceUrl || '')) :
      groupedSources;
    if (sources.length === 0) {
      safeCallback({ done: 0, total: 0, results: [], finished: true, status: '没有符合设置的启用书源' });
      return [];
    }
    const runtimeOwnerId = `search_${Date.now()}_${++SearchCoordinator.stageRuntimeOwnerSerial}`;
    this.stageRuntimeOwnerId = runtimeOwnerId;

    const all: SearchBook[] = [];
    let displayResultCount = 0;
    let done = 0;
    let nextIndex = 0;
    let lastProgressEmitAt = 0;
    let currentSourceLabel = '';
    let pendingDeltaResults: SearchBook[] = [];
    const validationOnly = options.validationOnly === true || options.healthCheck === true;
    const totalResultLimit = validationOnly ? 0 : this.normalizedLimit(options.maxTotalResults,
      MAX_TOTAL_SEARCH_RESULTS, 1, MAX_TOTAL_SEARCH_RESULTS);
    const stopAfterResults = validationOnly ? 0 : this.normalizedLimit(options.stopAfterResults,
      totalResultLimit, 1, totalResultLimit);
    const categoryLimit = validationOnly || options.maxResultsPerCategory === undefined ? 0 :
      this.normalizedLimit(options.maxResultsPerCategory, MAX_TOTAL_SEARCH_RESULTS, 1, MAX_TOTAL_SEARCH_RESULTS);
    const categoryCounts = new Map<string, number>();
    const resultBudgetSpent = (): boolean => {
      if (validationOnly) return false;
      if (categoryLimit > 0) {
        const budgetCategories = options.mediaCategories && options.mediaCategories.length > 0 ?
          options.mediaCategories : BookTypeSupport.MEDIA_CATEGORIES;
        return budgetCategories.every((category: string): boolean =>
          (categoryCounts.get(category) || 0) >= categoryLimit);
      }
      return stopAfterResults > 0 && all.length >= stopAfterResults;
    };
    const effectiveConcurrency = validationOnly ? Math.min(this.concurrency, MAX_VALIDATION_CONCURRENCY) : this.concurrency;
    const workerCount = Math.min(effectiveConcurrency, sources.length);

    const emitProgress = (force: boolean = false): void => {
      const now = Date.now();
      if (!force && done < sources.length && now - lastProgressEmitAt < SEARCH_PROGRESS_EMIT_INTERVAL_MS) {
        return;
      }
      lastProgressEmitAt = now;
      const verifyUrl = AppStorage.get<string>('pendingVerificationUrl') || '';
      const finished = force || done >= sources.length;
      const deltaResults = finished ? [] : pendingDeltaResults;
      pendingDeltaResults = [];
      const sortedResults = validationOnly ? [] : this.filterAndSortSearchResults(all, keyword, options);
      displayResultCount = sortedResults.length;
      safeCallback({
        done: done, total: sources.length,
        results: finished ? sortedResults : [],
        sortedResults: sortedResults,
        deltaResults: validationOnly ? [] : deltaResults,
        finished: finished,
        status: verifyUrl ?
          `已搜索 ${done}/${sources.length}，当前：${currentSourceLabel || '准备中'}，找到 ${displayResultCount} 本；有书源需要网页验证` :
          `已搜索 ${done}/${sources.length}，当前：${currentSourceLabel || '准备中'}，找到 ${displayResultCount} 本`,
        needVerification: verifyUrl.length > 0,
        verificationUrl: verifyUrl,
        verificationContextToken: AppStorage.get<string>('pendingVerificationContextToken') || '',
        verificationTitle: AppStorage.get<string>('pendingVerificationTitle') || '网页验证'
      });
    };

    const hostQueue = validationOnly ? new SourceHostQueue(sources, MAX_VALIDATION_PER_HOST) : null;
    const runSource = async (sourceIndex: number): Promise<void> => {
      currentSourceLabel = sources[sourceIndex].bookSourceName || `书源 ${sourceIndex + 1}`;
      AppStorage.setOrCreate('searchLastSource', currentSourceLabel);
      AppStorage.setOrCreate('searchLastSourceIndex', sourceIndex + 1);
      // Books the source hands over while its script is still running go to the page right away; the final
      // result leaves them out below so the page never sees a book twice.
      const emittedKeys = new Set<string>();
      const onPartial = validationOnly ? null : (books: SearchBook[]): void => {
        if (this.cancelled || resultBudgetSpent()) return;
        const fresh = books.filter((book: SearchBook): boolean => !emittedKeys.has(this.searchBookKey(book)));
        const displayBooks = this.booksForDisplay(this.filterSearchResults(fresh, keyword, options), categoryLimit,
          categoryCounts, Math.max(0, totalResultLimit - all.length));
        if (displayBooks.length === 0) return;
        for (const book of displayBooks) emittedKeys.add(this.searchBookKey(book));
        pendingDeltaResults.push(...displayBooks);
        all.push(...displayBooks);
        emitProgress();
      };
      const sourceResult = await this.searchSourceForScript(sources[sourceIndex], keyword, options, onPartial);
      if (sourceResult.books.length === 0 && sourceResult.reason && sourceResult.reason !== '未搜索到结果') {
        this.lastFailureReason = `${sources[sourceIndex].bookSourceName || '书源'}：${sourceResult.reason}`;
      }
      const books = emittedKeys.size === 0 ? sourceResult.books :
        sourceResult.books.filter((book: SearchBook): boolean => !emittedKeys.has(this.searchBookKey(book)));
      if (this.cancelled) return;
      if (options.onSourceComplete) {
        try {
          await options.onSourceComplete(sources[sourceIndex], sourceResult);
        } catch (e) {
          console.error('[SC] source completion callback failed:', e);
        }
      }
      const matchedBooks = validationOnly ? [] : this.filterSearchResults(books, keyword, options);
      if (options.debugContext && !validationOnly) options.debugContext.addLog('info',
        `搜索展示过滤：有效记录 ${sourceResult.books.length}，相关性匹配 ${matchedBooks.length + emittedKeys.size}`);
      const displayBooks = this.booksForDisplay(matchedBooks, categoryLimit, categoryCounts,
        Math.max(0, totalResultLimit - all.length));
      if (options.debugContext && !validationOnly) {
        options.debugContext.addLog('info', `本书源纳入展示：${displayBooks.length + emittedKeys.size}`);
      }

      done++;
      if (!validationOnly) {
        pendingDeltaResults.push(...displayBooks);
        all.push(...displayBooks);
      }
      emitProgress();
    };

    const runWorker = async (): Promise<void> => {
      while (!this.cancelled) {
        if (resultBudgetSpent()) break;
        let sourceIndex = -1;
        if (hostQueue) {
          sourceIndex = await hostQueue.next((): boolean => this.cancelled);
          if (sourceIndex < 0) break;
          try {
            await runSource(sourceIndex);
          } finally {
            hostQueue.release(sourceIndex);
          }
          continue;
        }
        sourceIndex = nextIndex;
        nextIndex++;
        if (sourceIndex >= sources.length) break;
        await runSource(sourceIndex);
      }
    };

    const workers: Promise<void>[] = [];
    for (let i = 0; i < workerCount; i++) {
      workers.push(runWorker());
    }
    try {
      await Promise.all(workers);
      emitProgress(true);
      return validationOnly ? [] : this.filterAndSortSearchResults(all, keyword, options);
    } finally {
      RuleExecutionService.get().clearOwner(runtimeOwnerId);
      if (this.stageRuntimeOwnerId === runtimeOwnerId) this.stageRuntimeOwnerId = '';
    }
  }

  /**
   * Runs one source under an overall deadline. A dead or very slow source would otherwise keep its worker for as
   * long as the source cares to stall, and enough of them bring the whole search to a standstill.
   *
   * On timeout the worker moves on and the abandoned run stops at its next checkpoint; a request already on the
   * wire ends through the HTTP client's own timeout.
   */
  /**
   * 简繁同搜时按书源用字选关键词；还不知道用字的书源先发原词，没有相关结果再补搜另一种写法（同一个书源依次进行）。
   * 搜完记下站点用字。没开简繁同搜或关键词没有简繁差异时就是一次普通搜索。
   */
  private async searchSourceForScript(source: BookSource, keyword: string, options: SearchOptions,
    onPartial: ((books: SearchBook[]) => void) | null): Promise<SearchSourceResult> {
    const script = this.chineseScript;
    const variants = this.keywordVariants;
    if (!script || !variants) return await this.searchOneWithDeadline(source, keyword, options, onPartial);
    const plan: SearchSourcePlan = script.plan(source, variants);
    const first = await this.searchOneWithDeadline(source, plan.first, options, onPartial);
    let result = first;
    let workedScript = plan.firstScript;
    let relevant = this.filterSearchResults(first.books, keyword, options).length;
    if (relevant === 0 && plan.second && !this.cancelled && this.canRetryWithVariant(first)) {
      const second = await this.searchOneWithDeadline(source, plan.second, options, onPartial);
      result = this.mergeSourceResults(first, second);
      workedScript = plan.secondScript;
      relevant = this.filterSearchResults(second.books, keyword, options).length;
    }
    if (!this.cancelled) script.learn(source, result.books, relevant > 0 ? workedScript : '');
    return result;
  }

  /** 超时、网络或规则出错时换写法也没用，只有“正常搜完但没有相关结果”才补搜。 */
  private canRetryWithVariant(result: SearchSourceResult): boolean {
    return result.books.length > 0 || !result.reason || result.reason === '未搜索到结果';
  }

  private mergeSourceResults(first: SearchSourceResult, second: SearchSourceResult): SearchSourceResult {
    if (first.books.length === 0) return second;
    if (second.books.length === 0) return first;
    const seen = new Set<string>(first.books.map((book: SearchBook): string => this.searchBookKey(book)));
    const books = first.books.slice();
    for (const book of second.books) {
      const key = this.searchBookKey(book);
      if (seen.has(key)) continue;
      seen.add(key);
      books.push(book);
    }
    return this.sourceResult(books, BookSource.VALIDATION_PASSED, '');
  }

  private async searchOneWithDeadline(source: BookSource, keyword: string, options: SearchOptions,
    onPartial: ((books: SearchBook[]) => void) | null = null): Promise<SearchSourceResult> {
    const abort = new SearchSourceAbort();
    // Time spent queueing behind the source's own rate limit is capped separately and comes on top.
    const validation = options.validationOnly === true || options.healthCheck === true;
    const deadlineMs = (validation ? VALIDATION_SOURCE_TIMEOUT_MS : SEARCH_SOURCE_TIMEOUT_MS) +
      (source.concurrentRate ? this.rateLimitMaxWaitMs(options) : 0);
    let timerId = -1;
    const timeout = new Promise<SearchSourceResult>((resolve: (result: SearchSourceResult) => void): void => {
      // The budget restarts whenever the source hands over a batch: an aggregating script that is still producing
      // results is slow, not dead, and the books it has shown so far must not be thrown away with a timeout.
      const check = (): void => {
        const remaining = abort.activityAt + deadlineMs - Date.now();
        if (remaining > 0) {
          timerId = setTimeout(check, Math.max(50, remaining));
          return;
        }
        timerId = -1;
        abort.timedOut = true;
        console.warn(`[SC] source timed out after ${deadlineMs}ms of silence:`, source.bookSourceName);
        resolve(this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR,
          `书源响应超时（超过 ${Math.round(deadlineMs / 1000)} 秒）`));
      };
      timerId = setTimeout(check, deadlineMs);
    });
    const partial = onPartial ? (books: SearchBook[]): void => {
      if (abort.timedOut) return;
      abort.activityAt = Date.now();
      onPartial(books);
    } : null;
    try {
      return await Promise.race([this.searchOne(source, keyword, options, abort, partial), timeout]);
    } finally {
      if (timerId >= 0) clearTimeout(timerId);
    }
  }

  private async searchOne(source: BookSource, keyword: string, options: SearchOptions,
    abort: SearchSourceAbort, onPartial: ((books: SearchBook[]) => void) | null = null): Promise<SearchSourceResult> {
    const stopped = (): boolean => this.cancelled || abort.timedOut;
    const debugContext = options.debugContext;
    if (debugContext) debugContext.beginStep(SourceRuntimeStage.SEARCH, `搜索：${keyword}`);
    let debugPassed = false;
    let debugError = '';
    try {
      if (stopped()) {
        return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
      }
      if (options.validationOnly === true && !NativeSourceService.isNative(source)) {
        const compatibilityIssue = this.validationCompatibilityIssue(source);
        if (compatibilityIssue) {
          AppStorage.setOrCreate('searchLastSourceError',
            `${source.bookSourceName || source.bookSourceUrl}: ${compatibilityIssue}`);
          console.warn('[SC] skip unsafe validation source:', source.bookSourceName, compatibilityIssue);
          return this.sourceResult([], BookSource.VALIDATION_FAILED, compatibilityIssue);
        }
      }
      const responseLimit = options.validationOnly === true ?
        MAX_VALIDATION_RESPONSE_BYTES : MAX_SEARCH_RESPONSE_BYTES;
      const budget = (options.validationOnly === true || options.healthCheck === true) ? new SourceResultBudget(1, false) :
        new SourceResultBudget(this.normalizedLimit(options.maxResultsPerSource, MAX_RESULTS_PER_SOURCE, 1,
          MAX_RESULTS_PER_SOURCE), options.maxResultsPerCategory !== undefined);
      if (stopped()) {
        return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
      }
      if (NativeSourceService.isNative(source)) {
        const nativeResult = await this.searchNative(source, keyword, options, responseLimit, budget, stopped,
          onPartial);
        debugPassed = nativeResult.books.length > 0;
        debugError = debugPassed ? '' : nativeResult.reason;
        return nativeResult;
      }
      const partial = new PartialSearchSink(options.validationOnly === true ? null : onPartial);
      const merged = await partial.merge(await this.searchCompat(source, keyword, options, stopped, responseLimit,
        budget, debugContext || null, partial));
      debugPassed = merged.books.length > 0;
      debugError = debugPassed ? '' : merged.reason;
      return merged;
    } catch (e) {
      if (ENABLE_SEARCH_DEBUG_LOG) {
        console.error('[SC] search failed:', source.bookSourceName, e);
      }
      const reason = e instanceof Error ? e.message : String(e);
      debugError = reason;
      return this.sourceResult([], this.isExplicitRuleError(reason) ?
        BookSource.VALIDATION_FAILED : BookSource.VALIDATION_TEMPORARY_ERROR,
      reason || '搜索过程中发生异常');
    } finally {
      if (debugContext) debugContext.finishStep(debugPassed ? 'passed' : 'failed', debugError);
    }
  }

  /**
   * Legado-format source: searchUrl (template or script) → response → bookList and field rules. Batches the script
   * hands over through java.emitSearch() are parsed by the sink while the script keeps running; the result returned
   * here holds only the books the final response adds beyond them. Rule errors propagate to the caller.
   */
  private async searchCompat(source: BookSource, keyword: string, options: SearchOptions, stopped: () => boolean,
    responseLimit: number, budget: SourceResultBudget, debugContext: BookSourceDebugContext | null,
    partial: PartialSearchSink): Promise<SearchSourceResult> {
    if (!source.searchUrl || !source.searchRule?.bookList || !source.searchRule?.name || !source.searchRule?.bookUrl) {
      if (ENABLE_SEARCH_DEBUG_LOG) {
        console.warn('[SC] skip source without search rules:', source.bookSourceName);
      }
      return this.sourceResult([], BookSource.VALIDATION_FAILED, '缺少搜索地址或必要搜索规则');
    }
    const js = new JsRuntime();
    js.setVar('key', encodeURIComponent(keyword));
    js.setVar('searchKey', encodeURIComponent(keyword));
    js.setVar('keyword', encodeURIComponent(keyword));
    js.setVar('searchKeyRaw', keyword);
    js.setVar('page', String(this.currentPage));

    const searchSerial = this.searchSerial;
    const au = new AnalyzeUrl(source, this.http).trustSourceAuthoredUrl()
      .setCancelCheck((): boolean => stopped() || searchSerial !== this.searchSerial,
        this.rateLimitMaxWaitMs(options));
    const onPartialBody = partial.listener ? (text: string): void => {
      partial.enqueue(async (): Promise<SearchBook[]> => {
        if (stopped() || budget.full) return [];
        const batch = await this.resolvePartialSearchBody(text, source, au, responseLimit);
        if (!batch.body || stopped()) return [];
        const parsed = await this.parseSearchBooks(source, keyword, options, stopped, batch.body, batch.baseUrl,
          batch.variables, budget, debugContext, partial.seenBookKeys);
        return parsed.cancelled ? [] : parsed.books;
      }, source.bookSourceName || '', debugContext);
    } : null;
    let urlTemplate = await this.evalAndBuild(js, source, keyword, responseLimit,
      options.validationOnly === true, debugContext || null, onPartialBody);
    if (!urlTemplate) {
      return this.sourceResult([], BookSource.VALIDATION_FAILED, '搜索地址无法解析');
    }
    // Search requests the first page, so `<first,following>` resolves to its first candidate.
    urlTemplate = PageCandidateUrl.apply(urlTemplate, this.currentPage);
    if (ENABLE_SEARCH_DEBUG_LOG) {
      console.log('[SC] search source:', source.bookSourceName);
    }
    const resp = EncodedSourceUrl.canHandle(urlTemplate) ?
      await this.fetchEncodedDataUrl(urlTemplate, source, responseLimit) :
        await au.fetch(urlTemplate, responseLimit, debugContext || null);
    if (debugContext) debugContext.setOutput('searchUrl', urlTemplate);
    if (stopped()) {
      return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
    }

    if (ENABLE_SEARCH_DEBUG_LOG) {
      console.log('[SC] response:', source.bookSourceName, resp.statusCode, 'len:', resp.body?.length || 0);
    }
    if (VerificationSupport.shouldRequestBrowserVerification(source, resp.body, resp.statusCode, source.searchUrl,
      resp.error)) {
      const verifyUrl = VerificationSupport.pickVerificationUrl(source, urlTemplate, source.searchUrl);
      VerificationSupport.requestVerification(verifyUrl, `${source.bookSourceName} 验证`, source);
      if (ENABLE_SEARCH_DEBUG_LOG) {
        console.warn('[SC] source needs browser verification:', source.bookSourceName, LogText.url(verifyUrl));
      }
      return this.sourceResult([], BookSource.VALIDATION_NEEDS_VERIFICATION, '需要登录或网页验证');
    }
    if (!resp.success) {
      return this.validationHttpFailure(resp);
    }
    if (!resp.body) {
      return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '服务器返回空响应');
    }

    const baseUrl = BookUrlResolver.effectiveBase(resp, urlTemplate, source.bookSourceUrl);
    // Batches still being parsed share the duplicate set with the final response: let them land first.
    await partial.settle();
    if (stopped()) {
      return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
    }
    if (budget.full) {
      return this.sourceResult([], BookSource.VALIDATION_PASSED, '');
    }
    const parsed = await this.parseSearchBooks(source, keyword, options, stopped, resp.body, baseUrl,
      EncodedSourceUrl.scalarVariables(urlTemplate), budget, debugContext, partial.seenBookKeys);
    if (parsed.cancelled) {
      return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
    }
    if (parsed.listRuleTimedOut && partial.emitted.length === 0) {
      return this.sourceResult([], BookSource.VALIDATION_FAILED,
        `搜索列表规则执行超过 ${SEARCH_LIST_RULE_DEADLINE_MS / 1000} 秒，已跳过（规则对每条结果运行的脚本过慢）`);
    }
    if (parsed.books.length > 0 || partial.emitted.length > 0) {
      if (debugContext) {
        debugContext.setOutput('resultCount', String(partial.emitted.length + parsed.books.length));
      }
      return this.sourceResult(parsed.books, BookSource.VALIDATION_PASSED, '');
    }
    if (parsed.itemCount > 0) {
      return this.sourceResult([], BookSource.VALIDATION_FAILED, '搜索规则未能解析出有效书名和详情地址');
    }
    return this.sourceResult([], BookSource.VALIDATION_NO_RESULTS, '未搜索到结果');
  }

  /**
   * A batch a search script handed over: the same text the script would return as its final value, so a data: URL
   * is decoded exactly like the final response, and anything else is the response body itself.
   */
  private async resolvePartialSearchBody(text: string, source: BookSource, au: AnalyzeUrl,
    responseLimit: number): Promise<PartialSearchBody> {
    const value = (text || '').trim();
    if (!value) return { body: '', baseUrl: source.bookSourceUrl, variables: {} };
    if (!value.startsWith('data:')) return { body: value, baseUrl: source.bookSourceUrl, variables: {} };
    const resp = await au.fetch(value, responseLimit, null);
    if (!resp.success || !resp.body) return { body: '', baseUrl: source.bookSourceUrl, variables: {} };
    return {
      body: resp.body,
      baseUrl: BookUrlResolver.effectiveBase(resp, value, source.bookSourceUrl),
      variables: EncodedSourceUrl.scalarVariables(value)
    };
  }

  /** Runs the source's bookList and field rules over one response body; seenBookKeys carries across batches. */
  private async parseSearchBooks(source: BookSource, keyword: string, options: SearchOptions, stopped: () => boolean,
    body: string, baseUrl: string, encodedVariables: Record<string, string>, budget: SourceResultBudget,
    debugContext: BookSourceDebugContext | null, seenBookKeys: Set<string>): Promise<ParsedSearchBooks> {
    const parsed: ParsedSearchBooks = { books: [], itemCount: 0, cancelled: false, listRuleTimedOut: false };
    const searchRule = source.searchRule;
    const rule = new AnalyzeRule(body, baseUrl);
    this.seedSourceVariables(rule.getContext(), source);
    for (const key in encodedVariables) rule.getContext().put(key, encodedVariables[key]);
    rule.setJsVar('key', encodeURIComponent(keyword));
    rule.setJsVar('searchKey', encodeURIComponent(keyword));
    rule.setJsVar('keyword', encodeURIComponent(keyword));
    rule.setJsVar('page', String(this.currentPage));
    const stageItems = await BookSourceStageRuleSupport.getElements(source, body, baseUrl,
      searchRule.bookList || '', SourceRuntimeStage.SEARCH, this.stageRuntimeOwnerId,
      options.validationOnly === true ? MAX_VALIDATION_STAGE_RESPONSE_BYTES : 8 * 1024 * 1024,
      options.validationOnly === true ? MAX_VALIDATION_STAGE_TOTAL_RESPONSE_BYTES : 16 * 1024 * 1024,
      encodedVariables);
    if (stopped()) {
      parsed.cancelled = true;
      return parsed;
    }
    const allTypedItems = stageItems === null ?
      rule.setDeadline(SEARCH_LIST_RULE_DEADLINE_MS).execute(searchRule.bookList || '', RuleExecutionTarget.ELEMENTS) :
      stageItems.map((item: string): RuleValue => RuleValue.fromExternal(item));
    if (rule.deadlineExceeded()) {
      console.warn('[SC] list rule over main-thread budget, source skipped:', source.bookSourceName,
        `${SEARCH_LIST_RULE_DEADLINE_MS}ms`);
      parsed.listRuleTimedOut = true;
      return parsed;
    }
    // A per-type search reads further down the list, so an aggregated source's later types are reached at all.
    const validation = options.validationOnly === true || options.healthCheck === true;
    const candidateLimit = this.normalizedLimit(options.maxCandidatesPerSource,
      validation ? VALIDATION_CANDIDATES_PER_SOURCE : options.leanResult === true ? 60 :
        options.maxResultsPerCategory !== undefined ? 200 : 120, 1, 200);
    const typedItems = allTypedItems.length > candidateLimit ?
      allTypedItems.slice(0, candidateLimit) : allTypedItems;
    const items = typedItems.map((item: RuleValue): string => item.asString());
    parsed.itemCount = items.length;
    if (stopped()) {
      parsed.cancelled = true;
      return parsed;
    }
    if (ENABLE_SEARCH_DEBUG_LOG) {
      console.log('[SC] parsed list:', source.bookSourceName, 'rule:', searchRule.bookList, 'count:', items.length);
    }

    const books = parsed.books;
    const normalizedKeyword = this.normalizeSearchText(keyword);
    const sourceBackendHost = BookSourceDataUrlSupport.sourceBackendHost(source);
    const fieldRequest = new RuleBatchExecutionRequest();
    fieldRequest.source = source;
    fieldRequest.stage = SourceRuntimeStage.SEARCH;
    fieldRequest.ownerId = this.stageRuntimeOwnerId;
    fieldRequest.typedContents = typedItems;
    fieldRequest.contents = items;
    fieldRequest.baseUrl = baseUrl || source.bookSourceUrl;
    fieldRequest.fields = [
      new RuleFieldRequest('name', searchRule.name || ''),
      new RuleFieldRequest('author', searchRule.author || ''),
      new RuleFieldRequest('bookUrl',
        this.applySimpleSourceUrlConstants(searchRule.bookUrl || '', source.jsLib || ''), true)
    ];
    // 校验只判断能否解析出书名和详情地址，其余字段的规则（常带逐条脚本）不必执行。
    if (!validation) {
      // 换源搜索同样需要展示各书源当前提供的最新章节。该字段通常与书名、作者
      // 位于同一搜索结果节点中，保留它不会引入额外网络请求。
      fieldRequest.fields.push(new RuleFieldRequest('lastChapter', searchRule.lastChapter || ''));
      fieldRequest.fields.push(new RuleFieldRequest('status', searchRule.status || ''));
      fieldRequest.fields.push(new RuleFieldRequest('updateTime', searchRule.updateTime || ''));
    }
    if (!options.leanResult && !validation) {
      fieldRequest.fields.push(new RuleFieldRequest('coverUrl',
        this.applySimpleSourceUrlConstants(searchRule.coverUrl || '', source.jsLib || '')));
      fieldRequest.fields.push(new RuleFieldRequest('intro', searchRule.intro || ''));
      fieldRequest.fields.push(new RuleFieldRequest('kind', searchRule.kind || ''));
      fieldRequest.fields.push(new RuleFieldRequest('wordCount', searchRule.wordCount || ''));
    }
    if (sourceBackendHost) {
      fieldRequest.contextValues['host'] = sourceBackendHost;
      fieldRequest.contextValues['backend'] = sourceBackendHost;
    }
    for (const key in encodedVariables) fieldRequest.contextValues[key] = encodedVariables[key];
    fieldRequest.timeoutMs = validation ? 15000 : 30000;
    fieldRequest.debugContext = debugContext || null;
    const fieldBatch = await RuleExecutionService.get().executeBatch(fieldRequest);
    if (fieldBatch.cancelled || stopped()) {
      parsed.cancelled = true;
      return parsed;
    }
    if (fieldBatch.errors.length > 0) {
      console.warn('[SC] unified field errors:', source.bookSourceName, fieldBatch.errors.join('; '));
    }
    const parsingSlice = CooperativeScheduler.createTimeSlice();
    for (let itemIndex = 0; itemIndex < items.length; itemIndex++) {
      // Parsing a large response used to keep every result-field rule in one native callback. Even individually
      // fast selectors could then accumulate past HarmonyOS' 3-second foreground freeze threshold.
      if (itemIndex > 0) await parsingSlice.checkpoint();
      const item = items[itemIndex];
      if (stopped()) {
        parsed.cancelled = true;
      return parsed;
      }
      const ir = new AnalyzeRule(item, baseUrl);
      this.seedSourceVariables(ir.getContext(), source);
      if (sourceBackendHost) {
        ir.getContext().put('host', sourceBackendHost);
        ir.getContext().put('backend', sourceBackendHost);
      }
      const book = new SearchBook();
      const fieldValues = itemIndex < fieldBatch.values.length ? fieldBatch.values[itemIndex] : {};
      book.name = BookFieldSanitizer.clean(fieldValues['name'] || '');
      book.author = BookFieldSanitizer.clean(fieldValues['author'] || '');
      const sourceApiRecord = this.parseJsonRecord(item);
      if (sourceApiRecord) {
        if (!book.name) book.name = String(sourceApiRecord['name'] || sourceApiRecord['bookName'] ||
          sourceApiRecord['title'] || '');
        if (!book.author) book.author = String(sourceApiRecord['author'] || sourceApiRecord['writer'] || '');
      }
      book.bookUrl = BookUrlResolver.resolveScalar(fieldValues['bookUrl'] || '', baseUrl);
      this.fillSearchFallbackFields(source, ir, book, baseUrl, item);
      if (options.exactMatch) {
        if (!this.matchesExactSearch(this.normalizeSearchText(book.name), this.normalizeSearchText(book.author),
          normalizedKeyword, options)) {
          continue;
        }
      }

      book.coverUrl = BookSourceDataUrlSupport.normalizeCoverUrlFromItem(source,
        fieldValues['coverUrl'] || '', item, baseUrl);
      book.intro = BookFieldSanitizer.clean(fieldValues['intro'] || '');
      book.kind = BookFieldSanitizer.clean(fieldValues['kind'] || '');
      book.status = BookFieldSanitizer.clean(fieldValues['status'] || '');
      book.latestChapterTitle = BookFieldSanitizer.clean(fieldValues['lastChapter'] || '');
      book.updateTime = BookFieldSanitizer.clean(fieldValues['updateTime'] || '');
      book.wordCount = BookFieldSanitizer.clean(fieldValues['wordCount'] || '');
      if (sourceApiRecord) {
        if (!book.coverUrl) book.coverUrl = String(sourceApiRecord['cover'] || sourceApiRecord['coverUrl'] || '');
        if (!book.intro) book.intro = String(sourceApiRecord['desc'] || sourceApiRecord['intro'] ||
          sourceApiRecord['description'] || '');
        if (!book.latestChapterTitle) book.latestChapterTitle = String(sourceApiRecord['lastChapter'] ||
          sourceApiRecord['latestChapterTitle'] || '');
        if (!book.wordCount) book.wordCount = String(sourceApiRecord['wordsCount'] ||
          sourceApiRecord['wordCount'] || '');
        if (!book.kind) {
          book.kind = [sourceApiRecord['category'], sourceApiRecord['subCategory']]
            .map((value: Object): string => String(value || '').trim()).filter((value: string): boolean => !!value)
            .join(' ');
        }
        if (!book.status) book.status = BookFieldSanitizer.clean(String(sourceApiRecord['status'] || ''));
        if (!book.updateTime) book.updateTime = BookFieldSanitizer.clean(String(sourceApiRecord['updateTime'] ||
          sourceApiRecord['updatedAt'] || ''));
      }
      book.variable = itemIndex < fieldBatch.contextValues.length ? fieldBatch.contextValues[itemIndex] :
        ir.getContext().toPersistentJson();
      // 如果解析后仍含 JSONPath 表达式，直接从 item 提取
      if (!book.bookUrl || book.bookUrl.startsWith('$') || book.bookUrl.includes('$._id') || book.bookUrl.includes('$..')) {
        // 尝试常见字段
        book.bookUrl = ir.analyzeFirst('bookUrl') || ir.analyzeFirst('url') || ir.analyzeFirst('link') ||
          ir.analyzeFirst('_id') || ir.analyzeFirst('id') || ir.analyzeFirst('nid') || ir.analyzeFirst('enid') || '';
        // 如果还是路径表达式，直接从原始 JSON 提取
        if (book.bookUrl && (book.bookUrl.startsWith('$') || book.bookUrl.includes('$..'))) {
          try {
            const raw = JSON.parse(item) as Record<string, Object>;
            book.bookUrl = String(raw['url'] || raw['bookUrl'] || raw['link'] || raw['href'] || raw['nid'] || '');
          } catch (_) {}
        }
        book.bookUrl = BookUrlResolver.resolveScalar(book.bookUrl, baseUrl);
      }
      if (!book.bookUrl || /["']\s*\+\s*result|\bresult\s*\+\s*["']|@js:/.test(book.bookUrl) ||
        (/result/.test(searchRule.bookUrl || '') && /\+/.test(searchRule.bookUrl || ''))) {
        const repaired = this.repairResultConcatUrl(searchRule.bookUrl || '', ir, baseUrl);
        if (repaired) book.bookUrl = repaired;
      }
      const searchBookId = this.extractBookId(ir, item, book.bookUrl);
      const responseCoverUrl = BookSourceDataUrlSupport.normalizeCoverUrlFromResponse(source, body, searchBookId,
        baseUrl);
      if (responseCoverUrl && this.shouldReplaceCover(book.coverUrl)) {
        book.coverUrl = responseCoverUrl;
        if (ENABLE_SEARCH_DEBUG_LOG) {
          console.log('[SC] cover from response:', source.bookSourceName, book.name, searchBookId);
        }
      }
      book.origin = source.bookSourceUrl;
      BookSourceMetadataSupport.applySearchBook(source, book, [book.bookUrl]);
      // The searchUrl script declares the media type it searched for (source.put('type',…)).
      // Honor it so an audio-tab search opens as audio instead of defaulting to text.
      if (!Number(book.type)) {
        const searchedType = this.readSourceRuntimeMediaType(source);
        if (searchedType) book.type = searchedType;
      }
      book.bookSourceComment = source.bookSourceComment;
      book.customOrder = source.customOrder;
      book.weight = source.weight;

      if (options.leanResult) this.stripLeanFieldValues(book);
      this.sanitizeSearchBook(book);
      book.mediaCategory = BookTypeSupport.mediaCategoryOf(book);
      if (!this.matchesMediaCategory(book, options)) continue;
      const bookKey = `${book.origin || ''}::${book.bookUrl || ''}`;
      if (book.name && book.bookUrl && !seenBookKeys.has(bookKey)) {
        if (!budget.take(book)) continue;
        seenBookKeys.add(bookKey);
        if (ENABLE_SEARCH_DEBUG_LOG && books.length === 0) {
          console.log('[SC] 第一条结果:', book.name, 'from:', source.bookSourceName);
        }
        books.push(book);
        if (budget.full) {
          break;
        }
      }
    }
    if (books.length === 0 && items.length > 0) {
      if (ENABLE_SEARCH_DEBUG_LOG) {
        console.warn('[SC] list matched but no valid book:', source.bookSourceName,
          'nameRule:', searchRule.name, 'urlRule:', searchRule.bookUrl,
          'firstItem:', items[0].substring(0, Math.min(items[0].length, 240)));
      }
    }
    return parsed;
  }

  /** 原生书源的搜索：不经过脚本引擎，结果仍走统一的精确匹配、去重与字段清洗。 */
  private async searchNative(source: BookSource, keyword: string, options: SearchOptions,
    responseLimit: number, budget: SourceResultBudget, stopped: () => boolean,
    onPartial: ((books: SearchBook[]) => void) | null = null): Promise<SearchSourceResult> {
    if (!source.searchUrl) return this.sourceResult([], BookSource.VALIDATION_FAILED, '该书源没有配置搜索');
    const normalizedKeyword = this.normalizeSearchText(keyword);
    const seen = new Set<string>();
    const accept = (candidates: SearchBook[]): SearchBook[] => {
      const books: SearchBook[] = [];
      if (budget.full) return books;
      for (const book of candidates) {
        if (options.exactMatch && !this.matchesExactSearch(this.normalizeSearchText(book.name),
          this.normalizeSearchText(book.author), normalizedKeyword, options)) {
          continue;
        }
        if (seen.has(book.bookUrl)) continue;
        seen.add(book.bookUrl);
        if (options.leanResult) this.stripLeanFieldValues(book);
        this.sanitizeSearchBook(book);
        book.mediaCategory = BookTypeSupport.mediaCategoryOf(book);
        if (!this.matchesMediaCategory(book, options)) continue;
        // 聚合书源一次交回几百条、其中不少只是沾边：每源上限只数与关键词相关的，
        // 否则排在后面的子站（哪怕书名完全一致）会被前面不相关的结果挤掉。校验只看有没有结果，不筛。
        if (options.validationOnly !== true && options.healthCheck !== true && this.filterSearchResults([book], keyword, options).length === 0) continue;
        if (!budget.take(book)) continue;
        books.push(book);
        if (budget.full) break;
      }
      return books;
    };
    // Batches the script hands over through ui.emitSearch() reach the page at once, under the same rules.
    const emitted: SearchBook[] = [];
    const partial = onPartial && options.validationOnly !== true ? (batch: SearchBook[]): void => {
      if (stopped()) return;
      const books = accept(batch);
      if (books.length === 0) return;
      emitted.push(...books);
      if (options.debugContext) options.debugContext.addLog('info', `脚本分批返回：本批 ${books.length} 本`);
      onPartial(books);
    } : null;
    let found: SearchBook[] = [];
    try {
      found = await NativeSourceService.search(source, this.http, keyword, stopped, responseLimit,
        options.debugContext || null, this.currentPage, partial);
    } catch (e) {
      const reason = e instanceof Error ? e.message : String(e);
      if (emitted.length > 0 && !stopped()) {
        // The script failed after handing books over; those stay, the failure goes to the debug log.
        if (options.debugContext) options.debugContext.addLog('warn', `分批返回后脚本出错：${reason}`);
        return this.sourceResult(emitted, BookSource.VALIDATION_PASSED, '');
      }
      if (reason.indexOf(NativeSourceService.VERIFICATION_REASON) >= 0) {
        return this.sourceResult([], BookSource.VALIDATION_NEEDS_VERIFICATION, NativeSourceService.VERIFICATION_REASON);
      }
      return this.sourceResult([], /请求失败|空响应|已取消/.test(reason) ?
        BookSource.VALIDATION_TEMPORARY_ERROR : BookSource.VALIDATION_FAILED, reason || '搜索过程中发生异常');
    }
    if (stopped()) return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, '校验已取消');
    if (options.debugContext) options.debugContext.addLog('info', `原生搜索有效记录：${found.length}`);
    const books = emitted.concat(accept(found));
    if (options.debugContext) options.debugContext.addLog('info', `去重、精确匹配及上限后：${books.length}`);
    return books.length > 0 ? this.sourceResult(books, BookSource.VALIDATION_PASSED, '') :
      this.sourceResult([], BookSource.VALIDATION_NO_RESULTS, '未搜索到结果');
  }

  /** 书源自带限速时最多排队多久；超过就记为限速失败，换下一个书源。 */
  private rateLimitMaxWaitMs(options: SearchOptions): number {
    return (options.validationOnly === true || options.healthCheck === true) ? VALIDATION_RATE_LIMIT_MAX_WAIT_MS : SEARCH_RATE_LIMIT_MAX_WAIT_MS;
  }

  private sourceResult(books: SearchBook[], validationStatus: number, reason: string): SearchSourceResult {
    return {
      books: books,
      validationStatus: validationStatus,
      reason: reason
    };
  }

  private validationHttpFailure(response: HttpResponse): SearchSourceResult {
    const statusCode = response.statusCode;
    if (statusCode === 401 || statusCode === 403) {
      return this.sourceResult([], BookSource.VALIDATION_NEEDS_VERIFICATION,
        `请求需要身份验证（HTTP ${statusCode}）`);
    }
    if (statusCode === 408 || statusCode === 425 || statusCode === 429 || statusCode >= 500 ||
      statusCode === 0 || (response.error || '').includes('response too large')) {
      const reason = statusCode > 0 ? `服务器暂时异常（HTTP ${statusCode}）` :
        (NetworkErrorText.describe(response.error || '', response.url || '') || response.error || '网络请求失败');
      return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR, reason);
    }
    if ((statusCode >= 300 && statusCode < 400) || (statusCode >= 400 && statusCode < 500)) {
      return this.sourceResult([], BookSource.VALIDATION_FAILED, `搜索请求错误（HTTP ${statusCode}）`);
    }
    return this.sourceResult([], BookSource.VALIDATION_TEMPORARY_ERROR,
      response.error || '搜索请求暂时异常');
  }

  private isExplicitRuleError(reason: string): boolean {
    return /(?:rule|规则|selector|选择器|xpath|jsonpath|regexp|regex|regular expression|正则|syntax|语法|parse error|解析错误)/i
      .test(reason || '');
  }

  private validationCompatibilityIssue(source: BookSource): string {
    const searchRule = source.searchRule;
    const executableRules = [
      source.searchUrl || '',
      searchRule?.bookList || '',
      searchRule?.name || '',
      searchRule?.author || '',
      searchRule?.bookUrl || '',
      searchRule?.coverUrl || '',
      searchRule?.intro || '',
      searchRule?.kind || '',
      searchRule?.lastChapter || ''
    ];
    for (const rule of executableRules) {
      if (rule.length > MAX_VALIDATION_RULE_CHARS) return '搜索规则过大';
    }
    const executable = executableRules.join('\n');
    const hostCode = [source.jsLib || '', executable].join('\n');
    if (hostCode.length > MAX_VALIDATION_CONFIG_CHARS) return '书源脚本配置过大';
    const usesScript = /(?:@js:|<js>|\bjava\.|\bsource\.|\bcache\.)/i.test(executable);
    const routed = BookSourceRuntimeRouter.decide(SourceRuntimeStage.SEARCH, hostCode);
    const unsupportedScript = usesScript && routed.runtime !== 'arkweb' ? ScriptCompatibility.unsupportedReason(hostCode) : '';
    if (unsupportedScript) return unsupportedScript;
    if (this.containsRiskyNestedQuantifier(executable)) return '包含高风险嵌套正则';
    return '';
  }

  private containsRiskyNestedQuantifier(value: string): boolean {
    const candidates = (value || '').match(/\/(?:\\.|[^/\r\n]){1,300}\/[gimsuy]*/g) || [];
    for (const candidate of candidates) {
      const body = candidate.replace(/^\/|\/[gimsuy]*$/g, '');
      if (/\((?:\\.|[^()]){0,200}(?:\.\*|\.\+|[^\\][+*])(?:\\.|[^()]){0,200}\)\s*(?:[+*]|\{\d*,?\d*\})/
        .test(body)) {
        return true;
      }
    }
    return false;
  }

  private sortSearchResults(results: SearchBook[], keyword: string): SearchBook[] {
    const normalizedKeyword = this.normalizeSearchText(keyword);
    if (!normalizedKeyword) return [...results];
    const scored: ScoredSearchBook[] = results.map((book: SearchBook, index: number): ScoredSearchBook => {
      return this.rankSearchBook(book, normalizedKeyword, index);
    });
    scored.sort((a: ScoredSearchBook, b: ScoredSearchBook): number => {
      // 书名匹配等级不可被作者、分类或简介的累计分反超。
      if (a.titleTier !== b.titleTier) return b.titleTier - a.titleTier;
      if (a.titleQuality !== b.titleQuality) return b.titleQuality - a.titleQuality;
      if (a.authorTier !== b.authorTier) return b.authorTier - a.authorTier;
      if (a.authorQuality !== b.authorQuality) return b.authorQuality - a.authorQuality;
      if (a.metadataQuality !== b.metadataQuality) return b.metadataQuality - a.metadataQuality;
      const weightDiff = (b.book.weight || 0) - (a.book.weight || 0);
      if (weightDiff !== 0) return weightDiff;
      const orderDiff = (a.book.customOrder || 0) - (b.book.customOrder || 0);
      if (orderDiff !== 0) return orderDiff;
      return a.index - b.index;
    });
    return scored.map((item: ScoredSearchBook): SearchBook => item.book);
  }

  /**
   * Media type the source's searchUrl/bookUrl script wrote into its persisted runtime state
   * (type=audio/comic/novel/…), mapped onto the Legado book type bits.
   */
  private readSourceRuntimeMediaType(source: BookSource): number {
    try {
      const loginInfo = JSON.parse(source.loginInfo || '{}') as Record<string, Object>;
      let runtime = loginInfo['__legadoHarmonyRuntime'];
      if (typeof runtime === 'string') runtime = JSON.parse(runtime) as Object;
      const state = runtime && typeof runtime === 'object' && !Array.isArray(runtime) ?
        (runtime as Record<string, Object>)['source'] : null;
      const value = state && typeof state === 'object' && !Array.isArray(state) ?
        String((state as Record<string, Object>)['type'] || '') : '';
      return BookTypeSupport.typeFromTab(value);
    } catch (_) {
      return 0;
    }
  }

  private sanitizeSearchBook(book: SearchBook): void {
    book.name = this.cleanTextField(book.name, 120);
    book.author = this.cleanTextField(book.author, 120);
    book.kind = this.cleanTextField(book.kind, 240);
    book.status = this.cleanTextField(book.status, 120);
    book.intro = this.cleanTextField(book.intro, 1200);
    book.latestChapterTitle = this.cleanTextField(book.latestChapterTitle, 160);
    book.wordCount = this.cleanTextField(book.wordCount, 80);
    book.updateTime = this.cleanTextField(book.updateTime, 80);
    book.bookUrl = this.cleanUrlField(book.bookUrl, 2048);
    book.tocUrl = this.cleanUrlField(book.tocUrl, 2048);
    book.coverUrl = this.cleanUrlField(book.coverUrl, 4096);
    book.origin = this.cleanUrlField(book.origin, 2048);
    book.originName = this.cleanTextField(book.originName, 160);
    book.bookSourceComment = this.cleanTextField(book.bookSourceComment, 1200);
    book.variable = this.cleanJsonField(book.variable, 8192);
  }

  private stripLeanFieldValues(book: SearchBook): void {
    book.coverUrl = '';
    book.intro = '';
    book.kind = '';
    book.status = '';
    book.wordCount = '';
    book.updateTime = '';
    book.bookSourceComment = '';
  }

  /** Keeps the books whose media type still has room and counts them against that type. */
  /** Applies the per-category or the overall display budget to a source's relevance-matched books. */
  private booksForDisplay(matchedBooks: SearchBook[], categoryLimit: number, categoryCounts: Map<string, number>,
    remainingCapacity: number): SearchBook[] {
    return categoryLimit > 0 ? this.takeWithinCategoryLimit(matchedBooks, categoryLimit, categoryCounts) :
      matchedBooks.slice(0, remainingCapacity);
  }

  private searchBookKey(book: SearchBook): string {
    return `${book.origin || ''}::${book.bookUrl || ''}`;
  }

  private takeWithinCategoryLimit(books: SearchBook[], limit: number, counts: Map<string, number>): SearchBook[] {
    const kept: SearchBook[] = [];
    for (const book of books) {
      const category = BookTypeSupport.mediaCategoryOf(book);
      const count = counts.get(category) || 0;
      if (count >= limit) continue;
      counts.set(category, count + 1);
      kept.push(book);
    }
    return kept;
  }

  private normalizedLimit(value: number | undefined, fallback: number, minimum: number, maximum: number): number {
    if (value === undefined || value === null || !Number.isFinite(value)) return fallback;
    return Math.max(minimum, Math.min(Math.floor(value), maximum));
  }

  private fillSearchFallbackFields(source: BookSource, ir: AnalyzeRule, book: SearchBook, baseUrl: string,
    item: string): void {
    if (!book.name) {
      book.name = this.cleanFallbackTitle(ir.analyzeFirst('a@title') || ir.analyzeFirst('a@text') ||
        ir.analyzeFirst('span.sr-only@text') || ir.analyzeFirst('.sr-only@text'));
    }
    if (!book.bookUrl) {
      book.bookUrl = ir.getString('a@href', true) || ir.getString('[href]@href', true);
    }
  }

  private cleanFallbackTitle(value: string): string {
    return (value || '')
      .replace(/^复选框\s*/, '')
      .replace(/Html|PDF下载|评审材料/g, '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  private cleanTextField(value: string, maxLength: number): string {
    const text = BookFieldSanitizer.clean(this.safeString(value));
    return text.length > maxLength ? text.substring(0, maxLength) : text;
  }

  private cleanUrlField(value: string, maxLength: number): string {
    const text = BookUrlResolver.scalar(this.safeString(value));
    if (!text || this.isUnresolvedUrl(text)) return '';
    return text.length > maxLength ? text.substring(0, maxLength) : text;
  }

  private isUnresolvedUrl(value: string): boolean {
    const text = (value || '').trim();
    const optionIndex = text.indexOf(',{');
    if (optionIndex <= 0) return BookFieldSanitizer.isUnresolved(text);
    const target = text.substring(0, optionIndex).trim();
    const optionText = text.substring(optionIndex + 1).trim();
    try {
      const options = JSON.parse(optionText) as Object;
      if (!options || typeof options !== 'object' || Array.isArray(options)) {
        return BookFieldSanitizer.isUnresolved(text);
      }
      // A valid Legado request URL commonly ends in nested JSON braces (`..."headers":{...}}`).
      // Those braces are request syntax, not an unresolved `{{template}}`. Validate the actual
      // target with the strict field sanitizer and inspect the parsed option text only for an
      // opening template/executable expression that still needs evaluation.
      return BookFieldSanitizer.isUnresolved(target) || optionText.includes('{{') ||
        optionText.includes('@js:') || optionText.includes('java.') || optionText.includes('result.replace') ||
        /(^|[^\w])\$\.\.?[A-Za-z_]/.test(optionText);
    } catch (_) {
      return BookFieldSanitizer.isUnresolved(text);
    }
  }

  private cleanJsonField(value: string, maxLength: number): string {
    const text = this.safeString(value).trim();
    return text.length > maxLength ? text.substring(0, maxLength) : text;
  }

  private safeString(value: Object | string | null | undefined): string {
    if (value === null || value === undefined) return '';
    if (typeof value === 'string') return value;
    if (typeof value === 'number' || typeof value === 'boolean') return String(value);
    try {
      return JSON.stringify(value);
    } catch (_) {
      return '';
    }
  }

  private repairResultConcatUrl(rule: string, ir: AnalyzeRule, baseUrl: string): string {
    const jsIndex = String(rule || '').indexOf('@js:');
    if (jsIndex < 0) return '';
    const baseExpr = String(rule || '').substring(0, jsIndex).trim();
    const jsExpr = String(rule || '').substring(jsIndex + 4).trim();
    const baseValue = ir.analyzeFirst(baseExpr, false);
    if (!baseValue) return '';
    const prefixMatch = jsExpr.match(/^["']([\s\S]*?)["']\s*\+\s*result(?:\s*\+\s*["']([\s\S]*?)["'])?$/);
    const suffixMatch = jsExpr.match(/^result\s*\+\s*["']([\s\S]*?)["']$/);
    const headMatch = jsExpr.match(/^["']([\s\S]*?)["']\s*\+\s*result$/);
    if (prefixMatch) return BookUrlResolver.resolve(prefixMatch[1] + baseValue + (prefixMatch[2] || ''), baseUrl);
    if (suffixMatch) return BookUrlResolver.resolve(baseValue + suffixMatch[1], baseUrl);
    if (headMatch) return BookUrlResolver.resolve(headMatch[1] + baseValue, baseUrl);
    return '';
  }

  private parseJsonRecord(value: string): Record<string, Object> | null {
    let current: Object;
    try {
      current = JSON.parse(value || '{}') as Object;
    } catch (_) {
      return null;
    }
    // Some full-JS list runtimes return each JSON object as a quoted JSON string.
    // Unwrap that representation so ordinary field rules and native API fallbacks
    // receive the same record shape as Legado's JavaScript runtime.
    for (let depth = 0; depth < 2 && typeof current === 'string'; depth++) {
      try {
        current = JSON.parse(current as string) as Object;
      } catch (_) {
        return null;
      }
    }
    if (!current || typeof current !== 'object' || Array.isArray(current)) return null;
    return current as Record<string, Object>;
  }

  private rankSearchBook(book: SearchBook, normalizedKeyword: string, index: number): ScoredSearchBook {
    const title = this.normalizeSearchText(book.name);
    const author = this.normalizeSearchText(book.author);
    const titleMatch = this.titleMatch(title, normalizedKeyword);
    const authorMatch = this.textMatch(author, normalizedKeyword, true);
    return {
      book: book,
      index: index,
      titleTier: titleMatch.tier,
      titleQuality: titleMatch.quality,
      authorTier: authorMatch.tier,
      authorQuality: authorMatch.quality,
      metadataQuality: this.metadataMatchQuality(book, normalizedKeyword)
    };
  }

  /**
   * 书名等级：6 完全一致、5 去除版本标记后一致、4 前缀、3 连续包含、2 有序模糊。
   * 任何较低等级都不能通过其他字段加分越级。
   */
  private titleMatch(value: string, keyword: string): SearchTextMatch {
    const match = new SearchTextMatch();
    if (!value || !keyword) return match;
    if (value === keyword) {
      match.tier = 6;
      match.quality = 10000;
      return match;
    }
    const coreValue = this.normalizeCoreTitle(value);
    const coreKeyword = this.normalizeCoreTitle(keyword);
    if (coreValue && coreKeyword && coreValue === coreKeyword) {
      match.tier = 5;
      match.quality = 10000 - Math.min(3000, Math.abs(value.length - keyword.length) * 80);
      return match;
    }
    const direct = this.textMatch(value, keyword, true);
    if (direct.tier === 3) match.tier = 4;
    else if (direct.tier === 2) match.tier = 3;
    else if (direct.tier === 1) match.tier = 2;
    match.quality = direct.quality;
    return match;
  }

  /** 普通字段等级：4 完全一致、3 前缀、2 连续包含、1 有序模糊。 */
  private textMatch(value: string, keyword: string, allowOrdered: boolean): SearchTextMatch {
    const match = new SearchTextMatch();
    if (!value || !keyword) return match;
    if (value === keyword) {
      match.tier = 4;
      match.quality = 10000;
      return match;
    }
    const lengthDelta = Math.max(0, value.length - keyword.length);
    if (value.startsWith(keyword)) {
      match.tier = 3;
      match.quality = 9000 + Math.max(0, 1000 - lengthDelta * 40);
      return match;
    }
    const directIndex = value.indexOf(keyword);
    if (directIndex >= 0) {
      match.tier = 2;
      match.quality = 7000 + Math.max(0, 1000 - directIndex * 80 - lengthDelta * 25);
      return match;
    }
    if (allowOrdered) {
      const orderedQuality = this.orderedSubsequenceQuality(value, keyword);
      if (orderedQuality > 0) {
        match.tier = 1;
        match.quality = orderedQuality;
      }
    }
    return match;
  }

  /**
   * 有序模糊匹配会消费真实字符位置，因此重复字符必须在候选文本中实际出现多次；
   * 连续命中更高，缺字、间隔和额外文本会降低质量。
   */
  private orderedSubsequenceQuality(value: string, keyword: string): number {
    if (!value || keyword.length <= 1) return 0;
    let fromIndex = 0;
    let matched = 0;
    let firstIndex = -1;
    let previousIndex = -1;
    let gapCount = 0;
    let currentRun = 0;
    let longestRun = 0;
    for (let i = 0; i < keyword.length; i++) {
      const foundIndex = value.indexOf(keyword.charAt(i), fromIndex);
      if (foundIndex < 0) continue;
      if (firstIndex < 0) firstIndex = foundIndex;
      if (previousIndex >= 0) {
        if (foundIndex === previousIndex + 1) currentRun++;
        else {
          gapCount += Math.max(0, foundIndex - previousIndex - 1);
          currentRun = 1;
        }
      } else {
        currentRun = 1;
      }
      longestRun = Math.max(longestRun, currentRun);
      previousIndex = foundIndex;
      fromIndex = foundIndex + 1;
      matched++;
    }
    const coverage = matched / keyword.length;
    const minimumCoverage = keyword.length <= 3 ? 1 : 0.75;
    if (matched < 2 || coverage < minimumCoverage) return 0;
    const lengthPenalty = Math.abs(value.length - keyword.length) * 12;
    const startPenalty = Math.max(0, firstIndex) * 30;
    return Math.max(1, Math.floor(coverage * 6000 + longestRun * 180 - gapCount * 45 -
      lengthPenalty - startPenalty));
  }

  private metadataMatchQuality(book: SearchBook, keyword: string): number {
    const kindMatch = this.textMatch(this.normalizeSearchText(book.kind), keyword, false);
    const introMatch = this.textMatch(this.normalizeSearchText(book.intro), keyword, false);
    // 最新章节描述更新状态，不代表书籍本身相关度，故不参与排名。
    return kindMatch.tier * 20000 + kindMatch.quality * 2 + introMatch.tier * 5000 + introMatch.quality;
  }

  private normalizeCoreTitle(value: string): string {
    if (!value) return '';
    let core = value;
    const prefixes: string[] = ['已完结', '完结', '全本', '精品', '精校', '校对', '免费'];
    const suffixes: string[] = ['无删减版', '完整版', '精校版', '校对版', '番外篇', '有声版', '听书版',
      '全集', '全本', '完结', '番外'];
    for (const prefix of prefixes) {
      if (core.startsWith(prefix) && core.length >= prefix.length + 2) {
        core = core.substring(prefix.length);
        break;
      }
    }
    for (const suffix of suffixes) {
      if (core.endsWith(suffix) && core.length >= suffix.length + 2) {
        core = core.substring(0, core.length - suffix.length);
        break;
      }
    }
    return core.length >= 2 ? core : value;
  }

  private normalizeSearchText(value: string): string {
    const normalized = (value || '').trim().toLowerCase()
      .replace(/[\u200B-\u200D\uFEFF]/g, '')
      .replace(/\s+/g, '')
      .replace(/[《》【】\[\]（）()「」『』"“”'‘’.,，。:：;；!！?？、·_\-]/g, '');
    // 简繁同搜时折成简体再比，「鬥破蒼穹」与「斗破苍穹」视为同一书名。
    return this.chineseScript ? this.chineseScript.fold(normalized) : normalized;
  }

  private filterAndSortSearchResults(results: SearchBook[], keyword: string, options: SearchOptions): SearchBook[] {
    const sorted = this.sortSearchResults(this.filterSearchResults(results, keyword, options), keyword);
    return sorted;
  }

  private filterSearchResults(allResults: SearchBook[], keyword: string, options: SearchOptions): SearchBook[] {
    const results = options.mediaCategory || (options.mediaCategories && options.mediaCategories.length > 0) ?
      allResults.filter((book: SearchBook): boolean => this.matchesMediaCategory(book, options)) : allResults;
    const normalizedKeyword = this.normalizeSearchText(keyword);
    if (!normalizedKeyword) return results;
    if (!options.exactMatch) {
      return results.filter((book: SearchBook, index: number): boolean => {
        const rank = this.rankSearchBook(book, normalizedKeyword, index);
        return rank.titleTier > 0 || rank.authorTier > 0 || rank.metadataQuality > 0;
      });
    }
    return results.filter((book: SearchBook) => {
      if (this.normalizeSearchText(book.name) === normalizedKeyword) {
        return true;
      }
      return options.exactMatchAuthor === true &&
        this.normalizeSearchText(book.author) === normalizedKeyword;
    });
  }

  private matchesMediaCategory(book: SearchBook, options: SearchOptions): boolean {
    if (options.mediaCategories && options.mediaCategories.length > 0) {
      return options.mediaCategories.includes(BookTypeSupport.mediaCategoryOf(book));
    }
    return !options.mediaCategory || BookTypeSupport.mediaCategoryOf(book) === options.mediaCategory;
  }

  private matchesExactSearch(normalizedName: string, normalizedAuthor: string, normalizedKeyword: string,
    options: SearchOptions): boolean {
    if (normalizedName === normalizedKeyword) {
      return true;
    }
    return options.exactMatchAuthor === true && normalizedAuthor === normalizedKeyword;
  }

  private normalizeSelectedGroups(groups: string[]): string[] {
    const result: string[] = [];
    for (const group of groups) {
      const normalized = this.normalizeGroupName(group);
      if (normalized && !result.includes(normalized)) {
        result.push(normalized);
      }
    }
    return result;
  }

  private normalizeGroupName(group: string): string {
    const value = (group || '').trim();
    return value || '未分组';
  }

  private extractBookId(ir: AnalyzeRule, itemJson: string, bookUrl: string): string {
    const fromContext = ir.getContext().get('book_id') || ir.getContext().get('bookId') || ir.getContext().get('id');
    if (fromContext) return fromContext;
    const fromUrl = this.extractQueryValue(bookUrl, 'book_id') || this.extractQueryValue(bookUrl, 'bookId') ||
      this.extractQueryValue(bookUrl, 'bookid') || this.extractQueryValue(bookUrl, 'id');
    if (fromUrl) return fromUrl;
    try {
      const item = JSON.parse(itemJson || '{}') as Record<string, Object>;
      return String(item['book_id'] || item['bookId'] || item['id'] || '');
    } catch (_) {
      return '';
    }
  }

  private extractQueryValue(url: string, key: string): string {
    if (!url || !key) return '';
    const escaped = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const match = url.match(new RegExp(`[?&]${escaped}=([^&#]+)`, 'i'));
    return match && match[1] ? decodeURIComponent(match[1]) : '';
  }

  private shouldReplaceCover(url: string): boolean {
    const value = (url || '').trim().toLowerCase();
    return !value || value === 'thumb_url' || value === 'cover' || value === 'audio_thumb_uri' ||
      value.includes('{{') || value.includes('}}') || value.includes('$..') || value.includes('$.') ||
      value.includes('.heic') ||
      /\/(?:thumb_url|cover|audio_thumb_uri)$/.test(value);
  }

  private async evalAndBuild(js: JsRuntime, source: BookSource, keyword: string,
    maxResponseBytes: number, validationOnly: boolean,
    debugContext: BookSourceDebugContext | null = null,
    onPartialBody: ((text: string) => void) | null = null): Promise<string> {
    const searchUrl = source.searchUrl;
    const baseUrl = source.bookSourceUrl;
    if (!searchUrl) return `${baseUrl}/search?q={{key}}`;
    const isFullJsSearchUrl = this.isFullJsUrl(searchUrl);
    // A plain URL whose template uses only built-in deterministic expressions does not need the
    // source's unrelated jsLib. Keeping it on the lightweight path avoids both semantic pollution
    // from top-level library state and unnecessary ArkWeb compilation.
    if (!isFullJsSearchUrl && this.isLightweightUrlTemplate(searchUrl)) {
      let lightweightUrl = this.applySourceTemplate(searchUrl, source);
      lightweightUrl = this.applySimpleSourceUrlConstants(lightweightUrl, source.jsLib || '');
      lightweightUrl = js.evalTemplate(lightweightUrl).replace(/\{\{[^}]+\}\}/g, '');
      if (lightweightUrl) return lightweightUrl;
    }
    const searchRuntimeDecision = BookSourceRuntimeRouter.decide(SourceRuntimeStage.SEARCH,
      `${source.jsLib || ''}\n${searchUrl}`);
    const requiresStageRuntime = isFullJsSearchUrl ||
      (searchUrl.includes('{{') && searchRuntimeDecision.runtime === 'arkweb');
    const stageUrl = await this.tryBuildStageRuntimeSearchUrl(source, keyword, validationOnly, debugContext,
      onPartialBody);
    if (stageUrl) return stageUrl;
    const scriptedFormUrl = await this.tryBuildScriptedFormSearchUrl(source, keyword, maxResponseBytes);
    if (scriptedFormUrl) return scriptedFormUrl;
    // Complete or complex JavaScript URLs are never retried in the synchronous compatibility
    // interpreter. A failed ArkWeb execution should fail this source, not freeze the UI thread.
    if (requiresStageRuntime) return '';
    let url = searchUrl;
    url = this.stripLeadingJsUrl(url);
    if (url.startsWith('@js:')) {
      const assignMatch = url.match(/\burl\s*=\s*(["'])([\s\S]*?)\1\s*;/);
      if (assignMatch) {
        url = assignMatch[2];
      }
      const baseJoin = url.match(/baseUrl\s*\+\s*(".*?"|'.*?')/);
      if (baseJoin) {
        url = baseUrl + baseJoin[1].substring(1, baseJoin[1].length - 1);
        const optionMatch = searchUrl.match(/,\{[\s\S]*\}/);
        if (optionMatch && !url.includes(',{')) url += optionMatch[0];
      } else if (url.startsWith('@js:')) {
        const resultMatch = url.match(/result\s*=\s*["']([^"']+)["']/);
        const directUrlMatch = url.match(/["'](https?:\/\/[^"']+)["']/);
        const relativeOptionMatch = url.match(/["'](\/[^"']+,\{[\s\S]*?\})["']/);
        url = resultMatch ? resultMatch[1] : (relativeOptionMatch ? relativeOptionMatch[1] : (directUrlMatch ? directUrlMatch[1] : ''));
      }
    }
    url = this.applySourceTemplate(url, source);
    url = js.evalTemplate(url);
    // 清理残留模板
    url = url.replace(/\{\{[^}]+\}\}/g, '');
    return url;
  }

  private async tryBuildStageRuntimeSearchUrl(source: BookSource, keyword: string,
    validationOnly: boolean, debugContext: BookSourceDebugContext | null = null,
    onPartialBody: ((text: string) => void) | null = null): Promise<string> {
    const rawSearchUrl = source.searchUrl || '';
    const isFullJsUrl = this.isFullJsUrl(rawSearchUrl);
    const hostCode = `${source.jsLib || ''}\n${source.searchUrl || ''}`;
    const decision = BookSourceRuntimeRouter.decide(SourceRuntimeStage.SEARCH, hostCode);
    if (!isFullJsUrl && decision.runtime !== 'arkweb') return '';
    const runtime = BookSourceStageWebRuntime.get();
    if (!runtime.isAvailable()) {
      const available = await runtime.waitUntilAvailable(8000);
      if (!available) return '';
    }
    const request = new StageWebRuntimeRequest();
    request.applyStageBudget(SourceRuntimeStage.SEARCH);
    request.source = source;
    request.baseUrl = source.bookSourceUrl;
    request.ownerId = this.stageRuntimeOwnerId;
    request.debugContext = debugContext;
    request.onPartialResult = onPartialBody;
    if (validationOnly) {
      request.maxResponseBytes = MAX_VALIDATION_STAGE_RESPONSE_BYTES;
      request.maxTotalResponseBytes = MAX_VALIDATION_STAGE_TOTAL_RESPONSE_BYTES;
    }
    request.variables = {
      key: isFullJsUrl ? keyword : encodeURIComponent(keyword),
      searchKey: isFullJsUrl ? keyword : encodeURIComponent(keyword),
      keyword: isFullJsUrl ? keyword : encodeURIComponent(keyword),
      searchKeyRaw: keyword,
      page: String(this.currentPage),
      pageIndex: String(this.currentPage)
    };
    if (isFullJsUrl) {
      // A full-JS URL must run as code. Treating it as a template returns the literal "@js:..."
      // text, so AnalyzeUrl never sees request options such as an Authorization header.
      request.code = this.unwrapFullJsUrl(rawSearchUrl);
    } else {
      const template = JSON.stringify(rawSearchUrl);
      request.code = `const __searchTemplate=${template};result=__searchTemplate.replace(/\\{\\{([\\s\\S]*?)\\}\\}/g,` +
        `function(_,expr){try{return String(eval(expr));}catch(e){return '';}});result;`;
    }
    try {
      const result = await runtime.execute(request);
      let value = result.value || '';
      // Android Legado also applies {{...}} templates to a full-JS search URL's return value.
      // Sources in that style (for example STV) return "...&findinname={{key}}&p={{page-1}}" and
      // rely on this second pass; without it the literal braces reach the request. Reuse the same
      // eval-based substitution as plain templates, driven by the identical variable set.
      if (isFullJsUrl && value.includes('{{')) {
        const followUp = new StageWebRuntimeRequest();
        followUp.applyStageBudget(SourceRuntimeStage.SEARCH);
        followUp.source = request.source;
        followUp.baseUrl = request.baseUrl;
        followUp.ownerId = request.ownerId;
        followUp.debugContext = request.debugContext;
        followUp.variables = request.variables;
        const template = JSON.stringify(value);
        followUp.code = `const __searchTemplate=${template};` +
          `result=__searchTemplate.replace(/\\{\\{([\\s\\S]*?)\\}\\}/g,` +
          `function(_,expr){try{return String(eval(expr));}catch(e){return '';}});result;`;
        const replaced = await runtime.execute(followUp);
        if (replaced.value) value = replaced.value;
      }
      return value;
    } catch (error) {
      console.warn('[SC] stage runtime search URL failed:', source.bookSourceName, error);
      return '';
    }
  }

  private applySourceTemplate(url: string, source: BookSource): string {
    return (url || '')
      .replace(/\{\{\s*source\.bookSourceUrl\s*\}\}/g, source.bookSourceUrl || '')
      .replace(/\{\{\s*source\.bookSourceName\s*\}\}/g, source.bookSourceName || '')
      .replace(/\{\{\s*source\.bookSourceGroup\s*\}\}/g, source.bookSourceGroup || '');
  }

  /** Resolve URL constants such as `const api = 'https://example.com'` without executing jsLib. */
  private applySimpleSourceUrlConstants(url: string, jsLib: string): string {
    if (!url.includes('{{') || !jsLib) return url;
    const constants: Record<string, string> = {};
    const declaration = /(?:^|[\r\n])\s*(?:const|let|var)\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*=\s*(['"])(https?:\/\/[^'"\r\n]+)\2\s*;?/g;
    let match: RegExpExecArray | null;
    while ((match = declaration.exec(jsLib)) !== null) {
      const name = match[1] || '';
      const value = match[3] || '';
      if (name && value) constants[name] = value;
    }
    return url.replace(/\{\{\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\}\}/g,
      (placeholder: string, name: string): string => constants[name] || placeholder);
  }

  private isFullJsUrl(value: string): boolean {
    const raw = (value || '').trim();
    return /^@?js:/i.test(raw) || /^<js>[\s\S]*<\/js>$/i.test(raw);
  }

  private unwrapFullJsUrl(value: string): string {
    return (value || '').trim()
      .replace(/^@?js:\s*/i, '')
      .replace(/^<js>\s*|\s*<\/js>$/gi, '');
  }

  private isLightweightUrlTemplate(value: string): boolean {
    const raw = value || '';
    if (!raw.includes('{{')) return true;
    const allowedCalls = [
      'Date.now', 'Math.round', 'Math.floor', 'Math.ceil', 'String',
      'encodeURIComponent', 'encodeURI', 'java.urlEncode', 'java.encodeURI',
      'java.base64Encode', 'java.base64EncodeToString', 'java.base64Decode',
      'java.base64DecodeToString', 'java.hexEncodeToString', 'java.hexDecodeToString'
    ];
    const expression = /\{\{([\s\S]*?)\}\}/g;
    let match: RegExpExecArray | null;
    while ((match = expression.exec(raw)) !== null) {
      const code = match[1] || '';
      if (/=>|\b(?:let|const|var|return|if|try|new)\b/.test(code)) return false;
      const call = /\b([A-Za-z_$][A-Za-z0-9_$]*(?:\.[A-Za-z_$][A-Za-z0-9_$]*)*)\s*\(/g;
      let callMatch: RegExpExecArray | null;
      while ((callMatch = call.exec(code)) !== null) {
        if (!allowedCalls.includes(callMatch[1] || '')) return false;
      }
    }
    return true;
  }

  private seedSourceVariables(ctx: RuleContext, source: BookSource): void {
    ctx.put('source.bookSourceUrl', source.bookSourceUrl || '');
    ctx.put('bookSourceUrl', source.bookSourceUrl || '');
    ctx.put('source.bookSourceName', source.bookSourceName || '');
    ctx.put('bookSourceName', source.bookSourceName || '');
    ctx.put('source.bookSourceGroup', source.bookSourceGroup || '');
    ctx.put('bookSourceGroup', source.bookSourceGroup || '');
    ctx.put('source.bookSourceComment', source.bookSourceComment || '');
    ctx.put('bookSourceComment', source.bookSourceComment || '');
    ctx.put('source.jsLib', source.jsLib || '');
    ctx.put('jsLib', source.jsLib || '');
    if (!ctx.has('source.variable')) ctx.put('source.variable', source.variable || '');
  }

  private async tryBuildScriptedFormSearchUrl(source: BookSource, keyword: string,
    maxResponseBytes: number): Promise<string> {
    const script = source.searchUrl || '';
    if (!script.startsWith('@js:') || !script.includes('java.ajax') || !script.includes('input[name=act]')) {
      return '';
    }
    const baseUrl = BookUrlResolver.cleanBaseUrl(source.bookSourceUrl);
    const formBaseUrl = this.extractScriptBaseUrl(script, baseUrl);
    const appendPath = this.extractAppendedPath(script);
    if (!formBaseUrl || !appendPath) return '';

    const resp = await this.http.execute({
      url: formBaseUrl,
      method: 'GET',
      headers: this.parseSourceHeaders(source.header),
      maxResponseBytes: maxResponseBytes
    });
    if (!resp.success || !resp.body) return '';

    const act = this.extractInputValue(resp.body, 'act');
    if (!act) return '';
    const submit = /\/www/i.test(formBaseUrl) ? '搜索 ' : '快速搜书';
    const body = `act=${encodeURIComponent(act)}&q=${encodeURIComponent(keyword)}&submit=${encodeURIComponent(submit)}`;
    const targetUrl = BookUrlResolver.resolve(appendPath, formBaseUrl);
    const option = JSON.stringify({
      body: body,
      method: 'POST',
      charset: 'GBK',
      headers: { Referer: formBaseUrl }
    });
    return `${targetUrl},${option}`;
  }

  private extractScriptBaseUrl(script: string, fallbackUrl: string): string {
    if (script.includes('source.key') || script.includes('source.getKey()')) return fallbackUrl;
    const literalMatch = script.match(/\burl\s*=\s*["'](https?:\/\/[^"']+)["']/);
    if (literalMatch && literalMatch[1]) return literalMatch[1];
    if (script.includes('baseUrl')) return fallbackUrl;
    return fallbackUrl;
  }

  private extractAppendedPath(script: string): string {
    const appendMatch = script.match(/\burl\s*\+=\s*["']([^"']+)["']/);
    if (appendMatch && appendMatch[1]) return appendMatch[1];
    const pathMatch = script.match(/["'](\/[^"']*search[^"']*)["']/i) ||
      script.match(/["'](\/[^"']*ss[^"']*)["']/i);
    return pathMatch && pathMatch[1] ? pathMatch[1] : '';
  }

  private extractInputValue(html: string, name: string): string {
    const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const nameFirst = new RegExp(`<input\\b[^>]*\\bname=["']${escaped}["'][^>]*\\bvalue=["']([^"']*)["'][^>]*>`, 'i');
    const valueFirst = new RegExp(`<input\\b[^>]*\\bvalue=["']([^"']*)["'][^>]*\\bname=["']${escaped}["'][^>]*>`, 'i');
    const match = html.match(nameFirst) || html.match(valueFirst);
    return match && match[1] ? match[1] : '';
  }

  private parseSourceHeaders(header: string): Record<string, string> {
    if (!header) return {};
    try {
      return JSON.parse(header.replace(/'/g, '"')) as Record<string, string>;
    } catch (_) {
      const result: Record<string, string> = {};
      for (const line of header.split(/[\n\r]+/)) {
        const idx = line.indexOf(':');
        if (idx > 0) result[line.substring(0, idx).trim()] = line.substring(idx + 1).trim();
      }
      return result;
    }
  }

  private async fetchEncodedDataUrl(url: string, source: BookSource,
    maxResponseBytes: number): Promise<{ url: string, statusCode: number, headers: Record<string, string>, body: string, success: boolean, error?: string }> {
    const root = await EncodedSourceUrl.requestJsonForDataUrl(this.http, url, source, maxResponseBytes);
    if (!root) {
      return { url: url, statusCode: 0, headers: {}, body: '', success: false, error: 'encoded data url request failed' };
    }
    return { url: url, statusCode: 200, headers: {}, body: JSON.stringify(root), success: true };
  }

  private stripLeadingJsUrl(url: string): string {
    const end = url.lastIndexOf('</js>');
    if (end >= 0) {
      const tail = url.substring(end + 5).trim();
      if (tail) return tail;
      const head = url.substring(0, end);
      const pathWithOption = head.match(/(\/[^"'`;]+,\{[\s\S]*?\})/);
      if (pathWithOption) return pathWithOption[1];
      const path = head.match(/(\/[A-Za-z0-9_./?=&%{}-]+)/);
      if (path) return path[1];
    }
    return url.replace(/<js>[\s\S]*?<\/js>/gi, '').trim();
  }

}
