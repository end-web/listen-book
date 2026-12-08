// Import upstream cores. UI, account, database and app configuration stay local.
if (process.argv.includes('--verification-page')) {
  const fs = require('node:fs');
  const path = require('node:path');
  const name = 'core/http/VerificationSupport.ts';
  const target = path.join(__dirname, '../entry/src/main/ets/service/rulesource/light/upstream', name);
  const text = fs.readFileSync(target, 'utf8').replaceAll('\r\n', '\n');
  fs.writeFileSync(target, require('./light-verification-page.cjs')(name, text));
  const manifestPath = path.join(__dirname, '../third_party/light-source/upstream.json');
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  const patch = 'host-verification-page-v1';
  if (!manifest.patches.includes(patch)) manifest.patches.push(patch);
  fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + '\n');
  return;
}
if (process.argv.includes('--selector-index')) {
  const fs = require('node:fs');
  const path = require('node:path');
  const name = 'core/rule/AnalyzeRule.ts';
  const target = path.join(__dirname, '../entry/src/main/ets/service/rulesource/light/upstream', name);
  const text = fs.readFileSync(target, 'utf8').replaceAll('\r\n', '\n');
  fs.writeFileSync(target, require('./light-selector-document-index.cjs')(name, text));
  return;
}
if (process.argv.includes('--epub')) {
  require('./light-epub-sync.cjs').sync(process.argv.slice(2)).catch(error => {
    console.error(error.message); process.exitCode = 1;
  });
  return;
}
const fs = require('node:fs');
const path = require('node:path');
const readerCacheBoundary = require('./light-reader-cache-boundary.cjs');
const applicationScope = require('./light-application-scope.cjs');
const project = path.resolve(__dirname, '..');
const args = process.argv.slice(2);
if (args.length !== 2) throw new Error('Usage: node scripts/sync-light-source.cjs <engine-directory> <application-directory>');
const engineSource = path.resolve(args[0]);
const source = path.resolve(args[1]);
const sourceRoot = path.join(source, 'entry/src/main/ets');
const engineRoot = path.join(engineSource, 'sourceengine/src/main/ets');
// Never fall back to the application's old sourceengine copy.
const sourceRoots = [engineRoot, sourceRoot];
const readText = filename => fs.readFileSync(filename, 'utf8').replaceAll('\r\n', '\n');
const sources = {
  engine: { repository: 'https://github.com/wip3l/harmony-book-source-engine',
    branch: 'main' },
  application: { repository: 'https://github.com/wip3l/qingye-reader',
    branch: 'main' }
};
const exportOwners = new Map();
const packageIndex = path.join(engineSource, 'sourceengine/Index.ts');
if (!fs.existsSync(packageIndex)) throw new Error(`Missing independent engine entry: ${packageIndex}`);
if (fs.existsSync(packageIndex)) {
  const index = fs.readFileSync(packageIndex, 'utf8');
  for (const match of index.matchAll(/export\s*\{([^}]+)\}\s*from\s*['"]\.\/src\/main\/ets\/([^'"]+)['"]/g)) {
    for (const name of match[1].split(',').map(value => value.trim()).filter(Boolean)) {
      if (exportOwners.has(name)) throw new Error(`Duplicate sourceengine export: ${name}`);
      exportOwners.set(name, match[2]);
    }
  }
}
const locate = name => sourceRoots.map(root => path.join(root, name)).find(fs.existsSync);
function provenance(filename) {
  const owner = filename.startsWith(engineRoot + path.sep) ? 'engine' : 'application';
  return { source: owner, upstreamPath: path.relative(owner === 'engine' ? engineSource : source, filename).replaceAll('\\', '/') };
}
function rewritePackageImports(name, text) {
  return text.replace(/\b(import|export)\s*\{([^}]+)\}\s*from\s*['"]@legado\/sourceengine['"];?/g,
    (all, keyword, members) => {
      const groups = new Map();
      for (const member of members.split(',').map(value => value.trim()).filter(Boolean)) {
        const symbol = member.split(/\s+as\s+/)[0];
        const owner = exportOwners.get(symbol);
        if (!owner) throw new Error(`Unknown sourceengine export ${symbol} in ${name}`);
        if (!groups.has(owner)) groups.set(owner, []);
        groups.get(owner).push(member);
      }
      return [...groups].map(([owner, symbols]) => {
        let relative = path.posix.relative(path.posix.dirname(name), owner);
        if (!relative.startsWith('.')) relative = './' + relative;
        return `${keyword} { ${symbols.join(', ')} } from '${relative}';`;
      }).join('\n');
    });
}
const target = path.join(project, 'entry/src/main/ets/service/rulesource/light/upstream');
const manifestPath = path.join(project, 'third_party/light-source/upstream.json');
const excluded = new Set(['model/data/AppDatabase.ts']);
const seeds = ['core/book/WebBookService.ts', 'core/book/SearchCoordinator.ts',
  'core/book/AudioUrlResolver.ts',
  'core/nativesource/SourceCoverLoader.ts',
  'core/book/ExploreCoordinator.ts', 'core/nativesource/NativeSourceService.ts',
  'core/book/ReaderInteractionProvider.ts', 'core/book/BookSourceScriptRunner.ts',
  'core/book/BookSourceLoginWebRuntime.ts', 'core/http/RawHttpTextClient.ts'];
