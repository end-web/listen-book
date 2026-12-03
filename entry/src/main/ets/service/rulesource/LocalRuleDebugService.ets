import { AppLocale } from '../../utils/AppLocale';
import { BookInfo, SearchResult, TocItem } from '../../model/BookSource';
import { LocalRuleSource } from '../../model/LocalRuleSource';
import { LocalRuleDispatcher } from './LocalRuleDispatcher';
import { LocalRuleDiagnostics } from './LocalRuleDiagnostics';
import { LocalRulePanelService } from './LocalRulePanelService';

export class LocalRuleDebugResult {
  success: boolean = false;
  data: string = '';
  error: string = '';
  warning: string = '';
}

export class LocalRuleDebugService {
  static async run(source: LocalRuleSource, stage: string, keyword: string, address: string,
    variables: Record<string, string>): Promise<LocalRuleDebugResult> {
    const result = new LocalRuleDebugResult();
    try {
      if (stage === 'explore') {
        variables['__debugStage'] = 'explore';
        const panel = await LocalRulePanelService.load(source, false, variables);
        const category = panel.entries.find(entry => entry.url.length > 0);
        if (category === undefined) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_008')));
        const explored = await LocalRuleDispatcher.explore(source, category.url, 1, variables);
        if (explored.books.length === 0) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_009')));
        result.data = LocalRuleDebugService.searchPreview(explored.books);
      } else if (stage === 'search' || stage === 'full') {
        const books = stage === 'full'
          ? await LocalRuleDebugService.fullChainBooks(source, keyword, variables, result)
          : await LocalRuleDebugService.search(source, keyword, variables);
        result.data = LocalRuleDebugService.searchPreview(books);
        if (stage === 'full') {
          const book = books[0];
          LocalRuleDebugService.merge(variables, book.variables);
          const info = await LocalRuleDebugService.detail(source, book.bookUrl, variables);
          const chapters = await LocalRuleDebugService.toc(source, info.tocUrl || book.bookUrl, variables);
          const chapter = chapters.find(item => !item.isVolume && item.url.length > 0 &&
            (!result.warning || (!item.isVip && !item.isPay)));
          if (chapter === undefined) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_010')));
          LocalRuleDebugService.merge(variables, chapter.variables);
          result.data = await LocalRuleDebugService.content(source, chapter.url, variables,
            book.contentType === undefined ? source.isAudio() : book.contentType === 'audio');
        }
      } else {
        if (!address.trim()) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_011')));
        if (stage === 'content') {
          result.data = await LocalRuleDebugService.content(source, address, variables, source.isAudio());
        } else {
          const info = await LocalRuleDebugService.detail(source, address, variables);
          const preview: Record<string, string> = {
            'name': info.name, 'author': info.author, 'intro': info.intro, 'tocUrl': info.tocUrl
          };
          result.data = JSON.stringify(preview, null, 2);
          if (stage === 'toc') {
            const chapters = await LocalRuleDebugService.toc(source, info.tocUrl || address, variables);
            const previews: Record<string, string>[] = [];
            for (const item of chapters.slice(0, 10)) {
              previews.push({ 'name': item.name, 'url': item.url });
            }
            result.data = JSON.stringify(previews, null, 2);
          }
        }
      }
      LocalRuleDiagnostics.check(variables);
      result.success = true;
      if (result.warning) result.data = AppLocale.text($r('app.string.localized_local_rule_debug_service_001'), String(result.warning), String(result.data));
      LocalRuleDiagnostics.record(variables, 'success', AppLocale.text($r('app.string.localized_local_rule_debug_service_012')));
    } catch (error) {
      result.error = error instanceof Error ? error.message : String(error);
      if (result.warning) result.error = AppLocale.text($r('app.string.localized_local_rule_debug_service_002'), String(result.warning), String(result.error));
      LocalRuleDiagnostics.record(variables, 'error', AppLocale.text($r('app.string.localized_local_rule_debug_service_013')), result.error);
    }
    result.data = LocalRuleDiagnostics.redact(result.data).substring(0, 16000);
    result.error = LocalRuleDiagnostics.redact(result.error);
    result.warning = LocalRuleDiagnostics.redact(result.warning);
    return result;
  }

