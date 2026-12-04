// Source health checks reuse the engine while sampling fields and keeping work cancellable.
function sourceHealth(name, text) {
  if (name === 'core/host/SourceEngineHost.ts') {
    text = text.replace('export interface SourceRequestScheduler {',
      'export interface SourceRequestScheduler {\n  isHealthCheck?(source: BookSource): boolean;');
    text = text.replace('  static priority(source: BookSource | null): number {',
      '  static isHealthCheck(source: BookSource): boolean {\n' +
      '    return SourceEngineHost.adapter.requests?.isHealthCheck?.(source) === true;\n  }\n\n' +
      '  static priority(source: BookSource | null): number {');
  }
  if (name === 'core/book/SearchCoordinator.ts') {
    text = text.replace('  validationOnly?: boolean;', '  validationOnly?: boolean;\n  healthCheck?: boolean;');
    text = text.replaceAll('const validationOnly = options.validationOnly === true;',
      'const validationOnly = options.validationOnly === true || options.healthCheck === true;');
    text = text.replaceAll('const validation = options.validationOnly === true;',
      'const validation = options.validationOnly === true || options.healthCheck === true;');
    text = text.replace('const budget = options.validationOnly === true ? new SourceResultBudget(1, false)',
      'const budget = (options.validationOnly === true || options.healthCheck === true) ? new SourceResultBudget(1, false)');
    text = text.replace('fieldRequest.timeoutMs = options.validationOnly === true ? 15000 : 30000;',
      'fieldRequest.timeoutMs = validation ? 15000 : 30000;');
    text = text.replace('if (options.validationOnly !== true && this.filterSearchResults([book], keyword, options).length === 0)',
      'if (options.validationOnly !== true && options.healthCheck !== true && this.filterSearchResults([book], keyword, options).length === 0)');
    text = text.replace('return options.validationOnly === true ? VALIDATION_RATE_LIMIT_MAX_WAIT_MS',
      'return (options.validationOnly === true || options.healthCheck === true) ? VALIDATION_RATE_LIMIT_MAX_WAIT_MS');
  }
  if (name === 'core/book/ExploreCoordinator.ts') {
    text = "import { SourceEngineHost } from '../host/SourceEngineHost';\n" + text;
    text = text.replace('  async explore(entry: ExploreEntry, page: number = 1, maxItems: number = 0,\n' +
      '    debugContext: BookSourceDebugContext | null = null): Promise<SearchBook[]> {\n' +
      '    const generation = this.loadGeneration;\n' +
      '    const cancelled = (): boolean => generation !== this.loadGeneration;\n' +
      "    this.noticeMessage = '';\n" +
      '    const source = await appDb.getBookSource(entry.sourceUrl);',
      '  async explore(entry: ExploreEntry, page: number = 1, maxItems: number = 0,\n' +
      '    debugContext: BookSourceDebugContext | null = null,\n' +
      '    providedSource: BookSource | null = null): Promise<SearchBook[]> {\n' +
      '    const generation = this.loadGeneration;\n' +
      "    this.noticeMessage = '';\n" +
      '    const source = providedSource || await appDb.getBookSource(entry.sourceUrl);\n' +
      '    const cancelled = (): boolean => generation !== this.loadGeneration || SourceEngineHost.isCancelled(source);');
  }
  if (name === 'core/book/BookSourceStageWebRuntime.ts') {
    text = text.replace('    if (request.ownerId && this.cancelledOwners.has(request.ownerId)) {',
      '    if (SourceEngineHost.isCancelled(request.source) ||\n' +
      '      (request.ownerId && this.cancelledOwners.has(request.ownerId))) {');
  }
  if (name === 'core/nativesource/NativeSourceService.ts') {
    text = text.replace('class NativeHost implements NativeRunnerHost {',
      'class NativeHost implements NativeRunnerHost {\n  healthCheck: boolean;');
    text = text.replace('    this.cancelled = cancelled;',
      '    this.cancelled = (): boolean => cancelled() || SourceEngineHost.isCancelled(source);\n' +
      '    this.healthCheck = SourceEngineHost.isHealthCheck(source);');
    text = text.replace('if (parser && SourceEngineHost.readerImagesDeferred(source)) {',
      'if (parser && (this.healthCheck || SourceEngineHost.readerImagesDeferred(source))) {');
    text = text.replace('if (input.length > NativePureRule.MAX_CHARS) return null;',
      'if (input.length > NativePureRule.MAX_CHARS && !this.healthCheck) return null;');
    text = text.replace('        } catch (e) {\n          if (cancelled())',
      '        } catch (e) {\n          if (this.healthCheck) throw e;\n          if (cancelled())');
    text = text.replace('NativeSourceService.storedVars(source)).setCancelCheck(cancelled)',
      'NativeSourceService.storedVars(source)).setCancelCheck(\n' +
      '        (): boolean => cancelled() || SourceEngineHost.isCancelled(source))');
  }
  if (name === 'core/nativesource/NativeSourceRunner.ts') {
    text = text.replace('export interface NativeRunnerHost extends NativeExprHost {',
      'export interface NativeRunnerHost extends NativeExprHost {\n  healthCheck?: boolean;');
    const start = text.indexOf('  private async readBooks(');
    const end = text.indexOf('  private async readScriptFields(', start);
    let readBooks = text.slice(start, end);
    readBooks = readBooks.replace('    const items = (await this.listItems(',
      "    const sample = this.host.healthCheck === true && prefix === 'search';\n" +
      '    const fields: Record<string, NativeValue> = sample ? {} : stage.fields || {};\n' +
      "    if (sample) for (const name of ['name', 'author', 'bookUrl', 'tocUrl', 'type', 'site']) {\n" +
      '      const rule = stage.fields?.[name];\n' +
      '      if (rule !== undefined) fields[name] = rule;\n' +
      '    }\n' +
      '    const items = (await this.listItems(');
    readBooks = readBooks.replace('i < items.length; i++', 'i < (sample ? Math.min(30, items.length) : items.length); i++');
    readBooks = readBooks.replace('      if (i % 16 === 0) {',
      '      if (this.cancelled()) throw new Error(\'Source validation cancelled\');\n' +
      '      if (i % 16 === 0) {');
    readBooks = readBooks.replaceAll('this.readScriptFields(stage.fields || {},', 'this.readScriptFields(fields,');
    readBooks = readBooks.replaceAll('this.readSelectorFields(stage.fields || {},', 'this.readSelectorFields(fields,');
    readBooks = readBooks.replaceAll('this.readBook(stage.fields || {},', 'this.readBook(fields,');
    readBooks = readBooks.replaceAll('items.slice(i, i + 16)',
      'items.slice(i, sample ? Math.min(i + 16, 30) : i + 16)');
    readBooks = readBooks.replace('      if (book.name && book.bookUrl) books.push(book);',
      '      if (book.name && book.bookUrl) books.push(book);\n' +
      '      if (sample && books.length > 0) break;');
    text = text.slice(0, start) + readBooks + text.slice(end);
    text = text.replace('    const coverHeaders = Object.assign({},',
      "    if (this.host.healthCheck === true && prefix === 'search') {\n" +
      '      return {\n' +
      "        name: await text('name'), author: await text('author'), bookUrl: await url('bookUrl'),\n" +
      "        tocUrl: await url('tocUrl'), site: fields['site'] === undefined ? '' : await text('site'),\n" +
      "        type: (literalType ? String(typeSpec).trim() : await text('type')).toLowerCase(),\n" +
      "        kind: '', intro: '', coverUrl: '', wordCount: '', lastChapter: '', updateTime: '',\n" +
      "        status: '', authorUrl: '', keep: {}\n" +
      '      };\n' +
      '    }\n' +
      '    const coverHeaders = Object.assign({},');
  }
  if (name === 'core/http/HttpClient.ts') {
    const start = text.indexOf('  private async executeWithProtocol(');
    const end = text.indexOf('\n  }', start) + 4;
    let execute = text.slice(start, end);
    execute = execute.replace('    try {\n      const method',
      '    const cancelTimer = req.cancelCheck ? setInterval((): void => {\n' +
      '      if (req.cancelCheck?.()) {\n' +
      '        clearInterval(cancelTimer);\n' +
      '        try { client.destroy(); } catch (_) { }\n' +
      '      }\n' +
      '    }, 50) : -1;\n' +
      '    try {\n      const method');
    execute = execute.replaceAll('      if (expired ||',
      '      if (req.cancelCheck?.()) return this.cancelledResponse(req);\n      if (expired ||');
    execute = execute.replace('      if (deadlineTimer >= 0) clearTimeout(deadlineTimer);',
      '      if (deadlineTimer >= 0) clearTimeout(deadlineTimer);\n' +
      '      if (cancelTimer >= 0) clearInterval(cancelTimer);');
    text = text.slice(0, start) + execute + text.slice(end);
  }
  return discoverySampling(name, text);
}

