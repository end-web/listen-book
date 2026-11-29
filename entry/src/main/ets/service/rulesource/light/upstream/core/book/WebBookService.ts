import { SourceEngineHost } from '../host/SourceEngineHost';
import { Book, BookChapter, BookSource, ContentRule } from '../../model/data/Book';
import { HttpClient, HttpResponse } from '../http/HttpClient';
import { AnalyzeUrl } from '../rule/AnalyzeUrl';
import { AnalyzeRule } from '../rule/AnalyzeRule';
import { RuleContext } from '../rule/RuleContext';
import { VerificationSupport } from '../http/VerificationSupport';
import { EncodedSourceUrl } from './EncodedSourceUrl';
import { BookUrlResolver } from './BookUrlResolver';
import { BookFieldSanitizer } from '../../utils/BookFieldSanitizer';
import { AjaxRuleCompat } from '../rule/AjaxRuleCompat';
import { JavaRegexCompat } from '../rule/JavaRegexCompat';
import { JsRuntime } from '../rule/JsRuntime';
import { ScriptEngine, ScriptEngineContext } from '../rule/ScriptEngine';
import { BookSourceRuntimeRouter, SourceRuntimeStage } from './BookSourceRuntimeRouter';
import { BookSourceStageWebRuntime, StageWebRuntimeRequest } from './BookSourceStageWebRuntime';
import { ReaderActionMarker, ReaderActionHot } from './ReaderActionMarker';
import { CookieStore } from '../http/CookieStore';
import { RuleExecutionService } from '../rule/RuleExecutionService';
import { RuleBatchExecutionRequest, RuleFieldRequest } from '../rule/RuleExecutionModels';
import { CooperativeScheduler } from '../concurrency/CooperativeScheduler';
import { RuleExecutionTarget, RuleValue } from '../rule/RuleValue';
import { BookSourceDebugContext } from './BookSourceDebugModels';
import { LogText } from '../../utils/LogText';
import { NativeSourceService } from '../nativesource/NativeSourceService';
import { NetworkErrorText } from '../http/NetworkErrorText';
import { util } from '@kit.ArkTS';
import { BookSourceDataUrlSupport } from './BookSourceDataUrlSupport';
import { ReaderImageMarker } from './ReaderImageMarker';
import { ReaderImageDimensions } from './ReaderImageDimensions';
import { ComicImagePipeline, ComicImageTiming } from './ComicImagePipeline';
import { ReaderImageRequest, ReaderImageScheduler } from './ReaderImageScheduler';
import { ReaderImageResults } from './ReaderImageResults';
import { BookSourceInteractionPostProcessor } from './BookSourceInteractionPostProcessor';
import { BookSourceAudioWebRuntime } from './BookSourceAudioWebRuntime';
import { AudioRuleSupport } from './AudioRuleSupport';
import { AudioUrlResolver } from './AudioUrlResolver';
import { BookSourceMetadataSupport } from './BookSourceMetadataSupport';
import { VideoPlaybackSource, VideoPlaybackSupport, VideoPlaylistMode } from './VideoPlaybackSupport';

class ContentPageData {
  content: string = '';
  nextUrl: string = '';
}

/** 书源自带的本章说图卡拆出的条数与那一条评论。 */
class ReaderDataImageChapter {
  count: string = '';
  /** 卡面上依次列出的评论；常见的只有一条，也有书源把几条都画在同一张卡上。 */
  items: ReaderActionHot[] = [];

  /** 第一条评论的文字，卡面没有评论时为空。 */
  get text(): string {
    return this.items.length ? this.items[0].text : '';
  }

  hots(): ReaderActionHot[] {
    return this.items.filter((item: ReaderActionHot): boolean => !!item.text);
  }
}

export class WebBookService {
  static readonly GENERIC_TOC_FALLBACK_KEY: string = '__genericTocFallback';
  private http: HttpClient;
  private activeRuleOwners: Set<string> = new Set();

  private preparationCancelled: (() => boolean) | null;
  private requireCompleteCatalog: boolean;
  /**
   * 书架检查更新用：目录分页有一页取不到（请求失败或要网页验证）就整体失败，不返回半截目录。
   * 半截目录会被当成新目录写进库，最新章节反而退回到中间某章。比换源的完整模式宽松：字段规则
   * 报错、分页地址循环照旧容忍，免得个别规则小毛病让这本书每次检查都失败。
   */
  private requireAllCatalogPages: boolean;
  /**
   * 原生书源的详情、目录、正文脚本这次能不能弹出网页（browser.verify / browser.open）。默认可以；书架检查更新、
   * 缓存下载、预加载、搜索结果补封面等后台调用设为不行，书源要验证时改走「去验证」，不打断用户。
   */
  private sourceInteraction: () => boolean = (): boolean => true;

  constructor(preparationCancelled: (() => boolean) | null = null, requireCompleteCatalog: boolean = false,
    requireAllCatalogPages: boolean = false) {
    this.http = new HttpClient(10000);
    this.preparationCancelled = preparationCancelled;
    this.requireCompleteCatalog = requireCompleteCatalog;
    this.requireAllCatalogPages = requireAllCatalogPages;
  }

  /** 目录分页没取全：换源模式与书架检查模式各自抛出对应说明，其余调用方照旧保留已取到的部分。 */
  private rejectIncompleteCatalog(switchMessage: string, refreshMessage: string): void {
    if (this.requireCompleteCatalog) throw new Error(switchMessage);
    if (this.requireAllCatalogPages) throw new Error(refreshMessage);
  }

  /** 网页书源目录每读完一页回报（已读页数、已得章数）；换源用来显示进度。原生书源不回报。 */
  private catalogProgress: ((pages: number, chapters: number) => void) | null = null;

  setCatalogProgress(listener: ((pages: number, chapters: number) => void) | null): void {
    this.catalogProgress = listener;
  }

  private reportCatalogProgress(pages: number, chapters: number): void {
    if (!this.catalogProgress) return;
    try {
      this.catalogProgress(pages, chapters);
    } catch (error) {
      console.warn('[WS] catalog progress listener failed:', (error as Error).message);
    }
  }

  /** 见 sourceInteraction。返回自身便于链式创建。 */
  setSourceInteraction(allowed: () => boolean): WebBookService {
    this.sourceInteraction = allowed;
    return this;
  }

  private checkPreparation(): void {
    if (this.preparationCancelled && this.preparationCancelled()) throw new Error('已取消换源');
  }

  private isPreparationCancelled(): boolean {
    return this.preparationCancelled ? this.preparationCancelled() : false;
  }

  cancelPendingRequests(): void {
    this.http.cancelAll();
    for (const ownerId of this.activeRuleOwners) {
      RuleExecutionService.get().cancelOwner(ownerId);
    }
  }

  async getVideoContent(source: BookSource, book: Book, chapter: BookChapter,
    cancelled: () => boolean): Promise<VideoPlaybackSource> {
    const video = new VideoPlaybackSource();
    try {
      if (NativeSourceService.isNative(source)) {
        const result = await NativeSourceService.getVideoContent(source, this.http, book, chapter, cancelled,
          this.sourceInteraction);
        if (cancelled()) return video;
        video.url = VideoPlaybackSupport.httpUrl(result.text);
        video.pageUrl = VideoPlaybackSupport.httpUrl(result.videoPage || '');
        video.headers = result.mediaHeaders;
        video.error = result.mediaError || '';
        if (result.playlist) {
          const mode = new VideoPlaylistMode();
          mode.lowLatency = result.playlist.lowLatency;
          video.playlist = mode;
        }
      } else {
        // 兼容书源沿用“地址,{"headers":{…}}”的写法，整串交给播放器会被当成一个打不开的地址。
        const options = AudioRuleSupport.splitRequestOptions(await this.getContent(source, book, chapter, cancelled));
        video.url = VideoPlaybackSupport.httpUrl(options.url);
        if (video.url) video.headers = AudioUrlResolver.videoHeaders(video.url, source, options.headers);
      }
      if (!video.url && !video.error) video.error = '没有取到有效的视频地址';
    } catch (error) {
      if (!cancelled()) video.error = (error as Error).message || '视频地址解析失败';
    }
    return video;
  }

  private contentRequestCanceled(shouldCancel: (() => boolean) | null): boolean {
    return shouldCancel ? shouldCancel() : false;
  }

  async getBookInfo(source: BookSource, book: Book,
    debugContext: BookSourceDebugContext | null = null): Promise<Book> {
    this.checkPreparation();
    if (NativeSourceService.isNative(source)) {
      // 原生书源不经过脚本引擎，也不套用兼容书源的各类兜底修补。
      try {
        return await NativeSourceService.getBookInfo(source, this.http, book, debugContext,
          (): boolean => this.isPreparationCancelled(), this.sourceInteraction);
      } catch (e) {
        console.warn('[WS] native book info failed:', source.bookSourceName, (e as Error).message);
        SourceEngineHost.setError(source, (e as Error).message || '详情解析失败');
        return book;
      }
    }
    // Imported rules may build the virtual detail URL while the field batch is still executing.
    // Preserve its request data and bridge the SearchBook identity that is already known.
    book.bookUrl = EncodedSourceUrl.repairBookName(book.bookUrl, book.name, 'details');
    BookSourceMetadataSupport.applyBook(source, book, [book.bookUrl]);
    console.log('[WS] getBookInfo');
    const au = new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled());
    const resp = EncodedSourceUrl.canHandle(book.bookUrl) ?
      await this.fetchEncodedDataUrl(book.bookUrl, source) : await au.fetch(book.bookUrl, undefined, debugContext);
    this.checkPreparation();
    console.log('[WS] getBookInfo resp:', resp.success, 'len:', resp.body.length);
    if (this.requestVerificationIfNeeded(source, book.bookUrl, resp.body, resp.statusCode, source.bookInfoRule.init,
      resp.error || '')) {
      return book;
    }
    if (!resp.success || !resp.body) {
      SourceEngineHost.setError(source, resp.error || '详情请求失败或空响应');
      return book;
    }
    const baseUrl = BookUrlResolver.effectiveBase(resp, book.bookUrl, source.bookSourceUrl);

    const ctx = new RuleContext();
    ctx.loadFromJson(book.variable);
    this.seedBookVariables(ctx, book.bookUrl);

    // init 规则
    let content = resp.body;
    const infoRule = source.bookInfoRule;
    if (infoRule.init) {
      // Data URLs are virtual rule payloads. Their scripts often branch on baseUrl before
      // requesting the real detail endpoint, so preserve that virtual URL for the script.
      const stageBaseUrl = EncodedSourceUrl.decode(book.bookUrl) ? book.bookUrl : baseUrl;
      let initResult = await this.runStageRule(source, book, infoRule.init, content, stageBaseUrl,
        SourceRuntimeStage.BOOK_INFO, null, {}, debugContext);
      if (!initResult && !this.stageRuleCode(infoRule.init)) {
        const ir = new AnalyzeRule(content, baseUrl, ctx)
          .setNoticeScope(SourceRuntimeStage.BOOK_INFO, source.bookSourceName);
        this.seedSourceVariables(ctx, source);
        initResult = ir.getString(infoRule.init);
      }
      if (initResult) content = initResult;
    }

    this.seedSourceVariables(ctx, source);
    const fieldRequest = new RuleBatchExecutionRequest();
    fieldRequest.source = source;
    fieldRequest.book = book;
    fieldRequest.stage = SourceRuntimeStage.BOOK_INFO;
    fieldRequest.ownerId = `book_info_${Date.now()}_${book.bookUrl}`;
    fieldRequest.typedContents = [RuleValue.fromExternal(content)];
    fieldRequest.contents = [content];
    fieldRequest.baseUrl = baseUrl;
    fieldRequest.contextValues = ctx.toPersistentRecord();
    fieldRequest.fields = [
      new RuleFieldRequest('name', infoRule.name || ''),
      new RuleFieldRequest('author', infoRule.author || ''),
      new RuleFieldRequest('coverUrl', infoRule.coverUrl || ''),
      new RuleFieldRequest('intro', infoRule.intro || ''),
      new RuleFieldRequest('kind', infoRule.kind || ''),
      new RuleFieldRequest('status', infoRule.status || ''),
      new RuleFieldRequest('lastChapter', infoRule.lastChapter || ''),
      new RuleFieldRequest('wordCount', infoRule.wordCount || ''),
      new RuleFieldRequest('updateTime', infoRule.updateTime || ''),
      new RuleFieldRequest('tocUrl', infoRule.tocUrl || '', true)
    ];
    fieldRequest.timeoutMs = 20000;
    fieldRequest.debugContext = debugContext;
    let fieldValues: Record<string, string> = {};
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(fieldRequest.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(fieldRequest);
      this.checkPreparation();
      if (batch.errors.length > 0) {
        console.warn('[WS] book info field errors:', source.bookSourceName, batch.errors.join('; '));
      }
      if (batch.values.length > 0) fieldValues = batch.values[0];
      if (batch.contextValues.length > 0) ctx.loadFromJson(batch.contextValues[0]);
    } finally {
      this.activeRuleOwners.delete(fieldRequest.ownerId);
      RuleExecutionService.get().clearOwner(fieldRequest.ownerId);
    }
    book.name = BookFieldSanitizer.prefer(fieldValues['name'] || '', book.name);
    book.author = BookFieldSanitizer.prefer(fieldValues['author'] || '', book.author);
    const infoCoverUrl = BookSourceDataUrlSupport.normalizeCoverUrl(source,
      fieldValues['coverUrl'] || '', baseUrl);
    book.coverUrl = book.coverUrl || infoCoverUrl;
    book.intro = BookFieldSanitizer.prefer(fieldValues['intro'] || '', book.intro);
    if (!book.intro) {
      book.intro = BookFieldSanitizer.clean(this.detailFallbackText(content,
        ['desc', 'intro', 'description', 'abstract', 'summary', 'book_desc', 'book_intro',
          'book_abstract', 'book_description', 'content_desc', 'brief']));
    }
    book.kind = BookFieldSanitizer.prefer(fieldValues['kind'] || '', book.kind);
    book.status = BookFieldSanitizer.prefer(fieldValues['status'] || '', book.status);
    book.latestChapterTitle = BookFieldSanitizer.prefer(fieldValues['lastChapter'] || '', book.latestChapterTitle);
    book.wordCount = BookFieldSanitizer.prefer(fieldValues['wordCount'] || '', book.wordCount);
    book.updateTime = BookFieldSanitizer.prefer(fieldValues['updateTime'] || '', book.updateTime);

    // A few source-defined detail scripts build the catalog data URL in the same field batch
    // that updates book metadata. Their script runtime mutates the shared Book object, while the
    // per-field result object remains the original detail JSON. If that yields an incomplete
    // virtual catalog identity, merge only the missing scalar metadata from the source-defined
    // detail payload. Endpoints and request behavior remain entirely owned by the imported rule.
    const bridgedTocUrl = this.bridgeVirtualCatalogMetadata(fieldValues['tocUrl'] || '', book.bookUrl,
      ['book_id', 'item_id', 'source', 'sources', 'tab', 'url', 'toc_url', 'book_name', 'author',
        'abstract', 'thumb_url']);
    const tocUrl = EncodedSourceUrl.repairCatalogBookName(bridgedTocUrl, book.name);
    if (tocUrl) book.tocUrl = this.repairUrlWithBookId(tocUrl, book.bookUrl);

    // 保存变量
    book.variable = ctx.toPersistentJson();

    // 如果 tocUrl 为空，尝试从 bookUrl 构造
    if (!book.tocUrl) {
      book.tocUrl = this.fallbackTocUrl(book.bookUrl, infoRule.tocUrl, baseUrl);
    }

    // Detail rules commonly add the definitive tab only to their catalog URL. Apply it after the
    // rule has finished so the details page and the following reader route agree on media type.
    BookSourceMetadataSupport.applyBook(source, book, [book.bookUrl, book.tocUrl]);