const files = new Map();
const visit = name => {
  if (files.has(name) || excluded.has(name)) return;
  const filename = locate(name);
  if (!filename) throw new Error(`Missing upstream module: ${name}`);
  const text = readText(filename);
  files.set(name, text);
  const dependencies = applicationScope(name, name === 'core/nativesource/NativeImageScriptRunner.ts' ?
    text.replace(/^import .* from '@devzeng\/quickjs';\n/m, '')
      .replace(/^import .* from '\.\/NativeImageTransform';\n/m, '') : readerCacheBoundary(name, text));
  for (const match of rewritePackageImports(name, name === 'core/book/ReaderCacheBudget.ts' ? '' : dependencies).matchAll(/(?:from\s*|import\s*)['"]([^'"]+)['"]/g)) {
    if (match[1].startsWith('@legado/sourceengine')) throw new Error(`Unsupported package import: ${match[1]}`);
    if (!match[1].startsWith('.')) continue;
    const base = path.posix.normalize(path.posix.join(path.posix.dirname(name), match[1]));
    if (excluded.has(base + '.ts')) continue;
    const found = ['.ts', '.ets', '/index.ts', '/index.ets'].map(ext => base + ext).find(locate);
    if (!found) throw new Error(`Unresolved dependency ${name}: ${match[1]}`);
    const relative = found;
    if (relative.endsWith('.ets')) throw new Error(`UI dependency must be adapted explicitly: ${relative}`);
    visit(relative);
  }
};
seeds.forEach(visit);
const replaceMethod = (text, signature, body) => {
  const expression = new RegExp('(^  ' + signature + '[\\s\\S]*?\\n  \\})', 'm');
  if (!expression.test(text)) throw new Error(`Upstream method changed: ${signature}`);
  return text.replace(expression, body);
};
function adapt(name, text) {
  text = applicationScope(name, text);
  if (name === 'core/nativesource/NativeExpr.ts') text = require('./light-native-library-cache.cjs')(text);
  text = require('./light-native-expression-isolation.cjs')(name, text);
  text = require('./light-native-selector-batch.cjs')(name, text);
  text = require('./light-source-health.cjs')(name, text);
  text = require('./light-verification-page.cjs')(name, text);
  if (name === 'core/rule/AnalyzeRule.ts') {
    // Imported scripts own data payload construction; do not synthesize protocol-specific requests.
    for (const method of ['evalEncodedDataUrlJs', 'evalRawEncodedValue', 'parseJsonSafe', 'pickValue', 'extractLiteralAssignment']) {
      text = replaceMethod(text, 'private ' + method + '\\(', '');
    }
    text = text.replace('EncodedJsonMap, EncodedSourceUrl', 'EncodedSourceUrl');
    const shortcut = /^ +const (\w+) = this\.evalEncodedDataUrlJs\([^\n]+\);\n +if \(\1\) return \1;\n/gm;
    if ([...text.matchAll(shortcut)].length !== 3) throw new Error('Upstream data-script shortcut entries changed');
    text = text.replace(shortcut, '').replace(/\n{3,}/g, '\n\n');
  }
  if (name === 'core/book/BookSourceDataUrlSupport.ts') {
    const detectors = /^  static sourceUses\w+\(source: BookSource\): boolean \{\n    return false;\n  \}\n\n/gm;
    if ([...text.matchAll(detectors)].length !== 2) throw new Error('Upstream retired source detectors changed');
    text = text.replace(detectors, '');
    for (const method of ['isEncodedSource', 'getSingleSitePlatformName', 'buildRequestUrl',
      'normalizeExplorePlatform']) {
      text = replaceMethod(text, 'static ' + method + '\\(', '');
    }
    for (const method of ['search', 'getExplorePlatforms', 'getExploreEntries', 'explore',
      'getBookInfo', 'getChapterList', 'getContent']) {
      text = replaceMethod(text, 'static async ' + method + '\\(', '');
    }
    text = text.replace('Book, BookChapter, BookSource, SearchBook', 'BookSource')
      .replace(/^import \{ HttpClient \} from [^\n]+\n/m, '');
    const entry = /export class ExploreDataUrlEntry \{\n  title: string = '';\n  url: string = '';\n\}\n/;
    if (!entry.test(text)) throw new Error('Upstream retired discovery entry changed');
    text = text.replace(entry, '').replace(/\n{3,}/g, '\n\n');
  }
  if (name === 'core/book/ExploreCoordinator.ts') {
    const fallback = /^ +\} else if \(BookSourceDataUrlSupport\.sourceUses\w+\(source\)\) \{\n +platforms = await BookSourceDataUrlSupport\.getExplorePlatforms\(this\.http, source\);\n/m;
    if (!fallback.test(text)) throw new Error('Upstream retired discovery fallback changed');
    text = text.replace(fallback, '');
    const request = /^    const built = BookSourceDataUrlSupport\.buildRequestUrl\(source, url, String\(page\)\);\n    if \(built\) return built;\n/m;
    if (!request.test(text)) throw new Error('Upstream retired explore request shortcut changed');
    text = text.replace(request, '');
    const example = /^(    \/\/ Imported source lists commonly use unquoted keys immediately after the opening brace),\n    \/\/ for example [^\n]+\n/m;
    if (!example.test(text)) throw new Error('Upstream source-list comment changed');
    text = text.replace(example, '$1.\n');
    const fieldRepairComment = /^        \/\/ Explore rules use the same Legado field grammar as search rules\. Some sources \(notably\n        \/\/ API-backed sources such as [^\n]+\n        \/\/ evaluator on the first pass; do the same scalar\/fallback repair used by search so the\n        \/\/ detail route never receives an unevaluated expression\.\n/m;
    if (!fieldRepairComment.test(text)) throw new Error('Upstream explore field-repair comment changed');
    text = text.replace(fieldRepairComment,
      '        // Explore and search share the Legado field grammar. Repair unevaluated JSONPath/result\n' +
      '        // expressions from the batch evaluator before passing a scalar URL to the detail route.\n');
  }
  if (name === 'core/book/SearchCoordinator.ts') {
    const request = /^    const buildRequestUrl = BookSourceDataUrlSupport\.buildRequestUrl\(source, searchUrl, String\(this\.currentPage\),\n      keyword\);\n    if \(buildRequestUrl\) return buildRequestUrl;\n/m;
    if (!request.test(text)) throw new Error('Upstream retired search request shortcut changed');
    text = text.replace(request, '');
  }
  if (name === 'core/book/WebBookService.ts') {
    const shortcuts = /^    if \(BookSourceDataUrlSupport\.isEncodedSource\([^\n]+\) \{\n[\s\S]*?^    \}\n/gm;
    if ([...text.matchAll(shortcuts)].length !== 3) throw new Error('Upstream retired content shortcuts changed');
    text = text.replace(shortcuts, '');
  }
  text = readerCacheBoundary(name, text);
  if (name === 'core/book/ComicImagePipeline.ts') text = require('./light-image-protection.cjs')(text);
  if (name === 'core/book/ReaderCacheCoordinator.ts') {
    text = "import { ReaderCacheService } from '../../../../../ReaderCacheService';\n" + text;
    text = replaceMethod(text, 'static retainFile\\(', `  static retainFile(path: string): () => void {
    const normalized = ReaderCacheCoordinator.path(path);
    const release = ReaderCacheCoordinator.retain(ReaderCacheCoordinator.files, normalized);
    ReaderCacheService.hold(normalized);
    let released = false;
    return (): void => {
      if (released) return;
      released = true;
      release();
      ReaderCacheService.unhold(normalized);
    };
  }`);
  }
  if (name === 'core/book/ReaderCacheBudget.ts') return `
import { ReaderCacheService } from '../../../../../ReaderCacheService';
/** Cache lifetime belongs to the app, including active-reader holds and durable text chapters. */
export class ReaderCacheBudget {
  static touchComicFile(path: string): void { ReaderCacheService.record([path]).catch(() => {}); }
  static noteComicWrite(path?: string): void {
    if (path) ReaderCacheService.record([path]).catch(() => {});
    else ReaderCacheService.reconcile();
  }
}
`;
  if (name === 'core/book/WebBookService.ts') {
    const guard = '    if (!content || !content.includes(ReaderImageMarker.PREFIX)) return content;';
    if (text.split(guard).length !== 2) throw new Error('Upstream reader image entry changed');
    text = text.replace(guard, guard + '\n    if (cancelled()) throw new Error(HttpClient.CANCELLED_ERROR);' +
      '\n    // The app owns visible-image scheduling and source-bound decoding.' +
      '\n    if (SourceEngineHost.readerImagesDeferred(source)) return content;');
  }
  if (name === 'core/nativesource/NativeImageScriptRunner.ts') {
    text = text.replace(/^import .* from '@devzeng\/quickjs';\n/m, '')
      .replace(/^import .* from '\.\/NativeSourceCrypto';\n/m, '')
      .replace(/^import .* from '\.\/NativeImageTransform';\n/m, '');
    return replaceMethod(text, 'static async run\\(', `  static async run(js: string, fn: string, input: Uint8Array, context: NativeImageScriptContext,
    cancelled: () => boolean = (): boolean => false, label: string = 'content.imageDecode'): Promise<Uint8Array> {
    const code = this.program(js, fn, context, label);
    if (!input.length || input.length > this.MAX_BYTES) throw new Error('图片脚本输入须为 1 字节至 20 MiB');
    if (cancelled()) throw new Error('书源请求已取消');
    const executor = SourceEngineHost.imageScripts();
    if (!executor) throw new Error('Image script requires the isolated host');
    const bytes = await executor.run(code, input, cancelled);
    if (cancelled()) throw new Error('书源请求已取消');
    if (!bytes.length || bytes.length > this.MAX_BYTES) throw new Error('图片脚本输出超过限制');
    return bytes;
  }`);
  }
  // Execution policy stays in host ports; upstream owns the web-wait behavior.
  // This host deliberately has no synchronous or pooled QuickJS runtime. Keep the
  // optional upstream defaults out of the dependency graph; nativeScripts supplies both paths.
  if (name === 'core/nativesource/NativeJsLibrary.ts') return `
import type { NativeScriptLibrary } from './NativeExpr';
export class NativeJsLibrary {
  static check(_code: string, _names: string[], _functions: string[] = [],
    _calls: Array<{ path: string, name: string }> = []): string { return ''; }
  static forCode(_code: string): NativeScriptLibrary {
    return { has: () => true, call: () => { throw new Error('Native JS requires the isolated host'); } };
  }
}
`;
  if (name === 'core/nativesource/NativeScriptSessions.ts') return `
import type { NativeScriptEngine } from './NativeScriptHost';
export class NativeScriptSessions {
  static forCode(_code: string): NativeScriptEngine {
    throw new Error('Native script requires the isolated host');
  }
}
`;
  return rewritePackageImports(name, text).replaceAll('\r\n', '\n');
}

// Prepare and validate every transformation before mutating the working tree.
const generated = [...files].map(([name, original]) => ({ name, original, text: adapt(name, original) }));
// Both parsers have no platform imports. JSONPath must stay in the same bounded task
// as NativeExpr so each $.field access does not replay the entire batch across the host.
const ts = require(path.join(process.env.DEVECO_HOME, 'sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const exprOriginal = files.get('core/nativesource/NativeExpr.ts') + '\n' + files.get('core/rule/JsonPathEvaluator.ts');
const exprProgram = ts.transpileModule(exprOriginal, { compilerOptions: {
  target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS, removeComments: true
}}).outputText;
generated.push({ name: 'NativeExprProgram.ts', original: exprOriginal,
  origin: locate('core/nativesource/NativeExpr.ts'), generated: true,
  text: 'export const nativeExprProgram: string = ' + JSON.stringify(exprProgram) + ';\n' });
// Keep upstream CookieStore semantics reusable, while its persistence/session entry remains local.
const cookieOriginal = files.get('core/http/CookieStore.ts');
let cookieSemantics = cookieOriginal.replaceAll('CookieStore', 'LightCookieSemantics')
    .replace('fetchCookieSync(target)', 'fetchCookieSync(target, true)')
    .replace('fetchCookieSync(target, false, true)', 'fetchCookieSync(target, true, true)')
    .replaceAll('configCookieSync(target, value, false, true)', 'configCookieSync(target, value, true, true)')
    .replaceAll('configCookieSync(target, value)', 'configCookieSync(target, value, true)')
    .replace('clearAllCookiesSync()', 'clearAllCookiesSync(true)')
    .replace('private static withoutExpiredJwtCookies', 'static withoutExpiredJwtCookies');
cookieSemantics = replaceMethod(cookieSemantics, 'static saveAsync\\(',
  '  static saveAsync(): void { /* Encrypted persistence is flushed by the source lease. */ }');
generated.push({name:'core/http/LightCookieSemantics.ts',original:cookieOriginal,text:cookieSemantics,
  origin: locate('core/http/CookieStore.ts'), generated: true});
const page = fs.readFileSync(path.join(sourceRoot, 'pages/BookSource.ets'), 'utf8').replaceAll('\r\n', '\n');
const methods = ['parseBookSource', 'parseCompactRule', 'applyRuleToSearchRule', 'applyRuleToTocRule',
  'applyRuleToContentRule', 'applyRuleToBookInfoRule'].map(name => {
  const match = page.match(new RegExp('^  ' + name + '\\([\\s\\S]*?\\n  \\}', 'm'));
  if (!match) throw new Error(`Source import method changed: ${name}`);
  return match[0];
});
generated.push({ name: 'LightSourceImport.ts', original: methods.join('\n'),
  origin: path.join(sourceRoot, 'pages/BookSource.ets'), generated: true, text:
  `import { BookSource, SearchRule, ExploreRule, BookInfoRule, TocRule, ContentRule } from './model/data/Book';\n` +
  `export class LightSourceImport {\n${methods.join('\n\n')}\n}\n` });
// The package now provides a platform-free import entry; keep the existing application alias.
generated.push({ name: 'LightNativeImport.ts', original: files.get('core/nativesource/NativeSourceImport.ts'),
  origin: locate('core/nativesource/NativeSourceImport.ts'), generated: true,
  text: "export { NativeSourceImport as NativeSourceService } from './core/nativesource/NativeSourceImport';\n" });
// Upstream now shares the same resolver between playback and offline download; preserve the application alias.
generated.push({ name: 'LightAudioSupport.ts', original: files.get('core/book/AudioUrlResolver.ts'),
  origin: locate('core/book/AudioUrlResolver.ts'), generated: true,
  text: "export { AudioUrlResolver as LightAudioSupport } from './core/book/AudioUrlResolver';\n" });
const manifest = { schemaVersion: 3, sources, license: 'GPL-3.0',
  patches: ['host-visible-image-scheduling-v1', 'host-reader-cache-budget-v1', 'host-image-protection-v2',
    'host-reader-cache-boundary-v2', 'host-incognito-partitioned-cookies-v1', 'host-generic-source-rules-v3',
    'host-native-library-cache-v1', 'host-native-expression-isolation-v1', 'host-application-scope-v1',
    'host-native-selector-batch-v1', 'host-verification-page-v1'],
  files: generated.map(entry => ({ path: entry.name,
    ...provenance(entry.origin || locate(entry.name)),
    ...(entry.generated ? { generated: true } : {}) }))
};
const manifestText = JSON.stringify(manifest, null, 2) + '\n';
const license = readText(path.join(engineSource, 'LICENSE'));
const notice = readText(path.join(engineSource, 'NOTICE'));
const thirdPartyLegal = ['THIRD_PARTY_NOTICES.md', 'THIRD_PARTY_LICENSES.txt']
  .map(name => ({ name, text: readText(path.join(engineSource, name)) }));
for (const entry of generated) {
  const filename = path.join(target, entry.name);
  fs.mkdirSync(path.dirname(filename), { recursive: true });
  fs.writeFileSync(filename, entry.text);
}
const licenseDir = path.dirname(manifestPath);
fs.mkdirSync(licenseDir, { recursive: true });
fs.writeFileSync(path.join(licenseDir, 'LICENSE'), license);
fs.writeFileSync(path.join(licenseDir, 'NOTICE'), notice);
const packagedLicense = path.join(project, 'entry/src/main/resources/rawfile/third_party/light-source/LICENSE');
fs.mkdirSync(path.dirname(packagedLicense), {recursive:true});
fs.writeFileSync(packagedLicense, license);
fs.writeFileSync(path.join(path.dirname(packagedLicense), 'NOTICE'), notice);
for (const entry of thirdPartyLegal) {
  fs.writeFileSync(path.join(licenseDir, entry.name), entry.text);
  fs.writeFileSync(path.join(path.dirname(packagedLicense), entry.name), entry.text);
}
fs.writeFileSync(manifestPath, manifestText);
console.log(`Imported ${generated.length} files from the engine and application helper directories.`);
