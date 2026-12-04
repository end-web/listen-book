import { AppLocale } from '../../utils/AppLocale';
import { BookInfo, SearchResult, TocItem } from '../../model/BookSource';
import {
  LocalRuleSource,
  LocalRuleSourceHealth,
  LocalRuleSourceStatus
} from '../../model/LocalRuleSource';
import { LocalRuleContentResult, LocalRuleExecutionLimits, LocalRuleReaderActionResult } from './LocalRuleRuntimeTypes';
import { LocalRuleExploreResult } from '../../model/LocalRulePanel';
import { LightSourceBridge } from './light/LightSourceBridge';
import { LightSourceRequest } from './light/LightSourceRequestPolicy';
import { DiagnosticLogService } from '../DiagnosticLogService';

export class LocalRuleDispatcher {
  static async readerAction(source: LocalRuleSource, address: string, variables: Record<string, string>,
    request?: LightSourceRequest, chapterUrl: string = ''): Promise<LocalRuleReaderActionResult> {
    LocalRuleDispatcher.requireSource(source);
    if (request?.isCancelled()) throw new Error(AppLocale.text($r('app.string.localized_local_rule_dispatcher_001')));
    return LightSourceBridge.readerAction(source, address, variables, request, chapterUrl);
  }

  static async cacheComicImages(source: LocalRuleSource, urls: string[], request?: LightSourceRequest): Promise<string[]> {
    LocalRuleDispatcher.requireSource(source);
    return LightSourceBridge.cacheComicImages(source, urls, request);
  }

  static async explore(source: LocalRuleSource, address: string, page: number = 1,
    variables: Record<string, string> = {},
    resultLimit: number = LocalRuleExecutionLimits.MAX_SEARCH_RESULTS,
    request?: LightSourceRequest): Promise<LocalRuleExploreResult> {
    LocalRuleDispatcher.requireSource(source);
    if (!source.enabledExplore) throw new Error(AppLocale.text($r('app.string.localized_local_rule_dispatcher_002')));
    return LightSourceBridge.explore(source, address, page, resultLimit, request);
  }

  static async search(source: LocalRuleSource, keyword: string,
    page: number = 1, request?: LightSourceRequest, searchSimplifiedTraditional: boolean = false): Promise<SearchResult[]> {
    if (request?.isCancelled() || !source.isSearchEnabled()) return [];
    try {
      return await LocalRuleDispatcher.searchStrict(source, keyword, page, {}, request, searchSimplifiedTraditional);
    } catch (error) {
      if (request?.isCancelled()) return [];
      DiagnosticLogService.failure('search.rule_failed', error,
        `source=${source.bookSourceName}; page=${page}; ${request?.diagnosticContext ?? ''}`);
      LocalRuleDispatcher.logFailure(source, 'search', error as Object);
      return [];
    }
  }

  /** 健康检查需要绕过启用开关，并保留网络或规则异常供上层判定。 */
  static async searchForHealthCheck(source: LocalRuleSource, keyword: string,
    page: number = 1, variables: Record<string, string> = {}, request?: LightSourceRequest,
    validationOnly: boolean = false): Promise<SearchResult[]> {
    LocalRuleDispatcher.requireSource(source);
    return LightSourceBridge.search(source, keyword, page, request, false, validationOnly);
  }

  static async testSearch(source: LocalRuleSource, keyword: string = '测试'): Promise<LocalRuleSourceHealth> {
    const health = new LocalRuleSourceHealth();
    health.sourceUrl = source.bookSourceUrl;
    health.checkedAt = Date.now();
    const startedAt = Date.now();
    if (!source.canExecute()) {
      health.status = LocalRuleSourceStatus.UNSUPPORTED;
      health.message = source.validationMessage || AppLocale.text($r('app.string.localized_app_backup_service_001'));
      return health;
    }
    try {
      const results = await LocalRuleDispatcher.searchStrict(source, keyword, 1);
      health.responseTimeMs = Date.now() - startedAt;
      if (results.length === 0) {
        health.status = LocalRuleSourceStatus.FAILED;
        health.message = AppLocale.text($r('app.string.localized_local_rule_dispatcher_003'));
      } else {
        health.status = LocalRuleSourceStatus.READY;
        health.message = AppLocale.text($r('app.string.localized_book_source_service_001'), String(results.length));
      }
    } catch (error) {
      health.responseTimeMs = Date.now() - startedAt;
      health.status = LocalRuleSourceStatus.FAILED;
      health.message = LocalRuleDispatcher.errorMessage(error as Object);
    }
    return health;
  }

  static async getBookInfo(source: LocalRuleSource, bookUrl: string,
    variables: Record<string, string> = {}, request?: LightSourceRequest): Promise<BookInfo | null> {
    if (request?.isCancelled()) return null;
    LocalRuleDispatcher.requireSource(source);
    return LightSourceBridge.detail(source, bookUrl, variables, request);
  }

  static async getBookToc(source: LocalRuleSource, tocUrl: string,
    variables: Record<string, string> = {},
    onBatch?: (items: TocItem[]) => void, request?: LightSourceRequest): Promise<TocItem[]> {
    if (request?.isCancelled()) return [];
    LocalRuleDispatcher.requireSource(source);
    const items = await LightSourceBridge.toc(source, tocUrl, variables, request);
    if (onBatch !== undefined) onBatch(items);
    return items;
  }

  static async resolveContent(source: LocalRuleSource, chapterUrl: string,
    variables: Record<string, string> = {}, request?: LightSourceRequest,
    deferReaderImages: boolean = false): Promise<LocalRuleContentResult> {
    LocalRuleDispatcher.requireSource(source);
    return LightSourceBridge.content(source, chapterUrl, variables, request, deferReaderImages);
  }

  static async getContent(source: LocalRuleSource, chapterUrl: string,
    variables: Record<string, string> = {}): Promise<string> {
    const result = await LocalRuleDispatcher.resolveContent(source, chapterUrl, variables);
    return result.content;
  }

  static async getAudioUrl(source: LocalRuleSource, chapterUrl: string,
    variables: Record<string, string> = {}): Promise<string> {
    const result = await LocalRuleDispatcher.resolveContent(source, chapterUrl, variables);
    return result.audioUrl;
  }

  private static async searchStrict(source: LocalRuleSource, keyword: string,
    page: number, variables: Record<string, string> = {}, request?: LightSourceRequest,
    searchSimplifiedTraditional: boolean = false): Promise<SearchResult[]> {
    LocalRuleDispatcher.requireSource(source);
    return LightSourceBridge.search(source, keyword, page, request, searchSimplifiedTraditional);
  }

  private static requireSource(source: LocalRuleSource): void {
    if (!source.canExecute()) throw new Error(AppLocale.text($r('app.string.localized_local_rule_dispatcher_004')));
  }

  private static logFailure(source: LocalRuleSource, stage: string, error: Object): void {
    console.warn(`[LocalRuleDispatcher] ${stage} ${source.bookSourceName} failed: ` +
      LocalRuleDispatcher.errorMessage(error));
  }

  private static errorMessage(error: Object): string {
    if (error instanceof Error) return error.message || AppLocale.text($r('app.string.localized_local_rule_dispatcher_005'));
    return String(error || AppLocale.text($r('app.string.localized_local_rule_dispatcher_005')));
  }
}