    return book;
  }

  private detailFallbackText(content: string, keys: string[]): string {
    const value = (content || '').trim();
    if (!value || (!value.startsWith('{') && !value.startsWith('['))) return '';
    try {
      const parsed = JSON.parse(value) as Object;
      const record = Array.isArray(parsed) ?
        (parsed.length > 0 && parsed[0] && typeof parsed[0] === 'object' ?
          parsed[0] as Record<string, Object> : null) :
        (parsed && typeof parsed === 'object' ? parsed as Record<string, Object> : null);
      if (!record) return '';
      const wanted = keys.map((key: string): string => key.toLowerCase());
      const find = (node: Object, depth: number): string => {
        if (!node || depth > 5) return '';
        if (Array.isArray(node)) {
          for (const item of node as Object[]) {
            const found = item && typeof item === 'object' ? find(item, depth + 1) : '';
            if (found) return found;
          }
          return '';
        }
        const current = node as Record<string, Object>;
        // API-backed sources commonly nest metadata under data/book/result. Search the requested
        // keys at every object level instead of assuming the first JSON object is the detail record.
        for (const key of Object.keys(current)) {
          if (!wanted.includes(key.toLowerCase())) continue;
          const field = current[key];
          if (field !== undefined && field !== null && typeof field !== 'object') {
            const text = String(field).trim();
            if (text) return text;
          }
        }
        for (const key of Object.keys(current)) {
          const field = current[key];
          if (field && typeof field === 'object') {
            const found = find(field, depth + 1);
            if (found) return found;
          }
        }
        return '';
      };
      return find(record, 0);
    } catch (_) {
    }
    return '';
  }

  private fallbackTocUrl(bookUrl: string, tocRule: string, baseUrl: string): string {
    // 从 bookUrl 提取 novelId
    let novelId = this.extractQueryParam(bookUrl, 'book_id') || this.extractQueryParam(bookUrl, 'bookid') ||
      this.extractQueryParam(bookUrl, 'bookId') || this.extractQueryParam(bookUrl, 'id');
    const segs = bookUrl.replace(/\?.*$/, '').split('/').filter(s => s.length > 0);
    if (!novelId) {
      for (let i = segs.length - 1; i >= 0; i--) {
        if (segs[i].match(/^[a-zA-Z0-9_-]{3,40}$/)) { novelId = segs[i]; break; }
      }
    }
    if (!novelId || !tocRule) return bookUrl;
    const url = tocRule
      .replace(/\{\{\s*\$\.\.?\w+\s*\}\}/g, novelId)
      .replace(/\{\{\s*\w+\s*\}\}/g, novelId);
    if (url.startsWith('http')) return url;
    return BookUrlResolver.resolve(url, baseUrl);
  }

  private resolveTocUrl(source: BookSource, book: Book): string {
    return book.tocUrl || book.bookUrl;
  }

  private repairUrlWithBookId(url: string, bookUrl: string): string {
    if (!url || !bookUrl) return url;
    if (!url.includes('/book/chapters') && !url.includes('/book//')) return url;
    const bookId = this.extractBookId(bookUrl);
    if (!bookId) return url;

    return url
      .replace(/\/{2,}/g, '/')
      .replace(/^http:\//, 'http://')
      .replace(/^https:\//, 'https://')
      .replace(/\/book\/chapters/g, `/book/${bookId}/chapters`)
      .replace(/\/book\/\//g, `/book/${bookId}/`);
  }

  private extractBookId(bookUrl: string): string {
    const clean = bookUrl.replace(/\?.*$/, '');
    const match = clean.match(/\/book\/([^/]+)$/);
    if (match) return match[1];

    const segs = clean.split('/').filter(s => s.length > 0);
    for (let i = segs.length - 1; i >= 0; i--) {
      if (/^[a-zA-Z0-9_-]{3,40}$/.test(segs[i])) return segs[i];
    }
    return '';
  }

  // Catalog pages listed all at once by nextTocUrl are fetched this many at a time.
  private static readonly TOC_PAGE_FETCH_BATCH: number = 4;

  async getChapterList(source: BookSource, book: Book, maxChapters: number = 0,
    allowGenericFallback: boolean = true,
    debugContext: BookSourceDebugContext | null = null): Promise<BookChapter[]> {
    this.checkPreparation();
    SourceEngineHost.setError(source, '');
    if (NativeSourceService.isNative(source)) {
      try {
        const nativeChapters = await NativeSourceService.getChapterList(source, this.http, book,
          maxChapters > 0 ? Math.max(1, Math.round(maxChapters)) : 0, debugContext, (): boolean => this.isPreparationCancelled(),
          this.requireCompleteCatalog, this.sourceInteraction);
        if (nativeChapters.length === 0) {
          SourceEngineHost.setError(source, '目录规则没有匹配到章节');
        }
        return nativeChapters;
      } catch (e) {
        console.warn('[WS] native chapter list failed:', source.bookSourceName, (e as Error).message);
        SourceEngineHost.setError(source, (e as Error).message || '目录解析失败');
        return [];
      }
    }
    BookSourceMetadataSupport.applyBook(source, book, [book.bookUrl, book.tocUrl]);
    const chapterLimit = maxChapters > 0 ? Math.max(1, Math.round(maxChapters)) : 0;
    console.log('[WS] getChapterList');
    const tocUrl = this.resolveTocUrl(source, book);
    const au = new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled());
    let resp = EncodedSourceUrl.canHandle(tocUrl) ?
      await this.fetchEncodedDataUrl(tocUrl, source) : await au.fetch(tocUrl, undefined, debugContext);
    if (!resp.success || !resp.body) {
      // A silent empty return left the chapter list showing a generic placeholder with no hint
      // of whether the network, the tocUrl composition or the API failed.
      SourceEngineHost.setError(source, `目录请求失败：${!resp.success ?
        (resp.statusCode > 0 ? `HTTP ${resp.statusCode}` : (resp.error || '网络异常')) : '接口返回空响应'}`);
      return [];
    }
    const tocApiFailure = this.apiFailureMessage(resp.body);
    if (tocApiFailure) {
      // Servers commonly answer a malformed tocUrl (e.g. a missing bookid) with a JSON error.
      // Record it so the chapter list page can show the real cause instead of 暂无目录.
      SourceEngineHost.setError(source, `目录接口返回失败：${tocApiFailure}`);
      return [];
    }
    const ctx = new RuleContext();
    ctx.loadFromJson(book.variable);
    this.seedBookVariables(ctx, book.bookUrl);
    this.seedSourceVariables(ctx, source);
    const tocRule = source.tocRule;
    const chapters: BookChapter[] = [];
    const seenChapterUrls = new Set<string>();
    const seenPageUrls = new Set<string>();
    let currentUrl = resp.url || tocUrl;
    let currentResp = resp;
    let firstBody = resp.body;
    let firstBaseUrl = BookUrlResolver.effectiveBase(resp, tocUrl, book.bookUrl || source.bookSourceUrl);
    // Pagination is already protected by seenPageUrls and the optional chapterLimit. The old
    // 100-page ceiling truncated long novels at roughly 2,000 chapters (20 chapters/page).
    // Keep a generous abuse guard while allowing common 4,000–10,000 chapter catalogs.
    const hasStageRule = !!this.stageRuleCode(tocRule.chapterList || '');
    const appendChapters = (pageChapters: BookChapter[]): void => {
      for (const chapter of pageChapters) {
        if (chapterLimit > 0 && chapters.length >= chapterLimit) return;
        const chapterKey = this.urlWithoutFragment(chapter.url);
        // Chapters without an address (volume headings, script-built entries) are never duplicates of each other.
        if (chapterKey) {
          if (seenChapterUrls.has(chapterKey)) continue;
          seenChapterUrls.add(chapterKey);
        }
        chapter.index = chapters.length;
        chapters.push(chapter);
      }
    };
    // Chapters of one catalog page. The chapterList rule runs on every page, scripts included, as Legado's
    // BookChapterList does; null means the source asked for browser verification and paging must stop.
    const parsePage = async (pageResp: HttpResponse, pageUrl: string, first: boolean): Promise<BookChapter[] | null> => {
      if (this.requestVerificationIfNeeded(source, pageUrl, pageResp.body, pageResp.statusCode, tocRule.chapterList,
        pageResp.error || '')) {
        return null;
      }
      const baseUrl = BookUrlResolver.effectiveBase(pageResp, pageUrl, book.bookUrl || source.bookSourceUrl);
      if (first) {
        firstBody = pageResp.body;
        firstBaseUrl = baseUrl;
      }
      const remainingLimit = chapterLimit > 0 ? Math.max(0, chapterLimit - chapters.length) : 0;
      if (first || hasStageRule) {
        const runtimeInput = this.stageDataUrlInput(tocRule.chapterList, pageUrl, pageResp.body);
        const stageBaseUrl = EncodedSourceUrl.decode(pageUrl) ? pageUrl : baseUrl;
        const runtimeList = await this.runStageRule(source, book, tocRule.chapterList,
          runtimeInput, stageBaseUrl, SourceRuntimeStage.TOC, null,
          EncodedSourceUrl.scalarVariables(pageUrl), debugContext);
        if (runtimeList) {
          const runtimeChapters = await this.parseStageChapterList(source, book, runtimeList, baseUrl,
            first ? chapterLimit : remainingLimit, debugContext);
          if (runtimeChapters.length > 0) return runtimeChapters;
          if (first) {
            SourceEngineHost.setError(source,
              `目录脚本已返回内容，但没有转换出章节（返回 ${runtimeList.length} 字符）`);
          }
        } else if (first && hasStageRule) {
          const lastError = SourceEngineHost.getError(source) || '';
          if (!lastError) SourceEngineHost.setError(source, '目录脚本返回空结果');
        }
      }
      return await this.parseChapterPage(source, book, pageResp.body, baseUrl, ctx,
        chapters.length, remainingLimit, debugContext);
    };
    const fetchPage = async (pageUrl: string): Promise<HttpResponse> => EncodedSourceUrl.canHandle(pageUrl) ?
      await this.fetchEncodedDataUrl(pageUrl, source) : await au.fetch(pageUrl, undefined, debugContext);

    for (let page = 0; page < 1000; page++) {
      this.checkPreparation();
      if (!currentResp.success || !currentResp.body) {
        this.rejectIncompleteCatalog('目录分页加载失败，已保留原书源', `目录第 ${page + 1} 页加载失败`);
        break;
      }
      const pageKey = this.urlWithoutFragment(currentResp.url || currentUrl);
      if (seenPageUrls.has(pageKey)) {
        if (this.requireCompleteCatalog) throw new Error('目录分页循环，已保留原书源');
        break;
      }
      seenPageUrls.add(pageKey);
      if (chapterLimit > 0 && chapters.length >= chapterLimit) break;
      const pageChapters = await parsePage(currentResp, currentUrl, page === 0);
      this.checkPreparation();
      if (pageChapters === null) {
        this.rejectIncompleteCatalog('目录需要网页验证，已保留原书源', '目录需要网页验证');
        break;
      }
      if (page === 0 && !tocRule.nextTocUrl && hasStageRule && pageChapters.length > 0) {
        // A script-built single-page catalog is returned exactly as the script produced it.
        const lastError = SourceEngineHost.getError(source) || '';
        if (!lastError) return pageChapters;
      }
      appendChapters(pageChapters);
      this.reportCatalogProgress(seenPageUrls.size, chapters.length);
      // A later page produced chapters: a diagnostic left by an empty earlier attempt is no longer the outcome.
      if (page > 0 && pageChapters.length > 0) SourceEngineHost.setError(source, '');
      if (chapterLimit > 0 && chapters.length >= chapterLimit) break;
      if (!tocRule.nextTocUrl) break;

      const baseUrl = BookUrlResolver.effectiveBase(currentResp, currentUrl, book.bookUrl || source.bookSourceUrl);
      const pendingUrls: string[] = [];
      for (const nextUrl of await this.evaluateNextTocUrls(source, book, currentResp.body, baseUrl, ctx,
        debugContext)) {
        const nextKey = this.urlWithoutFragment(nextUrl);
        if (!nextKey || seenPageUrls.has(nextKey) || pendingUrls.indexOf(nextUrl) >= 0) continue;
        pendingUrls.push(nextUrl);
      }
      this.checkPreparation();
      if (pendingUrls.length === 0) break;
      if (this.requireCompleteCatalog && (page === 999 || pendingUrls.length > 1000 - seenPageUrls.size)) {
        throw new Error('目录分页超过限制，已保留原书源');
      }
      if (pendingUrls.length === 1) {
        currentUrl = pendingUrls[0];
        currentResp = await fetchPage(currentUrl);
        continue;
      }
      // Legado semantics: nextTocUrl yielding several addresses lists every remaining page at once. Fetch them
      // a few at a time and parse in the listed order; their own nextTocUrl is not followed.
      const remainingPages = pendingUrls.slice(0, Math.max(0, 1000 - seenPageUrls.size));
      let stopped = false;
      for (let offset = 0; offset < remainingPages.length && !stopped; offset += WebBookService.TOC_PAGE_FETCH_BATCH) {
        this.checkPreparation();
        const batchUrls = remainingPages.slice(offset, offset + WebBookService.TOC_PAGE_FETCH_BATCH);
        const batchResponses = await Promise.all(batchUrls.map((url: string): Promise<HttpResponse | null> =>
          fetchPage(url).catch((error: Error): null => {
            console.warn('[WS] toc page fetch failed:', source.bookSourceName, error.message);
            return null;
          })));
        for (let index = 0; index < batchUrls.length; index++) {
          const listedResp = batchResponses[index];
          seenPageUrls.add(this.urlWithoutFragment(batchUrls[index]));
          this.checkPreparation();
          if (!listedResp || !listedResp.success || !listedResp.body) {
            this.rejectIncompleteCatalog('目录分页加载失败，已保留原书源',
              `目录第 ${seenPageUrls.size} 页加载失败`);
            continue;
          }
          const listedChapters = await parsePage(listedResp, batchUrls[index], false);
          this.checkPreparation();
          if (listedChapters === null) {
            this.rejectIncompleteCatalog('目录需要网页验证，已保留原书源', '目录需要网页验证');
            stopped = true;
            break;
          }
          appendChapters(listedChapters);
          this.reportCatalogProgress(seenPageUrls.size, chapters.length);
          if (listedChapters.length > 0) SourceEngineHost.setError(source, '');
          if (chapterLimit > 0 && chapters.length >= chapterLimit) {
            stopped = true;
            break;
          }
        }
      }
      break;
    }

    book.variable = ctx.toPersistentJson();
    if (chapters.length > 0) return chapters;

    if (!allowGenericFallback) return chapters;

    const fallbackChapters = this.tryBuildGenericChapterList(book, firstBody, firstBaseUrl);
    if (fallbackChapters.length > 0) {
      SourceEngineHost.setError(source, '正式目录规则未匹配，当前使用临时通用目录');
      return chapterLimit > 0 ? fallbackChapters.slice(0, chapterLimit) : fallbackChapters;
    }
    return chapters;
  }

  /**
   * Extract a server-declared failure from a JSON body. Only called before rule parsing; a body
   * carrying meaningful data keys is treated as success regardless of its message fields.
   */
  private apiFailureMessage(body: string): string {
    const value = (body || '').trim();
    if (!value.startsWith('{') || value.length > 4096) return '';
    try {
      const record = JSON.parse(value) as Record<string, Object>;
      if (!record || typeof record !== 'object' || Array.isArray(record)) return '';
      const message = String(record['msg'] || record['message'] || record['error'] || '').trim();
      if (!message || !/失败|错误|异常|参数|未登录|请登录|无权限|拒绝|invalid|error|fail|missing|cannot/i.test(message)) {
        return '';
      }
      for (const key of ['data', 'list', 'records', 'items', 'books', 'result', 'item_data_list']) {
        const field = record[key];
        if (Array.isArray(field) && field.length > 0) return '';
        if (field && typeof field === 'object' && !Array.isArray(field) &&
          Object.keys(field as Record<string, Object>).length > 0) return '';
      }
      return message.substring(0, 160);
    } catch (_) {
      return '';
    }
  }

  private bridgeVirtualCatalogMetadata(tocUrl: string, detailUrl: string, allowedKeys: string[]): string {
    const tocPayload = EncodedSourceUrl.decode(tocUrl || '');
    const detailPayload = EncodedSourceUrl.decode(detailUrl || '');
    if (!tocPayload || !detailPayload || !tocPayload.type || !/catalog/i.test(tocPayload.type)) return tocUrl;
    let changed = false;
    for (const key of allowedKeys) {
      const current = tocPayload.data[key];
      const fallback = detailPayload.data[key];
      if ((current === undefined || current === null || String(current).trim() === '') &&
        fallback !== undefined && fallback !== null && typeof fallback !== 'object' && String(fallback).trim()) {
        tocPayload.data[key] = fallback;
        changed = true;
      }
    }
    if (!changed) return tocUrl;
    const type = tocPayload.type || String(tocPayload.options['type'] || 'catalog');
    return EncodedSourceUrl.encode(tocPayload.data, type);
  }

  private async parseChapterPage(source: BookSource, book: Book, body: string, baseUrl: string,
    ctx: RuleContext, startIndex: number, maxItems: number = 0,
    debugContext: BookSourceDebugContext | null = null): Promise<BookChapter[]> {
    const tocRule = source.tocRule;
    // A complete list script has already been attempted through ArkWeb by getChapterList. Never
    // retry it synchronously when it returned no usable chapters.
    if (this.stageRuleCode(tocRule.chapterList || '')) return [];
    const rule = new AnalyzeRule(body, baseUrl, ctx).setNoticeScope(SourceRuntimeStage.TOC, source.bookSourceName);
    const matchedValues = rule.execute(tocRule.chapterList || '', RuleExecutionTarget.ELEMENTS);
    const itemValues = maxItems > 0 ? matchedValues.slice(0, maxItems) : matchedValues;
    const items = itemValues.map((item: RuleValue): string => item.asString());
    console.log('[WS] getChapterList page items:', matchedValues.length, 'processing:', items.length,
      'from resp:', body.length);
    const chapters: BookChapter[] = [];
    if (items.length === 0) return chapters;
    const fieldRequest = new RuleBatchExecutionRequest();
    fieldRequest.source = source;
    fieldRequest.book = book;
    fieldRequest.stage = SourceRuntimeStage.TOC;
    fieldRequest.ownerId = `toc_fields_${Date.now()}_${book.bookUrl}`;
    fieldRequest.typedContents = itemValues;
    fieldRequest.contents = items;
    fieldRequest.baseUrl = baseUrl;
    fieldRequest.contextValues = ctx.toPersistentRecord();
    fieldRequest.fields = [
      new RuleFieldRequest('chapterName', tocRule.chapterName || ''),
      new RuleFieldRequest('chapterUrl', tocRule.chapterUrl || ''),
      new RuleFieldRequest('isVip', tocRule.isVip || ''),
      new RuleFieldRequest('isPay', tocRule.isPay || ''),
      new RuleFieldRequest('updateTime', tocRule.updateTime || '')
    ];
    // A fixed 30 s budget failed the whole catalog of very long novels; scale it with the page size.
    fieldRequest.timeoutMs = Math.max(30000, items.length * 15);
    fieldRequest.debugContext = debugContext;
    let fieldValues: Record<string, string>[] = [];
    let contextValues: string[] = [];
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(fieldRequest.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(fieldRequest);
      this.checkPreparation();
      fieldValues = batch.values;
      contextValues = batch.contextValues;
      console.info(`[WS] toc fields items=${items.length} elapsed=${batch.elapsedMs}ms yields=${batch.yieldedCount}`);
      if (batch.errors.length > 0) {
        console.warn('[WS] toc field errors:', source.bookSourceName, batch.errors.join('; '));
        // A failed chapterUrl rule silently empties every chapter; surface the cause on the
        // catalog page instead of a generic 暂无目录.
        SourceEngineHost.setError(source, `目录字段解析失败：${batch.errors[0]}`);
        if (this.requireCompleteCatalog) throw new Error('目录字段解析失败：' + batch.errors[0]);
      }
    } finally {
      this.activeRuleOwners.delete(fieldRequest.ownerId);
      RuleExecutionService.get().clearOwner(fieldRequest.ownerId);
    }
    const parsingSlice = CooperativeScheduler.createTimeSlice();
    for (let i = 0; i < items.length; i++) {
      if (i > 0) await parsingSlice.checkpoint();
      this.checkPreparation();
      const values = i < fieldValues.length ? fieldValues[i] : {};
      const chap = new BookChapter();
      chap.title = this.cleanChapterTitle(values['chapterName'] || `第${startIndex + i + 1}章`);
      let rawUrl = values['chapterUrl'] || '';
      if (rawUrl && (rawUrl.startsWith('@js:') || rawUrl.includes('$..') || rawUrl.includes('$.'))) {
        let itemData: Record<string, Object> | null = null;
        try { itemData = JSON.parse(items[i]) as Record<string, Object>; } catch (_) {}
        let tocData: Record<string, Object> | null = null;
        try { tocData = JSON.parse(body) as Record<string, Object>; } catch (_) {}
        rawUrl = rawUrl.replace(/^@js:\s*/, '').replace(/\s*,\s*\{[^}]*\}\s*$/, '');
        rawUrl = rawUrl.replace(/\$\.\.(\w+)/g, (_: string, key: string) => {
          return this.resolveJsonKey(itemData, tocData, key, true) || '';
        });
        rawUrl = rawUrl.replace(/\$\.(\w+)/g, (_: string, key: string) => {
          return this.resolveJsonKey(itemData, tocData, key, false) || '';
        });
        rawUrl = rawUrl.replace(/\s*\+\s*/g, '').replace(/^['"]|['"]$/g, '').trim();
      }
      const virtualPayload = this.ruleExpectsHexDataUrlInput(source.contentRule.content || '') ?
        this.extractVirtualChapterPayload(rawUrl) : '';
      const resolvedChapterUrl = this.resolveVars(virtualPayload || BookUrlResolver.resolve(rawUrl, baseUrl), ctx);
      chap.url = this.repairUrlWithBookId(resolvedChapterUrl, book.bookUrl);
      chap.bookUrl = book.bookUrl;
      chap.index = startIndex + i;
      chap.isVip = this.ruleBoolean(values['isVip'] || '');
      chap.isPay = this.ruleBoolean(values['isPay'] || '');
      chap.variable = BookUrlResolver.setVariableJson(chap.variable, 'baseUrl', baseUrl);
      const updateTime = values['updateTime'] || '';
      if (updateTime) {
        chap.variable = BookUrlResolver.setVariableJson(chap.variable, 'updateTime', updateTime);
      }
      if (chap.title && chap.url) chapters.push(chap);
    }
    if (chapters.length === 0 && items.length > 0) {
      // Every chapter was dropped (chapterUrl rule produced nothing usable). Record why so the
      // catalog page shows the real cause instead of a silent empty state.
      const droppedError = SourceEngineHost.getError(source) ||
        `目录匹配 ${items.length} 章，但章节地址全部为空（chapterUrl 规则未生成有效地址）`;
      SourceEngineHost.setError(source, droppedError);
    }
    if (contextValues.length > 0) ctx.loadFromJson(contextValues[contextValues.length - 1]);
    return chapters;
  }

  /**
   * imageRequest 决定正文图片的调度优先级，以及是否先返回待加载标记，见 ReaderImageRequest。
   * nextChapterUrl 是目录里下一章的地址：“正文下一页”翻到它就停，不把后面的章节拼进本章。
   * sourceInteraction 给出时代替本实例的设置，用于同一阅读引擎里区分当前章与预加载的邻章。
   */
  async getContent(source: BookSource, book: Book, chapter: BookChapter,
    shouldCancel: (() => boolean) | null = null,
    debugContext: BookSourceDebugContext | null = null,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT,
    nextChapterUrl: string = '', sourceInteraction: (() => boolean) | null = null): Promise<string> {
    if (NativeSourceService.isNative(source)) {
      return await this.getNativeContent(source, book, chapter, shouldCancel, debugContext, imageRequest,
        sourceInteraction ?? this.sourceInteraction);
    }
    // `ruleContent.audioUrl` is the dedicated media-address rule of an audio source. It takes
    // precedence over `content`, which remains the fallback when it yields nothing.
    const audioUrlRule = this.isAudioContent(source, book) ? (source.contentRule.audioUrl || '').trim() : '';
    if (audioUrlRule) {
      const preferred = await this.getContentWithRules(this.sourceWithContentRule(source, audioUrlRule),
        book, chapter, shouldCancel, debugContext, ReaderImageRequest.DEFAULT, nextChapterUrl);
      if (preferred || this.contentRequestCanceled(shouldCancel) ||
        !(source.contentRule.content || '').trim()) {
        return preferred;
      }
    }
    return await this.getContentWithRules(source, book, chapter, shouldCancel, debugContext, imageRequest,
      nextChapterUrl);
  }

  private async getNativeContent(source: BookSource, book: Book, chapter: BookChapter,
    shouldCancel: (() => boolean) | null, debugContext: BookSourceDebugContext | null = null,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT,
    sourceInteraction: (() => boolean) | null = null): Promise<string> {
    SourceEngineHost.setError(source, '');
    try {
      const result = await NativeSourceService.getContent(source, this.http, book, chapter,
        (): boolean => this.contentRequestCanceled(shouldCancel), debugContext, sourceInteraction ?? this.sourceInteraction);
      if (this.contentRequestCanceled(shouldCancel)) return '';
      if (result.kind === 'audio' || result.kind === 'video') return result.text.trim();
      if (result.kind === 'images' && result.images.length > 0) {
        // 漫画图片按显式图片列表处理，地址后附带的请求头选项会在取图时生效。
        return await this.normalizeReaderContent(source, '',
          result.baseUrl || chapter.url || book.bookUrl || source.bookSourceUrl, result.images,
          (): boolean => this.contentRequestCanceled(shouldCancel), imageRequest);
      }
      if (!result.text.trim()) {
        SourceEngineHost.setError(source, '正文规则没有取到内容');
        return '';
      }
      return await this.normalizeReaderContent(source, result.text,
        result.baseUrl || chapter.url || book.bookUrl || source.bookSourceUrl, [],
        (): boolean => this.contentRequestCanceled(shouldCancel), imageRequest);
    } catch (e) {
      if (this.contentRequestCanceled(shouldCancel)) return '';
      console.warn('[WS] native content failed:', source.bookSourceName, (e as Error).message);
      SourceEngineHost.setError(source, (e as Error).message || '正文解析失败');
      return '';
    }
  }

  private isAudioContent(source: BookSource, book: Book): boolean {
    return source.bookSourceType === 1 || (Number(book.type) & 32) !== 0;
  }

  private sourceWithContentRule(source: BookSource, contentRule: string): BookSource {
    const copy = Object.assign(new BookSource(), source);
    SourceEngineHost.bindSource(source, copy);
    copy.contentRule = Object.assign(new ContentRule(), source.contentRule);
    copy.contentRule.content = contentRule;
    copy.contentRule.audioUrl = '';
    return copy;
  }

  private async getContentWithRules(source: BookSource, book: Book, chapter: BookChapter,
    shouldCancel: (() => boolean) | null = null,
    debugContext: BookSourceDebugContext | null = null,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT,
    nextChapterUrl: string = ''): Promise<string> {
    if (this.contentRequestCanceled(shouldCancel)) return '';
    // Validation and reader diagnostics must describe the current content request, not a
    // stale error left by a previous catalog/script stage.
    SourceEngineHost.setError(source, '');
    const isAudioContent = source.bookSourceType === 1 || (Number(book.type) & 32) !== 0;
    if (isAudioContent) {
      const audioRule = (source.contentRule.content || '').trim();
      const directAudioUrl = this.resolvedAudioChapterUrl(source, book, chapter);
      const directRule = !audioRule || this.isPureAudioBaseUrlRule(audioRule);
      const webJs = AudioRuleSupport.webJsCode(audioRule);
      if (webJs) return await this.resolveAudioWebJsUrl(source, chapter, webJs);
      const webViewAudioUrl = await this.tryResolveAudioWebViewUrl(source, chapter,
        AudioRuleSupport.splitRequestOptions(directAudioUrl).url, directRule);
      if (webViewAudioUrl) return webViewAudioUrl;
      // In Legado an empty audio content rule means that the catalog's chapterUrl is already
      // the playable address. It does not need a filename extension (signed streams commonly do not).
      if (directRule) return directAudioUrl;
    }
    const stageContent = await this.tryGetStageContent(source, book, chapter, debugContext);
    if (this.contentRequestCanceled(shouldCancel)) return '';
    if (stageContent) {
      if (isAudioContent) return stageContent.trim();
      const interactiveContent = await BookSourceInteractionPostProcessor.process(source, book, chapter,
        stageContent);
      if (this.contentRequestCanceled(shouldCancel)) return '';
      return await this.normalizeReaderContent(source,
        this.applyContentReplaceRule(interactiveContent, source.contentRule.replaceRegex,
          new RuleContext(), chapter, debugContext), chapter.url, [], (): boolean => false, imageRequest);
    }
    if (this.stageRuleCode(source.contentRule.content || '')) {
      // The complete content script was already executed in ArkWeb. Retrying an empty/error result
      // with the synchronous compatibility engine is precisely the path that can trigger AppFreeze.
      return '';
    }
    console.log('[WS] getContent');
    if (this.contentRequestCanceled(shouldCancel)) return '';
    const au = new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled());
    let resp = EncodedSourceUrl.canHandle(chapter.url) ?
      await this.fetchEncodedDataUrl(chapter.url, source) : await au.fetch(chapter.url, undefined, debugContext);
    if (this.contentRequestCanceled(shouldCancel)) return '';
    console.log('[WS] getContent resp:', resp.success, 'len:', resp.body.length);
    if (!resp.success) {
      const status = Number(resp.statusCode || 0);
      const detail = String(resp.error || '').trim();
      if (status === 401 || status === 403) {
        SourceEngineHost.setError(source, `正文请求需要登录、验证或授权（HTTP ${status}）`);
      } else if (status === 408 || status === 425 || status === 429 || status >= 500 || status === 0) {
        SourceEngineHost.setError(source,
          `正文网络请求暂时失败${status > 0 ? `（HTTP ${status}）` : ''}${detail ? `：${detail}` : ''}`);
      } else {
        SourceEngineHost.setError(source,
          `正文请求失败（HTTP ${status}）${detail ? `：${detail}` : ''}`);
      }
      return '';
    }
    if (!resp.body) return '';
    const ctx = new RuleContext();
    ctx.loadFromJson(book.variable);
    this.seedBookVariables(ctx, book.bookUrl);
    this.seedSourceVariables(ctx, source);
    this.seedChapterVariables(ctx, chapter);
    const contentRule = source.contentRule;
    const parts: string[] = [];
    const seenPageUrls = new Set<string>();
    const nextChapterKey = this.contentPageKey(nextChapterUrl);
    let currentUrl = resp.url || chapter.url;
    let currentResp = resp;
    let totalLength = 0;
    for (let page = 0; page < 50; page++) {
      if (this.contentRequestCanceled(shouldCancel)) return '';
      if (!currentResp.success || !currentResp.body) break;
      const pageKey = this.urlWithoutFragment(currentResp.url || currentUrl);
      if (seenPageUrls.has(pageKey)) break;
      seenPageUrls.add(pageKey);
      if (this.requestVerificationIfNeeded(source, currentUrl, currentResp.body, currentResp.statusCode, contentRule.content,
        currentResp.error || '')) {
        break;
      }
      const baseUrl = BookUrlResolver.effectiveBase(currentResp,
        page === 0 ? this.getChapterBaseUrl(chapter, book, source) : currentUrl,
        book.bookUrl || source.bookSourceUrl);
      const pageData = await this.parseContentPage(source, book, chapter, currentResp.body, baseUrl, ctx,
        shouldCancel, debugContext, imageRequest);
      if (this.contentRequestCanceled(shouldCancel)) return '';
      if (!pageData.content && isAudioContent) {
        // The content rule found nothing; `sourceRegex` may still select the stream from the
        // final response address or from the page itself.
        pageData.content = this.extractAudioSourceRegexUrl(contentRule.sourceRegex || '',
          currentResp.url || currentUrl, currentResp.body, baseUrl);
      }
      if (pageData.content) {
        totalLength += pageData.content.length;
        if (totalLength > 8 * 1024 * 1024) break;
        parts.push(pageData.content);
      }
      if (!contentRule.nextContentUrl || !pageData.nextUrl) break;
      const nextKey = this.urlWithoutFragment(pageData.nextUrl);
      if (seenPageUrls.has(nextKey)) break;
      // 很多站点在本章末页把“下一页”换成“下一章”，规则照样取得到；翻到下一章就停，否则会把后面几章拼进本章。
      if (nextChapterKey && this.contentPageKey(pageData.nextUrl) === nextChapterKey) break;
      currentUrl = pageData.nextUrl;
      currentResp = EncodedSourceUrl.canHandle(currentUrl) ?
        await this.fetchEncodedDataUrl(currentUrl, source) : await au.fetch(currentUrl, undefined, debugContext);
      if (this.contentRequestCanceled(shouldCancel)) return '';
    }
    book.variable = ctx.toPersistentJson();
    return parts.join('\n\n');
  }

  private async parseContentPage(source: BookSource, book: Book, chapter: BookChapter, body: string,
    baseUrl: string, ctx: RuleContext, shouldCancel: (() => boolean) | null = null,
    debugContext: BookSourceDebugContext | null = null,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT): Promise<ContentPageData> {
    const data = new ContentPageData();
    if (this.contentRequestCanceled(shouldCancel)) return data;
    const contentRule = source.contentRule;
    const isAudioContent = source.bookSourceType === 1 || (Number(book.type) & 32) !== 0;
    const directContent = await this.tryGetDirectAjaxRuleContent(source, body, baseUrl, ctx, contentRule.content);
    if (this.contentRequestCanceled(shouldCancel)) return data;
    const fieldRequest = new RuleBatchExecutionRequest();
    fieldRequest.source = source;
    fieldRequest.book = book;
    fieldRequest.chapter = chapter;
    fieldRequest.readerActionMode = true;
    fieldRequest.stage = SourceRuntimeStage.CONTENT;
    fieldRequest.ownerId = `content_fields_${Date.now()}_${chapter.url}`;
    fieldRequest.typedContents = [RuleValue.fromExternal(body)];
    fieldRequest.contents = [body];
    fieldRequest.baseUrl = baseUrl;
    fieldRequest.contextValues = ctx.toPersistentRecord();
    fieldRequest.fields = [
      // A text chapter selector commonly matches one node per paragraph. Content is the one
      // scalar field where all matches are meaningful; ordinary title/URL fields still use the
      // first match exactly as before.
      new RuleFieldRequest('content', directContent ? '' : (contentRule.content || ''), false, false, true),
      new RuleFieldRequest('nextContentUrl', contentRule.nextContentUrl || '', true),
      new RuleFieldRequest('images', contentRule.images || '', false, true)
    ];
    fieldRequest.timeoutMs = 20000;
    fieldRequest.debugContext = debugContext;
    let values: Record<string, string> = {};
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(fieldRequest.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(fieldRequest);
      this.checkPreparation();
      if (this.contentRequestCanceled(shouldCancel)) return data;
      if (batch.values.length > 0) values = batch.values[0];
      if (batch.contextValues.length > 0) ctx.loadFromJson(batch.contextValues[0]);
      if (batch.errors.length > 0) {
        console.warn('[WS] content field errors:', source.bookSourceName, batch.errors.join('; '));
      }
    } finally {
      this.activeRuleOwners.delete(fieldRequest.ownerId);
      RuleExecutionService.get().clearOwner(fieldRequest.ownerId);
    }
    data.nextUrl = values['nextContentUrl'] || '';
    let imageRuleValues = this.parseStringListValue(values['images'] || '');
    if (imageRuleValues.length === 0) {
      imageRuleValues = this.tryExtractScriptedComicImages(body);
    }
    let content = directContent || values['content'] || '';
    // Audio rules return a media address (or JSON/HTML containing one), not reader text.
    // Preserve that value so the audio page can resolve relative, escaped and tagged URLs.
    if (isAudioContent) {
      if (!content) return data;
      data.content = this.applyContentReplaceRule(content, contentRule.replaceRegex, ctx, chapter,
        debugContext).trim();
      return data;
    }
    if (!content || this.isBadExtractedContent(content)) {
      const fallbackContent = this.tryExtractReadableContentFromHtml(body);
      if (fallbackContent) content = fallbackContent;
    }
    if (!content && imageRuleValues.length === 0) return data;
    content = this.applyContentReplaceRule(content, contentRule.replaceRegex, ctx, chapter, debugContext);
    if (this.contentRequestCanceled(shouldCancel)) return data;
    // 切走章节时图片下载随之停止，不再把整章图片下完。
    try {
      data.content = await this.normalizeReaderContent(source, content, baseUrl, imageRuleValues,
        (): boolean => this.contentRequestCanceled(shouldCancel), imageRequest);
    } catch (e) {
      if (!this.contentRequestCanceled(shouldCancel)) throw e as Error;
    }
    if (this.contentRequestCanceled(shouldCancel)) data.content = '';
    return data;
  }

  /**
   * Some lightweight comic sites create their image tags in an inline script
   * instead of including them in the returned HTML.  The common shape is a
   * base path plus a page count.  Supporting that shape here avoids executing
   * arbitrary imported JavaScript while still allowing the chapter to stream
   * through the normal reader image pipeline.
   */
  private tryExtractScriptedComicImages(body: string): string[] {
    if (!body) return [];
    const pathMatch = body.match(/\b(?:pasd|imagePath|image_path)\s*=\s*["']([^"']+)["']/i);
    const countMatch = body.match(/\b(?:num|imageCount|image_count)\s*=\s*(?:eval\s*\(\s*)?["']?(\d{1,4})/i);
    if (!pathMatch || !pathMatch[1] || !countMatch || !countMatch[1]) return [];

    const count = Math.min(parseInt(countMatch[1]), 500);
    if (!Number.isFinite(count) || count <= 0) return [];
    const extensionMatch = body.match(/(?:pasd|imagePath|image_path)\s*\+\s*[^+;]+\+\s*["'](\.(?:avif|gif|jpe?g|png|webp))["']/i);
    const extension = extensionMatch && extensionMatch[1] ? extensionMatch[1] : '.webp';
    const images: string[] = [];
    for (let index = 1; index <= count; index++) {
      images.push(`${pathMatch[1]}${index}${extension}`);
    }
    return images;
  }

  private async tryGetDirectAjaxRuleContent(source: BookSource, body: string, baseUrl: string,
    ctx: RuleContext, contentRule: string): Promise<string> {
    const plan = AjaxRuleCompat.directResultPlan(contentRule);
    if (!plan) return '';

    const urlAnalyze = new AnalyzeRule(body, baseUrl, ctx)
      .setNoticeScope(SourceRuntimeStage.CONTENT, source.bookSourceName);
    const requestUrl = urlAnalyze.getString(plan.urlRule, true);
    if (!requestUrl || !/^https?:\/\//.test(requestUrl)) return '';

    const response = await new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled()).fetch(requestUrl);
    if (!response.success || !response.body) return '';

    return AjaxRuleCompat.applyReplaceChain(response.body, plan.jsCode);
  }

  private async fetchEncodedDataUrl(url: string, source: BookSource): Promise<{ url: string, statusCode: number, headers: Record<string, string>, body: string, success: boolean, error?: string }> {
    const root = await EncodedSourceUrl.requestJsonForDataUrl(this.http, url, source);
    if (!root) {
      return { url: url, statusCode: 0, headers: {}, body: '', success: false, error: 'encoded data url request failed' };
    }
    return { url: url, statusCode: 200, headers: {}, body: JSON.stringify(root), success: true };
  }

  private requestVerificationIfNeeded(source: BookSource, requestUrl: string, body: string, statusCode: number, rule: string,
    error: string = ''): boolean {
    if (!VerificationSupport.shouldRequestBrowserVerification(source, body, statusCode, rule, error)) {
      if (statusCode === 0 && error) {
        const reason = NetworkErrorText.describe(error, requestUrl);
        if (reason) console.warn('[WS] network request failed:', source.bookSourceName, reason);
      }
      return false;
    }
    const verifyUrl = VerificationSupport.pickVerificationUrl(source, requestUrl, rule);
    VerificationSupport.requestVerification(verifyUrl, `${source.bookSourceName} 验证`, source);
    console.warn('[WS] source needs browser verification:', source.bookSourceName, LogText.url(verifyUrl));
    return true;
  }

  private isBadExtractedContent(content: string): boolean {
    if (!content) return false;
    const sample = content.substring(0, Math.min(content.length, 1200));
    // A failed combined extraction rule must never become chapter text. Require several strong
    // script markers together so ordinary novels that merely mention code are not rejected.
    const leakedRuleScript = /(?:result\s*\.\s*match|\.match\s*\(\s*\/\^https?)/i.test(sample) &&
      /java\s*\.\s*ajax\s*\(/i.test(sample) && /java\s*\.\s*base64Decode\s*\(/i.test(sample);
    return leakedRuleScript || sample.includes('font-family:') || sample.includes('-webkit-text-size-adjust') ||
      sample.includes('.nuxt-progress') || sample.includes('box-sizing:border-box') ||
      sample.includes('<!doctype html') || sample.includes('<html');
  }

  private tryBuildGenericChapterList(book: Book, body: string, baseUrl: string): BookChapter[] {
    if (!body) return [];
    const bookKey = this.extractGenericBookKey(book.tocUrl || book.bookUrl || baseUrl);
    const catalogHtml = this.pickGenericCatalogBlock(body, baseUrl, bookKey);
    let links = this.collectGenericChapterLinks(catalogHtml, baseUrl, bookKey, catalogHtml !== body);
    if (catalogHtml !== body) {
      const bodyLinks = this.collectGenericChapterLinks(body, baseUrl, bookKey, false);
      // A named catalog container can itself be the short "latest chapters" widget. Prefer the
      // full-page candidate when it contains substantially more chapter-like links.
      if (links.length < 3 || bodyLinks.length > links.length * 2) links = bodyLinks;
    }
    links = this.normalizeGenericChapterLinks(links);
    if (links.length < 3) return [];

    const chapters: BookChapter[] = [];
    for (const link of links) {
      const chapter = new BookChapter();
      chapter.title = this.cleanChapterTitle(link['title'] || `第${chapters.length + 1}章`);
      chapter.url = link['url'] || '';
      chapter.bookUrl = book.bookUrl;
      chapter.index = chapters.length;
      chapter.variable = BookUrlResolver.setVariableJson(chapter.variable, 'baseUrl', chapter.url || baseUrl);
      chapter.variable = BookUrlResolver.setVariableJson(chapter.variable,
        WebBookService.GENERIC_TOC_FALLBACK_KEY, 'true');
      if (chapter.title && chapter.url) chapters.push(chapter);
    }
    console.log('[WS] 通用目录兜底:', chapters.length);
    return chapters;
  }

  private tryExtractReadableContentFromHtml(body: string): string {
    if (!body) return '';
    const names = [
      'nr1',
      'chaptercontent',
      'chapter-content',
      'chapter_content',
      'reader-content',
      'read-content',
      'article-content',
      'article_content',
      'TxtContent',
      'txtcontent',
      'word_read',
      'readtxt',
      'booktext',
      'BookText',
      'content',
      'post'
    ];
    const blocks: string[] = [];
    for (const name of names) {
      blocks.push(this.extractIdBlock(body, name));
      blocks.push(this.extractClassBlock(body, name));
    }
    blocks.push(this.extractTagBlock(body, 'article'));

    let best = '';
    let bestScore = 0;
    for (const block of blocks) {
      const text = this.cleanReadableContentText(block);
      const score = this.scoreReadableContent(text);
      if (score > bestScore) {
        best = text;
        bestScore = score;
      }
    }

    if (!best) {
      const text = this.cleanReadableContentText(body);
      if (this.isUsableReadableContent(text)) best = text;
    }
    return best;
  }

  private pickGenericCatalogBlock(body: string, baseUrl: string, bookKey: string): string {
    const names = [
      'book-list',
      'chapter-list',
      'chapterlist',
      'catalog-list',
      'catalog',
      'directory',
      'book-chapter-list',
      'chapters',
      'listmain',
      'list',
      'play_0',
      'volume-list',
      'chapter'
    ];
    let best = '';
    let bestCount = 0;
    for (const name of names) {
      const block = this.extractClassBlock(body, name) || this.extractIdBlock(body, name);
      if (!block) continue;
      const count = this.collectGenericChapterLinks(block, baseUrl, bookKey, true).length;
      if (count > bestCount) {
        best = block;
        bestCount = count;
      }
    }
    return bestCount >= 3 ? best : body;
  }

  private collectGenericChapterLinks(html: string, baseUrl: string, bookKey: string, inCatalogBlock: boolean):
    Record<string, string>[] {
    const links: Record<string, string>[] = [];
    const re = /<a\b([^>]*)>([\s\S]*?)<\/a>/gi;
    let match: RegExpExecArray | null;
    while ((match = re.exec(html || '')) !== null) {
      const attrs = match[1] || '';
      const hrefMatch = attrs.match(/\shref\s*=\s*["']([^"']+)["']/i);
      if (!hrefMatch || !hrefMatch[1]) continue;
      const url = BookUrlResolver.resolve(this.decodeHtmlEntities(hrefMatch[1]), baseUrl);
      const chapterKey = this.normalizeChapterLinkKey(url);
      if (!chapterKey) continue;
      const titleMatch = attrs.match(/\stitle\s*=\s*["']([^"']+)["']/i);
      const title = this.cleanInlineText(titleMatch && titleMatch[1] ? titleMatch[1] : match[2]);
      if (!title || this.isNavigationTitle(title)) continue;
      const likelyChapter = this.isLikelyChapterTitle(title) || this.isLikelyChapterUrl(url, baseUrl, bookKey);
      if (!inCatalogBlock && !likelyChapter) continue;
      links.push({
        title: title,
        url: url,
        key: chapterKey,
        likely: likelyChapter ? 'true' : 'false'
      });
      if (links.length > 20000) break;
    }
    return links;
  }

  private normalizeGenericChapterLinks(links: Record<string, string>[]): Record<string, string>[] {
    // Pages commonly render a short "latest chapters" block before the complete catalog. Keep
    // duplicate URLs until this point so trimming the leading teaser cannot also discard the same
    // chapters from the complete list.
    const withoutTeaser = this.trimLeadingTeaserLinks(links);
    const unique: Record<string, string>[] = [];
    const seen = new Set<string>();
    for (const link of withoutTeaser) {
      const key = link['key'] || this.normalizeChapterLinkKey(link['url'] || '');
      if (!key || seen.has(key)) continue;
      seen.add(key);
      unique.push(link);
    }
    if (unique.length < 3) return [];

    let likelyCount = 0;
    for (const link of unique) {
      if (link['likely'] === 'true') likelyCount++;
    }
    if (likelyCount < 3 && unique.length > likelyCount * 2) return [];
    return this.normalizeGenericChapterOrder(unique);
  }

  private normalizeGenericChapterOrder(links: Record<string, string>[]): Record<string, string>[] {
    const ordinals: number[] = [];
    for (const link of links) {
      const ordinal = this.extractGenericChapterOrdinal(link['title'] || '');
      if (ordinal >= 0) ordinals.push(ordinal);
    }
    if (ordinals.length < 4) return links;
    let ascending = 0;
    let descending = 0;
    for (let index = 1; index < ordinals.length; index++) {
      if (ordinals[index] > ordinals[index - 1]) ascending++;
      if (ordinals[index] < ordinals[index - 1]) descending++;
    }
    // Only reverse when the evidence is strong. Volume resets and numbered side stories can create
    // occasional decreases in an otherwise ascending catalog and must not flip the whole book.
    if (descending >= 3 && descending > ascending * 2 && ordinals[0] > ordinals[ordinals.length - 1]) {
      return links.slice().reverse();
    }
    return links;
  }

  private extractGenericChapterOrdinal(title: string): number {
    const compact = (title || '').replace(/\s+/g, '').toLowerCase();
    const chineseStyle = compact.match(/^第(\d+)[章节節回卷]/);
    if (chineseStyle) return parseInt(chineseStyle[1]);
    const westernStyle = compact.match(/^(?:chapter|ch\.?)(\d+)/);
    if (westernStyle) return parseInt(westernStyle[1]);
    return -1;
  }

  private trimLeadingTeaserLinks(links: Record<string, string>[]): Record<string, string>[] {
    if (links.length < 6) return links;
    for (let i = 0; i < links.length; i++) {
      if (this.isLikelyFirstChapterTitle(links[i]['title'] || '')) {
        const remain = links.length - i;
        if (i > 0 && remain >= 3) return links.slice(i);
        return links;
      }
    }
    return links;
  }

  private isLikelyFirstChapterTitle(title: string): boolean {
    const compact = (title || '').replace(/\s+/g, '').toLowerCase();
    return /^chapter0/.test(compact) || /^chapter1/.test(compact) ||
      /^第(一|1|１|壹)[章节節回]/.test(compact) || /^第0[章节節回]/.test(compact) ||
      compact.startsWith('序章') || compact.startsWith('楔子') ||
      compact.startsWith('引子') || compact.startsWith('前言');
  }

  private isLikelyChapterTitle(title: string): boolean {
    const compact = (title || '').replace(/\s+/g, '').toLowerCase();
    return /^chapter\d+/.test(compact) || /^ch\.\d+/.test(compact) ||
      /^第[\d一二三四五六七八九十百千万零〇壹贰叁肆伍陆柒捌玖拾兩两]+[章节節回卷]/.test(compact) ||
      compact.startsWith('序章') || compact.startsWith('楔子') || compact.startsWith('引子') ||
      compact.startsWith('前言') || compact.startsWith('番外');
  }

  private isNavigationTitle(title: string): boolean {
    const compact = (title || '').replace(/\s+/g, '');
    return !compact || compact === '開始閱讀' || compact === '开始阅读' || compact === '最近閱讀' ||
      compact === '最近阅读' || compact === '上次閱讀' || compact === '上次阅读' ||
      compact === '阅读记录' || compact === '書頁/目錄' || compact === '书页/目录' ||
      compact === '上一章' || compact === '下一章' || compact === '上一頁' || compact === '下一頁' ||
      compact === '上一页' || compact === '下一页' || compact === '首頁' || compact === '首页' ||
      compact === '返回目录' || compact === '返回目錄' || compact === '書庫' || compact === '书库' ||
      compact === '作者' || compact === '目录' || compact === '目錄' || compact === '首页';
  }

  private cleanChapterTitle(title: string): string {
    const original = this.cleanInlineText(title || '');
    const cleaned = original
      .replace(/\s+/g, ' ')
      .replace(/[\s·|｜/／-]*上次(?:阅读|閱讀)(?:[\s:：，,。]*.*)?$/g, '')
      .replace(/^上次(?:阅读|閱讀)[\s:：，,。]*/g, '')
      .trim();
    return cleaned || original;
  }

  private extractGenericBookKey(url: string): string {
    const clean = (url || '').replace(/[?#].*$/, '').replace(/\.html?$/i, '');
    const segments = clean.split('/').filter(part => part.length > 0);
    if (segments.length === 0) return '';
    const last = segments[segments.length - 1];
    if (/^[A-Za-z0-9_-]{2,60}$/.test(last)) return last;
    return '';
  }

  private normalizeChapterLinkKey(url: string): string {
    const clean = (url || '').replace(/#[\s\S]*$/, '').replace(/[?&](?:from|spm|utm_[^=]+)=[^&]*/g, '');
    return clean.replace(/[?&]$/g, '').replace(/\/$/g, '');
  }

  private isLikelyChapterUrl(url: string, baseUrl: string, bookKey: string): boolean {
    const clean = (url || '').replace(/[?#].*$/, '').toLowerCase();
    if (!clean || clean === (baseUrl || '').replace(/[?#].*$/, '').toLowerCase()) return false;
    if (bookKey && clean.includes(`/${bookKey.toLowerCase()}/`)) return true;
    if (/\/(?:chapter|read|content|book)\/[^/]+\/[^/]+/.test(clean)) return true;
    const last = clean.split('/').filter(part => part.length > 0).pop() || '';
    return /^(?:\d+|chapter[_-]?\d+|ch[_-]?\d+|read[_-]?\d+)\.html?$/.test(last);
  }

  private cleanInlineText(value: string): string {
    return this.decodeHtmlEntities(value || '')
      .replace(/<script[\s\S]*?<\/script>/gi, '')
      .replace(/<style[\s\S]*?<\/style>/gi, '')
      .replace(/<[^>]+>/g, '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  private cleanReadableContentText(html: string): string {
    if (!html) return '';
    const raw = this.decodeHtmlEntities(html)
      .replace(/<script[\s\S]*?<\/script>/gi, '')
      .replace(/<style[\s\S]*?<\/style>/gi, '')
      .replace(/<iframe[\s\S]*?<\/iframe>/gi, '')
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/p>/gi, '\n')
      // A number of novel sites use one <div> per paragraph. Keep a blank line
      // so the reader's soft-line normalizer cannot merge adjacent paragraphs.
      .replace(/<\/div>/gi, '\n\n')
      .replace(/<\/li>/gi, '\n')
      .replace(/<h[1-6][^>]*>[\s\S]*?<\/h[1-6]>/gi, '\n')
      .replace(/<[^>]+>/g, '\n')
      .replace(/\r\n?/g, '\n');
    const lines: string[] = [];
    for (const sourceLine of raw.split('\n')) {
      let line = sourceLine.replace(/\s+/g, ' ').trim();
      if (!line || this.isNoiseLine(line)) continue;
      line = this.repairReversedLine(line);
      if (line && !this.isNoiseLine(line)) lines.push(line);
      if (lines.length > 4000) break;
    }
    return lines.join('\n\n')
      .replace(/\(本章完\)/g, '')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  private repairReversedLine(line: string): string {
    const value = line.trim();
    if (!/^[。！？!?，,、；;：:）」』”]/.test(value)) return value;
    let reversed = '';
    for (let i = value.length - 1; i >= 0; i--) {
      reversed += value.charAt(i);
    }
    return reversed
      .replace(/([\u3400-\u9fff])\s+(?=[\u3400-\u9fff])/g, '$1')
      .replace(/\s+/g, ' ')
      .trim();
  }

  private isNoiseLine(line: string): boolean {
    const compact = (line || '').replace(/\s+/g, '');
    return !compact || compact === 'A-AA+' || compact === '默認米黃護眼' || compact === '默认米黄护眼' ||
      compact.includes('檢舉本章錯誤') || compact.includes('检举本章错误') ||
      compact.includes('猜你喜歡') || compact.includes('猜你喜欢') ||
      compact.includes('確認檢舉') || compact.includes('确认检举') ||
      compact.includes('請選擇檢舉原因') || compact.includes('请选择检举原因') ||
      compact.includes('版權所有') || compact.includes('版权所有') ||
      compact.includes('如果被转码') || compact.includes('如果被轉碼') ||
      compact.includes('阅读模式') || compact.includes('閱讀模式') ||
      compact.includes('本章没完') || compact.includes('本章未完') ||
      compact.includes('继续阅读') || compact.includes('繼續閱讀') ||
      compact.includes('上一章') || compact.includes('下一章') ||
      compact.includes('上一頁') || compact.includes('下一頁') ||
      compact.includes('书页/目录') || compact.includes('書頁/目錄');
  }

  private scoreReadableContent(text: string): number {
    if (!this.isUsableReadableContent(text)) return 0;
    const lines = text.split('\n').filter(line => line.trim().length > 0).length;
    return text.length + lines * 80;
  }

  private isUsableReadableContent(text: string): boolean {
    if (!text || text.length < 30) return false;
    const compact = text.replace(/\s+/g, '');
    if (compact.includes('搜尋書名或作者') && compact.length < 200) return false;
    if (compact.includes('請輸入書名') && compact.length < 300) return false;
    if (compact.includes('请输入书名') && compact.length < 300) return false;
    return true;
  }

  private extractClassBlock(html: string, className: string): string {
    return this.extractAttrBlock(html, 'class', className);
  }

  private extractIdBlock(html: string, id: string): string {
    return this.extractAttrBlock(html, 'id', id);
  }

  private extractAttrBlock(html: string, attrName: string, attrValue: string): string {
    const re = new RegExp(`<([a-zA-Z][\\w-]*)([^>]*\\s${attrName}=["'][^"']*\\b` +
      `${this.escapeRegex(attrValue)}\\b[^"']*["'][^>]*)>`, 'i');
    const m = re.exec(html);
    if (!m) return '';
    const start = m.index;
    const tag = m[1];
    const tagRe = new RegExp(`<\\/?${this.escapeRegex(tag)}(?:\\s[^>]*)?>`, 'gi');
    tagRe.lastIndex = start;
    let depth = 0;
    let tm: RegExpExecArray | null;
    while ((tm = tagRe.exec(html)) !== null) {
      if (tm[0].startsWith('</')) {
        depth--;
        if (depth === 0) return html.substring(start, tagRe.lastIndex);
      } else if (!tm[0].endsWith('/>')) {
        depth++;
      }
    }
    return html.substring(start);
  }

  private extractTagBlock(html: string, tagName: string): string {
    if (!html || !tagName) return '';
    const tag = this.escapeRegex(tagName);
    const re = new RegExp(`<${tag}(?:\\s[^>]*)?>`, 'i');
    const m = re.exec(html);
    if (!m) return '';
    const start = m.index;
    const tagRe = new RegExp(`<\\/?${tag}(?:\\s[^>]*)?>`, 'gi');
    tagRe.lastIndex = start;
    let depth = 0;
    let tm: RegExpExecArray | null;
    while ((tm = tagRe.exec(html)) !== null) {
      if (tm[0].startsWith('</')) {
        depth--;
        if (depth === 0) return html.substring(start, tagRe.lastIndex);
      } else if (!tm[0].endsWith('/>')) {
        depth++;
      }
    }
    return html.substring(start);
  }

  private decodeHtmlEntities(value: string): string {
    return (value || '')
      .replace(/&#x([0-9a-fA-F]+);/g, (_: string, hex: string) => String.fromCharCode(parseInt(hex, 16)))
      .replace(/&#(\d+);/g, (_: string, num: string) => String.fromCharCode(parseInt(num, 10)))
      .replace(/&nbsp;/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&apos;/g, "'")
      .replace(/&#39;/g, "'");
  }

  private async normalizeReaderContent(source: BookSource, content: string, baseUrl: string,
    imageRuleValues: string[] = [], cancelled: () => boolean = (): boolean => false,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT): Promise<string> {
    const explicitImages = this.collectReaderImageUrls(imageRuleValues, baseUrl, true);
    if (explicitImages.length > 0) {
      return await this.materializeReaderImageMarkers(source,
        explicitImages.map((url: string): string => ReaderImageMarker.create(url)).join('\n\n'), cancelled,
        imageRequest);
    }

    let value = content || '';
    value = await this.inlineRemoteSvgControls(source, value, baseUrl, cancelled);
    value = this.convertReaderNativeActions(source, value, baseUrl);
    value = value.replace(/<(?:img|image)\b[^>]*>/gi, (tag: string): string => {
      const images = this.collectReaderImageUrls([tag], baseUrl, false);
      if (images.length === 0) return ' ';
      const icon = this.readerInlineIconSize(tag);
      return `\n\n${ReaderImageMarker.create(images[0], icon[0], icon[1])}\n\n`;
    });
    value = value.replace(/!\[[^\]]*\]\(([^)\s]+)(?:\s+["'][^"']*["'])?\)/g,
      (_all: string, rawUrl: string): string => {
        const url = this.normalizeReaderImageUrl(rawUrl, baseUrl, true);
        return url ? `\n\n${ReaderImageMarker.create(url)}\n\n` : ' ';
      });

    const lines: string[] = [];
    for (const rawLine of value.replace(/\r\n?/g, '\n').split('\n')) {
      const line = rawLine.trim();
      const imageUrl = this.normalizeReaderImageUrl(line, baseUrl, false);
      if (imageUrl && this.isLikelyReaderImageUrl(line)) {
        lines.push(ReaderImageMarker.create(imageUrl));
      } else {
        lines.push(rawLine);
      }
    }

    const normalized = lines.join('\n')
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/p>/gi, '\n\n')
      // Preserve block-level paragraph boundaries from div-based chapter HTML.
      .replace(/<\/div>/gi, '\n\n')
      .replace(/<[^>]+>/g, '')
      .replace(/&nbsp;/g, ' ')
      .replace(/[ \t]{2,}/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
    return await this.materializeReaderImageMarkers(source, ReaderActionMarker.limit(normalized), cancelled,
      imageRequest);
  }

  private convertReaderNativeActions(_source: BookSource, content: string, baseUrl: string): string {
    if (!content) return content;
    let value = this.convertReaderNoteActions(content, baseUrl);
    value = this.convertReaderImageScriptActions(value);
    value = value.replace(/<p\b[^>]*>\s*<img\b([^>]*\bident\s*=\s*["'][^"']+["'][^>]*)\/?\s*>\s*<\/p>/gi,
      (_all: string, attrs: string): string => {
        const identMatch = /\bident\s*=\s*["']([^"']+)["']/i.exec(attrs || '');
        const url = this.decodeHtmlEntities(identMatch && identMatch[1] ? identMatch[1] : '');
        const marker = ReaderActionMarker.create('神评论', url, '神评论');
        return marker ? `${marker}\n` : '';
      });
    // One paragraph only: neither side may run past a <p>/<div> boundary. A source that rewrites
    // `<p>甲</p><p>乙<comment/></p>` into `<div rs-native>甲</p><p>乙<comment></div></p>` would otherwise have the
    // div's closing tag eaten here, and the rs-native pass below would then pair that div with the next
    // paragraph's end and carry the bubble off after it.
    value = value.replace(new RegExp('<p\\b[^>]*>((?:(?!<\\/?(?:p|div)\\b)[\\s\\S])*?)<comment\\b([^>]*)\\/?>' +
      '((?:(?!<\\/?(?:p|div)\\b)[\\s\\S])*?)<\\/p>', 'gi'),
      (_all: string, before: string, attrs: string, after: string): string => {
        const text = this.decodeHtmlEntities(`${before || ''}${after || ''}`.replace(/<[^>]+>/g, '')).trim();
        const marker = this.readerActionMarkerFromCommentAttributes(attrs || '');
        return `${text}${marker}\n`;
      });
    if (!/<(?:div|span)\b[^>]*\brs-native\b/i.test(value)) return value;
    return value.replace(/<(div|span)\b[^>]*\brs-native\b[^>]*>([\s\S]*?)<\/\1>/gi,
      (_all: string, _tagName: string, inner: string): string => {
        // Clickable images inside the paragraph (hot-comment cards) were already turned into
        // action markers; keep them after the paragraph and its comment bubble. A count bubble that is
        // already a marker belongs to the text before it and stays where it is.
        const cards: string[] = [];
        let rest = inner || '';
        let card = ReaderActionMarker.findFirst(rest);
        while (card) {
          if (/^(?:热评|章评|神评论)$/.test(card.data.title || '')) {
            cards.push(card.marker);
            rest = rest.substring(0, card.start) + rest.substring(card.end);
            card = ReaderActionMarker.findFirst(rest, card.start);
          } else {
            card = ReaderActionMarker.findFirst(rest, card.end);
          }
        }
        const comment = /<comment\b([^>]*)>/i.exec(rest);
        // The block can hold more than one paragraph (see above); their boundaries stay line breaks and the
        // bubble follows the last one, the paragraph it was written into.
        const text = this.decodeHtmlEntities(rest.replace(/<comment\b[^>]*>/gi, '')
          .replace(/<\/p>|<br\s*\/?>|<p\b[^>]*>/gi, '\n')
          .replace(/<[^>]+>/g, '')).replace(/[^\S\n]*\n\s*/g, '\n').trim();
        const marker = comment ? this.readerActionMarkerFromCommentAttributes(comment[1] || '') : '';
        const lines = cards.map((item: string): string => `${item}\n`).join('');
        if (!text && !marker) return lines;
        return `${text}${marker}\n${lines}`;
      });
  }

  /**
   * `<note label="神评论" ident="/path" text="…"></note>` is an inline comment card of iOS-style readers.
   * Turn it into a reader action that opens `ident`. Attribute values are matched quote-aware: a server
   * that wraps every line in `<div rs-native>` can split a multi-line `text` across two of those divs,
   * so the whole tag must go before the rs-native pass or its halves leak into the text. A note without
   * a usable address is dropped.
   */
  private convertReaderNoteActions(content: string, baseUrl: string): string {
    if (!/<note\b/i.test(content || '')) return content;
    return content.replace(/<note\b((?:[^>"']|"[^"]*"|'[^']*')*)>(?:\s*<\/note>)?/gi,
      (_all: string, attrs: string): string => {
        const attr = (name: string): string => {
          const match = new RegExp(`\\b${name}\\s*=\\s*(["'])([\\s\\S]*?)\\1`, 'i').exec(attrs || '');
          return this.decodeHtmlEntities(match && match[2] ? match[2] : '').trim();
        };
        const url = BookUrlResolver.resolve(attr('ident'), baseUrl || '');
        if (!/^https?:\/\//i.test(url)) return '';
        const wording = attr('label');
        const kind = /本章说|章评|章末/.test(wording) ? '章评' : (/热评|神评/.test(wording) ? '热评' : '段评');
        // The note's text is the comment itself (or the chapter card's wording); the reader can show it as a card.
        const marker = ReaderActionMarker.create(kind, url, kind, attr('text'));
        return marker ? `${marker}\n` : '';
      });
  }

  /**
   * Android-style Legado sources can render a clickable data-image whose trailing source options
   * contain a click/js expression. Convert that expression into a deferred reader action. The
   * expression is executed only after the user taps it, in the same bounded source runtime.
   */
  private convertReaderImageScriptActions(content: string): string {
    return (content || '').replace(/<img\b[^>]*>/gi, (tag: string, offset: number, whole: string): string => {
      const clickMarker = this.readerActionMarkerFromClickableImage(tag);
      if (clickMarker) return this.readerActionLine(clickMarker);
      const data = /data:image\/[A-Za-z0-9.+-]+;base64,([A-Za-z0-9+/=]+),(\{[\s\S]*\})/i.exec(tag);
      if (!data || !data[2]) {
        const remote = this.readerRemoteBubbleAction(tag, offset, whole);
        return remote === null ? tag : remote;
      }
      const action = this.readerImageOptionString(data[2], 'click') ||
        this.readerImageOptionString(data[2], 'js');
      if (!action) return tag;
      // Chapter-tail cards mark themselves with a distinct marker id or say so on the card
      // (本章说); hot-comment cards say 热评/神评. Only the remaining count bubbles are paragraph
      // comments — a card's number is a like count, not a comment count.
      const texts = this.readerDataImageTexts(data[1] || '');
      const wording = this.readerDataImageText(texts);
      const isChapterTail = this.readerImageOptionString(data[2], 'marker').startsWith('xyCommentTail') ||
        /本章说|章评|章末/.test(wording);
      const isHot = !isChapterTail && (/热评|神评/.test(wording) || this.readerDataImageIsCard(texts,
        this.readerImageOptionString(data[2], 'style'), this.readerDataImageIsWide(data[1] || '')));
      const count = isChapterTail || isHot ? '' : this.readerDataImageLabel(texts);
      const kind = isChapterTail ? '章评' : (isHot ? '热评' : '段评');
      const label = count ? `段评 ${count}` : kind;
      const hot = isHot ? this.readerDataImageHot(texts) : ['', ''];
      // 本章说卡面拆成条数与那一条评论；卡面上的数字含义因书源而异，不当点赞数。
      const chapter = isChapterTail ? this.readerDataImageChapter(texts) : new ReaderDataImageChapter();
      const marker = isChapterTail ?
        ReaderActionMarker.createSourceScript(label, action, kind, chapter.text || chapter.count, '', chapter.count,
          chapter.hots()) :
        ReaderActionMarker.createSourceScript(label, action, kind, hot[0], hot[1]);
      // This data-image is an interaction control, not正文 artwork. If its imported click script exceeds the
      // bounded action budget, drop the control instead of passing the enormous base64/options tag into the
      // ordinary image pipeline (the latter can exhaust memory while opening the chapter).
      if (!marker) return '';
      // An inline-style (TEXT) bubble with prose right after it sits at the start or in the middle of its
      // paragraph. Android draws it in place; breaking the line there would leave the bubble alone on a line.
      const inline = /^text$/i.test(this.readerImageOptionString(data[2], 'style')) &&
        /^[^\S\n]*[^\s<]/.test(whole.substring(offset + tag.length, offset + tag.length + 16));
      return this.readerActionLine(marker, inline);
    });
  }

  /**
   * Text that replaces a converted comment control. A count bubble stays at the end of its paragraph (or, when
   * `inline`, exactly where the source put it); a card (热评、本章说) always gets a line of its own, even when
   * the source put it inside the paragraph.
   */
  private readerActionLine(marker: string, inline: boolean = false): string {
    const data = ReaderActionMarker.parse(marker);
    const card = !!data && /^(?:热评|章评)$/.test(data.title || '');
    if (card) return `\n${marker}\n`;
    return inline ? marker : `${marker}\n`;
  }

  /**
   * A paragraph-comment badge served by the source's own server:
   * `<img src='https://…/bubble.svg?…&n=12,{"click":"…","style":"text"}'>`. It is the same control as the
   * data-image bubble, only fetched remotely, so it becomes the same 段评 action instead of a picture: drawn as one,
   * the SVG's declared size stretched it over half a page and its `<text>` count did not render. The count is the
   * number the source appended to the address. Returns null when the tag is no such badge, '' when its script
   * exceeds the action budget (the control is dropped, as for data-image bubbles).
   */
  private readerRemoteBubbleAction(tag: string, offset: number, whole: string): string | null {
    const value = this.decodeHtmlEntities(this.findReaderImageAttribute(tag)).trim();
    if (!value || /^data:/i.test(value)) return null;
    const optionIndex = this.readerImageOptionIndex(value);
    if (optionIndex < 0) return null;
    const options = value.substring(optionIndex + 1).trim();
    if (!/^text$/i.test(this.readerImageOptionString(options, 'style'))) return null;
    const action = this.readerImageOptionString(options, 'click') || this.readerImageOptionString(options, 'js');
    if (!action) return null;
    const count = /[=\/](\d{1,7})$/.exec(value.substring(0, optionIndex).trim());
    const marker = ReaderActionMarker.createSourceScript(count ? `段评 ${count[1]}` : '段评', action, '段评');
    if (!marker) return '';
    const inline = /^[^\S\n]*[^\s<]/.test(whole.substring(offset + tag.length, offset + tag.length + 16));
    return this.readerActionLine(marker, inline);
  }

  /**
   * Layout size (vp) for an image that is an icon in the line rather than an illustration: a `style:"text"` image
   * the source draws inside the text, or one sized at most 64×64 px by its own attributes or inline style. Without
   * a size the paginator treats an image as a full-page illustration, so a stray badge took half a page.
   */
  private readerInlineIconSize(tag: string): number[] {
    const value = this.decodeHtmlEntities(this.findReaderImageAttribute(tag)).trim();
    const optionIndex = this.readerImageOptionIndex(value);
    if (optionIndex >= 0 && /^text$/i.test(this.readerImageOptionString(value.substring(optionIndex + 1).trim(),
      'style'))) {
      return [WebBookService.INLINE_ICON_VP, WebBookService.INLINE_ICON_VP];
    }
    const length = (name: string): number => {
      const css = new RegExp(`(?:^|[;\\s"'])${name}\\s*:\\s*(\\d+(?:\\.\\d+)?)px`, 'i')
        .exec(/\bstyle\s*=\s*(["'])([\s\S]*?)\1/i.exec(tag)?.[2] || '');
      const attr = new RegExp(`\\s${name}\\s*=\\s*["']?(\\d+(?:\\.\\d+)?)(?:px)?["']?(?=[\\s/>])`, 'i').exec(tag);
      return Number((css && css[1]) || (attr && attr[1]) || 0);
    };
    const width = length('width');
    const height = length('height');
    return width > 0 && height > 0 && width <= 64 && height <= 64 ? [Math.max(1, width), Math.max(1, height)] :
      [0, 0];
  }

  private static readonly INLINE_ICON_VP: number = 24;
  private static readonly REMOTE_SVG_CONTROL_LIMIT: number = 8;
  /** Remote control address → its SVG as base64, '' when the address served something else. */
  private static readonly remoteSvgControls: Map<string, string> = new Map<string, string>();

  /**
   * Clickable cards a source serves as remote SVGs (`<img src='https://…/hot.svg,{"click":"…","style":"full"}'>`:
   * hot comment, 本章说, author's words). Their words are SVG `<text>`, which does not render, so drawn as pictures
   * they were blank boxes. Fetch each one (at most a few per chapter) and, when it really is an SVG, inline it as
   * the data-image card it stands for; convertReaderImageScriptActions then reads its wording and turns it into the
   * matching card. Anything else, or a failed fetch, stays an ordinary image.
   */
  private async inlineRemoteSvgControls(source: BookSource, content: string, baseUrl: string,
    cancelled: () => boolean): Promise<string> {
    if (!/<img\b/i.test(content || '') || !/\b(?:click|js)\b/.test(content)) return content;
    const pending = new Map<string, string[]>();
    const urls: string[] = [];
    for (const tag of content.match(/<img\b[^>]*>/gi) || []) {
      if (pending.has(tag)) continue;
      const value = this.decodeHtmlEntities(this.findReaderImageAttribute(tag)).trim();
      if (!value || /^data:/i.test(value)) continue;
      const optionIndex = this.readerImageOptionIndex(value);
      if (optionIndex < 0) continue;
      const options = value.substring(optionIndex + 1).trim();
      // Badges (style text) need no fetch: readerRemoteBubbleAction reads their count from the address.
      if (/^text$/i.test(this.readerImageOptionString(options, 'style'))) continue;
      if (!this.readerImageOptionString(options, 'click') && !this.readerImageOptionString(options, 'js')) continue;
      const url = BookUrlResolver.resolve(value.substring(0, optionIndex).trim(), baseUrl);
      if (!/^https?:\/\//i.test(url)) continue;
      if (!urls.includes(url)) {
        if (urls.length >= WebBookService.REMOTE_SVG_CONTROL_LIMIT) continue;
        urls.push(url);
      }
      pending.set(tag, [url, options]);
    }
    if (pending.size === 0) return content;
    const svgs = new Map<string, string>();
    await Promise.all(urls.map(async (url: string): Promise<void> => {
      svgs.set(url, await this.fetchRemoteSvgControl(source, url));
    }));
    if (cancelled()) return content;
    return content.replace(/<img\b[^>]*>/gi, (tag: string): string => {
      const item = pending.get(tag);
      const encoded = item ? svgs.get(item[0]) || '' : '';
      if (!item || !encoded) return tag;
      // Entity-encode what would end the tag or its attribute; option reading decodes entities again.
      const options = item[1].replace(/&/g, '&amp;').replace(/'/g, '&#39;').replace(/</g, '&lt;')
        .replace(/>/g, '&gt;');
      return `<img src='data:image/svg+xml;base64,${encoded},${options}'/>`;
    });
  }

  private async fetchRemoteSvgControl(source: BookSource, url: string): Promise<string> {
    const cached = WebBookService.remoteSvgControls.get(url);
    if (cached !== undefined) return cached;
    try {
      const analyzer = new AnalyzeUrl(source, this.http);
      analyzer.parse(url);
      const response = await this.http.execute({
        ...analyzer.buildRequest(),
        connectTimeout: 5000,
        readTimeout: 8000,
        maxResponseBytes: 256 * 1024
      });
      if (!response.success) return '';
      const body = (response.body || '').trim();
      const isSvg = /^(?:<\?xml[^>]*>\s*)?(?:<!--[\s\S]*?-->\s*)*(?:<!DOCTYPE[^>]*>\s*)?<svg\b/i.test(body) &&
        /<\/svg>$/i.test(body);
      const encoded = isSvg ? new util.Base64Helper().encodeToStringSync(new util.TextEncoder().encodeInto(body)) : '';
      if (WebBookService.remoteSvgControls.size >= 128) {
        const oldest = WebBookService.remoteSvgControls.keys().next().value as string;
        WebBookService.remoteSvgControls.delete(oldest);
      }
      WebBookService.remoteSvgControls.set(url, encoded);
      return encoded;
    } catch (_) {
      return '';
    }
  }

  /**
   * Read one string option from the trailing source options of a data-image tag. The options are
   * JSON whose string values may embed quote characters escaped as `\"` (Legado sources quote
   * URLs inside the click expression), so a naive "read until the next quote" scan truncates the
   * script mid-expression. Parse as JSON first, then fall back to an escape-aware scan.
   */
  private readerImageOptionString(optionsText: string, key: string): string {
    const value = String(optionsText || '');
    if (!value) return '';
    try {
      const parsed = JSON.parse(value) as Record<string, Object> | null;
      const direct = parsed ? parsed[key] : '';
      if (typeof direct === 'string' && direct.trim()) {
        return this.decodeHtmlEntities(direct).trim();
      }
    } catch (_) {
    }
    const escapedKey = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const head = new RegExp(`["']${escapedKey}["']\\s*:\\s*(["'])`, 'i').exec(value);
    if (!head) return '';
    const quote = head[1];
    let collected = '';
    for (let index = head.index + head[0].length; index < value.length; index++) {
      const char = value.charAt(index);
      if (char === '\\') {
        collected += char;
        if (index + 1 < value.length) collected += value.charAt(index + 1);
        index++;
        continue;
      }
      if (char === quote) break;
      collected += char;
    }
    // The scanned value is a string-literal body: resolve JSON/JS escapes such as \" before use.
    try {
      collected = JSON.parse(`"${collected}"`) as string;
    } catch (_) {
    }
    return this.decodeHtmlEntities(collected).trim();
  }

  /**
   * Every `<text>` of a data-URI SVG, nested `<tspan>` flattened, entities decoded and whitespace folded
   * (at most 24), followed by the text of any `<foreignObject>`. Some cards split one label across tspans,
   * which a plain `<text>…</text>` match misses; a long comment wrapped into one tspan per line runs to
   * thousands of characters of markup, so the element length is bounded generously.
   */
  private readerDataImageTexts(encoded: string): string[] {
    try {
      const bytes = new util.Base64Helper().decodeSync(encoded || '');
      const svg = util.TextDecoder.create('utf-8').decodeWithStream(bytes, { stream: false });
      const found = (svg.match(/<text\b[^>]*>[\s\S]{0,8000}?<\/text>/gi) || []).slice(0, 48)
        .concat((svg.match(/<foreignObject\b[^>]*>[\s\S]{0,8000}?<\/foreignObject>/gi) || []).slice(0, 4));
      return found.map((item: string): string => this.decodeHtmlEntities(item.replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim())
        .filter((text: string): boolean => !!text);
    } catch (_) {
      return [];
    }
  }

  /**
   * Whether a data-URI SVG is drawn as a wide strip (at least three times as wide as tall, by its viewBox or
   * width/height). Count bubbles are small and roughly square; a strip is a comment card even when none of its
   * words could be read (drawn as paths or pictures).
   */
  private readerDataImageIsWide(encoded: string): boolean {
    try {
      const bytes = new util.Base64Helper().decodeSync(encoded || '');
      const svg = util.TextDecoder.create('utf-8').decodeWithStream(bytes, { stream: false });
      const root = /<svg\b[^>]*>/i.exec(svg);
      if (!root) return false;
      const numbers = (text: string): number[] => (text.match(/-?\d+(?:\.\d+)?/g) || [])
        .map((item: string): number => Number(item));
      const box = /\bviewBox\s*=\s*["']([^"']*)["']/i.exec(root[0]);
      const boxValues = box ? numbers(box[1]) : [];
      const widthAttr = /\bwidth\s*=\s*["']([^"'%]*)["']/i.exec(root[0]);
      const heightAttr = /\bheight\s*=\s*["']([^"'%]*)["']/i.exec(root[0]);
      const width = boxValues.length === 4 ? boxValues[2] : (widthAttr ? numbers(widthAttr[1])[0] || 0 : 0);
      const height = boxValues.length === 4 ? boxValues[3] : (heightAttr ? numbers(heightAttr[1])[0] || 0 : 0);
      return width > 0 && height > 0 && width >= height * 3;
    } catch (_) {
      return false;
    }
  }

  /** The comment count drawn on a bubble: its first bare number. */
  private readerDataImageLabel(texts: string[]): string {
    for (const text of texts) {
      if (/^(?:\d+|99\+)$/.test(text)) return text;
    }
    return '';
  }

  /**
   * A comment card rather than a count bubble. Cards are drawn full width, or carry words — a nickname or the
   * comment itself — while a count bubble shows only its number (sometimes with 段评/评论/条). A card's number is
   * a like count; reading it as a paragraph-comment count put a stray bubble on its own line under the paragraph.
   */
  private readerDataImageIsCard(texts: string[], style: string, wide: boolean = false): boolean {
    if (wide || /^(?:FULL|BLOCK|CARD)$/i.test((style || '').trim())) return true;
    return texts.some((text: string): boolean => text
      .replace(/\d+(?:\.\d+)?[kKwW万千]?\+?|段评|评论|条|[\s，。！？、：；“”‘’"'.,!?:;()（）〈〉《》<>›»«…·\-—_|\/\\]/g, '')
      .length >= 2);
  }

  /** The first few labels of a card, joined; used to name its action. */
  private readerDataImageText(texts: string[]): string {
    return texts.slice(0, 4).join(' ');
  }

  /**
   * Comment text and like count of a hot-comment SVG card: every `<text>` except the 神评/热评 tag; a trailing
   * bare number is the like count. A 本章说 card gives its wording (such as “76条评论”). Returns [text, likes].
   */
  private readerDataImageHot(texts: string[]): string[] {
    const parts = texts.map((text: string): string => text.replace(/[\s〉›>»]+$/, '').trim())
      .filter((text: string): boolean => !!text && !/^(?:神评论?|热评|热门评论|精彩评论|本章说|章评)$/.test(text));
    let likes = '';
    if (parts.length > 1 && /^(?:\d+(?:\.\d+)?[kKwW万千]?\+?|99\+)$/.test(parts[parts.length - 1])) {
      likes = parts.pop() as string;
    }
    // Lines of one wrapped comment join directly; a short leading part (a nickname) keeps a space.
    let text = '';
    for (const part of parts) {
      text += text && text.length < 8 && !/[，。！？：,.!?:]$/.test(text) ? ` ${part}` : part;
    }
    return [text, likes];
  }

  /**
   * A 本章说 SVG card split into its parts: the comment count (“79 条评论” → “79条评论”) for the card's title row,
   * and the comments it shows. A card listing several comments draws each as nickname, a bare number in a pill,
   * then the comment's wrapped lines, so a short line followed by a bare number starts the next comment. A card
   * with no such numbers shows one comment: a short first line is the nickname, the remaining lines its text.
   * Numbers on these cards mean different things per source, so none is read as a like count.
   */
  private readerDataImageChapter(texts: string[]): ReaderDataImageChapter {
    const found = new ReaderDataImageChapter();
    const parts: string[] = [];
    const numbers: boolean[] = [];
    for (const raw of texts) {
      const text = raw.replace(/^(?:本章说|章评|章末评论)\s*/, '').replace(/[\s〉›>»]+$/, '').trim();
      if (!text) continue;
      const count = /^(?:共\s*)?(\d+(?:\.\d+)?[万wWkK千]?\+?)\s*(?:条评论|条|评论)$/.exec(text);
      if (count && !found.count) {
        found.count = `${count[1]}条评论`;
        continue;
      }
      parts.push(text);
      numbers.push(/^(?:\d+(?:\.\d+)?[kKwW万千]?\+?|99\+)$/.test(text));
    }
    const nickname = (text: string, limit: number = 16): boolean => text.length <= limit &&
      !/[，。！？：；,.!?:;…]$/.test(text);
    // A line followed by a bare number is already a strong sign of a nickname, so allow longer names there:
    // 起点's default “书友” + 15 digits is 17 characters and used to merge into the comment.
    const headsAt = (i: number): boolean => !numbers[i] && i + 1 < parts.length && numbers[i + 1] &&
      nickname(parts[i], 24);
    let listed = false;
    for (let i = 0; i < parts.length; i++) {
      if (headsAt(i)) {
        listed = true;
        break;
      }
    }
    if (listed) {
      let current: ReaderActionHot | null = null;
      for (let i = 0; i < parts.length; i++) {
        if (headsAt(i)) {
          current = new ReaderActionHot();
          current.user = parts[i];
          found.items.push(current);
          i++;
          continue;
        }
        if (numbers[i]) continue;
        if (!current) {
          current = new ReaderActionHot();
          found.items.push(current);
        }
        current.text += parts[i];
      }
      return found;
    }
    const lines = parts.filter((_: string, i: number): boolean => !numbers[i]);
    const hot = new ReaderActionHot();
    if (lines.length >= 2 && nickname(lines[0])) {
      hot.user = lines.shift() as string;
    }
    hot.text = lines.join('');
    if (hot.text) found.items.push(hot);
    return found;
  }

  /**
   * iOS-style Legado markup puts the action on the image itself:
   * `<img src="data:image/svg+xml;base64,…" onClick="java.startBrowser('url')"/>` (hot-comment and
   * chapter-comment cards). Turn the card into a reader action that opens the page; the label comes
   * from the card's own wording. Images without such an action are left to the image pipeline.
   */
  private readerActionMarkerFromClickableImage(tag: string): string {
    const press = /\b(?:onPress|onClick)\s*=\s*(["'])([\s\S]*?)\1/i.exec(tag || '');
    if (!press) return '';
    const action = /java\.(?:showReadingBrowser|startBrowserDp|startBrowser|showBrowser)\(\s*(["'])([\s\S]*?)\1/i
      .exec(this.decodeHtmlEntities(press[2] || ''));
    const url = action && action[2] ? action[2] : '';
    if (!/^https?:\/\//i.test(url)) return '';
    // Only generated SVG cards are controls; a real picture with a link stays a picture.
    const svg = /\bsrc\s*=\s*["']data:image\/svg\+xml;base64,([A-Za-z0-9+/=]+)/i.exec(tag);
    if (!svg) return '';
    const texts = this.readerDataImageTexts(svg[1] || '');
    const wording = this.readerDataImageText(texts);
    const count = this.readerDataImageLabel(texts);
    const card = /热评|神评/.test(wording) ||
      this.readerDataImageIsCard(texts, '', this.readerDataImageIsWide(svg[1] || ''));
    const label = /本章说|章评|章末/.test(wording) ? '章评' : (card ? '热评' : (count ? `段评 ${count}` : '评论'));
    if (label === '章评') {
      const chapter = this.readerDataImageChapter(texts);
      return ReaderActionMarker.create(label, url, '章评', chapter.text || chapter.count, '', chapter.count,
        chapter.hots());
    }
    const hot = label === '热评' ? this.readerDataImageHot(texts) : ['', ''];
    return ReaderActionMarker.create(label, url, label === '热评' ? '热评' : '段评', hot[0], hot[1]);
  }

  private readerActionMarkerFromCommentAttributes(attrs: string): string {
    const countMatch = /\bcount\s*=\s*["']([^"']*)["']/i.exec(attrs || '');
    const identMatch = /\bident\s*=\s*["']([^"']*)["']/i.exec(attrs || '');
    const pressMatch = /\b(?:onPress|onClick|click)\s*=\s*(["'])([\s\S]*?)\1/i.exec(attrs || '');
    const actionMatch = pressMatch ?
      /java\.(?:showReadingBrowser|startBrowserDp|startBrowser|showBrowser)\(\s*(["'])([\s\S]*?)\1(?:\s*,\s*(["'])([\s\S]*?)\3)?/i.exec(pressMatch[2]) : null;
    const url = this.decodeHtmlEntities(actionMatch && actionMatch[2] ? actionMatch[2] :
      (identMatch && identMatch[1] ? identMatch[1] : ''));
    if (!url) return '';
    const rawTitle = this.decodeHtmlEntities(actionMatch && actionMatch[4] ? actionMatch[4] : '');
    const count = this.decodeHtmlEntities(countMatch && countMatch[1] ? countMatch[1] : '');
    // `<comment>` is the paragraph-comment tag of Legado-compatible readers, whatever the page's path.
    const title = rawTitle ? `段评 · ${rawTitle}` : '段评';
    const label = count ? `段评 ${count}` : '段评';
    return ReaderActionMarker.create(label, url, title);
  }

  private async materializeReaderImageMarkers(source: BookSource, content: string,
    cancelled: () => boolean = (): boolean => false,
    imageRequest: ReaderImageRequest = ReaderImageRequest.DEFAULT): Promise<string> {
    if (!content || !content.includes(ReaderImageMarker.PREFIX)) return content;
    if (cancelled()) throw new Error(HttpClient.CANCELLED_ERROR);
    // The app owns visible-image scheduling and source-bound decoding.
    if (SourceEngineHost.readerImagesDeferred(source)) return content;
    // The encoded source never contains "|" (encodeURIComponent escapes it), so a size given at marker creation
    // (an inline icon, see readerInlineIconSize) is captured apart and carried onto the processed marker.
    const pattern = new RegExp(`${this.escapeRegex(ReaderImageMarker.PREFIX)}([^\\]|]+)(?:\\|(\\d{1,6})x(\\d{1,6}))?` +
      `${this.escapeRegex(ReaderImageMarker.SUFFIX)}`, 'g');
    const values: string[] = [];
    let match: RegExpExecArray | null;
    while ((match = pattern.exec(content)) !== null) {
      try {
        const raw = decodeURIComponent(match[1]);
        if (raw && !values.includes(raw)) values.push(raw);
      } catch (_) {
      }
    }
    if (values.length === 0) return content;
    let failed = 0;
    const started = Date.now();
    const startedAs = imageRequest.priority() < ReaderImageScheduler.BACKGROUND ? '当前章' : '后台';
    let firstDoneMs = -1;
    let cacheHits = 0;
    let downloadMs = 0;
    let scriptMs = 0;
    let decryptMs = 0;
    // 一张图下载或解密失败只影响这一张：原因写进它的标记由阅读器显示，其余图片照常显示。
    const processImage = async (value: string, index: number, stop: () => boolean): Promise<string> => {
      if (stop()) throw new Error(HttpClient.CANCELLED_ERROR);
      const timing = new ComicImageTiming();
      let result: string;
      try {
        result = await ComicImagePipeline.materialize(this.http, source, value, true, stop, index, timing) || value;
      } catch (e) {
        const message = (e as Error)?.message || String(e);
        if (stop() || message === HttpClient.CANCELLED_ERROR) throw e as Error;
        failed++;
        console.warn(`[ReaderImage] 第 ${index + 1} 张图片处理失败: ${message}`);
        result = ReaderImageMarker.failureSource(message);
      }
      imageRequest.hold(result);
      if (firstDoneMs < 0) firstDoneMs = Date.now() - started;
      if (timing.cacheHit) cacheHits++;
      downloadMs += timing.downloadMs;
      scriptMs += timing.scriptMs;
      decryptMs += timing.decryptMs;
      return result;
    };
    const report = (mode: string): void => {
      console.info(`[ReaderImageTiming] 本章 ${values.length} 张（${mode}，开始时为${startedAs}）：` +
        `首张完成 ${firstDoneMs}ms，全部完成 ${Date.now() - started}ms，缓存命中 ${cacheHits} 张，失败 ${failed} 张；` +
        `累计 下载 ${downloadMs}ms 脚本(含排队) ${scriptMs}ms 解密 ${decryptMs}ms`);
      if (failed > 0) console.warn(`[ReaderImage] 本章 ${values.length} 张图片中 ${failed} 张未能显示`);
    };

    if (imageRequest.deferred) {
      // 渐进：图片全部交给后台，正文先带着待加载标记返回；屏幕上的图片排在最前。
      const stop = imageRequest.deferredCancelled;
      const jobs = values.map((value: string, index: number): Promise<void> =>
        ReaderImageResults.load(value, (): Promise<string> => ReaderImageScheduler.run(
          (): number => ReaderImageResults.priority(value, imageRequest.priority),
          stop, (): Promise<string> => processImage(value, index, stop))));
      Promise.all(jobs).then((): void => {
        if (!stop()) report('渐进');
      });
      return content.replace(pattern, (_all: string, encoded: string, width?: string, height?: string): string => {
        try {
          return ReaderImageMarker.create(ReaderImageMarker.pendingSource(decodeURIComponent(encoded)),
            Number(width || 0), Number(height || 0));
        } catch (_) {
          return _all;
        }
      });
    }

    // 整章：图片一次交给全局调度，按顺序排队，全部处理完才返回正文。
    const resolved: Record<string, string> = {};
    await Promise.all(values.map((value: string, index: number): Promise<void> =>
      ReaderImageScheduler.run(imageRequest.priority, cancelled, async (): Promise<void> => {
        resolved[value] = await processImage(value, index, cancelled);
      })));
    report('整章');
    return content.replace(pattern, (_all: string, encoded: string, width?: string, height?: string): string => {
      try {
        const raw = decodeURIComponent(encoded);
        return ReaderImageDimensions.marker(resolved[raw] || raw, Number(width || 0), Number(height || 0));
      } catch (_) {
        return _all;
      }
    });
  }

  private collectReaderImageUrls(values: string[], baseUrl: string, trustPlainValue: boolean): string[] {
    const result: string[] = [];
    const seen = new Set<string>();
    for (const rawValue of values) {
      const value = this.decodeHtmlEntities(rawValue || '').trim();
      if (!value) continue;
      const tags = value.match(/<(?:img|image|source|object)\b[^>]*>/gi) || [];
      for (const tag of tags) {
        const attrValue = this.findReaderImageAttribute(tag);
        this.appendReaderImageUrl(result, seen, attrValue, baseUrl, true);
      }
      const markdown = /!\[[^\]]*\]\(([^)\s]+)(?:\s+["'][^"']*["'])?\)/g;
      let markdownMatch: RegExpExecArray | null;
      while ((markdownMatch = markdown.exec(value)) !== null) {
        this.appendReaderImageUrl(result, seen, markdownMatch[1], baseUrl, true);
      }
      if (tags.length === 0 && trustPlainValue) {
        const parts = this.splitReaderImageRuleValue(value);
        for (const part of parts) {
          this.appendReaderImageUrl(result, seen, part, baseUrl, true);
        }
      }
    }
    return result;
  }

  private appendReaderImageUrl(result: string[], seen: Set<string>, rawUrl: string, baseUrl: string,
    trustValue: boolean): void {
    const url = this.normalizeReaderImageUrl(rawUrl, baseUrl, trustValue);
    if (!url || seen.has(url)) return;
    seen.add(url);
    result.push(url);
  }

  private findReaderImageAttribute(tag: string): string {
    const protectedSource = /(?:^|\s)(?:src|data-r-src|data-src)\s*=\s*["']([\s\S]*,\s*\{[\s\S]*\})["']/i.exec(tag);
    if (protectedSource && protectedSource[1]) return protectedSource[1];
    const names = ['data-original', 'data-src', 'data-url', 'data-lazy-src', 'data-echo', 'src',
      'data-r-src', 'xlink:href', 'href', 'srcset'];
    for (const name of names) {
      const escaped = name.replace(':', '\\:');
      const quoted = new RegExp(`(?:^|\\s)${escaped}\\s*=\\s*["']([^"']+)["']`, 'i').exec(tag);
      if (quoted && quoted[1]) return name === 'srcset' ? quoted[1].split(',')[0].trim().split(/\s+/)[0] : quoted[1];
      const unquoted = new RegExp(`(?:^|\\s)${escaped}\\s*=\\s*([^\\s>]+)`, 'i').exec(tag);
      if (unquoted && unquoted[1]) return name === 'srcset' ? unquoted[1].split(',')[0].trim().split(/\s+/)[0] : unquoted[1];
    }
    return '';
  }

  private splitReaderImageRuleValue(value: string): string[] {
    const trimmed = value.trim().replace(/^\[|\]$/g, '');
    if (!trimmed) return [];
    return trimmed.split(/(?:\r?\n|\|\||,\s*(?=["']?(?:https?:|\/|\.\.?\/)))/)
      .map((item: string): string => item.trim().replace(/^['"]|['"]$/g, ''))
      .filter((item: string): boolean => item.length > 0);
  }

  private normalizeReaderImageUrl(rawUrl: string, baseUrl: string, trustValue: boolean): string {
    let value = this.decodeHtmlEntities(rawUrl || '').trim()
      .replace(/^url\(\s*|\s*\)$/gi, '')
      .replace(/^['"]|['"]$/g, '');
    if (!value || /^(?:javascript:|about:|#)/i.test(value)) return '';
    const optionIndex = this.readerImageOptionIndex(value);
    const options = optionIndex >= 0 ? value.substring(optionIndex) : '';
    if (optionIndex >= 0) value = value.substring(0, optionIndex).trim();
    if (!trustValue && !this.isLikelyReaderImageUrl(value)) return '';
    if (/^data:image\//i.test(value)) return value;
    if (/^(?:https?:)?\/\//i.test(value) || /^\.?\.?\//.test(value)) {
      const resolved = BookUrlResolver.resolve(value, baseUrl);
      return resolved ? `${resolved}${options}` : '';
    }
    if (trustValue && !/\s/.test(value) && !value.startsWith('<') && !value.startsWith('{')) {
      const resolved = BookUrlResolver.resolve(value, baseUrl);
      return resolved ? `${resolved}${options}` : '';
    }
    return '';
  }

  private readerImageOptionIndex(value: string): number {
    for (let index = value.length - 1; index >= 0; index--) {
      if (value.charAt(index) !== ',') continue;
      const tail = value.substring(index + 1).trim();
      if (tail.startsWith('{') && tail.endsWith('}')) return index;
    }
    return -1;
  }

  private isLikelyReaderImageUrl(value: string): boolean {
    const clean = (value || '').trim();
    return /^data:image\//i.test(clean) ||
      /\.(?:avif|bmp|gif|jpe?g|png|svg|webp)(?:[?#].*)?$/i.test(clean);
  }

  private escapeRegex(value: string): string {
    return (value || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  }

  private applyContentReplaceRule(content: string, replaceRule: string, ctx: RuleContext,
    chapter: BookChapter, debugContext: BookSourceDebugContext | null = null): string {
    if (!content) return content;
    let value = content
      .replace(/<\/p>\s*<p/gi, '</p>\n<p')
      .replace(/<br\s*\/?>/gi, (match: string) => `${match}\n`);
    const beforeReplace = value;
    if (!replaceRule) {
      if (debugContext) debugContext.recordContentReplaceComparison(beforeReplace, value);
      return value;
    }
    const jsIndex = replaceRule.indexOf('@js:');
    const regexPart = (jsIndex >= 0 ? replaceRule.substring(0, jsIndex) : replaceRule).trim();
    const jsPart = jsIndex >= 0 ? replaceRule.substring(jsIndex + 4).trim() : '';
    if (regexPart) {
      let pattern = '';
      let replacement = '';
      if (regexPart.startsWith('##')) {
        pattern = regexPart.substring(2);
      } else {
        const delimiter = this.findUnescapedDoubleHash(regexPart);
        if (delimiter >= 0) {
          pattern = regexPart.substring(0, delimiter);
          replacement = regexPart.substring(delimiter + 2);
        } else {
          pattern = regexPart;
        }
      }
      pattern = this.expandRuleTemplate(pattern.replace(/\\##/g, '##'), ctx);
      replacement = this.expandRuleTemplate(replacement.replace(/\\##/g, '##'), ctx);
      if (pattern) {
        try {
          // 书源的正文替换净化沿用 Android 的 Java 正则方言。
          value = value.replace(JavaRegexCompat.compile(pattern, 'g'),
            JavaRegexCompat.convertReplacement(replacement));
        } catch (_) {
        }
      }
    }
    if (jsPart) {
      const env = new ScriptEngineContext();
      env.content = value;
      env.baseUrl = chapter.url;
      env.ctx = ctx;
      const result = new ScriptEngine(new JsRuntime()).evalResultJs(jsPart, value, env);
      if (result.handled) value = result.value;
    }
    if (debugContext) debugContext.recordContentReplaceComparison(beforeReplace, value);
    return value;
  }

  private findUnescapedDoubleHash(value: string): number {
    for (let i = 0; i < value.length - 1; i++) {
      if (value.charAt(i) === '#' && value.charAt(i + 1) === '#' && value.charAt(i - 1) !== '\\') {
        return i;
      }
    }
    return -1;
  }

  private expandRuleTemplate(value: string, ctx: RuleContext): string {
    return (value || '').replace(/\{\{\s*([^}]+?)\s*\}\}/g, (_: string, key: string) => {
      return ctx.get(key.trim());
    });
  }

  private async runStageRule(source: BookSource, book: Book, rawRule: string, content: string,
    baseUrl: string, stage: string, chapter: BookChapter | null = null,
    variables: Record<string, string> = {}, debugContext: BookSourceDebugContext | null = null): Promise<string> {
    this.checkPreparation();
    const code = this.stageRuleCode(rawRule);
    if (!code) return '';
    const decision = BookSourceRuntimeRouter.decide(stage, `${source.jsLib || ''}\n${code}`);
    if (decision.runtime !== 'arkweb') {
      SourceEngineHost.setError(source, `${stage} 阶段未路由到完整脚本运行层`);
      return '';
    }
    const runtime = BookSourceStageWebRuntime.get();
    if (!await runtime.waitUntilAvailable()) {
      SourceEngineHost.setError(source, `${stage} 阶段脚本运行环境未就绪`);
      return '';
    }
    this.checkPreparation();
    const request = new StageWebRuntimeRequest();
    request.ownerId = stage + '_switch_stage_' + Date.now() + '_' + book.bookUrl;
    request.applyStageBudget(stage);
    request.source = source;
    request.book = book;
    request.chapter = chapter;
    request.readerActionMode = stage === SourceRuntimeStage.CONTENT;
    request.code = code;
    request.content = content || '';
    request.contextContent = '';
    request.baseUrl = baseUrl || book.bookUrl || source.bookSourceUrl;
    request.variables = { ...variables, ...(chapter ? EncodedSourceUrl.scalarVariables(chapter.url) : {}) };
    request.debugContext = debugContext;
    try {
      this.activeRuleOwners.add(request.ownerId);
      const result = await runtime.execute(request);
      this.checkPreparation();
      let value = result.value || '';
      const trailingRule = this.stageTrailingRule(rawRule);
      if (value && trailingRule) {
        const transformed = this.applyStageTrailingRule(value, trailingRule, request.baseUrl);
        console.info('[WS] stage trailing rule:', stage, trailingRule,
          'input:', value.length, 'output:', transformed.length);
        value = transformed;
      }
      return value;
    } catch (error) {
      console.warn('[WS] stage runtime failed:', source.bookSourceName, stage, error);
      const message = error instanceof Error ? error.message : String(error || '');
      SourceEngineHost.setError(source, `${stage} 阶段：${message || '脚本执行失败'}`);
      this.checkPreparation();
      if (this.requireCompleteCatalog) throw error;
      return '';
    } finally {
      this.activeRuleOwners.delete(request.ownerId);
      RuleExecutionService.get().clearOwner(request.ownerId);
    }
  }

  private async executeSingleRuleField(source: BookSource, book: Book, chapter: BookChapter | null,
    rawRule: string, content: string, baseUrl: string, stage: string, ctx: RuleContext,
    resolveUrl: boolean = false, debugContext: BookSourceDebugContext | null = null): Promise<string> {
    if (!rawRule) return '';
    const request = new RuleBatchExecutionRequest();
    request.source = source;
    request.book = book;
    request.chapter = chapter;
    request.readerActionMode = stage === SourceRuntimeStage.CONTENT;
    request.stage = stage;
    request.ownerId = `${stage}_field_${Date.now()}_${book.bookUrl}`;
    request.typedContents = [RuleValue.fromExternal(content)];
    request.contents = [content];
    request.baseUrl = baseUrl;
    request.contextValues = ctx.toPersistentRecord();
    request.fields = [new RuleFieldRequest('value', rawRule, resolveUrl)];
    request.timeoutMs = 15000;
    request.debugContext = debugContext;
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(request.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(request);
      this.checkPreparation();
      if (batch.contextValues.length > 0) ctx.loadFromJson(batch.contextValues[0]);
      if (batch.errors.length > 0) {
        console.warn('[WS] single field error:', source.bookSourceName, stage, batch.errors.join('; '));
      }
      return batch.values.length > 0 ? batch.values[0]['value'] || '' : '';
    } finally {
      this.activeRuleOwners.delete(request.ownerId);
      RuleExecutionService.get().clearOwner(request.ownerId);
    }
  }

  /**
   * nextTocUrl as a list of addresses, the way Legado reads it: one address means "the next page", several mean
   * "all remaining pages". Falls back to the single-value evaluation when the list form yields nothing.
   */
  private async evaluateNextTocUrls(source: BookSource, book: Book, content: string, baseUrl: string,
    ctx: RuleContext, debugContext: BookSourceDebugContext | null): Promise<string[]> {
    const rawRule = source.tocRule.nextTocUrl || '';
    if (!rawRule) return [];
    const request = new RuleBatchExecutionRequest();
    request.source = source;
    request.book = book;
    request.chapter = null;
    request.readerActionMode = false;
    request.stage = SourceRuntimeStage.TOC;
    request.ownerId = `${SourceRuntimeStage.TOC}_next_${Date.now()}_${book.bookUrl}`;
    request.typedContents = [RuleValue.fromExternal(content)];
    request.contents = [content];
    request.baseUrl = baseUrl;
    request.contextValues = ctx.toPersistentRecord();
    request.fields = [new RuleFieldRequest('value', rawRule, false, true)];
    request.timeoutMs = 15000;
    request.debugContext = debugContext;
    const urls: string[] = [];
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(request.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(request);
      this.checkPreparation();
      if (batch.contextValues.length > 0) ctx.loadFromJson(batch.contextValues[0]);
      if (batch.errors.length > 0) {
        console.warn('[WS] toc next urls error:', source.bookSourceName, batch.errors.join('; '));
        if (this.requireCompleteCatalog) throw new Error('目录分页规则失败：' + batch.errors[0]);
      }
      const raw = batch.values.length > 0 ? batch.values[0]['value'] || '' : '';
      const listedValues = this.parseStringListValue(raw);
      // Whole-rule scripts are answered as plain text rather than a JSON array.
      if (listedValues.length === 0 && raw.trim() && !raw.trim().startsWith('[')) listedValues.push(raw);
      for (const listed of listedValues) {
        // A script may hand back one string holding several lines instead of an array.
        for (const item of listed.split(/\r?\n/)) {
          const url = item.trim() ? BookUrlResolver.resolve(item.trim(), baseUrl) : '';
          if (url && urls.indexOf(url) < 0) urls.push(url);
        }
      }
    } catch (error) {
      console.warn('[WS] toc next urls failed:', source.bookSourceName, (error as Error).message);
      this.checkPreparation();
      if (this.requireCompleteCatalog) throw error;
    } finally {
      this.activeRuleOwners.delete(request.ownerId);
      RuleExecutionService.get().clearOwner(request.ownerId);
    }
    if (urls.length > 0) return urls;
    const single = await this.executeSingleRuleField(source, book, null, rawRule, content, baseUrl,
      SourceRuntimeStage.TOC, ctx, true, debugContext);
    return single ? [single] : [];
  }

  private parseStringListValue(value: string): string[] {
    if (!value) return [];
    try {
      const parsed = JSON.parse(value) as Object;
      if (!Array.isArray(parsed)) return [];
      return (parsed as Object[]).map((item: Object): string => String(item || ''))
        .filter((item: string): boolean => !!item);
    } catch (_) {
      return [];
    }
  }

  private stageRuleCode(rawRule: string): string {
    const raw = (rawRule || '').trim();
    if (/^@?js:/i.test(raw)) return raw.replace(/^@?js:\s*/i, '');
    const leadingBlock = raw.match(/^<js>\s*([\s\S]*?)<\/js>/i);
    if (leadingBlock) return leadingBlock[1] || '';
    return '';
  }

  private stageTrailingRule(rawRule: string): string {
    const raw = (rawRule || '').trim();
    if (!raw.toLowerCase().startsWith('<js>')) return '';
    const closeIndex = raw.toLowerCase().indexOf('</js>');
    if (closeIndex < 0) return '';
    const trailing = raw.substring(closeIndex + 5).trim();
    if (!trailing || trailing.startsWith('##') || /^@?js:/i.test(trailing)) return '';
    return trailing;
  }

  private applyStageTrailingRule(value: string, trailingRule: string, baseUrl: string): string {
    // Scalar extraction normally returns the first match, but a stage pipeline must preserve
    // an array selected by a simple JSONPath (for example a complete catalog in $.data or
    // $.[*]). AnalyzeRule#getString joins wildcard matches as text, which removes the outer
    // JSON array and makes the following stage unable to deserialize the item list.
    const normalizedRule = trailingRule.replace(/\.\[\*\]$/, '[*]');
    const preserveArray = normalizedRule.endsWith('[*]');
    const propertyRule = preserveArray ? normalizedRule.substring(0, normalizedRule.length - 3) : normalizedRule;
    if (propertyRule === '$' || /^\$(?:\.[A-Za-z_$][A-Za-z0-9_$-]*)+$/.test(propertyRule)) {
      try {
        let current = JSON.parse(value || '{}') as Object;
        const parts = propertyRule === '$' ? [] : propertyRule.substring(2).split('.');
        for (const part of parts) {
          if (!current || typeof current !== 'object' || Array.isArray(current)) return '';
          current = (current as Record<string, Object>)[part];
        }
        if (current === undefined || current === null) return '';
        if (preserveArray && !Array.isArray(current)) return '';
        return typeof current === 'string' ? current as string : JSON.stringify(current);
      } catch (_) {
      }
    }
    return new AnalyzeRule(value, baseUrl).getString(trailingRule);
  }

  private async parseStageChapterList(source: BookSource, book: Book, raw: string,
    baseUrl: string, maxItems: number = 0,
    debugContext: BookSourceDebugContext | null = null): Promise<BookChapter[]> {
    let values: Object[] = [];
    try {
      const parsed = JSON.parse(raw || '[]') as Object;
      if (Array.isArray(parsed)) values = parsed;
    } catch (_) {
      return [];
    }
    const chapters: BookChapter[] = [];
    const tocRule = source.tocRule;
    const records: Record<string, Object>[] = [];
    const items: string[] = [];
    for (const value of values) {
      if (!value || typeof value !== 'object' || Array.isArray(value)) continue;
      records.push(value as Record<string, Object>);
      items.push(JSON.stringify(value));
      if (maxItems > 0 && items.length >= maxItems) break;
    }
    if (items.length === 0) return chapters;
    const ctx = new RuleContext();
    ctx.loadFromJson(book.variable);
    this.seedBookVariables(ctx, book.bookUrl);
    this.seedSourceVariables(ctx, source);
    const fieldRequest = new RuleBatchExecutionRequest();
    fieldRequest.source = source;
    fieldRequest.book = book;
    fieldRequest.stage = SourceRuntimeStage.TOC;
    fieldRequest.ownerId = `stage_toc_fields_${Date.now()}_${book.bookUrl}`;
    fieldRequest.typedContents = records.map((record: Record<string, Object>, index: number): RuleValue => {
      return RuleValue.jsonValue(record, items[index] || JSON.stringify(record));
    });
    fieldRequest.contents = items;
    fieldRequest.baseUrl = baseUrl;
    fieldRequest.contextValues = ctx.toPersistentRecord();
    fieldRequest.fields = [
      new RuleFieldRequest('chapterName', tocRule.chapterName || ''),
      new RuleFieldRequest('chapterUrl', tocRule.chapterUrl || ''),
      new RuleFieldRequest('isVip', tocRule.isVip || ''),
      new RuleFieldRequest('updateTime', tocRule.updateTime || '')
    ];
    fieldRequest.timeoutMs = 30000;
    fieldRequest.debugContext = debugContext;
    let parsedFields: Record<string, string>[] = [];
    try {
      this.checkPreparation();
      this.activeRuleOwners.add(fieldRequest.ownerId);
      const batch = await RuleExecutionService.get().executeBatch(fieldRequest);
      this.checkPreparation();
      parsedFields = batch.values;
      if (batch.contextValues.length > 0) ctx.loadFromJson(batch.contextValues[batch.contextValues.length - 1]);
      if (batch.errors.length > 0) {
        console.warn('[WS] stage toc field errors:', source.bookSourceName, batch.errors.join('; '));
        if (this.requireCompleteCatalog) throw new Error('目录字段解析失败：' + batch.errors[0]);
      }
    } finally {
      this.activeRuleOwners.delete(fieldRequest.ownerId);
      RuleExecutionService.get().clearOwner(fieldRequest.ownerId);
    }
    const parsingSlice = CooperativeScheduler.createTimeSlice();
    for (let index = 0; index < records.length; index++) {
      if (index > 0) await parsingSlice.checkpoint();
      this.checkPreparation();
      const record = records[index];
      const fields = index < parsedFields.length ? parsedFields[index] : {};
      const isVolume = record['isVolume'] === true || String(record['isVolume'] || '') === 'true';
      const title = this.cleanChapterTitle(fields['chapterName'] || String(record['title'] || ''));
      let url = fields['chapterUrl'] || String(record['url'] || '');
      if (!title || isVolume || !url) continue;
      const virtualPayload = this.ruleExpectsHexDataUrlInput(source.contentRule.content || '') ?
        this.extractVirtualChapterPayload(url) : '';
      if (virtualPayload) url = virtualPayload;
      else if (!url.startsWith('data:')) url = BookUrlResolver.resolve(url, baseUrl);
      const chapter = new BookChapter();
      chapter.title = title;
      chapter.url = url;
      chapter.bookUrl = book.bookUrl;
      chapter.index = chapters.length;
      chapter.isVip = fields['isVip'] === 'true' || record['v'] === true;
      chapter.variable = BookUrlResolver.setVariableJson(chapter.variable, 'baseUrl', baseUrl);
      const updateTime = fields['updateTime'] || String(record['t'] || '');
      if (updateTime) chapter.variable = BookUrlResolver.setVariableJson(chapter.variable, 'updateTime', updateTime);
      chapters.push(chapter);
    }
    book.variable = ctx.toPersistentJson();
    return chapters;
  }

  private async tryGetStageContent(source: BookSource, book: Book, chapter: BookChapter,
    debugContext: BookSourceDebugContext | null = null): Promise<string> {
    const rawRule = source.contentRule.content || '';
    const code = this.stageRuleCode(rawRule);
    if (!code) return '';
    const decision = BookSourceRuntimeRouter.decide(SourceRuntimeStage.CONTENT,
      `${source.jsLib || ''}\n${code}`);
    if (decision.runtime !== 'arkweb') return '';
    const runtime = BookSourceStageWebRuntime.get();
    if (!await runtime.waitUntilAvailable()) return '';
    let content = '';
    let baseUrl = chapter.url || book.bookUrl || source.bookSourceUrl;
    const virtualChapterPayload = this.extractVirtualChapterPayload(chapter.url);
    console.info('[WS] stage content input:', source.bookSourceName,
      virtualChapterPayload ? `virtual(${virtualChapterPayload.length})` : `url(${(chapter.url || '').length})`);
    const payload = EncodedSourceUrl.decode(chapter.url);
    const dataUrlInput = this.stageDataUrlContentInput(chapter.url, rawRule);
    if (dataUrlInput) {
      content = dataUrlInput;
    } else if (payload) {
      // A source-defined data URL is an opaque chapter descriptor. Legado exposes its decoded
      // identity to the content script; it must never be sent to the native HTTP client as if it
      // were a remote URL. Keep baseUrl unchanged so scripts can still read the full descriptor.
      content = payload.text || virtualChapterPayload || chapter.url;
    } else if (this.ruleExpectsHexDataUrlInput(rawRule) && virtualChapterPayload) {
      // Aggregating sources often return a chapter identity such as
      // `book_id=...&item_id=...`. It is rule input, not a relative web address. Legado exposes
      // this value to the content script as bytes; mirror that contract without interpreting it.
      content = this.textToHex(virtualChapterPayload);
    } else {
      const response = await new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled()).fetch(chapter.url, undefined, debugContext);
      if (!response.success || !response.body) return '';
      content = response.body;
      baseUrl = BookUrlResolver.effectiveBase(response, chapter.url, book.bookUrl || source.bookSourceUrl);
      if (source.bookSourceType === 1 || (Number(book.type) & 32) !== 0) {
        const mediaUrl = this.extractAudioSourceRegexUrl(source.contentRule.sourceRegex || '',
          response.url || baseUrl, content, baseUrl);
        if (mediaUrl) return mediaUrl;
      }
    }
    return await this.runStageRule(source, book, rawRule, content, baseUrl,
      SourceRuntimeStage.CONTENT, chapter, {}, debugContext);
  }

  private resolvedAudioChapterUrl(source: BookSource, book: Book, chapter: BookChapter): string {
    const analyzer = new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled());
    const config = analyzer.parse(chapter.url || '');
    const value = config.url || chapter.url || '';
    // Headers the catalog rule attached to the address (`url,{"headers":{...}}`) belong to the
    // media request, so they stay part of the returned value for the player.
    return AudioRuleSupport.joinRequestOptions(
      BookUrlResolver.resolve(value, book.bookUrl || source.bookSourceUrl),
      AudioRuleSupport.splitRequestOptions(chapter.url || '').headers);
  }

  private isPureAudioBaseUrlRule(rawRule: string): boolean {
    const normalized = (rawRule || '').trim()
      .replace(/^<js>\s*|\s*<\/js>$/gi, '')
      .replace(/^@?js:\s*/i, '')
      .replace(/;\s*$/, '')
      .trim();
    return normalized === 'baseUrl' || normalized === 'String(baseUrl)';
  }

  /**
   * `@webjs:` audio rule: the script runs inside the rendered chapter page and returns the stream
   * address. The page is loaded by the same isolated WebView transport as `webView: true` requests.
   */
  private async resolveAudioWebJsUrl(source: BookSource, chapter: BookChapter, webJs: string): Promise<string> {
    const analyzer = new AnalyzeUrl(source, this.http).setCancelCheck((): boolean => this.isPreparationCancelled());
    analyzer.parse(chapter.url || '');
    const request = analyzer.buildRequest();
    if (!/^https?:\/\//i.test(request.url || '')) {
      SourceEngineHost.setError(source, '网页音频规则需要 HTTP(S) 章节地址');
      return '';
    }
    const response = await this.http.execute({
      ...request,
      useWebView: true,
      webJs: webJs,
      webJsAcceptPattern: '^https?://\\S',
      webJsMaxAttempts: 10
    });
    let value = (response.body || '').trim();
    if (value.startsWith('"') && value.endsWith('"')) {
      try { value = String(JSON.parse(value)).trim(); } catch (_) {}
    }
    // Without a script result the transport returns the page DOM, which is not an address.
    if (response.success && /^https?:\/\/[^\s<>]+$/i.test(AudioRuleSupport.splitRequestOptions(value).url)) {
      return value;
    }
    SourceEngineHost.setError(source, response.success ?
      '网页音频规则未返回 HTTP(S) 音频地址' : `网页音频规则执行失败：${response.error || '网页加载失败'}`);
    return '';
  }

  private async tryResolveAudioWebViewUrl(source: BookSource, chapter: BookChapter,
    resolvedChapterUrl: string, directRule: boolean): Promise<string> {
    const sourceRegex = source.contentRule.sourceRegex || '';
    // Without `sourceRegex` the sniffer accepts known media extensions only. That is the whole
    // resolution for a rule-less chapter; with a content rule the rule itself reads the page.
    if (!this.audioChapterUsesWebView(source, chapter) || (!sourceRegex && !directRule)) return '';
    return SourceEngineHost.withWeb(source.bookSourceUrl, async (): Promise<string> => {
      const runtime = BookSourceAudioWebRuntime.get();
      if (!await runtime.waitUntilAvailable()) return '';
      try {
        return await runtime.resolveAudioUrl(resolvedChapterUrl, sourceRegex,
          this.audioSourceUserAgent(source), 15000);
      } catch (error) {
        console.warn('[WS] audio WebView source interception failed, fallback HTTP:',
          source.bookSourceName, chapter.title, error);
        return '';
      }
    });
  }

  /** The option may be literal in the catalog rule or computed into the chapter address by a script. */
  private audioChapterUsesWebView(source: BookSource, chapter: BookChapter): boolean {
    const declared = /["'“”]?webView["'“”]?\s*:\s*["'“”]?true["'“”]?/i;
    return declared.test(source.tocRule.chapterUrl || '') || declared.test(chapter.url || '');
  }

  private audioSourceUserAgent(source: BookSource): string {
    const raw = source.header || '';
    try {
      const parsed = JSON.parse(raw.replace(/[“”]/g, '"').replace(/'/g, '"')) as Record<string, Object>;
      for (const key of Object.keys(parsed)) {
        if (key.toLowerCase() === 'user-agent') return String(parsed[key] || '');
      }
    } catch (_) {
      const match = raw.match(/["']?User-Agent["']?\s*:\s*["']([^"']+)["']/i);
      if (match && match[1]) return match[1].trim();
    }
    return '';
  }

  private extractAudioSourceRegexUrl(rawRegex: string, responseUrl: string,
    body: string, baseUrl: string): string {
    const pattern = (rawRegex || '').trim();
    if (!pattern) return '';
    const matches = (candidate: string): boolean => AudioRuleSupport.matchesSourceRegex(candidate, pattern);
    const candidates: string[] = [];
    const append = (value: string): void => {
      const decoded = String(value || '').replace(/&amp;/gi, '&').replace(/\\\//g, '/').trim();
      if (!decoded) return;
      const resolved = BookUrlResolver.resolve(decoded, baseUrl);
      if (resolved && !candidates.includes(resolved)) candidates.push(resolved);
    };
    append(responseUrl);
    const tagPattern = /<(?:audio|source|video)\b[^>]*(?:src|data-src|data-url)\s*=\s*["']([^"']+)["']/gi;
    let tagMatch: RegExpExecArray | null;
    while ((tagMatch = tagPattern.exec(body || '')) !== null && candidates.length < 512) {
      append(tagMatch[1] || '');
    }
    const urlPattern = /(?:https?:)?\/\/[^\s"'<>\\]+/gi;
    let urlMatch: RegExpExecArray | null;
    while ((urlMatch = urlPattern.exec(body || '')) !== null && candidates.length < 1024) {
      append(urlMatch[0] || '');
    }
    for (const candidate of candidates) {
      if (matches(candidate)) return candidate;
    }
    // A pattern written against the page text (`"play":"(.*?)"`) selects the address itself.
    for (const captured of AudioRuleSupport.captureFromBody(body || '', pattern)) {
      const decoded = captured.replace(/&amp;/gi, '&').replace(/\\\//g, '/').trim();
      if (!decoded || /[\s<>"']/.test(decoded)) continue;
      const resolved = BookUrlResolver.resolve(decoded, baseUrl);
      if (/^https?:\/\//i.test(resolved)) return resolved;
    }
    return '';
  }

  private stageDataUrlInput(rawRule: string, url: string, fallback: string): string {
    if (!this.ruleExpectsHexDataUrlInput(rawRule)) return fallback;
    const payload = EncodedSourceUrl.decode(url);
    return payload ? this.textToHex(payload.text) : fallback;
  }

  /**
   * Input prepared for a content rule whose chapter address is a source-owned data URL.
   *
   * Android Legado exposes a data URI to the rule pipeline as the hexadecimal encoding of its
   * decoded bytes whenever the URL's trailing options object declares a `type`
   * (`AnalyzeUrl.getStrResponseAwait`: `if (type != null) StrResponse(url, HexUtil.encodeHexStr(...))`).
   * That declaration belongs to the address, not to the rule: packed sources routinely hide the
   * decoder in jsLib (`var payload = xyChapterPayload(this, result)` where the helper calls
   * java.hexDecodeToString), so scanning the content rule alone misses the contract and hands the
   * script plain JSON text instead of the byte string. The script then fails while decoding the
   * address and no request is ever issued, which surfaces as an empty chapter.
   *
   * Returns '' when the address is not a data URL, or when neither the address nor the rule asks
   * for the byte-string form.
   */
  private stageDataUrlContentInput(chapterUrl: string, rawRule: string): string {
    const payload = EncodedSourceUrl.decode(chapterUrl);
    if (!payload) return '';
    if (payload.declaredType) return this.textToHex(payload.text);
    // Compatibility fallback for sources that spell the decoder inside the content rule itself.
    if (this.ruleExpectsHexDataUrlInput(rawRule)) return this.textToHex(payload.text);
    return '';
  }

  private ruleExpectsHexDataUrlInput(rawRule: string): boolean {
    const rule = rawRule || '';
    if (/\bjava\s*\.\s*hexDecodeToString\s*\(\s*(?:String\s*\(\s*)?result\b/.test(rule)) return true;
    // Packed source scripts commonly rename `result` before calling the decoder. The content
    // field still receives the same Legado byte-string contract, so presence of the decoder in
    // an executable JS content rule is the reliable capability signal.
    return /\bhexDecodeToString\b/.test(rule) &&
      /(?:<js>|@js:|\beval\s*\()/i.test(rule);
  }

  private extractVirtualChapterPayload(url: string): string {
    const value = (url || '').trim();
    if (!value) return '';
    // A data URL is already a complete virtual chapter descriptor. Its Base64 payload may contain
    // `/`, and the suffix after that slash can coincidentally look like `name=value`. Running the
    // generic relative-query matcher over it truncates the descriptor and makes the content rule
    // parse a Base64 tail instead of the decoded chapter JSON. Keep compatibility only for the old
    // cached form that appended a real query string after the trailing options object.
    if (EncodedSourceUrl.isEncodedDataUrl(value)) {
      const legacyAppended = /}\s*((?:[A-Za-z_$][\w$.-]*=[^&\s]*)(?:&[A-Za-z_$][\w$.-]*=[^&\s]*)*)$/.exec(value);
      return legacyAppended && legacyAppended[1] ? legacyAppended[1] : '';
    }
    // Recover legacy cached values produced by concatenating a virtual data: base directly with
    // the chapter payload (there may be no slash between the metadata object and the first key).
    const appended = /(?:^|[}\/])((?:[A-Za-z_$][\w$.-]*=[^&\s]*)(?:&[A-Za-z_$][\w$.-]*=[^&\s]*)*)$/.exec(value);
    if (appended && appended[1]) return appended[1];
    let candidate = value;
    const slash = value.lastIndexOf('/');
    const tail = slash >= 0 ? value.substring(slash + 1) : '';
    if (/^(?:[A-Za-z_$][\w$.-]*=[^\s]*)(?:&[A-Za-z_$][\w$.-]*=[^\s]*)*$/.test(tail)) return tail;
    if (/^https?:/i.test(value)) candidate = tail;
    if (/^(?:[A-Za-z_$][\w$.-]*=[^\s]*)(?:&[A-Za-z_$][\w$.-]*=[^\s]*)*$/.test(candidate)) {
      return candidate;
    }
    if (!/^(?:https?:|data:|\/|\.\/|\.\.\/)/i.test(candidate) &&
      ((candidate.startsWith('{') && candidate.endsWith('}')) ||
        (candidate.startsWith('[') && candidate.endsWith(']')))) return candidate;
    return '';
  }

  private textToHex(value: string): string {
    const bytes = new util.TextEncoder().encodeInto(value || '');
    let result = '';
    for (const byte of bytes) result += Number(byte).toString(16).padStart(2, '0');
    return result;
  }

  private resolveVars(url: string, ctx: RuleContext): string {
    // 替换 @get:{key} 模式
    return url.replace(/@get:\{(\w+)\}/g, (_: string, key: string) => {
      return ctx.get(key);
    });
  }

  private ruleBoolean(value: string): boolean {
    const normalized = String(value || '').trim().toLowerCase();
    return normalized === 'true' || normalized === '1' || normalized === 'yes' ||
      normalized === 'vip' || normalized === 'pay' || normalized === 'paid' ||
      normalized === '付费' || normalized === '收费';
  }

  private getChapterBaseUrl(chapter: BookChapter, book: Book, source: BookSource): string {
    return BookUrlResolver.getVariableJson(chapter.variable, 'baseUrl') || chapter.url || book.tocUrl || book.bookUrl || source.bookSourceUrl;
  }

  private seedBookVariables(ctx: RuleContext, bookUrl: string): void {
    if (!bookUrl) return;
    ctx.put('book.bookUrl', bookUrl);
    ctx.put('bookUrl', bookUrl);
    const id = this.extractQueryParam(bookUrl, 'book_id') || this.extractQueryParam(bookUrl, 'bookid') ||
      this.extractQueryParam(bookUrl, 'id') || this.extractBookId(bookUrl);
    if (id) {
      if (!ctx.get('book')) ctx.put('book', id);
      if (!ctx.get('book_id')) ctx.put('book_id', id);
      if (!ctx.get('id')) ctx.put('id', id);
    }
  }

  private seedChapterVariables(ctx: RuleContext, chapter: BookChapter): void {
    ctx.put('chapter.title', chapter.title || '');
    ctx.put('chapter.url', chapter.url || '');
    ctx.put('chapter.index', String(chapter.index));
    ctx.put('chapterTitle', chapter.title || '');
    const encodedVariables = EncodedSourceUrl.scalarVariables(chapter.url);
    for (const key in encodedVariables) ctx.put(key, encodedVariables[key]);
  }

  private urlWithoutFragment(url: string): string {
    const index = (url || '').indexOf('#');
    return index >= 0 ? url.substring(0, index) : (url || '');
  }

  /** 比较正文分页与章节地址用：去掉请求参数后缀（`,{...}`）、锚点和末尾斜杠。 */
  private contentPageKey(url: string): string {
    let key = (url || '').trim();
    const optionsIndex = key.indexOf(',{');
    if (optionsIndex > 0) key = key.substring(0, optionsIndex);
    key = this.urlWithoutFragment(key).trim();
    while (key.length > 1 && key.endsWith('/')) key = key.substring(0, key.length - 1);
    return key;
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

  private extractQueryParam(url: string, key: string): string {
    const re = new RegExp(`[?&]${key}=([^&]+)`, 'i');
    const m = url.match(re);
    return m ? decodeURIComponent(m[1]) : '';
  }

  private resolveJsonKey(itemData: Record<string, Object> | null, tocData: Record<string, Object> | null, key: string, deep: boolean): string {
    // 优先从 item 数据查找
    if (itemData) {
      const v = deep ? this.deepSearch(itemData, key) : String(itemData[key] ?? '');
      if (v) return v;
    }
    // 回退到 TOC 完整数据
    if (tocData) {
      const v = deep ? this.deepSearch(tocData, key) : String(tocData[key] ?? '');
      if (v) return v;
    }
    return '';
  }

  private deepSearch(obj: Object, key: string): string {
    if (!obj || typeof obj !== 'object') return '';
    if (Array.isArray(obj)) {
      for (const item of obj) {
        const r = this.deepSearch(item as Object, key);
        if (r) return r;
      }
    } else {
      const rec = obj as Record<string, Object>;
      if (rec[key] !== undefined) return String(rec[key]);
      for (const k in rec) {
        const r = this.deepSearch(rec[k] as Object, key);
        if (r) return r;
      }
    }
    return '';
  }
}