  private static async fullChainBooks(source: LocalRuleSource, keyword: string,
    variables: Record<string, string>, result: LocalRuleDebugResult): Promise<SearchResult[]> {
    try {
      return await LocalRuleDebugService.search(source, keyword, variables);
    } catch (error) {
      LocalRuleDiagnostics.check(variables);
      const message = error instanceof Error ? error.message : String(error);
      result.warning = AppLocale.text($r('app.string.localized_local_rule_debug_service_003'), String(message));
      LocalRuleDiagnostics.record(variables, 'warn', AppLocale.text($r('app.string.localized_local_rule_debug_service_014')), message);
    }
    variables['__debugStage'] = 'explore';
    LocalRuleDiagnostics.check(variables);
    if (!source.enabledExplore || !source.exploreUrl.trim()) {
      throw new Error(AppLocale.text($r('app.string.localized_book_source_service_019')));
    }
    const panel = await LocalRulePanelService.load(source, false, variables);
    const categories = panel.entries.filter(entry => entry.url.trim().length > 0).slice(0, 8);
    let lastError = AppLocale.text($r('app.string.localized_local_rule_debug_service_008'));
    for (const category of categories) {
      LocalRuleDiagnostics.check(variables);
      try {
        const explored = await LocalRuleDispatcher.explore(source, category.url, 1, variables);
        LocalRuleDiagnostics.check(variables);
        if (explored.books.length > 0) {
          LocalRuleDiagnostics.record(variables, 'success', AppLocale.text($r('app.string.localized_local_rule_debug_service_004'), String(explored.books.length)));
          return explored.books;
        }
        lastError = AppLocale.text($r('app.string.localized_local_rule_debug_service_009'));
      } catch (error) {
        LocalRuleDiagnostics.check(variables);
        lastError = error instanceof Error ? error.message : String(error);
        LocalRuleDiagnostics.record(variables, 'warn', AppLocale.text($r('app.string.localized_local_rule_debug_service_015')), lastError);
      }
    }
    throw new Error(lastError);
  }

  private static async search(source: LocalRuleSource, keyword: string,
    variables: Record<string, string>): Promise<SearchResult[]> {
    if (!keyword.trim()) throw new Error(AppLocale.text($r('app.string.localized_rule_source_debug_page_011')));
    variables['__debugStage'] = 'search';
    LocalRuleDiagnostics.check(variables);
    const books = await LocalRuleDispatcher.searchForHealthCheck(source, keyword, 1, variables);
    if (books.length === 0) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_016')));
    LocalRuleDiagnostics.record(variables, 'success', AppLocale.text($r('app.string.localized_local_rule_debug_service_005'), String(books.length)));
    return books;
  }

  private static async detail(source: LocalRuleSource, address: string,
    variables: Record<string, string>): Promise<BookInfo> {
    variables['__debugStage'] = 'detail';
    LocalRuleDiagnostics.check(variables);
    const info = await LocalRuleDispatcher.getBookInfo(source, address, variables);
    if (info === null || (!info.name && !info.tocUrl)) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_017')));
    LocalRuleDebugService.merge(variables, info.variables);
    LocalRuleDiagnostics.record(variables, 'success', AppLocale.text($r('app.string.localized_local_rule_debug_service_018')), info.name);
    return info;
  }

  private static async toc(source: LocalRuleSource, address: string,
    variables: Record<string, string>): Promise<TocItem[]> {
    variables['__debugStage'] = 'toc';
    LocalRuleDiagnostics.check(variables);
    const chapters = await LocalRuleDispatcher.getBookToc(source, address, variables);
    if (chapters.length === 0) throw new Error(AppLocale.text($r('app.string.localized_local_rule_debug_service_019')));
    LocalRuleDiagnostics.record(variables, 'success', AppLocale.text($r('app.string.localized_local_rule_debug_service_006'), String(chapters.length)));
    return chapters;
  }

  private static async content(source: LocalRuleSource, address: string,
    variables: Record<string, string>, audio: boolean): Promise<string> {
    variables['__debugStage'] = 'content';
    LocalRuleDiagnostics.check(variables);
    const content = await LocalRuleDispatcher.resolveContent(source, address, variables);
    if (audio ? !content.audioUrl : !content.content.trim()) {
      throw new Error(audio ? AppLocale.text($r('app.string.localized_local_rule_debug_service_020')) : AppLocale.text($r('app.string.localized_local_rule_debug_service_021')));
    }
    LocalRuleDiagnostics.record(variables, 'success', audio ? AppLocale.text($r('app.string.localized_local_rule_debug_service_022')) :
      AppLocale.text($r('app.string.localized_local_rule_debug_service_007'), String(content.content.length)));
    const preview: Record<string, string> = { 'title': content.title,
      'content': content.content.substring(0, 8000), 'audioUrl': content.audioUrl };
    return JSON.stringify(preview, null, 2);
  }

  private static merge(target: Record<string, string>, input: Record<string, string> | undefined): void {
    if (input === undefined) return;
    for (const key of Object.keys(input)) {
      if (key !== '__debugStage' && key !== '__traceId') target[key] = input[key];
    }
  }

  private static searchPreview(books: SearchResult[]): string {
    const previews: Record<string, string>[] = [];
    for (const book of books.slice(0, 10)) {
      previews.push({ 'name': book.name, 'author': book.author, 'bookUrl': book.bookUrl });
    }
    return JSON.stringify(previews, null, 2);
  }
}