function discoverySampling(name, text) {
  if (name === 'core/nativesource/NativeSourceRunner.ts') {
    const menuStart = text.indexOf('  async exploreMenus()');
    const menuEnd = text.indexOf('  private static menuTextItems(', menuStart);
    let menus = text.slice(menuStart, menuEnd);
    menus = menus.replace('    const menus = explore.menus || [];',
      '    const menus = explore.menus || [];\n' +
      '    let sampleCount = 0;');
    menus = menus.replace('    for (let i = 0; i < menus.length; i++) {',
      '    for (let i = 0; i < menus.length; i++) {\n' +
      "      if (this.cancelled()) throw new Error('Source validation cancelled');");
    menus = menus.replace('      entries.push({ title: title, target: menu.url ? `${MENU_STATIC}${i}` : \'\' });',
      '      entries.push({ title: title, target: menu.url ? `${MENU_STATIC}${i}` : \'\' });\n' +
      '      if (menu.url) sampleCount++;\n' +
      '      if (this.host.healthCheck === true && sampleCount >= 8) return entries;');
    menus = menus.replace('    const items = await this.listItems(dynamic.list || \'\', pageScope, baseUrl);',
      '    let sampleCount = entries.filter(entry => !!entry.target).length;\n' +
      '    if (this.host.healthCheck === true && sampleCount >= 8) return;\n' +
      '    const items = await this.listItems(dynamic.list || \'\', pageScope, baseUrl);');
    menus = menus.replace('    for (const item of items) {',
      '    for (const item of items) {\n' +
      "      if (this.cancelled()) throw new Error('Source validation cancelled');");
    menus = menus.replace('      entries.push({ title: title, target: hasTarget ? MENU_ITEM + JSON.stringify(item) : \'\' });',
      '      entries.push({ title: title, target: hasTarget ? MENU_ITEM + JSON.stringify(item) : \'\' });\n' +
      '      if (hasTarget) sampleCount++;\n' +
      '      if (this.host.healthCheck === true && sampleCount >= 8) return;');
    text = text.slice(0, menuStart) + menus + text.slice(menuEnd);
    text = text.replaceAll("this.host.healthCheck === true && prefix === 'search'",
      "this.host.healthCheck === true && (prefix === 'search' || prefix === 'explore')");
    const start = text.indexOf('  private async readBooks(');
    const end = text.indexOf('  private async readScriptFields(', start);
    let books = text.slice(start, end);
    books = books.replace('    const fields: Record<string, NativeValue> = sample ? {} : stage.fields || {};',
      "    const sampleLimit = prefix === 'search' ? 1 : 4;\n" +
      '    const batchSize = sample ? sampleLimit : 16;\n' +
      '    const fields: Record<string, NativeValue> = sample ? {} : stage.fields || {};');
    books = books.replaceAll('i % 16', 'i % batchSize').replaceAll('i + 16', 'i + batchSize');
    books = books.replace('if (sample && books.length > 0) break;',
      'if (sample && books.length >= sampleLimit) break;');
    text = text.slice(0, start) + books + text.slice(end);
  }
  if (name === 'core/book/ExploreCoordinator.ts') {
    const start = text.indexOf('  async getEntries(');
    const end = text.indexOf('  async explore(', start);
    let entries = text.slice(start, end);
    entries = entries.replace('    debugContext: BookSourceDebugContext | null = null): Promise<ExploreEntry[]> {',
      '    debugContext: BookSourceDebugContext | null = null,\n' +
      '    providedSource: BookSource | null = null): Promise<ExploreEntry[]> {');
    entries = entries.replace('const cancelled = (): boolean => generation !== this.loadGeneration;',
      'const cancelled = (): boolean => generation !== this.loadGeneration || SourceEngineHost.isCancelled(providedSource);');
    entries = entries.replace('const sources = await appDb.getEnabledBookSourcesForExplore();',
      'const sources = providedSource ? [providedSource] : await appDb.getEnabledBookSourcesForExplore();');
    text = text.slice(0, start) + entries + text.slice(end);
    text = text.replace('      if (sourceBackendHost) {\n        fieldRequest.contextValues',
      '      if (SourceEngineHost.isHealthCheck(source)) fieldRequest.fields = fieldRequest.fields.slice(0, 3);\n' +
      '      if (sourceBackendHost) {\n        fieldRequest.contextValues');
    text = text.replace('      for (let itemIndex = 0; itemIndex < parseItems.length; itemIndex++) {',
      '      for (let itemIndex = 0; itemIndex < parseItems.length; itemIndex++) {\n' +
      '        if (cancelled()) return [];');
    const appendStart = text.indexOf('  private appendExploreItems(');
    const appendEnd = text.indexOf('  private captureExploreSelectors(', appendStart);
    let append = text.slice(appendStart, appendEnd);
    append = append.replace('    for (const item of items) {',
      '    for (const item of items) {\n' +
      '      if (SourceEngineHost.isCancelled(source) ||\n' +
      '        (SourceEngineHost.isHealthCheck(source) && entries.length >= 8)) return;');
    text = text.slice(0, appendStart) + append + text.slice(appendEnd);
    const parseStart = text.indexOf('  private async parseExploreUrl(');
    const parseEnd = text.indexOf('  private effectiveExploreRule(', parseStart);
    let parse = text.slice(parseStart, parseEnd);
    parse = parse.replace('    for (const line of lines) {',
      '    for (const line of lines) {\n' +
      '      if (SourceEngineHost.isCancelled(source) ||\n' +
      '        (SourceEngineHost.isHealthCheck(source) && entries.length >= 8)) return entries;');
    text = text.slice(0, parseStart) + parse + text.slice(parseEnd);
  }
  return text;
}

module.exports = sourceHealth;
module.exports.discoverySampling = discoverySampling;
