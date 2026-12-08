import { JsRuntime } from './JsRuntime';
import { RuleContext } from './RuleContext';
import { VerificationSupport } from '../http/VerificationSupport';
import { EncodedSourceUrl } from '../book/EncodedSourceUrl';
import { JsonPathEvaluator } from './JsonPathEvaluator';
import { JavaRegexCompat } from './JavaRegexCompat';
import { ScriptEngine, ScriptEngineContext } from './ScriptEngine';
import { BookUrlResolver } from '../book/BookUrlResolver';
import { RuleExecutionTarget, RuleValue, RuleValueKind } from './RuleValue';
import { SourceScriptNotice } from '../book/SourceScriptNotice';

const MAX_HTML_PARSE_LENGTH = 4 * 1024 * 1024;

interface ParsedSimpleSelector {
  tag: string;
  id: string;
  classes: string[];
  attrs: Array<Record<string, string>>;
  notAttrs: Array<Record<string, string>>;
  nthChild: number | null;
  nthOfType: number | null;
  indexStart: number | null;
  indexEnd: number | null;
  indexValues: number[];
  excludeIndices: number[];
}

/** matchSimpleElements 对一条简单选择器的预处理结果：伪类拆出来后剩下的部分已解析。只读。 */
interface SimpleSelectorQuery {
  containsText: string;
  hasSelector: string;
  notSelector: string;
  positionMode: string;
  positionValue: number;
  parsed: ParsedSimpleSelector | null;
}

function isVoidHtmlTag(tag: string): boolean {
  return tag === 'area' || tag === 'base' || tag === 'br' || tag === 'col' || tag === 'embed' ||
    tag === 'hr' || tag === 'img' || tag === 'input' || tag === 'link' || tag === 'meta' ||
    tag === 'param' || tag === 'source' || tag === 'track' || tag === 'wbr';
}

function sameTagPattern(tag: string): RegExp {
  return new RegExp(`<\\/?${tag.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?:\\s[^>]*)?>`, 'gi');
}

/** 从开始标签往后数同名标签的深度，数到 0 处为止；没有配对的结束标签时只取开始标签。 */
function sliceElementByDepth(html: string, startIndex: number, startTag: string, tag: string): string {
  if (isVoidHtmlTag(tag.toLowerCase())) return startTag;
  const re = sameTagPattern(tag);
  re.lastIndex = startIndex + startTag.length;
  let depth = 1;
  let m: RegExpExecArray | null;
  while ((m = re.exec(html)) !== null) {
    if (m[0].startsWith('</')) depth--;
    else if (!m[0].endsWith('/>')) depth++;
    if (depth === 0) return html.substring(startIndex, re.lastIndex);
  }
  return startTag;
}

/**
 * 在同一段 HTML 里逐个切出整元素。逐个数深度时，结束标签省略（目录页常见的 <li>、<dd>）或同名元素
 * 层层嵌套的话，每个元素都要扫到文末，几千项的大页面会把主线程卡住几秒以上。
 * 同一标签切过 DIRECT_LIMIT 个以后，整段只扫一遍、用栈给每个开始标签配上结束位置，之后查表。
 * 栈配对与数深度结果相同：某个开始标签被弹出的那一处，正是从它往后数深度归零的那一处。
 * 表里查不到的位置（自闭合的开始标签、扫描起点对不上）仍按深度数。
 */
class SelectorOpeningTag {
  constructor(readonly start: number, readonly opening: string, readonly tag: string,
    readonly attrs: string, readonly generic: boolean) {}
}

class ElementSpanIndex {
  private openings: SelectorOpeningTag[] | null = null;
  private byTag: Map<string, SelectorOpeningTag[]> = new Map();

  matching(tag: string): SelectorOpeningTag[] {
    if (this.openings === null) {
      this.openings = [];
      if (AnalyzeRule.elementDocumentScanner) {
        const values = AnalyzeRule.elementDocumentScanner(this.html);
        for (let at = 0; at < values.length; at += 5) {
          const start = values[at], end = values[at + 1], nameEnd = values[at + 2];
          const name = this.html.substring(start + 1, nameEnd);
          const entry = new SelectorOpeningTag(start, this.html.substring(start, end), name,
            this.html.substring(nameEnd, end - 1), values[at + 4] === 1);
          const key = name.toLowerCase();
          let entries = this.byTag.get(key);
          if (entries === undefined) { entries = []; this.byTag.set(key, entries); }
          entries.push(entry);
          if (entry.generic) this.openings.push(entry);
          let ends = this.ends.get(key);
          if (ends === undefined) { ends = new Map(); this.ends.set(key, ends); }
          ends.set(start, values[at + 3]);
        }
      } else {
        const regex = /<([a-zA-Z][a-zA-Z0-9_-]*)(\s[^>]*)?>/gi;
        let match: RegExpExecArray | null;
        while ((match = regex.exec(this.html)) !== null) {
          const entry = new SelectorOpeningTag(match.index, match[0], match[1], match[2] || '', true);
          this.openings.push(entry);
          const key = entry.tag.toLowerCase();
          let entries = this.byTag.get(key);
          if (entries === undefined) { entries = []; this.byTag.set(key, entries); }
          entries.push(entry);
        }
      }
    }
    return tag ? this.byTag.get(tag.toLowerCase()) || [] : this.openings;
  }

  private static readonly DIRECT_LIMIT: number = 4;
  private readonly html: string;
  private readonly counts: Map<string, number> = new Map<string, number>();
  /** 开始标签位置 → 配对结束标签之后的位置；-1 表示到文末都没有配上。 */
  private readonly ends: Map<string, Map<number, number>> = new Map<string, Map<number, number>>();

  constructor(html: string) {
    this.html = html;
  }

  slice(startIndex: number, startTag: string, tag: string): string {
    const lower = tag.toLowerCase();
    if (isVoidHtmlTag(lower)) return startTag;
    if (!startTag.endsWith('/>')) {
      let table = this.ends.get(lower);
      if (!table) {
        const count = (this.counts.get(lower) || 0) + 1;
        this.counts.set(lower, count);
        if (count > ElementSpanIndex.DIRECT_LIMIT) {
          table = this.pairTags(tag);
          this.ends.set(lower, table);
        }
      }
      if (table) {
        const end = table.get(startIndex);
        if (end !== undefined) return end < 0 ? startTag : this.html.substring(startIndex, end);
      }
    }
    return sliceElementByDepth(this.html, startIndex, startTag, tag);
  }

  private pairTags(tag: string): Map<number, number> {
    if (AnalyzeRule.elementTagScanner) {
      const pairs = AnalyzeRule.elementTagScanner(this.html, tag);
      const indexed = new Map<number, number>();
      for (let i = 0; i < pairs.length; i += 2) indexed.set(pairs[i], pairs[i + 1]);
      return indexed;
    }
    const table = new Map<number, number>();
    const open: number[] = [];
    const re = sameTagPattern(tag);
    let m: RegExpExecArray | null;
    while ((m = re.exec(this.html)) !== null) {
      if (m[0].startsWith('</')) {
        const start = open.pop();
        if (start !== undefined) table.set(start, re.lastIndex);
      } else if (!m[0].endsWith('/>')) {
        open.push(m.index);
        table.set(m.index, -1);
      }
    }
    return table;
  }
}

export class AnalyzeRule {
  static elementDocumentScanner: ((html: string) => number[]) | undefined;
  static elementTagScanner: ((html: string, tag: string) => number[]) | undefined;
  private sharedElementSpans: Map<string, ElementSpanIndex> | null = null;

  reuseElementSpansFrom(analyzer: AnalyzeRule): AnalyzeRule {
    if (analyzer.sharedElementSpans === null) analyzer.sharedElementSpans = new Map<string, ElementSpanIndex>();
    this.sharedElementSpans = analyzer.sharedElementSpans;
    return this;
  }

  private elementSpans(html: string): ElementSpanIndex {
    if (this.sharedElementSpans === null) this.sharedElementSpans = new Map<string, ElementSpanIndex>();
    let spans = this.sharedElementSpans.get(html);
    if (spans === undefined) {
      spans = new ElementSpanIndex(html);
      this.sharedElementSpans.set(html, spans);
    }
    return spans;
  }

  // Abuse guards for a single rule evaluation. The former 5,000 / 20,000 ceilings silently cut
  // catalogs of long novels (8,000+ chapters) down to 5,001 entries.
  private static readonly MAX_LIST_RESULTS: number = 50000;
  private static readonly MAX_VISITED_NODES: number = 200000;
  // 目录逐章取字段时同一条规则要执行上万次，只与规则文本有关的中间结果按文本缓存。
  // 只放只读的解析结果和不带 g/y 标志的正则（没有 lastIndex 状态，嵌套调用共用也安全）；条目过多时整体清空。
  private static readonly RULE_CACHE_LIMIT: number = 512;
  private static attrPatterns: Map<string, RegExp[]> = new Map<string, RegExp[]>();
  private static classPatterns: Map<string, RegExp> = new Map<string, RegExp>();
  private static simpleSelectors: Map<string, SimpleSelectorQuery> = new Map<string, SimpleSelectorQuery>();
  private static readonly KNOWN_ATTRS: string[] = ['href', 'src', 'content', 'data-src', 'data-lazy', 'data-original',
    'data-bid', 'onclick', 'title', 'alt', 'class', 'id'];
  private static readonly COMMON_TAGS: string[] = ['a', 'article', 'audio', 'body', 'br', 'button', 'dd', 'div', 'dl',
    'dt', 'em', 'footer', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'head', 'header', 'html', 'i', 'iframe', 'img',
    'input', 'label', 'li', 'main', 'meta', 'nav', 'ol', 'option', 'p', 'script', 'section', 'select', 'source', 'span',
    'strong', 'table', 'tbody', 'td', 'textarea', 'th', 'thead', 'title', 'tr', 'ul', 'video'];
  private content: string = '';
  private baseUrl: string = '';
  private ctx: RuleContext;
  private js: JsRuntime;
  private scriptEngine: ScriptEngine;
  // 阅读阶段（详情/目录/正文）由调用方设置，脚本里的 java.toast 才会转给 SourceScriptNotice 显示。
  private noticeStage: string = '';
  private noticeSourceName: string = '';
  // 原生书源的 `##` 可以串联多对，见 applyProcessor；兼容书源不开。
  private chainReplacements: boolean = false;
  // 主线程上同步执行的截止时间，见 setDeadline；0 表示不限。
  private deadlineAt: number = 0;
  private deadlineHit: boolean = false;

  constructor(content: string = '', baseUrl: string = '', ctx?: RuleContext) {
    this.content = content;
    this.baseUrl = baseUrl;
    this.ctx = ctx || new RuleContext();
    this.js = new JsRuntime();
    this.bindCookieSource();
    this.js.setVar('baseUrl', baseUrl);
    this.scriptEngine = new ScriptEngine(this.js);
  }

  /**
   * Bounds this rule's synchronous work on the main thread. Rule evaluation cannot yield midway, so a list rule that
   * runs JS on every element (`…@js:…`) over a large page could block past HarmonyOS' 6-second freeze kill. Once the
   * deadline passes, every further JS evaluation returns '' at once, so per-element loops finish quickly; the caller
   * checks deadlineExceeded() and reports the source as failed instead of using the partial list.
   */
  setDeadline(ms: number): AnalyzeRule {
    this.deadlineAt = ms > 0 ? Date.now() + ms : 0;
    this.deadlineHit = false;
    return this;
  }

  /** True when setDeadline's budget ran out and at least one JS evaluation was skipped. */
  deadlineExceeded(): boolean {
    return this.deadlineHit;
  }

  setContent(c: string): AnalyzeRule { this.content = c; return this; }
  /** 原生书源的选择器调用：`##` 可以串联多对替换。 */
  enableChainedReplacements(): AnalyzeRule { this.chainReplacements = true; return this; }
  setBaseUrl(u: string): AnalyzeRule {
    this.baseUrl = u;
    this.js.setVar('baseUrl', u);
    return this;
  }
  setContext(ctx: RuleContext): AnalyzeRule {
    this.ctx = ctx;
    this.bindCookieSource();
    return this;
  }

  /** 让 JsRuntime 里的 cookie.* 调用知道自己属于哪个书源；上下文里没有书源地址时不覆盖已有值。 */
  private bindCookieSource(): void {
    const sourceUrl = this.ctx.get('source.bookSourceUrl') || this.ctx.get('bookSourceUrl');
    if (sourceUrl) this.js.setVar('source.bookSourceUrl', sourceUrl);
  }
  getContext(): RuleContext { return this.ctx; }
  setJsVar(k: string, v: string): AnalyzeRule { this.js.setVar(k, v); return this; }
  setNoticeScope(stage: string, sourceName: string): AnalyzeRule {
    this.noticeStage = stage || '';
    this.noticeSourceName = sourceName || '';
    return this;
  }

  private reportScriptToast(env: ScriptEngineContext): void {
    if (this.noticeStage && env.toastMessage) {
      SourceScriptNotice.emit(this.noticeStage, this.noticeSourceName, env.toastMessage);
    }
  }

  private scriptEnv(): ScriptEngineContext {
    const env = new ScriptEngineContext();
    env.content = this.content;
    env.baseUrl = this.baseUrl;
    env.ctx = this.ctx;
    return env;
  }

  // === 主入口 ===

  getString(rule: string, isUrl: boolean = false): string {
    const values = this.execute(rule, RuleExecutionTarget.STRING, isUrl);
    return values.length > 0 ? values[0].asString() : '';
  }

  getStringList(rule: string): string[] {
    return this.execute(rule, RuleExecutionTarget.STRING_LIST)
      .map((value: RuleValue): string => value.asString());
  }

  getElements(rule: string): string[] {
    return this.execute(rule, RuleExecutionTarget.ELEMENTS)
      .map((value: RuleValue): string => value.asString());
  }

  /**
   * One typed gateway for the three public rule result shapes.  Recursive rule evaluation remains
   * inside AnalyzeRule, but conversion to the legacy string API now happens only after this
   * boundary.  That prevents list element, JSON and regex-group contexts from becoming display
   * text before a following field rule consumes them.
   */
  execute(rule: string, target: string = RuleExecutionTarget.STRING, isUrl: boolean = false): RuleValue[] {
    if (target === RuleExecutionTarget.ELEMENTS) return this.executeElementValues(rule);
    if (target === RuleExecutionTarget.STRING_LIST) return this.executeStringListValues(rule);
    // Android Legado joins every non-URL match with a newline. URL rules are the exception:
    // callers need one address, so only their first match is used.
    const extracted = this.analyzeFirst(rule, !isUrl);
    const value = isUrl ? this.resolveUrl(extracted) : extracted;
    return value ? [this.classifyValue(value)] : [];
  }

  private executeStringListValues(rule: string): RuleValue[] {
    if (!rule) return [];
    if (this.findTopLevelProcessor(rule, '##') === 0) {
      const processed = this.applyProcessor(this.content, rule);
      // Android converts the post-processed String to a one-item list even when the first-match
      // form did not match and therefore produced an empty string.
      return [this.classifyValue(processed)];
    }
    // analyze() deliberately removes the replacement suffix before extraction. Android applies
    // that suffix to every list member, rather than once to the joined string.
    return this.analyze(rule).map((item: string): RuleValue => {
      return this.classifyValue(this.applyProcessor(item, rule));
    });
  }

  private executeElementValues(rule: string): RuleValue[] {
    if (!rule) return [RuleValue.htmlElement(this.content)];
    // Legado uses a leading "-" on list rules to request reverse ordering.
    // Keep the convention at the element-list boundary so it works for both
    // JSONPath and HTML/CSS rules without changing scalar/regex semantics.
    let elementRule = rule.trim();
    const reverse = elementRule.startsWith('-') && elementRule.length > 1;
    if (reverse) elementRule = elementRule.substring(1).trim();
    // 防止超大 HTML 进入正则/CSS 解析，但 JSON 接口列表仍需要正常走 JSONPath。
    if (this.content.length > MAX_HTML_PARSE_LENGTH && !this.isJsonPathLikeRule(elementRule)) return [];
    const jsElements = this.evalJsElementsRule(elementRule)
      .map((item: string): RuleValue => this.classifyValue(item, RuleValueKind.JS_VALUE));
    if (jsElements.length > 0) return reverse ? jsElements.reverse() : jsElements;
    const regexElements = this.evalAllInOneRegexElements(elementRule);
    if (regexElements.length > 0) return reverse ? regexElements.reverse() : regexElements;
    // A CSS list rule selects element contexts, not their display text. Keeping the outer HTML is
    // essential because item rules commonly extract attributes (href/src/data-*) or run a regex
    // against the card after the list has been split. Scalar CSS rules continue to return text.
    const effectiveRule = this.stripProcessor(elementRule).trim();
    const cssSelector = this.cssSelectorForElements(effectiveRule);
    if (cssSelector) {
      const cssElements = this.matchElements(cssSelector)
        .map((item: string): RuleValue => RuleValue.htmlElement(item));
      if (cssElements.length > 0) return reverse ? cssElements.reverse() : cssElements;
      // An explicit CSS rule is unambiguous. Falling through to scalar analysis would turn a
      // legitimate empty list into the full page or selector text.
      if (effectiveRule.toLowerCase().startsWith('@css:')) return [];
    }
    const items = this.analyze(elementRule).map((item: string): RuleValue => this.classifyValue(item));
    if (items.length > 0) return reverse ? items.reverse() : items;
    // A non-empty list rule with no matches is empty in Android Legado. The old whole-page
    // fallback produced one false item and hid broken selectors from the caller.
    return [];
  }

  private classifyValue(value: string, preferredKind: string = ''): RuleValue {
    if (preferredKind === RuleValueKind.HTML_ELEMENT) return RuleValue.htmlElement(value);
    const text = value || '';
    const trimmed = text.trim();
    if (preferredKind === RuleValueKind.JS_VALUE) {
      try { return RuleValue.jsValue(JSON.parse(trimmed) as Object, text); } catch (_) {
        return new RuleValue(RuleValueKind.JS_VALUE, text, text as Object);
      }
    }
    return RuleValue.fromExternal(text);
  }

  private cssSelectorForElements(rule: string): string {
    let value = (rule || '').trim();
    const lowerValue = value.toLowerCase();
    const explicit = lowerValue.startsWith('@css:');
    if (explicit) value = value.substring(5).trim();
    if (!value || lowerValue.startsWith('@json:') || lowerValue.startsWith('@xpath:') || value.startsWith('//') ||
      value.startsWith('/') || value.startsWith('$') || value.startsWith('@.') || value.startsWith(':') ||
      value.startsWith('%') || value.startsWith('js:') || value.startsWith('@js:') || value.startsWith('<js>')) {
      return '';
    }
    // getElements selects contexts. Ignore a scalar attribute/text suffix if a source included
    // one accidentally, matching JSoup's element-list boundary rather than scalar evalCss().
    const atIndex = value.lastIndexOf('@');
    if (atIndex > 0) {
      const suffix = value.substring(atIndex + 1);
      if (suffix === 'text' || suffix === 'html' || this.isAttrName(suffix)) value = value.substring(0, atIndex);
    }
    return explicit || /^[A-Za-z*#.\[]/.test(value) ? value.trim() : '';
  }

  private evalAllInOneRegexElements(rule: string): RuleValue[] {
    const effective = this.stripProcessor((rule || '').trim());
    if (!effective.startsWith(':') || effective.length < 2) return [];
    const regexRules = this.splitCombinedRule(effective.substring(1), '&&')
      .map((item: string): string => item.trim()).filter((item: string): boolean => item.length > 0);
    if (regexRules.length === 0) return [];
    let input = this.content;
    for (let index = 0; index < regexRules.length; index++) {
      try {
        const regex = this.compileLegadoRegex(regexRules[index], true);
        const last = index === regexRules.length - 1;
        const values: RuleValue[] = [];
        let concatenated = '';
        let match: RegExpExecArray | null;
        while ((match = regex.exec(input)) !== null) {
          if (last) {
            const record: Record<string, string> = {};
            const groups: string[] = [];
            for (let groupIndex = 0; groupIndex < match.length; groupIndex++) {
              const group = match[groupIndex] || '';
              groups.push(group);
              record[`$${groupIndex}`] = group;
            }
            values.push(RuleValue.regexGroups(record, groups));
          } else {
            concatenated += match[0] || '';
          }
          if (values.length > AnalyzeRule.MAX_LIST_RESULTS) break;
          if ((match[0] || '').length === 0) regex.lastIndex++;
        }
        if (last) return values;
        if (!concatenated) return [];
        input = concatenated;
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  private compileLegadoRegex(pattern: string, global: boolean): RegExp {
    // Legado 书源里的直接正则按 Java/Kotlin 方言书写，交给兼容层转换后再编译。
    return JavaRegexCompat.compile(pattern, global ? 'g' : '');
  }

  private isJsonPathLikeRule(rule: string): boolean {
    const effective = this.stripProcessor((rule || '').trim());
    return effective.startsWith('$') || effective.startsWith('@.') || effective.startsWith('@json:');
  }

  private evalJsElementsRule(rule: string): string[] {
    const match = (rule || '').match(/^\s*\+?\s*<js>([\s\S]*?)<\/js>\s*$/i);
    if (!match) return [];
    const value = this.evalJsBlockSideEffects(match[1]);
    return this.jsonArrayToElementStrings(value);
  }

  private jsonArrayToElementStrings(value: string): string[] {
    const text = (value || '').trim();
    if (!text.startsWith('[')) return [];
    try {
      const data = JSON.parse(text) as Object[];
      if (!Array.isArray(data)) return [];
      return data.map((item: Object): string => typeof item === 'string' ? item : JSON.stringify(item));
    } catch (_) {
      return [];
    }
  }

  // === 核心解析 ===

  analyze(rule: string): string[] {
    if (!rule) return [];
    rule = this.applyJsBlocks(rule);
    const effective = this.stripProcessor(rule);
    if (!effective) return [];

    if (effective.startsWith('@json:')) {
      return this.jsonPathToStrings(effective.substring(6).trim());
    }

    if (effective.startsWith('js:')) {
      const value = this.evalJsBlockSideEffects(effective.substring(3));
      return value ? [value] : [];
    }

    const orParts = this.splitCombinedRule(effective, '||');
    if (orParts.length > 1) {
      const parts = orParts;
      for (const part of parts) {
        const values = this.analyze(part).filter((value: string): boolean => this.isNonEmptyRuleValue(value));
        if (values.length > 0) return values;
      }
      return [];
    }

    const andParts = this.splitCombinedRule(effective, '&&');
    if (andParts.length > 1) {
      const values: string[] = [];
      for (const part of andParts) {
        values.push(...this.analyze(part));
      }
      return values;
    }

    const interleaveParts = this.splitCombinedRule(effective, '%%');
    if (interleaveParts.length > 1) {
      const groups = interleaveParts.map(part => this.analyze(part));
      const values: string[] = [];
      const length = groups.length > 0 ? groups[0].length : 0;
      for (let i = 0; i < length; i++) {
        for (const group of groups) if (i < group.length) values.push(group[i]);
      }
      return values;
    }

    // 模板规则优先处理，避免 /book/{{$.id}} 或 /book/{$.id} 被误当 CSS
    if (effective.includes('{{') || /(^|[^{])\{(\$[.\[]|@\.)/.test(effective)) {
      return [this.evalTemplateRule(effective)];
    }

    if (/^\$\d+$/.test(effective)) {
      const jsonV = this.evalJsonPath(effective);
      if (jsonV !== undefined && jsonV !== null) return [this.jsonValueToString(jsonV)];
    }

    if (this.isJsonContent() && effective.startsWith('.') && !effective.startsWith('..')) {
      // Legado treats a root-relative filter as applying to the first nested array whose
      // items satisfy it. APIs commonly wrap that array in data/books or similar objects.
      const nestedFilterValues = this.evalTopLevelArrayFilter(effective);
      if (nestedFilterValues.length > 0) return this.jsonPathArrayToStrings(nestedFilterValues);
      const jsonV = this.evalJsonPath('$' + effective);
      if (Array.isArray(jsonV)) return this.jsonPathArrayToStrings(jsonV as Object[]);
      if (jsonV !== undefined && jsonV !== null) return [this.jsonValueToString(jsonV)];
    }

    if (this.isJsonContent() && /^[A-Za-z_][A-Za-z0-9_]*$/.test(effective)) {
      const jsonV = this.evalJsonPath(`$.${effective}`);
      if (Array.isArray(jsonV)) return this.jsonPathArrayToStrings(jsonV as Object[]);
      if (jsonV !== undefined && jsonV !== null) return [this.jsonValueToString(jsonV)];
    }

    const xpathV = this.evalXPathBasic(effective);
    if (xpathV.length > 0) return xpathV;

    const legacyV = this.evalLegacyRule(effective);
    if (legacyV.length > 0) return legacyV;

    // JSONPath
    const jsonV = this.evalJsonPath(effective);
    if (Array.isArray(jsonV)) return this.jsonPathArrayToStrings(jsonV as Object[]);
    if (jsonV !== undefined && jsonV !== null) return [this.jsonValueToString(jsonV)];

    // CSS 选择器
    const cssV = this.evalCss(effective);
    if (cssV.length > 0) return cssV;

    // Regex
    if (effective.startsWith('%')) {
      try {
        const m = this.content.match(new RegExp(effective.substring(1)));
        return m ? Array.from(m).map(value => value || '') : [];
      } catch (_) {
        return [];
      }
    }

    const regexV = this.evalRegexRule(effective);
    if (regexV.length > 0) return regexV;

    // 纯文本/html
    if (effective === 'text') return [this.stripHtml(this.content)];
    if (effective === 'html') return [this.content];

    // 默认 CSS
    return this.evalCss(effective);
  }

  analyzeFirst(rule: string, joinMatches: boolean = true): string {
    if (!rule) return '';
    const originalRule = rule;
    const pureJs = rule.match(/^\s*<js>([\s\S]*?)<\/js>\s*$/i);
    if (pureJs) {
      return this.evalJsBlockSideEffects(pureJs[1]) || this.evalResultJs(pureJs[1], this.content);
    }
    const embeddedJs = rule.match(/^([\s\S]+?)<js>([\s\S]*?)<\/js>([\s\S]*)$/i);
    if (embeddedJs && embeddedJs[1].trim()) {
      const baseValue = this.analyzeFirst(embeddedJs[1].trim());
      const jsValue = this.evalResultJs(embeddedJs[2], baseValue);
      return this.applyProcessor(jsValue, embeddedJs[3] || '');
    }
    rule = this.applyJsBlocks(rule);

    // 处理 @put:{key:value} - 存储变量，value 按普通规则执行后写入上下文
    const putBlock = this.extractPutBlock(rule);
    if (putBlock) {
      this.applyPutBlock(putBlock.body);
      rule = (rule.substring(0, putBlock.start) + rule.substring(putBlock.end)).trim();
      if (!rule) return '';
    }

    const directGet = this.evalDirectGetRule(rule);
    if (directGet !== null) return directGet;

    // 处理 @get:{key} 替换
    rule = rule.replace(/@get:\{([^}]+)\}/g, (_: string, key: string) => {
      return this.ctx.get(key.trim());
    });

    // Android Legado keeps the current content as the input when a rule starts directly with a
    // replacement processor (`##match##replacement`). This form is common for turning an href in
    // a whole search-result card into a canonical book URL.
    if (this.findTopLevelProcessor(rule, '##') === 0) {
      return this.applyProcessor(this.content, rule);
    }

    // Resolve extraction fallbacks before JS-like expression heuristics. A suffix such as
    // `@js:'prefix' + result` belongs to the selected branch, not to the whole source body.
    const combinedValue = this.analyzeCombinedFirst(rule, joinMatches);
    if (combinedValue !== null) return combinedValue;

    if (!rule.includes('@js:') && rule.includes('result') && rule.includes('+')) {
      const jsLikeValue = this.evalResultJs(rule, this.content);
      if (jsLikeValue && jsLikeValue !== rule) return this.applyProcessor(jsLikeValue, originalRule);
    }

    // 处理 @js: 前缀规则（JS 模板拼接，如 @js:'url'+$.nid+'/'+$.cid）
    if (rule.startsWith('@js:')) {
      return this.evalJsTemplate(rule.substring(4), this.content);
    }

    if (rule.startsWith('js:')) {
      return this.evalJsBlockSideEffects(rule.substring(3));
    }

    if (rule.startsWith('@json:')) {
      const values = this.jsonPathToStrings(rule.substring(6).trim());
      return values.length > 0 ? values[0] : '';
    }

    const literalEffective = this.stripProcessor(rule).trim();
    if (!literalEffective.includes('{{') && !/(^|[^{])\{(\$[.\[]|@\.)/.test(literalEffective) &&
      (/^(?:https?:|\/|data:)/.test(literalEffective) ||
      literalEffective === 'true' || literalEffective === 'false')) {
      return this.applyProcessor(literalEffective, rule);
    }

    const values = this.analyze(rule)
      .map((value: string): string => this.applyProcessor(value, originalRule))
      .filter((value: string): boolean => value.length > 0);
    if (values.length === 0) return '';
    return joinMatches ? values.join('\n') : values[0];
  }

  private analyzeCombinedFirst(rule: string, joinMatches: boolean): string | null {
    if (rule.startsWith('@js:') || rule.startsWith('js:')) return null;
    const extractionRule = this.stripProcessor(rule);
    const orParts = this.splitCombinedRule(extractionRule, '||');
    if (orParts.length <= 1) return null;

    const processorSuffix = rule.substring(extractionRule.length);
    for (const part of orParts) {
      const value = this.analyzeFirst(part + processorSuffix, joinMatches);
      if (this.isNonEmptyRuleValue(value)) return value;
    }
    return '';
  }

  private isNonEmptyRuleValue(value: string): boolean {
    return !!value && value.trim().length > 0;
  }

  private extractPutBlock(rule: string): { start: number, end: number, body: string } | null {
    const marker = '@put:{';
    const start = rule.indexOf(marker);
    if (start < 0) return null;
    const bodyStart = start + marker.length;
    let depth = 1;
    let quote = '';
    for (let i = bodyStart; i < rule.length; i++) {
      const ch = rule.charAt(i);
      if (quote) {
        if (ch === quote && rule.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") {
        quote = ch;
        continue;
      }
      if (ch === '{') depth++;
      if (ch === '}') {
        depth--;
        if (depth === 0) {
          return { start: start, end: i + 1, body: rule.substring(bodyStart, i) };
        }
      }
    }
    return null;
  }

  private applyPutBlock(body: string): void {
    const parts = this.splitTopLevel(body, [',', ';']);
    for (const part of parts) {
      const idx = this.indexOfTopLevel(part, ':');
      if (idx <= 0) continue;
      const key = this.stripQuotes(part.substring(0, idx).trim());
      let valueRule = part.substring(idx + 1).trim();
      valueRule = this.stripQuotes(valueRule);
      if (!key) continue;
      const value = this.evaluatePutValue(valueRule);
      this.ctx.put(key, value);
    }
  }

  private evaluatePutValue(valueRule: string): string {
    if (!valueRule) return '';
    if (valueRule.startsWith('@get:{')) {
      const value = this.evalDirectGetRule(valueRule);
      if (value !== null) return value;
    }
    const values = this.analyze(valueRule);
    if (values.length > 0) {
      const processed = values
        .map(value => this.applyProcessor(value, valueRule))
        .filter(value => value.length > 0);
      return processed.join('\n');
    }
    return valueRule;
  }

  private evalDirectGetRule(rule: string): string | null {
    const match = rule.match(/^@get:\{([^}]+)\}([\s\S]*)$/);
    if (!match) return null;
    let value = this.ctx.get(match[1].trim());
    const suffix = match[2] || '';
    if (!suffix) return value;
    const processors = suffix.split('@').map(part => part.trim()).filter(part => part.length > 0);
    for (const processor of processors) {
      if (processor === 'text' || processor === 'ownText' || processor === 'textNodes') {
        value = this.stripHtml(value);
      } else if (processor === 'html') {
        value = value;
      } else if (processor.startsWith('js:')) {
        value = this.evalResultJs(processor.substring(3), value);
      } else if (this.isAttrName(processor)) {
        value = this.extractAttr(value, processor);
      }
      if (!value) break;
    }
    return value;
  }

  private splitTopLevel(text: string, separators: string[]): string[] {
    const result: string[] = [];
    let depth = 0;
    let quote = '';
    let start = 0;
    for (let i = 0; i < text.length; i++) {
      const ch = text.charAt(i);
      if (quote) {
        if (ch === quote && text.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '(' || ch === '[' || ch === '{') depth++;
      if (ch === ')' || ch === ']' || ch === '}') depth--;
      if (depth === 0 && separators.includes(ch)) {
        const part = text.substring(start, i).trim();
        if (part) result.push(part);
        start = i + 1;
      }
    }
    const last = text.substring(start).trim();
    if (last) result.push(last);
    return result;
  }

  private indexOfTopLevel(text: string, target: string): number {
    return this.indexOfTopLevelFrom(text, target, 0);
  }

  private indexOfTopLevelFrom(text: string, target: string, from: number): number {
    let depth = 0;
    let quote = '';
    for (let i = from; i < text.length; i++) {
      const ch = text.charAt(i);
      if (quote) {
        if (ch === quote && text.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '(' || ch === '[' || ch === '{') depth++;
      if (ch === ')' || ch === ']' || ch === '}') depth--;
      if (depth === 0 && ch === target) return i;
    }
    return -1;
  }

  private handlePrefixAes(aesArgs: string, sourceJson: string): string {
    // aesArgs 格式: String(result).substring(28), "key", "iv"
    // 或: result, "key", "iv"
    const args = this.splitArgs(aesArgs);
    if (args.length < 2) return '';
    // 数据：如果 arg0 包含 substring(N)，截取 sourceJson
    let data = sourceJson;
    const subMatch = args[0].match(/\.substring\s*\(\s*(\d+)\s*\)/);
    if (subMatch) {
      const offset = parseInt(subMatch[1]);
      data = sourceJson.substring(offset);
    }
    const key = this.stripQuotes(args[1]);
    const iv = args.length >= 4 ? this.stripQuotes(args[3]) : (args.length >= 3 ? this.stripQuotes(args[2]) : '');
    return this.js.aesBase64DecodeToString(data, key, iv);
  }

  private evalJsTemplate(expr: string, sourceJson: string): string {
    if (!expr) return '';
    expr = expr.trim();
    const javaRuleValue = this.evalJavaRuleExtractionJs(expr);
    if (javaRuleValue !== null) return javaRuleValue;
    const javaStringValue = this.evalJavaGetStringExpression(expr, sourceJson);
    if (javaStringValue !== null) return javaStringValue;
    const javaStringListValue = this.evalJavaGetStringListExpression(expr);
    if (javaStringListValue !== null) return javaStringListValue;
    if (expr.includes('startBrowserAwait') || expr.includes('getVerificationCode')) {
      const verifyUrl = VerificationSupport.pickStartBrowserUrl(expr) || this.baseUrl;
      VerificationSupport.requestVerification(verifyUrl, '网页验证');
      if (VerificationSupport.isChallengeResponse(sourceJson)) return '';
    }
    const baseReplace = this.evalBaseUrlReplace(expr);
    if (baseReplace) return baseReplace;
    // 处理 java.aesBase64DecodeToString 调用（前缀形式，常用于内容解密）
    const aesIdx = expr.indexOf('java.aesBase64DecodeToString');
    if (aesIdx >= 0) {
      const parenStart = expr.indexOf('(', aesIdx);
      if (parenStart > 0) {
        const parenEnd = this.findMatchingParen(expr, parenStart);
        if (parenEnd > 0) {
          return this.handlePrefixAes(expr.substring(parenStart + 1, parenEnd), sourceJson);
        }
      }
    }
    if (/\bjava\.(?:base64|hex|md5|sha|url|encodeURI|aes|des|getCookie|getString|getStringList)/.test(expr)) {
      this.js.setVar('baseUrl', this.baseUrl);
      return this.js.evaluate(expr, sourceJson);
    }
    const simpleValue = this.evalSimpleJsExpression(expr, { result: sourceJson });
    if (simpleValue !== null) return simpleValue;
    // 包含复杂JS语句（非简单拼接），直接返回空，避免产生垃圾输出
    if (/\b(if|var|let|const|return|function|eval|parseInt|match|String|JSON)\b/.test(expr)) {
      console.warn('[AnalyzeRule] 复杂 @js: 规则暂不支持:', expr.substring(0, 80));
      return '';
    }
    // 去除尾部配置对象 ,{webView:true}
    expr = expr.replace(/\s*,\s*\{[^}]*\}\s*$/, '');
    // 解析 sourceJson 用于 $.xxx 查找
    let data: Record<string, Object> | null = null;
    try { data = JSON.parse(sourceJson) as Record<string, Object>; } catch (_) {}

    // 第一步：替换 $..key（深层搜索）和 $.key（根层搜索）
    expr = expr.replace(/\$\.\.(\w+)/g, (_m: string, key: string) => {
      if (data) {
        const v = this.deepFind(data as Object, key);
        if (v !== undefined) return String(v);
      }
      return '';
    });
    expr = expr.replace(/\$\.(\w+)/g, (_m: string, key: string) => {
      if (data && (data as Record<string, Object>)[key] !== undefined) {
        return String((data as Record<string, Object>)[key]);
      }
      return '';
    });

    // 第二步：清理 + 号和引号及 {{}} 模板括号，保留有效字符
    return expr.replace(/\s*\+\s*/g, '').replace(/['"]/g, '').replace(/\{\{|\}\}/g, '').trim();
  }

  private evalJavaGetStringExpression(expr: string, sourceJson: string): string | null {
    const getStringMatch = expr.match(/^\s*(?:replaceCover\s*\(\s*)?java\.getString\(\s*["']([^"']+)["']\s*\)\s*\)?\s*$/);
    if (!getStringMatch) return null;
    const keyOrPath = getStringMatch[1];
    let data: Object | null = null;
    try { data = JSON.parse(sourceJson) as Object; } catch (_) {}
    if (!data) return this.analyze(keyOrPath).join('\n');
    let value: Object | string | undefined = undefined;
    if (keyOrPath.startsWith('$')) {
      value = this.getByPath(data, keyOrPath);
    } else {
      value = (data as Record<string, Object>)[keyOrPath] as Object | string;
      if (value === undefined) value = this.deepFind(data, keyOrPath);
    }
    if (value === undefined || value === null) {
      const values = this.analyze(keyOrPath);
      if (values.length > 0) return values.join('\n');
    }
    if (Array.isArray(value)) return value.map(item => String(item)).join(',');
    return value === undefined || value === null ? '' : String(value);
  }

  private evalJavaRuleExtractionJs(expr: string): string | null {
    const getMatch = expr.match(/\b(?:let|var|const)?\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*java\.getString\(\s*(['"])([\s\S]*?)\2\s*\)\s*;?/);
    if (!getMatch) return null;
    const varName = getMatch[1];
    const values = this.analyze(getMatch[3]);
    const joined = values.join('\n');

    const splitMap = new RegExp(
      `String\\(\\s*${varName}\\s*\\)\\s*\\.split\\(\\s*(['"])([\\s\\S]*?)\\1\\s*\\)` +
      `\\s*\\.map\\(\\s*([A-Za-z_][A-Za-z0-9_]*)\\s*=>\\s*([\\s\\S]+?)\\)` +
      `\\s*\\.join\\(\\s*(['"])([\\s\\S]*?)\\5\\s*\\)`
    ).exec(expr);
    if (splitMap) {
      const separator = this.unescapeJsString(splitMap[2]);
      const itemName = splitMap[3];
      const body = splitMap[4].trim();
      const joiner = this.unescapeJsString(splitMap[6]);
      const items = (separator ? joined.split(separator) : joined.split(''))
        .map(item => item.trim())
        .filter(item => item.length > 0);
      return items.map(item => this.evalMapBody(body, itemName, item)).join(joiner);
    }

    const finalVar = expr.match(new RegExp(`(?:^|;)\\s*${varName}\\s*;?\\s*$`));
    return finalVar ? joined : null;
  }

  private evalMapBody(body: string, name: string, value: string): string {
    const tpl = body.match(/^`([\s\S]*)`$/);
    if (tpl) {
      const marker = new RegExp('\\$\\{\\s*' + this.escapeRegex(name) + '\\s*\\}', 'g');
      return tpl[1].replace(marker, value);
    }
    return this.evalSimpleJsExpression(body, { [name]: value }) || value;
  }

  private unescapeJsString(value: string): string {
    return (value || '').replace(/\\n/g, '\n').replace(/\\r/g, '\r').replace(/\\t/g, '\t')
      .replace(/\\"/g, '"').replace(/\\'/g, "'");
  }

  private evalJavaGetStringListExpression(expr: string): string | null {
    const listMatch = expr.match(/java\.getStringList\(\s*(['"])([\s\S]*?)\1\s*\)/);
    if (!listMatch) return null;
    const values = this.analyze(listMatch[2]);
    const mapMatch = expr.match(/\.map\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*=>\s*([\s\S]+?)\)\s*\.join\s*\(\s*([\s\S]*?)\s*\)/);
    if (!mapMatch) {
      const joinMatch = expr.match(/\.join\s*\(\s*(['"])([\s\S]*?)\1\s*\)/);
      return values.join(joinMatch ? joinMatch[2] : ',');
    }
    const mapped: string[] = [];
    for (const value of values) {
      const item = this.evalSimpleJsExpression(mapMatch[2], { [mapMatch[1]]: value });
      mapped.push(item === null ? value : item);
    }
    return mapped.join(this.stripQuotes(mapMatch[3]));
  }

  private jsonPathToStrings(rule: string): string[] {
    if (!rule) return [];
    const jsonV = this.evalJsonPath(rule);
    if (Array.isArray(jsonV)) {
      return this.jsonPathArrayToStrings(jsonV as Object[]);
    }
    if (jsonV !== undefined && jsonV !== null) {
      return [typeof jsonV === 'string' ? jsonV as string : JSON.stringify(jsonV)];
    }
    return [];
  }

  private jsonPathArrayToStrings(values: Object[]): string[] {
    const result: string[] = [];
    for (const value of values) {
      if (Array.isArray(value)) {
        result.push(...this.jsonPathArrayToStrings(value as Object[]));
      } else {
        result.push(typeof value === 'string' ? value as string : JSON.stringify(value));
      }
    }
    return result;
  }

  private jsonValueToString(value: Object | string | undefined): string {
    if (value === undefined || value === null) return '';
    return typeof value === 'string' ? value as string : JSON.stringify(value);
  }

  private normalizeJsonPath(path: string): string {
    return (path || '').replace(/\[(\*|\d+)\]([A-Za-z_$][A-Za-z0-9_$-]*)/g, '[$1].$2');
  }

  private evalBaseUrlReplace(expr: string): string {
    if (!expr.includes('baseUrl')) return '';
    let value = this.baseUrl;
    const replaceRe = /\.replace\s*\(\s*(['"])(.*?)\1\s*,\s*(['"])(.*?)\3\s*\)/g;
    let matched = false;
    let m: RegExpExecArray | null;
    while ((m = replaceRe.exec(expr)) !== null) {
      matched = true;
      value = value.split(m[2]).join(m[4]);
    }
    if (matched) return value;

    const concatMatch = expr.match(/baseUrl\s*\+\s*(['"])(.*?)\1/);
    if (concatMatch) return value + concatMatch[2];
    return '';
  }

  // === JSONPath ===

  private evalJsonPath(rule: string): Object | string | undefined {
    rule = this.normalizeJsonPath(rule);
    const isBareKey = /^[A-Za-z_][A-Za-z0-9_]*$/.test(rule);
    if (!rule.startsWith('$') && !rule.startsWith('@.') && !isBareKey) {
      // Legado interprets `data.list[*]`-style rules as root-relative JSON paths even without
      // the leading `$`; tolerate the same spelling for JSON content instead of dropping them.
      try {
        const data = JSON.parse(this.content) as Object;
        const values = JsonPathEvaluator.evaluate(data, '$.' + rule);
        if (values.length === 0) return undefined;
        return values.length === 1 ? values[0] as Object | string : values as Object[];
      } catch (_) {
        return undefined;
      }
    }
    try {
      const data = JSON.parse(this.content) as Object;
      if (/^\$\d+$/.test(rule)) return (data as Record<string, Object>)[rule] as Object | string;
      if (isBareKey) return (data as Record<string, Object>)[rule] as Object | string;
      const values = JsonPathEvaluator.evaluate(data, rule.startsWith('@.') ? '$.' + rule.substring(2) : rule);
      if (values.length === 0) return undefined;
      return values.length === 1 ? values[0] as Object | string : values as Object[];
    } catch (_) {
      return undefined;
    }
  }

  private getByPath(obj: Object, path: string): Object | string | undefined {
    if (!obj || !path) return undefined;
    path = this.normalizeJsonPath(path.trim());
    const normalized = path.startsWith('$') || path.startsWith('@') ? path : '$.' + path;
    const evaluated = JsonPathEvaluator.evaluate(obj, normalized);
    if (evaluated.length > 0) return evaluated.length === 1 ? evaluated[0] as Object | string : evaluated as Object[];

    // $..list[*] → 递归搜索
    if (path.startsWith('$..')) {
      const selector = path.substring(3);
      const values = this.evalDeepSelector(obj, selector);
      if (values.length === 0) return undefined;
      return values.length === 1 ? values[0] as Object | string : values as Object[];
    }

    // $.data[*] → 按层级
    const parts = path.replace(/^\$\./, '').replace(/\$/, '').split('.');
    let cur: Object = obj;
    for (const p of parts) {
      if (p === '[*]' || p === '*') {
        if (Array.isArray(cur)) return cur as Object[];
        return undefined;
      }
      if (p.includes('..')) {
        const segs = p.split('..');
        const first = segs[0];
        if (first) {
          cur = (cur as Record<string, Object>)[first] as Record<string, Object>;
        }
        return this.deepFindBySelector(cur, segs.slice(1).join('..'));
      }
      const bIdx = p.indexOf('[');
      if (bIdx > 0) {
        const key = p.substring(0, bIdx);
        cur = (cur as Record<string, Object>)[key] as Record<string, Object>;
        const idxText = p.substring(bIdx + 1, p.indexOf(']'));
        if (idxText === '*') return cur;
        const idx = parseInt(idxText);
        if (Array.isArray(cur)) cur = cur[idx] as Record<string, Object>;
      } else {
        cur = (cur as Record<string, Object>)[p] as Record<string, Object>;
      }
      if (cur === undefined || cur === null) return undefined;
    }
    return cur;
  }

  private isJsonContent(): boolean {
    const value = (this.content || '').trim();
    return (value.startsWith('{') && value.endsWith('}')) || (value.startsWith('[') && value.endsWith(']'));
  }

  private splitCombinedRule(rule: string, delimiter: string): string[] {
    const parts: string[] = [];
    let start = 0;
    let quote = '';
    let square = 0;
    let round = 0;
    let brace = 0;
    for (let i = 0; i <= rule.length - delimiter.length; i++) {
      const ch = rule.charAt(i);
      if (quote) {
        if (ch === quote && rule.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '[') square++;
      if (ch === ']') square--;
      if (ch === '(') round++;
      if (ch === ')') round--;
      if (ch === '{') brace++;
      if (ch === '}') brace--;
      if (square === 0 && round === 0 && brace === 0 && rule.substring(i, i + delimiter.length) === delimiter) {
        parts.push(rule.substring(start, i).trim());
        start = i + delimiter.length;
        i += delimiter.length - 1;
      }
    }
    parts.push(rule.substring(start).trim());
    return parts.filter(part => part.length > 0);
  }

  private deepFindBySelector(obj: Object, selector: string): Object | string | undefined {
    const clean = selector.replace(/\[\*\]$/, '');
    const idxMatch = clean.match(/^([A-Za-z_][A-Za-z0-9_-]*)\[(\d+)\]$/);
    const key = idxMatch ? idxMatch[1] : clean;
    const found = this.deepFind(obj, key);
    if (idxMatch && Array.isArray(found)) {
      const idx = parseInt(idxMatch[2]);
      return found[idx] as Object | string;
    }
    return found;
  }

  private evalDeepSelector(obj: Object, selector: string): Object[] {
    const parts = selector.split('.').map(part => part.trim()).filter(part => part.length > 0);
    if (parts.length === 0) return [];

    let current = this.findAllByToken(obj, parts[0], true);
    for (let i = 1; i < parts.length; i++) {
      const next: Object[] = [];
      for (const item of current) {
        next.push(...this.findAllByToken(item as Object, parts[i], false));
      }
      current = next;
      if (current.length === 0) break;
    }
    return current;
  }

  private findAllByToken(obj: Object, token: string, deep: boolean): Object[] {
    const parsed = this.parsePathToken(token);
    const values = deep ? this.deepFindAll(obj, parsed.key) : this.directFindAll(obj, parsed.key);
    return this.applyTokenIndex(values, parsed.index);
  }

  private parsePathToken(token: string): { key: string, index: string } {
    const match = token.match(/^([A-Za-z_][A-Za-z0-9_-]*)(?:\[(\*|\d+)\])?$/);
    if (!match) return { key: token.replace(/\[\*\]$/, ''), index: '' };
    return { key: match[1], index: match[2] || '' };
  }

  private directFindAll(obj: Object, key: string): Object[] {
    if (!obj || typeof obj !== 'object') return [];
    if (Array.isArray(obj)) {
      const values: Object[] = [];
      for (const item of obj) {
        if (item && typeof item === 'object' && (item as Record<string, Object>)[key] !== undefined) {
          values.push((item as Record<string, Object>)[key]);
        }
      }
      return values;
    }
    const value = (obj as Record<string, Object>)[key];
    return value === undefined || value === null ? [] : [value];
  }

  private deepFindAll(obj: Object, key: string): Object[] {
    const values: Object[] = [];
    const stack: Object[] = [obj];
    let visited = 0;
    while (stack.length > 0 && visited < AnalyzeRule.MAX_VISITED_NODES && values.length < AnalyzeRule.MAX_LIST_RESULTS) {
      const current = stack.pop();
      visited++;
      if (Array.isArray(current)) {
        const array = current as Object[];
        for (let i = array.length - 1; i >= 0; i--) {
          if (stack.length >= AnalyzeRule.MAX_VISITED_NODES) break;
          stack.push(array[i]);
        }
      } else if (typeof current === 'object' && current !== null) {
        const rec = current as Record<string, Object>;
        if (rec[key] !== undefined && rec[key] !== null) values.push(rec[key]);
        const childKeys: string[] = [];
        for (const childKey in rec) {
          childKeys.push(childKey);
        }
        for (let i = childKeys.length - 1; i >= 0; i--) {
          if (stack.length >= AnalyzeRule.MAX_VISITED_NODES) break;
          stack.push(rec[childKeys[i]]);
        }
      }
    }
    return values;
  }

  private applyTokenIndex(values: Object[], index: string): Object[] {
    const flattened: Object[] = [];
    for (const value of values) {
      if (Array.isArray(value)) {
        for (const item of value as Object[]) {
          if (flattened.length >= AnalyzeRule.MAX_LIST_RESULTS) break;
          flattened.push(item);
        }
      } else {
        flattened.push(value);
      }
      if (flattened.length >= AnalyzeRule.MAX_LIST_RESULTS) break;
    }
    if (!index || index === '*') return flattened;
    const idx = parseInt(index);
    return idx >= 0 && idx < flattened.length ? [flattened[idx]] : [];
  }

  private deepFind(obj: Object, key: string): Object | string | undefined {
    const stack: Object[] = [obj];
    let visited = 0;
    while (stack.length > 0 && visited < AnalyzeRule.MAX_VISITED_NODES) {
      const current = stack.pop();
      visited++;
      if (Array.isArray(current)) {
        const array = current as Object[];
        for (let i = array.length - 1; i >= 0; i--) {
          if (stack.length >= AnalyzeRule.MAX_VISITED_NODES) break;
          stack.push(array[i]);
        }
      } else if (typeof current === 'object' && current !== null) {
        const rec = current as Record<string, Object>;
        if (rec[key] !== undefined) return rec[key];
        const childKeys: string[] = [];
        for (const childKey in rec) {
          childKeys.push(childKey);
        }
        for (let i = childKeys.length - 1; i >= 0; i--) {
          if (stack.length >= AnalyzeRule.MAX_VISITED_NODES) break;
          stack.push(rec[childKeys[i]]);
        }
      }
    }
    return undefined;
  }

  private applyJsBlocks(rule: string): string {
    if (!rule || !rule.includes('<js>')) return rule;
    return rule.replace(/<js>([\s\S]*?)<\/js>/gi, (_: string, code: string) => {
      const result = this.evalJsBlockSideEffects(code);
      if (result) this.ctx.put('result', result);
      if (result && /\bresult\s*=/.test(code) && /^(?:https?:|\/|data:)/.test(result)) return result;
      return '';
    }).trim();
  }

  private evalJsBlockSideEffects(code: string): string {
    if (!code) return '';
    const env = this.scriptEnv();
    const engineValue = this.scriptEngine.evalBlock(code, env);
    this.reportScriptToast(env);
    if (engineValue.handled && engineValue.value) return engineValue.value;
    const knownValue = this.evalKnownJsLibBlock(code);
    if (knownValue) return knownValue;
    const generatedList = this.evalGeneratedChapterListJs(code);
    if (generatedList) return generatedList;
    let lastValue = '';
    this.applySimpleAssignmentsToContext(code);
    const putRe = /java\.put\(\s*([^,]+)\s*,\s*([^)]+(?:\)[^,;]*)?)\s*\)/g;
    let putMatch: RegExpExecArray | null;
    while ((putMatch = putRe.exec(code)) !== null) {
      const key = this.stripQuotes(putMatch[1]);
      const value = this.evalJsValue(putMatch[2]);
      if (key) {
        this.ctx.put(key, value);
        lastValue = value;
      }
    }
    const sourceSetRe = /source\.setVariable\(\s*([\s\S]*?)\s*\)\s*;?/g;
    let sourceSetMatch: RegExpExecArray | null;
    while ((sourceSetMatch = sourceSetRe.exec(code)) !== null) {
      const value = this.evalJsValue(sourceSetMatch[1]);
      this.ctx.put('source.variable', value);
      lastValue = value;
    }

    const resultAssign = code.match(/\bresult\s*=\s*([^;]+);?/);
    if (resultAssign) {
      const resultExpr = resultAssign[1].trim();
      lastValue = this.evalJsValue(resultExpr);
      if (lastValue === resultExpr && /^[A-Za-z_][A-Za-z0-9_]*$/.test(resultExpr)) lastValue = '';
      if (lastValue) this.ctx.put('result', lastValue);
    }
    if (!lastValue) {
      const vars: Record<string, string> = { result: this.ctx.get('result') };
      const statements = this.splitJsStatements(code);
      for (const statement of statements) {
        const assign = statement.match(/^(?:var|let|const)?\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([\s\S]+)$/);
        if (assign) {
          const value = this.evalSimpleJsExpression(assign[2], vars);
          vars[assign[1]] = value === null ? '' : value;
          if (assign[1] === 'result') {
            this.ctx.put('result', vars[assign[1]]);
            lastValue = vars[assign[1]];
          }
        } else {
          const value = this.evalSimpleJsExpression(statement, vars);
          if (value !== null) lastValue = value;
        }
      }
    }
    return lastValue;
  }

  private evalTopLevelArrayFilter(rule: string): Object[] {
    const value = (rule || '').trim();
    if (!/^\.\s*\[\?\([\s\S]+\)\]$/.test(value)) return [];
    try {
      const root = JSON.parse(this.content || '{}') as Object;
      if (!root || typeof root !== 'object') return [];
      const filterPath = '$' + value.substring(1);
      const existenceMatch = value.match(/^\.\s*\[\?\(\s*@((?:\.[A-Za-z0-9_$-]+)+)\s*\)\]$/);
      const existenceParts = existenceMatch ? existenceMatch[1].substring(1).split('.') : [];
      const result: Object[] = [];
      const pending: Object[] = [root];
      let pendingIndex = 0;
      let visited = 0;
      while (pendingIndex < pending.length && visited < AnalyzeRule.MAX_VISITED_NODES && result.length < AnalyzeRule.MAX_LIST_RESULTS) {
        const candidate = pending[pendingIndex++];
        visited++;
        if (Array.isArray(candidate)) {
          const values = JsonPathEvaluator.evaluate(candidate, filterPath);
          for (const item of values) {
            result.push(item);
            if (result.length >= AnalyzeRule.MAX_LIST_RESULTS) break;
          }
          if (values.length === 0 && existenceParts.length > 0) {
            for (const item of candidate as Object[]) {
              let current: Object | undefined = item;
              for (const part of existenceParts) {
                if (!current || typeof current !== 'object' || Array.isArray(current)) {
                  current = undefined;
                  break;
                }
                current = (current as Record<string, Object>)[part];
              }
              if (current !== undefined && current !== null) result.push(item);
              if (result.length >= AnalyzeRule.MAX_LIST_RESULTS) break;
            }
          }
          // Once an array satisfies the filter it is the intended list. Avoid returning
          // nested properties from the same records as duplicate list entries.
          if (result.length > 0) continue;
          for (const item of candidate as Object[]) {
            if (item && typeof item === 'object') pending.push(item);
          }
          continue;
        }
        const record = candidate as Record<string, Object>;
        for (const key of Object.keys(record)) {
          const child = record[key];
          if (child && typeof child === 'object') pending.push(child);
        }
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  private evalGeneratedChapterListJs(code: string): string {
    if (!/list\s*=\s*\[\s*\{[\s\S]*href\s*:\s*baseUrl/.test(code) || !/list\.push/.test(code)) return '';
    const pageMatch = this.content.match(/<b>\s*1\s*<\/b>\s*\/\s*<b>\s*(\d+)\s*<\/b>/i);
    if (!pageMatch) return '';
    const pageCount = Math.max(1, Math.min(parseInt(pageMatch[1]), 500));
    const items: Record<string, string>[] = [];
    for (let i = 1; i <= pageCount; i++) {
      const href = i === 1 ? this.baseUrl : this.baseUrl.replace(/\.html(?:([?#][\s\S]*))?$/i, `_${i}.html$1`);
      items.push({ text: `第${i}页`, href });
    }
    return JSON.stringify(items);
  }

  private splitJsStatements(code: string): string[] {
    const normalized = (code || '').replace(/\r/g, '\n').replace(/\n\s*\./g, '.');
    const parts: string[] = [];
    let start = 0;
    let quote = '';
    let depth = 0;
    for (let i = 0; i < normalized.length; i++) {
      const ch = normalized.charAt(i);
      if (quote) {
        if (ch === quote && normalized.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '(' || ch === '[' || ch === '{') depth++;
      if (ch === ')' || ch === ']' || ch === '}') depth--;
      if ((ch === ';' || ch === '\n') && depth === 0) {
        const part = normalized.substring(start, i).trim();
        if (part && !part.startsWith('//')) parts.push(part);
        start = i + 1;
      }
    }
    const last = normalized.substring(start).trim();
    if (last && !last.startsWith('//')) parts.push(last);
    return parts;
  }

  private applySimpleAssignmentsToContext(code: string): void {
    const data = EncodedSourceUrl.asMap(this.parseContentObject());
    const assignRe = /\b(?:let|var|const)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*result\.([A-Za-z_][A-Za-z0-9_]*)\s*;/g;
    let assignMatch: RegExpExecArray | null;
    while ((assignMatch = assignRe.exec(code)) !== null) {
      const value = data[assignMatch[2]];
      if (value !== undefined && value !== null) this.ctx.put(assignMatch[1], String(value));
    }
    const destructMatch = code.match(/\{([^}]+)\}\s*=\s*result/);
    if (destructMatch) {
      const names = destructMatch[1].split(',').map(item => item.trim()).filter(item => item.length > 0);
      for (const name of names) {
        const key = name.includes(':') ? name.split(':')[0].trim() : name;
        const alias = name.includes(':') ? name.split(':')[1].trim() : name;
        const value = data[key];
        if (value !== undefined && value !== null) this.ctx.put(alias, String(value));
      }
    }
  }

  private evalJsValue(expr: string): string {
    if (!expr) return '';
    let text = expr.trim();
    text = text.replace(/\{\{([^}]+)\}\}/g, (_: string, rule: string) => {
      return this.resolveRuleValue(rule.trim());
    });
    text = text.replace(/\$\.\.(\w+)/g, (_: string, key: string) => {
      const v = this.deepFind(this.parseContentObject(), key);
      return this.jsonValueToString(v);
    });
    text = text.replace(/\$\.(\w+)/g, (_: string, key: string) => {
      const data = EncodedSourceUrl.asMap(this.parseContentObject());
      const v = data ? data[key] : undefined;
      return this.jsonValueToString(v);
    });
    text = text.replace(/\bresult\b/g, this.ctx.get('result'));
    text = this.replaceSourceCalls(text);
    text = this.js.evalTemplate(`{{${text}}}`);
    return this.stripQuotes(text);
  }

  private evalSimpleJsExpression(expr: string, vars: Record<string, string>): string | null {
    if (!expr) return '';
    let text = expr.trim();
    if (!text || /\b(function|if|while|for|JSON|java\.ajax|java\.get\(|java\.post\()/i.test(text)) return null;
    text = text.replace(/\{\{([^}]+)\}\}/g, (_: string, rule: string) => this.resolveRuleValue(rule.trim()));
    // Resolve Legado's JSON accessors before the generic $.path replacement below.
    // Otherwise a template such as java.getString('$.state') == '1' ? '连载' : '完结'
    // has its quoted function argument rewritten first and the ternary is left as literal text.
    text = this.replaceJavaStringAccessorCalls(text);
    text = text.replace(/\$\.\.(\w+)/g, (_: string, key: string) => this.jsonValueToString(this.deepFind(this.parseContentObject(), key)));
    text = text.replace(/\$\.(\w+)/g, (_: string, key: string) => {
      const data = EncodedSourceUrl.asMap(this.parseContentObject());
      return this.jsonValueToString(data[key]);
    });
    const baseUrlMatch = this.evalBaseUrlMatchReplace(text);
    if (baseUrlMatch !== null) return baseUrlMatch;

    const question = this.indexOfTopLevel(text, '?');
    if (question >= 0) {
      const colon = this.indexOfTopLevelFrom(text, ':', question + 1);
      if (colon < 0) return null;
      const condition = this.evalJsCondition(text.substring(0, question), vars);
      return this.evalSimpleJsExpression(condition ? text.substring(question + 1, colon) : text.substring(colon + 1), vars);
    }

    const parts = this.splitJsConcat(text);
    if (parts.length > 1) {
      let value = '';
      for (const part of parts) {
        const item = this.evalSimpleJsExpression(part, vars);
        value += item === null ? '' : item;
      }
      return value;
    }

    text = text.trim();
    const sourceValue = this.evalSourceVariable(text);
    if (sourceValue !== null) return sourceValue;
    if (vars[text] !== undefined) return vars[text];
    if (text === 'baseUrl') return this.baseUrl;
    if (text === 'true' || text === 'false') return text;
    if ((text.startsWith('"') && text.endsWith('"')) || (text.startsWith("'") && text.endsWith("'"))) {
      return text.substring(1, text.length - 1);
    }
    if (/^-?\d+(?:\.\d+)?$/.test(text)) return text;
    if (/^[A-Za-z_][A-Za-z0-9_]*$/.test(text)) return this.ctx.get(text) || vars[text] || '';
    return null;
  }

  private replaceJavaStringAccessorCalls(expression: string): string {
    return expression.replace(/java\.(?:getString|getElement)\(\s*(['"])([\s\S]*?)\1\s*\)/g,
      (_: string, _quote: string, pathOrKey: string): string => {
        return JSON.stringify(this.getJavaString(this.unescapeJsString(pathOrKey)));
      });
  }

  private evalBaseUrlMatchReplace(expr: string): string | null {
    if (!expr.includes('baseUrl.match')) return null;
    const match = expr.match(/baseUrl\.match\((\/([\s\S]*?)\/[gimsuy]*)\)\s*\[\s*0\s*\]([\s\S]*)$/);
    if (!match) return null;
    const re = this.parseJsRegex(match[1]);
    const found = re ? this.baseUrl.match(re) : null;
    let value = found && found[0] !== undefined ? found[0] : '';
    const replaceRe = /\.replace\(\s*(['"])(.*?)\1\s*,\s*(['"])(.*?)\3\s*\)/g;
    let replaceMatch: RegExpExecArray | null;
    while ((replaceMatch = replaceRe.exec(match[3])) !== null) {
      value = value.split(replaceMatch[2]).join(replaceMatch[4]);
    }
    return value;
  }

  private evalJsCondition(expr: string, vars: Record<string, string>): boolean {
    const match = expr.match(/^([\s\S]+?)\s*(===|!==|==|!=|>=|<=|>|<)\s*([\s\S]+)$/);
    if (!match) {
      const value = this.evalSimpleJsExpression(expr, vars);
      return value !== null && value !== '' && value !== 'false' && value !== '0';
    }
    const left = this.evalSimpleJsExpression(match[1], vars) || '';
    const right = this.evalSimpleJsExpression(match[3], vars) || '';
    const ln = Number(left);
    const rn = Number(right);
    const numeric = !Number.isNaN(ln) && !Number.isNaN(rn) && left !== '' && right !== '';
    const a = numeric ? ln : left;
    const b = numeric ? rn : right;
    switch (match[2]) {
      case '===':
      case '==': return a === b;
      case '!==':
      case '!=': return a !== b;
      case '>=': return a >= b;
      case '<=': return a <= b;
      case '>': return a > b;
      case '<': return a < b;
    }
    return false;
  }

  private resolveRuleValue(rule: string): string {
    if (!rule) return '';
    if (rule.startsWith('@get:{')) {
      const m = rule.match(/@get:\{([^}]+)\}/);
      return m ? this.ctx.get(m[1].trim()) : '';
    }
    if (rule.startsWith('$') || rule.startsWith('@.')) {
      const v = this.evalJsonPath(rule);
      if (Array.isArray(v)) return this.jsonPathArrayToStrings(v as Object[]).join(',');
      return this.jsonValueToString(v);
    }
    const ctxVal = this.ctx.get(rule);
    if (ctxVal) return ctxVal;
    return this.js.evalTemplate(`{{${rule}}}`);
  }

  private parseContentObject(): Object {
    try {
      return JSON.parse(this.content) as Object;
    } catch (_) {
      return {};
    }
  }

  // === CSS 选择器 ===

  private evalLegacyRule(rule: string): string[] {
    if (!rule || !this.content) return [];
    rule = this.stripJsWrapper(rule).trim();
    if (rule.startsWith('@css:')) rule = rule.substring(5).trim();
    const textSelectorValues = this.evalLegacyTextSelector(rule);
    if (textSelectorValues !== null) return textSelectorValues;
    if (!rule.includes('@') && !this.isLegacySelector(rule) && !this.isAttrName(rule)) return [];

    const parts = rule.split('@').map(part => part.trim()).filter(part => part.length > 0);
    if (parts.length === 0) return [];

    let current: string[] = [this.content];
    for (const part of parts) {
      if (part.startsWith('js:')) {
        current = current.map(item => this.evalResultJs(part.substring(3), item)).filter(v => v.length > 0);
      } else if (part.startsWith('children[')) {
        const idx = parseInt(part.substring(9, part.indexOf(']')));
        const next: string[] = [];
        for (const item of current) next.push(...this.pickIndex(this.getDirectChildren(item), idx));
        current = next;
      } else
      if (part === 'text') {
        current = current.map(item => this.stripHtml(item)).filter(v => v.length > 0);
      } else if (part === 'ownText') {
        current = current.map(item => this.extractOwnText(item)).filter(v => v.length > 0);
      } else if (part === 'textNodes') {
        current = current.map(item => this.extractTextNodes(item)).filter(v => v.length > 0);
      } else if (part === 'html') {
        current = current.filter(v => v.length > 0);
      } else if (this.isAttrName(part)) {
        current = current.map(item => this.extractAttr(item, this.normalizeAttrName(part))).filter(v => v.length > 0);
      } else {
        const next: string[] = [];
        for (const item of current) {
          next.push(...this.matchLegacySelector(item, part));
        }
        current = next;
      }
      if (current.length === 0) break;
    }
    return current;
  }

  private evalLegacyTextSelector(rule: string): string[] | null {
    const parts = rule.split('@').map(part => part.trim()).filter(part => part.length > 0);
    if (parts.length === 0 || !parts[0].startsWith('text.')) return null;
    const expected = this.normalizeVisibleText(parts[0].substring(5));
    if (!expected) return [];
    const matches: string[] = [];
    const tagPattern = '[a-zA-Z][a-zA-Z0-9_-]*';
    const re = new RegExp(`<(${tagPattern})(\\s[^>]*)?>`, 'gi');
    const spans = this.elementSpans(this.content);
    let match: RegExpExecArray | null;
    while ((match = re.exec(this.content)) !== null) {
      const element = spans.slice(match.index, match[0], match[1]);
      const ownText = this.normalizeVisibleText(this.extractOwnText(element));
      // Keep compatible with Legado's `text.xxx` selector, which delegates to
      // Jsoup getElementsContainingOwnText(): match a substring of the
      // element's own/direct text rather than requiring the whole text to be
      // exactly equal. Descendant-only text remains excluded by extractOwnText.
      if (ownText.includes(expected)) matches.push(element);
      if (matches.length >= 100) break;
    }
    if (parts.length === 1) return matches.map(item => this.stripHtml(item)).filter(value => value.length > 0);
    const extractor = parts[parts.length - 1];
    if (extractor === 'text') return matches.map(item => this.stripHtml(item)).filter(value => value.length > 0);
    if (extractor === 'ownText') return matches.map(item => this.extractOwnText(item)).filter(value => value.length > 0);
    if (extractor === 'html') return matches;
    if (this.isAttrName(extractor)) {
      return matches.map(item => this.extractAttr(item, this.normalizeAttrName(extractor))).filter(value => value.length > 0);
    }
    return [];
  }

  private normalizeVisibleText(value: string): string {
    return this.decodeHtmlEntities(value || '').replace(/\s+/g, ' ').trim();
  }

  private isLegacySelector(part: string): boolean {
    return /^(class|id|tag)\.[^@]+/.test(part) || /^[-]?\d+$/.test(part) ||
      part.startsWith('.') || part.startsWith('#') || part.startsWith('@css:') || part.includes('[') || part.includes('!') ||
      /^[a-zA-Z][a-zA-Z0-9_-]*(\.-?\d+(?::-?\d+)*)?$/.test(part);
  }

  private isAttrName(part: string): boolean {
    if (!part || part.includes('.') || part.includes('[') || part.includes(']') || part.includes('(') ||
      part.includes(')') || part.includes(':')) {
      return false;
    }
    if (AnalyzeRule.KNOWN_ATTRS.includes(part)) return true;
    if (!/^[A-Za-z_][A-Za-z0-9_-]*$/.test(part)) return false;
    return !AnalyzeRule.COMMON_TAGS.includes(part.toLowerCase());
  }

  private normalizeAttrName(part: string): string {
    return part.startsWith('data-') ? part : part;
  }

  private matchLegacySelector(html: string, selector: string): string[] {
    if (!selector || !html) return [];

    const pieces = selector.split('.').filter(part => part.length > 0);
    if (pieces.length === 0) return [];

    let mode = '';
    let name = '';
    let index: number | null = null;

    if (pieces[0] === 'class' || pieces[0] === 'id' || pieces[0] === 'tag') {
      mode = pieces[0];
      name = pieces.length > 1 ? pieces[1] : '';
      const rangeMatch = name.match(/^([A-Za-z0-9_-]+)\[(-?\d+)(?::(-?\d+))?\]$/);
      if (rangeMatch) {
        name = rangeMatch[1];
        const matches = mode === 'class' ? this.matchByClass(html, name) :
          mode === 'id' ? this.matchById(html, name) : this.matchByTag(html, name);
        return this.pickRange(matches, parseInt(rangeMatch[2]), rangeMatch[3] !== undefined ? parseInt(rangeMatch[3]) : null);
      }
      if (pieces.length > 2 && /^-?\d+$/.test(pieces[2])) index = parseInt(pieces[2]);
    } else if (selector.startsWith('.') || selector.startsWith('#') || /^[a-zA-Z][a-zA-Z0-9_-]*/.test(selector)) {
      return this.matchSimpleElements(html, this.normalizeCssSelector(selector));
    }

    let matches: string[] = [];
    if (mode === 'class') matches = this.matchByClass(html, name);
    if (mode === 'id') matches = this.matchById(html, name);
    if (mode === 'tag') matches = this.matchByTag(html, name);

    return index === null ? matches : this.pickIndex(matches, index);
  }

  private pickIndex(values: string[], index: number): string[] {
    if (values.length === 0) return [];
    const real = index < 0 ? values.length + index : index;
    if (real < 0 || real >= values.length) return [];
    return [values[real]];
  }

  private matchByClass(html: string, className: string): string[] {
    if (!className) return [];
    return this.matchSimpleElements(html, '.' + className);
  }

  private matchById(html: string, id: string): string[] {
    if (!id) return [];
    return this.matchSimpleElements(html, '#' + id);
  }

  private matchByTag(html: string, tag: string): string[] {
    if (!tag) return [];
    return this.matchSimpleElements(html, tag);
  }

  private escapeRegex(text: string): string {
    return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  }

  /** 按规则文本取缓存；create 抛错时不缓存，错误照常抛给调用方。 */
  private static cached<T>(cache: Map<string, T>, key: string, create: () => T): T {
    const hit = cache.get(key);
    if (hit !== undefined) return hit;
    const value = create();
    if (cache.size >= AnalyzeRule.RULE_CACHE_LIMIT) cache.clear();
    cache.set(key, value);
    return value;
  }

  private evalCss(selector: string): string[] {
    if (!selector || !this.content) return [];
    const s = this.stripJsWrapper(selector).trim();
    const clean = s.startsWith('@css:') ? s.substring(5).trim() : s;

    // 属性提取:  selector@attr
    const atIdx = clean.lastIndexOf('@');
    let attr = '';
    let sel = clean;
    if (atIdx > 0) {
      const suf = clean.substring(atIdx + 1);
      if (suf === 'text' || suf === 'html' || this.isAttrName(suf)) {
        attr = suf;
        sel = clean.substring(0, atIdx);
      }
    }

    const matches = this.matchElements(sel);
    if (matches.length === 0) return [];

    if (attr === 'text') return matches.map(m => this.stripHtml(m));
    if (attr === 'html') return matches;
    if (attr) return matches.map(m => this.extractAttr(m, attr)).filter((v: string) => v.length > 0);

    return matches.map(m => this.stripHtml(m));
  }

  private matchElements(sel: string): string[] {
    // 防止大内容导致 OOM
    const MAX_LEN = MAX_HTML_PARSE_LENGTH;
    if (this.content.length > MAX_LEN) return [];

    sel = this.normalizeCssSelector(this.stripJsWrapper(sel).trim());
    const groups = this.splitSelectorGroups(sel);
    if (groups.length > 1) {
      const values: string[] = [];
      for (const group of groups) {
        for (const value of this.matchElements(group)) if (!values.includes(value)) values.push(value);
      }
      return values;
    }
    const selectors = this.splitCssSelector(sel);
    if (selectors.length > 1) {
      let contexts: string[] = [this.content];
      let directChild = false;
      for (const part of selectors) {
        if (part === '>') {
          directChild = true;
          continue;
        }
        const next: string[] = [];
        for (const ctx of contexts) {
          if (directChild) {
            for (const child of this.getDirectChildren(ctx)) {
              if (this.matchSimpleElements(child, part).includes(child)) next.push(child);
            }
          } else {
            next.push(...this.matchSimpleElements(ctx, part));
          }
        }
        contexts = next;
        directChild = false;
        if (contexts.length === 0) break;
      }
      return contexts;
    }

    return this.matchSimpleElements(this.content, sel);
  }

  private matchSimpleElements(html: string, sel: string): string[] {
    if (!html || !sel) return [];
    const selector = AnalyzeRule.cached(AnalyzeRule.simpleSelectors, sel,
      (): SimpleSelectorQuery => this.prepareSimpleSelector(sel));
    const containsText = selector.containsText;
    const hasSelector = selector.hasSelector;
    const notSelector = selector.notSelector;
    const positionMode = selector.positionMode;
    const positionValue = selector.positionValue;
    const parsed = selector.parsed;
    if (!parsed) return [];
    try {
      const res: string[] = [];
      const spans = this.elementSpans(html);
      for (const entry of spans.matching(parsed.tag)) {
        if (!this.matchSelectorAttrs(entry.attrs, parsed.id, parsed.classes, parsed.attrs)) continue;
        if (this.matchExcludedAttrs(entry.attrs, parsed.notAttrs)) continue;
        if (!this.matchNthPseudo(html, entry.start, entry.tag, parsed.nthChild, parsed.nthOfType)) continue;
        res.push(spans.slice(entry.start, entry.opening, entry.tag));
        if (res.length > AnalyzeRule.MAX_LIST_RESULTS) break;
      }
      let filtered = parsed.excludeIndices.length === 0 ? res : this.excludeIndices(res, parsed.excludeIndices);
      if (containsText) filtered = filtered.filter(item => this.stripHtml(item).includes(containsText));
      if (hasSelector) filtered = filtered.filter(item => new AnalyzeRule(item, this.baseUrl, this.ctx).matchElements(hasSelector).length > 0);
      if (notSelector) filtered = filtered.filter(item => !this.elementMatchesSelector(item, notSelector));
      if (parsed.indexValues.length > 0) return this.pickIndices(filtered, parsed.indexValues);
      if (parsed.indexStart !== null) return this.pickRange(filtered, parsed.indexStart, parsed.indexEnd);
      if (positionMode === 'first') return this.pickIndex(filtered, 0);
      if (positionMode === 'last') return this.pickIndex(filtered, -1);
      if (positionMode === 'eq') return this.pickIndex(filtered, positionValue);
      if (positionMode === 'lt') return filtered.slice(0, Math.max(0, positionValue < 0 ? filtered.length + positionValue : positionValue));
      if (positionMode === 'gt') {
        const index = positionValue < 0 ? filtered.length + positionValue : positionValue;
        return filtered.slice(Math.min(filtered.length, index + 1));
      }
      return filtered;
    } catch (_) {
      return [];
    }
  }

  /** 拆出 :contains / :has / :not / 位置伪类，剩下的部分交给 parseSimpleSelector。只依赖选择器文本。 */
  private prepareSimpleSelector(sel: string): SimpleSelectorQuery {
    let query = sel.trim();
    let containsText = '';
    let hasSelector = '';
    let notSelector = '';
    let positionMode = '';
    let positionValue = 0;
    query = query.replace(/:contains\(\s*(['"]?)(.*?)\1\s*\)/i, (_: string, _quote: string, text: string) => {
      containsText = text;
      return '';
    });
    query = query.replace(/:has\(\s*([^()]*)\s*\)/i, (_: string, nested: string) => {
      hasSelector = nested.trim();
      return '';
    });
    query = query.replace(/:not\(\s*([^()\[\]]+)\s*\)/i, (_: string, nested: string) => {
      notSelector = nested.trim();
      return '';
    });
    query = query.replace(/:(first|last)(?![-\w(])/i, (_: string, mode: string) => {
      positionMode = mode.toLowerCase();
      return '';
    });
    query = query.replace(/:(eq|lt|gt)\(\s*(-?\d+)\s*\)/i, (_: string, mode: string, index: string) => {
      positionMode = mode.toLowerCase();
      positionValue = parseInt(index);
      return '';
    });
    return {
      containsText: containsText,
      hasSelector: hasSelector,
      notSelector: notSelector,
      positionMode: positionMode,
      positionValue: positionValue,
      parsed: this.parseSimpleSelector(query)
    };
  }

  private extractAttr(html: string, attr: string): string {
    const startTag = html.match(/^<[^>]+>/);
    return startTag ? this.decodeHtmlEntities(this.getHtmlAttr(startTag[0], attr)) : '';
  }

  private stripJsWrapper(rule: string): string {
    let r = rule || '';
    if (r.includes('<js>') && (r.includes('startBrowserAwait') || r.includes('getVerificationCode')) &&
      VerificationSupport.isChallengeResponse(this.content)) {
      const code = this.extractJsBlock(r);
      const verifyUrl = VerificationSupport.pickStartBrowserUrl(code) || this.baseUrl;
      VerificationSupport.requestVerification(verifyUrl, '网页验证');
    }
    const end = r.lastIndexOf('</js>');
    if (end >= 0) r = r.substring(end + 5);
    r = r.replace(/<js>[\s\S]*?<\/js>/gi, '');
    return r;
  }

  private extractJsBlock(rule: string): string {
    const match = rule.match(/<js>([\s\S]*?)<\/js>/i);
    return match ? match[1] : rule;
  }

  private splitCssSelector(sel: string): string[] {
    const parts: string[] = [];
    let start = 0;
    let bracket = 0;
    let quote = '';
    for (let i = 0; i < sel.length; i++) {
      const ch = sel.charAt(i);
      if (quote) {
        if (ch === quote && sel.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '[') bracket++;
      if (ch === ']') bracket--;
      if (ch === '>' && bracket === 0) {
        const part = sel.substring(start, i).trim();
        if (part) parts.push(part);
        parts.push('>');
        start = i + 1;
      } else if (/\s/.test(ch) && bracket === 0) {
        const part = sel.substring(start, i).trim();
        if (part) parts.push(part);
        start = i + 1;
      }
    }
    const last = sel.substring(start).trim();
    if (last) parts.push(last);
    return parts;
  }

  private normalizeCssSelector(sel: string): string {
    let s = sel;
    if (s.startsWith('@css:')) s = s.substring(5).trim();
    s = s.replace(/\s*>\s*/g, ' > ');
    return s;
  }

  private splitSelectorGroups(selector: string): string[] {
    const groups: string[] = [];
    let start = 0;
    let square = 0;
    let round = 0;
    let quote = '';
    for (let i = 0; i < selector.length; i++) {
      const ch = selector.charAt(i);
      if (quote) {
        if (ch === quote && selector.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '[') square++;
      if (ch === ']') square--;
      if (ch === '(') round++;
      if (ch === ')') round--;
      if (ch === ',' && square === 0 && round === 0) {
        groups.push(selector.substring(start, i).trim());
        start = i + 1;
      }
    }
    groups.push(selector.substring(start).trim());
    return groups.filter(group => group.length > 0);
  }

  private elementMatchesSelector(element: string, selector: string): boolean {
    const start = element.match(/^<([a-zA-Z][a-zA-Z0-9_-]*)(\s[^>]*)?>/);
    if (!start) return false;
    const parsed = this.parseSimpleSelector(selector);
    if (!parsed) return false;
    if (parsed.tag && parsed.tag !== '*' && parsed.tag.toLowerCase() !== start[1].toLowerCase()) return false;
    const attrText = start[2] || '';
    return this.matchSelectorAttrs(attrText, parsed.id, parsed.classes, parsed.attrs) &&
      !this.matchExcludedAttrs(attrText, parsed.notAttrs);
  }

  private parseSimpleSelector(sel: string): ParsedSimpleSelector | null {
    let s = sel.trim();
    const notAttrs: Array<Record<string, string>> = [];
    s = s.replace(/:not\(\[([^\]]+)\]\)/g, (_: string, body: string) => {
      const m = body.match(/^([A-Za-z_:][\w:.-]*)([$~^*|]?=)?["']?([^"']*)["']?$/);
      if (m) notAttrs.push({ name: m[1], op: m[2] || '', value: m[3] || '' });
      return '';
    });
    let nthChild: number | null = null;
    let nthOfType: number | null = null;
    s = s.replace(/:nth-child\(\s*(\d+)\s*\)/gi, (_: string, index: string) => {
      nthChild = parseInt(index);
      return '';
    });
    s = s.replace(/:nth-of-type\(\s*(\d+)\s*\)/gi, (_: string, index: string) => {
      nthOfType = parseInt(index);
      return '';
    });
    // :first-child / :first-of-type 就是序号 1；:last-child 这类要数兄弟节点，仍不支持。
    s = s.replace(/:first-child(?![-\w(])/gi, () => {
      nthChild = 1;
      return '';
    });
    s = s.replace(/:first-of-type(?![-\w(])/gi, () => {
      nthOfType = 1;
      return '';
    });
    // `!0` remains the original single-index exclusion. Multiple values such as
    // `!0:-1:-2` are treated as an explicit exclusion list.
    const excludeIndices: number[] = [];
    const excludeMatch = s.match(/!(-?\d+(?::-?\d+)*)$/);
    if (excludeMatch) {
      excludeMatch[1].split(':').forEach((value: string) => {
        const index = parseInt(value);
        if (!Number.isNaN(index)) excludeIndices.push(index);
      });
      s = s.substring(0, excludeMatch.index).trim();
    }

    let indexStart: number | null = null;
    let indexEnd: number | null = null;
    // Keep the historical `.start:end` range semantics. Three or more values
    // switch to the concise explicit index-list form, e.g. `.0:1:2:3`.
    const indexValues: number[] = [];
    const indexMatch = s.match(/\.(-?\d+(?::-?\d+)*)$/);
    if (indexMatch) {
      const values: number[] = [];
      indexMatch[1].split(':').forEach((value: string) => {
        const index = parseInt(value);
        if (!Number.isNaN(index)) values.push(index);
      });
      if (values.length >= 3) {
        indexValues.push(...values);
      } else if (values.length > 0) {
        indexStart = values[0];
        if (values.length > 1) indexEnd = values[1];
      }
      s = s.substring(0, indexMatch.index).trim();
    }

    const attrs: Array<Record<string, string>> = [];
    s = s.replace(/\[([^\]]+)\]/g, (_: string, body: string) => {
      const m = body.match(/^([A-Za-z_:][\w:.-]*)([$~^*|]?=)?["']?([^"']*)["']?$/);
      if (m) attrs.push({ name: m[1], op: m[2] || '', value: m[3] || '' });
      return '';
    });

    let tag = '';
    let id = '';
    const classes: string[] = [];
    let i = 0;
    const tagMatch = s.match(/^(?:\*|[A-Za-z][A-Za-z0-9_-]*)/);
    if (tagMatch) {
      tag = tagMatch[0];
      i = tag.length;
    }
    while (i < s.length) {
      const ch = s.charAt(i);
      if (ch !== '.' && ch !== '#') return null;
      let j = i + 1;
      while (j < s.length && /[A-Za-z0-9_-]/.test(s.charAt(j))) j++;
      const value = s.substring(i + 1, j);
      if (!value) return null;
      if (ch === '.') classes.push(value);
      if (ch === '#') id = value;
      i = j;
    }
    return { tag, id, classes, attrs, notAttrs, nthChild, nthOfType, indexStart, indexEnd, indexValues, excludeIndices };
  }

  private matchSelectorAttrs(attrText: string, id: string, classes: string[], attrs: Array<Record<string, string>>): boolean {
    if (id && this.getHtmlAttr(attrText, 'id') !== id) return false;
    const classValue = this.getHtmlAttr(attrText, 'class');
    for (const cls of classes) {
      const pattern = AnalyzeRule.cached(AnalyzeRule.classPatterns, cls,
        (): RegExp => new RegExp(`(^|\\s)${this.escapeRegex(cls)}(\\s|$)`));
      if (!pattern.test(classValue)) return false;
    }
    for (const attr of attrs) {
      const value = this.getHtmlAttr(attrText, attr['name']);
      if (!value && attr['op']) return false;
      if (!attr['op'] && value === '') return false;
      const expect = attr['value'];
      switch (attr['op']) {
        case '=': if (value !== expect) return false; break;
        case '$=': if (!value.endsWith(expect)) return false; break;
        case '^=': if (!value.startsWith(expect)) return false; break;
        case '*=': if (!value.includes(expect)) return false; break;
        case '~=': if (!this.matchRegexLikeAttribute(value, expect)) return false; break;
        case '|=': if (value !== expect && !value.startsWith(expect + '-')) return false; break;
      }
    }
    return true;
  }

  private matchExcludedAttrs(attrText: string, attrs: Array<Record<string, string>>): boolean {
    for (const attr of attrs) {
      const value = this.getHtmlAttr(attrText, attr['name']);
      if (!value) continue;
      if (!attr['op']) return true;
      const expect = attr['value'];
      switch (attr['op']) {
        case '=': if (value === expect) return true; break;
        case '$=': if (value.endsWith(expect)) return true; break;
        case '^=': if (value.startsWith(expect)) return true; break;
        case '*=': if (value.includes(expect)) return true; break;
        case '~=': if (this.matchRegexLikeAttribute(value, expect)) return true; break;
        case '|=': if (value === expect || value.startsWith(expect + '-')) return true; break;
      }
    }
    return false;
  }

  private matchNthPseudo(html: string, startIndex: number, tag: string, nthChild: number | null, nthOfType: number | null): boolean {
    if (nthChild === null && nthOfType === null) return true;
    const pos = this.directChildPosition(html, startIndex, tag);
    if (nthChild !== null && pos.child !== nthChild) return false;
    if (nthOfType !== null && pos.type !== nthOfType) return false;
    return true;
  }

  private matchRegexLikeAttribute(value: string, expect: string): boolean {
    if (!value) return false;
    try {
      return new RegExp(expect, 'i').test(value);
    } catch (_) {
      return new RegExp(`(^|\\s)${this.escapeRegex(expect)}(\\s|$)`).test(value);
    }
  }

  private directChildPosition(html: string, targetIndex: number, targetTag: string): { child: number, type: number } {
    const stack: Array<{ tag: string, childCount: number, typeCounts: Record<string, number> }> = [];
    const re = /<\/?([a-zA-Z][a-zA-Z0-9_-]*)(?:\s[^>]*)?>/g;
    let m: RegExpExecArray | null;
    while ((m = re.exec(html)) !== null) {
      if (m.index > targetIndex) break;
      const raw = m[0];
      const tag = m[1].toLowerCase();
      if (raw.startsWith('</')) {
        for (let i = stack.length - 1; i >= 0; i--) {
          if (String(stack[i]['tag']) === tag) {
            stack.splice(i);
            break;
          }
        }
        continue;
      }

      let childIndex = 1;
      let typeIndex = 1;
      if (stack.length > 0) {
        const parent = stack[stack.length - 1];
        childIndex = parent.childCount + 1;
        parent.childCount = childIndex;
        typeIndex = (parent.typeCounts[tag] || 0) + 1;
        parent.typeCounts[tag] = typeIndex;
      }
      if (m.index === targetIndex) {
        return { child: childIndex, type: targetTag.toLowerCase() === tag ? typeIndex : 0 };
      }
      if (!raw.endsWith('/>') && !isVoidHtmlTag(tag)) {
        stack.push({ tag: tag, childCount: 0, typeCounts: {} as Record<string, number> });
      }
    }
    return { child: 0, type: 0 };
  }

  private getHtmlAttr(attrText: string, attr: string): string {
    // 引号里的值可以跨行（例如多行的 og:description）；用 . 会匹配不到，退到下面的无引号写法只取到一个引号。
    const patterns = AnalyzeRule.cached(AnalyzeRule.attrPatterns, attr, (): RegExp[] => [
      new RegExp(`\\s${this.escapeRegex(attr)}\\s*=\\s*(["'])([\\s\\S]*?)\\1`, 'i'),
      new RegExp(`\\s${this.escapeRegex(attr)}\\s*=\\s*([^\\s>]+)`, 'i')
    ]);
    const m = attrText.match(patterns[0]);
    if (m) return m[2];
    const bare = patterns[1].exec(attrText);
    return bare ? bare[1] : '';
  }

  private getDirectChildren(html: string): string[] {
    const innerMatch = html.match(/^<([a-zA-Z][a-zA-Z0-9_-]*)[^>]*>([\s\S]*)<\/\1>\s*$/);
    const inner = innerMatch ? innerMatch[2] : html;
    const children: string[] = [];
    const re = /<([a-zA-Z][a-zA-Z0-9_-]*)(\s[^>]*)?>/g;
    const spans = this.elementSpans(inner);
    let m: RegExpExecArray | null;
    while ((m = re.exec(inner)) !== null) {
      children.push(spans.slice(m.index, m[0], m[1]));
      if (children.length > AnalyzeRule.MAX_LIST_RESULTS) break;
      re.lastIndex = m.index + children[children.length - 1].length;
    }
    return children;
  }

  private evalRegexRule(rule: string): string[] {
    if (!rule || rule.length > 300 || !/[()\\[\].*+?]/.test(rule)) return [];
    try {
      const re = JavaRegexCompat.compile(rule, 'g');
      const values: string[] = [];
      let m: RegExpExecArray | null;
      while ((m = re.exec(this.content)) !== null) {
        if (m.length > 1) {
          const rec: Record<string, string> = { '$0': m[0] };
          for (let i = 1; i < m.length; i++) rec[`$${i}`] = m[i] || '';
          values.push(JSON.stringify(rec));
        } else {
          values.push(m[0]);
        }
        if (values.length > AnalyzeRule.MAX_LIST_RESULTS) break;
        if (m[0].length === 0) re.lastIndex++;
      }
      return values;
    } catch (_) {
      return [];
    }
  }

  private evalXPathBasic(rule: string): string[] {
    if (!rule.startsWith('//')) return [];
    const translated = this.translateXPath(rule);
    if (!translated.selector) return [];
    const matches = this.matchElements(translated.selector);
    if (translated.attr) return matches.map(item => this.extractAttr(item, translated.attr)).filter(value => value.length > 0);
    if (translated.mode === 'text') return matches.map(item => this.stripHtml(item)).filter(value => value.length > 0);
    if (translated.mode === 'html') return matches;
    return matches;
  }

  private translateXPath(xpath: string): { selector: string, attr: string, mode: string } {
    let value = xpath.trim();
    let attr = '';
    let mode = 'html';
    const attrMatch = value.match(/\/@([A-Za-z_:][\w:.-]*)$/);
    if (attrMatch) {
      attr = attrMatch[1];
      value = value.substring(0, value.length - attrMatch[0].length);
    } else if (/\/text\(\)$/.test(value) || /\/string\(\)$/.test(value)) {
      mode = 'text';
      value = value.replace(/\/(?:text|string)\(\)$/, '');
    }

    const rawParts = value.replace(/^\/\//, '').split(/\/\/?/).filter(part => part.length > 0);
    const parts: string[] = [];
    for (let part of rawParts) {
      let tag = (part.match(/^[A-Za-z*][\w-]*/) || ['*'])[0];
      const predicates = part.match(/\[[^\]]+\]/g) || [];
      for (const predicateRaw of predicates) {
        const predicate = predicateRaw.substring(1, predicateRaw.length - 1).trim();
        const attrEq = predicate.match(/^@([A-Za-z_:][\w:.-]*)\s*=\s*['"]([^'"]*)['"]$/);
        const containsAttr = predicate.match(/^contains\(\s*@([A-Za-z_:][\w:.-]*)\s*,\s*['"]([^'"]*)['"]\s*\)$/);
        const startsAttr = predicate.match(/^starts-with\(\s*@([A-Za-z_:][\w:.-]*)\s*,\s*['"]([^'"]*)['"]\s*\)$/);
        const containsText = predicate.match(/^contains\(\s*(?:\.|text\(\))\s*,\s*['"]([^'"]*)['"]\s*\)$/);
        if (attrEq) {
          if (attrEq[1] === 'id') tag += `#${attrEq[2]}`;
          else if (attrEq[1] === 'class' && !attrEq[2].includes(' ')) tag += `.${attrEq[2]}`;
          else tag += `[${attrEq[1]}="${attrEq[2]}"]`;
        } else if (containsAttr) {
          tag += `[${containsAttr[1]}*="${containsAttr[2]}"]`;
        } else if (startsAttr) {
          tag += `[${startsAttr[1]}^="${startsAttr[2]}"]`;
        } else if (containsText) {
          tag += `:contains("${containsText[1]}")`;
        } else if (/^\d+$/.test(predicate)) {
          tag += `:nth-of-type(${predicate})`;
        } else if (predicate === 'last()') {
          tag += ':last';
        } else if (/^@([A-Za-z_:][\w:.-]*)$/.test(predicate)) {
          tag += `[${predicate.substring(1)}]`;
        }
      }
      parts.push(tag);
    }
    return { selector: parts.join(' '), attr: attr, mode: mode };
  }

  private excludeIndex(values: string[], index: number): string[] {
    const real = index < 0 ? values.length + index : index;
    return values.filter((_, i) => i !== real);
  }

  private excludeIndices(values: string[], indices: number[]): string[] {
    const realIndices = indices.map((index: number) => index < 0 ? values.length + index : index);
    return values.filter((_: string, i: number) => !realIndices.includes(i));
  }

  private pickIndices(values: string[], indices: number[]): string[] {
    const selected: string[] = [];
    const selectedIndices: number[] = [];
    indices.forEach((index: number) => {
      const real = index < 0 ? values.length + index : index;
      if (real >= 0 && real < values.length && !selectedIndices.includes(real)) {
        selectedIndices.push(real);
        selected.push(values[real]);
      }
    });
    return selected;
  }

  private pickRange(values: string[], start: number, end: number | null): string[] {
    if (values.length === 0) return [];
    if (end === null) return this.pickIndex(values, start);
    const realStart = start < 0 ? values.length + start : start;
    const realEnd = end < 0 ? values.length + end : end;
    return values.slice(Math.max(0, realStart), Math.min(values.length, realEnd));
  }

  private evalResultJs(jsCode: string, value: string): string {
    if (!jsCode) return value;
    if (this.deadlineAt > 0 && Date.now() > this.deadlineAt) {
      this.deadlineHit = true;
      return '';
    }
    const env = this.scriptEnv();
    const engineValue = this.scriptEngine.evalResultJs(jsCode, value, env);
    this.reportScriptToast(env);
    if (engineValue.handled) return engineValue.value;
    const knownValue = this.evalKnownResultJs(jsCode, value);
    if (knownValue !== null) return knownValue;
    const simpleValue = this.evalSimpleJsExpression(jsCode, { result: value, baseUrl: this.baseUrl });
    if (simpleValue !== null) return simpleValue;
    const replaceChainValue = this.evalResultReplaceChain(jsCode, value);
    if (replaceChainValue !== null) return replaceChainValue;
    const legacyValue = this.evalCommonLegacyJs(jsCode, value);
    if (legacyValue) return legacyValue;
    const putMatch = jsCode.match(/java\.put\(\s*['"]([^'"]+)['"]\s*,\s*result\s*\)/);
    if (putMatch) {
      this.ctx.put(putMatch[1], value);
    }
    const prefixConcat = jsCode.match(/['"](https?:\/\/[^'"]*)['"]\s*\+\s*result/);
    if (prefixConcat) return prefixConcat[1] + value;
    const suffixConcat = jsCode.match(/result\s*\+\s*['"]([^'"]*)['"]/);
    if (suffixConcat) return value + suffixConcat[1];
    const baseReplace = this.evalBaseUrlReplace(jsCode);
    if (baseReplace) return baseReplace;
    if (jsCode.includes('result')) {
      const literal = jsCode
        .replace(/^\s*result\s*=\s*/, '')
        .replace(/;\s*result\s*;?\s*$/, '')
        .trim();
      if (/^['"][\s\S]*result[\s\S]*['"]$/.test(literal) || literal.includes('+result')) {
        return literal
          .replace(/\s*\+\s*/g, '')
          .replace(/['"]/g, '')
          .replace(/result/g, value)
          .trim();
      }
    }
    const matchRule = jsCode.match(/result\.match\((\/.*?\/[gimsuy]*)\)\s*\[\s*(\d+)\s*\]/);
    if (matchRule) {
      const re = this.parseJsRegex(matchRule[1]);
      const idx = parseInt(matchRule[2]);
      if (re) {
        const m = value.match(re);
        return m && m[idx] !== undefined ? m[idx] : '';
      }
    }
    if (jsCode.includes('java.t2s')) return value;
    if (/book\.origin\s*\+\s*result/.test(jsCode)) return this.resolveUrl(value);
    if (/\bjava\.(?:base64|hex|md5|sha|url|encodeURI|aes|des|getCookie)/.test(jsCode)) {
      this.js.setVar('baseUrl', this.baseUrl);
      return this.js.evaluate(jsCode, value);
    }
    return value;
  }

  private evalKnownJsLibBlock(code: string): string {
    const normalized = code || '';
    const vars: Record<string, string> = { result: this.content, baseUrl: this.baseUrl };

    if (normalized.includes('J(result)') || normalized.includes('JSON.parse')) {
      const articleId = this.extractArticleIdFromContent() || this.extractArticleIdFromUrl(this.baseUrl);
      if (articleId) {
        vars['id'] = articleId;
        vars['aid'] = articleId;
      }
    }

    const cacheGet = normalized.match(/cache\.getFromMemory\(\s*['"]([^'"]+)['"]\s*\)/);
    if (cacheGet) {
      const value = this.ctx.get(`cache.${cacheGet[1]}`) || this.ctx.get(cacheGet[1]);
      if (value) {
        vars['aid'] = value;
        vars[cacheGet[1]] = value;
      }
    }

    if (!vars['aid']) {
      const fromUrl = this.extractArticleIdFromUrl(this.baseUrl);
      if (fromUrl) vars['aid'] = fromUrl;
    }

    const cachePut = normalized.match(/cache\.putMemory\(\s*['"]([^'"]+)['"]\s*,\s*String\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*\)\s*\)/);
    if (cachePut) {
      const value = vars[cachePut[2]] || this.ctx.get(cachePut[2]) || '';
      if (value) {
        this.ctx.put(`cache.${cachePut[1]}`, value);
        this.ctx.put(cachePut[1], value);
      }
    }

    const baseExprIndex = normalized.lastIndexOf('Base()');
    const lastExpr = baseExprIndex >= 0 ? normalized.substring(baseExprIndex) : this.extractLastJsExpression(normalized);
    if (!lastExpr) return '';
    return this.evalKnownJsExpression(lastExpr, vars);
  }

  private evalKnownResultJs(jsCode: string, value: string): string | null {
    const trimmed = jsCode.trim();
    if (/^Clean\(\s*result\s*\)\s*;?$/.test(trimmed)) return this.cleanJsLibText(value);
    if (/^T\(\s*result\s*\)\s*;?$/.test(trimmed)) return this.cleanJsLibText(value);
    if (trimmed.includes('Base()')) {
      const vars: Record<string, string> = { result: value, baseUrl: this.baseUrl };
      const cacheGet = trimmed.match(/cache\.getFromMemory\(\s*['"]([^'"]+)['"]\s*\)/);
      if (cacheGet) {
        const cached = this.ctx.get(`cache.${cacheGet[1]}`) || this.ctx.get(cacheGet[1]);
        if (cached) {
          vars['aid'] = cached;
          vars[cacheGet[1]] = cached;
        }
      }
      if (!vars['aid']) {
        const fromUrl = this.extractArticleIdFromUrl(this.baseUrl);
        if (fromUrl) vars['aid'] = fromUrl;
      }
      const baseExprIndex = trimmed.lastIndexOf('Base()');
      if (baseExprIndex >= 0) {
        const resolved = this.evalKnownJsExpression(trimmed.substring(baseExprIndex), vars);
        if (resolved) return resolved;
      }
    }
    return null;
  }

  private evalKnownJsExpression(expr: string, vars: Record<string, string>): string {
    let value = (expr || '').trim().replace(/;$/, '');
    if (!value) return '';
    const cleanCall = value.match(/^(?:Clean|T)\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*\)$/);
    if (cleanCall) return this.cleanJsLibText(vars[cleanCall[1]] || '');
    value = value.replace(/\bBase\(\)/g, `'${this.extractBaseFunctionHost()}'`);
    value = value.replace(/\bString\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*\)/g, (_: string, key: string) => {
      return `'${(vars[key] || '').replace(/'/g, "\\'")}'`;
    });
    const parts = this.splitJsConcat(value);
    if (parts.length <= 1 && !/^['"]/.test(value)) return vars[value] || '';
    let out = '';
    for (const part of parts) {
      const token = part.trim();
      if (!token) continue;
      if ((token.startsWith("'") && token.endsWith("'")) || (token.startsWith('"') && token.endsWith('"'))) {
        out += token.substring(1, token.length - 1);
      } else if (vars[token] !== undefined) {
        out += vars[token];
      } else if (/^\d+$/.test(token)) {
        out += token;
      } else {
        return '';
      }
    }
    return out;
  }

  private extractArticleIdFromContent(): string {
    try {
      const data = EncodedSourceUrl.asMap(JSON.parse(this.content || '{}') as Object);
      const direct = EncodedSourceUrl.str(data['articleid']);
      if (direct) return direct;
      const nested = EncodedSourceUrl.asMap(data['data'] as Object);
      return EncodedSourceUrl.str(nested['articleid']);
    } catch (_) {
      return '';
    }
  }

  private extractArticleIdFromUrl(url: string): string {
    const value = url || '';
    const match = value.match(/\/(?:detail|list)\/(\d+)(?:\D|$)/) || value.match(/[?&]articleid=(\d+)/i);
    return match ? match[1] : '';
  }

  private extractBaseFunctionHost(): string {
    const raw = this.ctx.get('source.jsLib') || this.ctx.get('jsLib') || '';
    const baseMatch = raw.match(/function\s+Base\s*\(\s*\)\s*\{\s*return\s*['"]([^'"]+)['"]/);
    if (baseMatch) return baseMatch[1];
    const hostMatch = raw.match(/https?:\/\/[^'"`\s,)]+/);
    if (hostMatch) return hostMatch[0];
    const base = (this.ctx.get('source.bookSourceUrl') || this.ctx.get('bookSourceUrl') || this.baseUrl || '')
      .match(/^(https?:\/\/[^/]+)/);
    return base ? base[1] : '';
  }

  private cleanJsLibText(value: string): string {
    return (value || '')
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<p[^>]*>/gi, '\n')
      .replace(/<\/p>/gi, '\n')
      .replace(/<[^>]+>/g, '')
      .replace(/&nbsp;/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&#39;/g, "'")
      .replace(/&quot;/g, '"')
      .replace(/\r/g, '')
      .replace(/[ \t]+\n/g, '\n')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  private evalResultReplaceChain(jsCode: string, value: string): string | null {
    if (!jsCode || !jsCode.includes('result.replace')) return null;
    const vars = this.evalSimpleJsVariables(jsCode, value);
    let current = value;
    const replaceRe = /(?:result|String\s*\(\s*result\s*\)|\))\.replace\s*\(\s*([^,]+)\s*,\s*([^)]+)\s*\)/g;
    let matched = false;
    let match: RegExpExecArray | null;
    while ((match = replaceRe.exec(jsCode)) !== null) {
      const pattern = this.parseReplacePattern(match[1]);
      if (!pattern) continue;
      matched = true;
      current = current.replace(pattern, this.evalReplaceArgument(match[2], vars));
    }
    return matched ? current : null;
  }

  private evalSimpleJsVariables(jsCode: string, resultValue: string): Record<string, string> {
    const vars: Record<string, string> = { result: resultValue };
    const getStringAssignRe = /\b(?:let|var|const)?\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*java\.getString\(\s*["']([^"']+)["']\s*\)\s*;?/g;
    let getMatch: RegExpExecArray | null;
    while ((getMatch = getStringAssignRe.exec(jsCode)) !== null) {
      vars[getMatch[1]] = this.getJavaString(getMatch[2]);
    }

    const wanMatch = jsCode.match(/if\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*>\s*10000\s*\)\s*\1\s*=\s*\(Number\(\s*\1\s*\)\s*\/\s*10000\s*\)\.toFixed\(\s*(\d+)\s*\)\s*\+\s*['"]万['"]/);
    if (wanMatch) {
      const key = wanMatch[1];
      const digits = parseInt(wanMatch[2]);
      const num = Number(vars[key] || '0');
      if (num > 10000) vars[key] = `${(num / 10000).toFixed(Number.isNaN(digits) ? 2 : digits)}万`;
    }

    const timeMatch = jsCode.match(/java\.timeFormat\(\s*result\.match\((\/[\s\S]*?\/[gimsuy]*)\)\s*\[\s*(\d+)\s*\]\s*\*\s*1000\s*\)/);
    if (timeMatch) {
      const re = this.parseJsRegex(timeMatch[1]);
      const idx = parseInt(timeMatch[2]);
      const found = re ? resultValue.match(re) : null;
      const raw = found && found[idx] !== undefined ? found[idx] : '';
      vars['__timeFormatMatch'] = this.formatTimestamp(Number(raw) * 1000);
    }
    return vars;
  }

  private parseReplacePattern(raw: string): RegExp | null {
    const text = raw.trim();
    const re = this.parseJsRegex(text);
    if (re) return new RegExp(re.source, re.flags.includes('g') ? re.flags : re.flags + 'g');
    const literal = this.stripQuotes(text);
    if (!literal) return null;
    return new RegExp(this.escapeRegex(literal), 'g');
  }

  private evalReplaceArgument(raw: string, vars: Record<string, string>): string {
    let text = raw.trim();
    if (text.includes('java.timeFormat') && vars['__timeFormatMatch'] !== undefined) {
      text = text.replace(/java\.timeFormat\([\s\S]*?\)/, vars['__timeFormatMatch']);
    }
    const parts = this.splitJsConcat(text);
    if (parts.length > 1) {
      return parts.map((part: string) => this.evalReplaceArgument(part, vars)).join('');
    }
    text = this.stripQuotes(text);
    if (vars[text] !== undefined) return vars[text];
    return text;
  }

  private evalCommonLegacyJs(jsCode: string, value: string): string {
    const vars: Record<string, string> = { result: value };
    const matchAssignRe = /\b(?:var|let|const)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*result\.match\((\/[\s\S]*?\/[gimsuy]*)\)\s*\[\s*(\d+)\s*\]\s*;?/g;
    let matchAssign: RegExpExecArray | null;
    while ((matchAssign = matchAssignRe.exec(jsCode)) !== null) {
      const re = this.parseJsRegex(matchAssign[2]);
      const idx = parseInt(matchAssign[3]);
      if (re) {
        const m = value.match(re);
        vars[matchAssign[1]] = m && m[idx] !== undefined ? m[idx] : '';
      }
    }

    const parseIntRe = /\b(?:var|let|const)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*parseInt\(\s*([A-Za-z_][A-Za-z0-9_]*|\d+)\s*\/\s*(\d+)\s*\)\s*;?/g;
    let parseIntAssign: RegExpExecArray | null;
    while ((parseIntAssign = parseIntRe.exec(jsCode)) !== null) {
      const left = parseIntAssign[2];
      const raw = /^[0-9]+$/.test(left) ? left : (vars[left] || '');
      const divisor = parseInt(parseIntAssign[3]);
      const num = parseInt(raw);
      vars[parseIntAssign[1]] = divisor > 0 && !isNaN(num) ? String(Math.floor(num / divisor)) : '';
    }

    const expr = this.extractLastJsExpression(jsCode);
    if (!expr) return '';
    return this.evalSimpleConcatExpression(expr, vars);
  }

  private extractLastJsExpression(jsCode: string): string {
    const trimmed = jsCode.trim();
    const returnMatch = trimmed.match(/return\s+([\s\S]*?);?\s*$/);
    if (returnMatch) return returnMatch[1].trim();

    const parts = trimmed
      .split(';')
      .map(part => part.trim())
      .filter(part => part.length > 0);
    for (let i = parts.length - 1; i >= 0; i--) {
      const part = parts[i];
      if (!part.startsWith('var ') && !part.startsWith('let ') && !part.startsWith('const ')) {
        return part;
      }
    }
    return '';
  }

  private evalSimpleConcatExpression(expr: string, vars: Record<string, string>): string {
    const parts = this.splitJsConcat(expr);
    if (parts.length === 0) return '';
    let out = '';
    for (const part of parts) {
      const token = part.trim();
      if (!token) continue;
      if ((token.startsWith("'") && token.endsWith("'")) || (token.startsWith('"') && token.endsWith('"'))) {
        out += token.substring(1, token.length - 1);
      } else if (vars[token] !== undefined) {
        out += vars[token];
      } else if (/^\d+$/.test(token)) {
        out += token;
      } else {
        return '';
      }
    }
    return out;
  }

  private splitJsConcat(expr: string): string[] {
    const parts: string[] = [];
    let quote = '';
    let start = 0;
    for (let i = 0; i < expr.length; i++) {
      const ch = expr.charAt(i);
      if (quote) {
        if (ch === quote && expr.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") {
        quote = ch;
        continue;
      }
      if (ch === '+') {
        parts.push(expr.substring(start, i));
        start = i + 1;
      }
    }
    parts.push(expr.substring(start));
    return parts;
  }

  private parseJsRegex(literal: string): RegExp | null {
    const m = literal.match(/^\/([\s\S]*)\/([gimsuy]*)$/);
    if (!m) return null;
    try {
      return new RegExp(m[1].replace(/\\\//g, '/'), m[2].replace('g', ''));
    } catch (_) {
      return null;
    }
  }

  private evalTemplateRule(template: string): string {
    let result = template.replace(/\{\{([\s\S]*?)\}\}/g, (_: string, expr: string) => {
      const rule = expr.trim();
      const javaTime = this.evalJavaTimeFormatTemplate(rule);
      if (javaTime !== null) return javaTime;
      // Evaluate nested Java helpers as one expression so calls such as
      // java.put(key, java.timeFormatUTC(java.getString(path), format, zone)) both return the
      // formatted value and update the shared RuleContext for a following @get rule.
      if (rule.includes('java.')) {
        const env = this.scriptEnv();
        const engineValue = this.scriptEngine.evalBlock(rule, env);
        this.reportScriptToast(env);
        if (engineValue.handled) return engineValue.value;
      }
      if (this.indexOfTopLevel(rule, '?') >= 0 || /java\.(?:getString|getElement)\s*\(/.test(rule)) {
        const expressionValue = this.evalSimpleJsExpression(rule, {});
        if (expressionValue !== null) return expressionValue;
      }
      const sourceValue = this.evalSourceVariable(rule);
      if (sourceValue !== null) return sourceValue;
      if (rule.startsWith('@get:{')) {
        const m = rule.match(/@get:\{([^}]+)\}/);
        return m ? this.ctx.get(m[1].trim()) : '';
      }
      // In Android Legado, `@@selector` inside a `{{...}}` template is still an HTML
      // extraction rule. Route it back through the ordinary analyzer instead of treating it as
      // JavaScript; the latter returns the selector text literally when the expression is invalid.
      if (rule.startsWith('@@')) return this.analyzeFirst(rule.substring(2));
      if ((rule.startsWith('$') || rule.startsWith('@.')) && (rule.includes('##') || rule.includes('@js:'))) {
        return this.analyzeFirst(rule);
      }
      if (rule.startsWith('$') || rule.startsWith('@.') || (this.isJsonContent() && rule.startsWith('.'))) {
        if (rule.includes('||') || rule.includes('&&') || rule.includes('%%')) return this.analyzeFirst(rule);
        const v = this.evalJsonPath(rule.startsWith('.') ? '$' + rule : rule);
        if (Array.isArray(v)) return this.jsonPathArrayToStrings(v as Object[]).join(',');
        return this.jsonValueToString(v);
      }
      if (/^[A-Za-z_][A-Za-z0-9_]*$/.test(rule)) {
        const ctxVal = this.ctx.get(rule);
        if (ctxVal) return ctxVal;
      }
      const ctxVal = this.ctx.get(rule);
      if (ctxVal) return ctxVal;
      return this.js.evalTemplate(`{{${rule}}}`);
    });
    result = result.replace(/(^|[^{])\{(\$[.\[][^\r\n{}]+|@\.[^\r\n{}]+)\}/g, (_: string, prefix: string, expr: string) => {
      const rule = expr.trim();
      const v = this.evalJsonPath(rule.startsWith('@.') ? '$.' + rule.substring(2) : rule);
      if (Array.isArray(v)) return prefix + this.jsonPathArrayToStrings(v as Object[]).join(',');
      return prefix + this.jsonValueToString(v);
    });

    const jsIndex = this.findTopLevelProcessor(result, '@js:');
    if (jsIndex > 0) {
      result = result.substring(0, jsIndex);
    }
    return result;
  }

  private evalJavaTimeFormatTemplate(rule: string): string | null {
    // Keep this legacy shortcut scoped to the one-argument local-time helper. Variants such as
    // timeFormatUTC(value, pattern, zone) must continue through ScriptEngine's generic Java bridge.
    if (!/^java\.timeFormat\s*\(/.test(rule)) return null;
    const match = rule.match(/^java\.timeFormat\(\s*java\.getString\(\s*["']([^"']+)["']\s*\)\s*(?:\*\s*(\d+))?\s*\)$/);
    if (!match) return null;
    const raw = this.getJavaString(match[1]);
    const multiplier = match[2] ? Number(match[2]) : 1;
    const timestamp = Number(raw) * multiplier;
    return this.formatTimestamp(timestamp);
  }

  private getJavaString(pathOrKey: string): string {
    const data = this.parseContentObject();
    let value: Object | string | undefined = undefined;
    if (pathOrKey.startsWith('$')) {
      value = this.getByPath(data, pathOrKey);
    } else {
      value = (data as Record<string, Object>)[pathOrKey] as Object | string;
      if (value === undefined) value = this.deepFind(data, pathOrKey);
    }
    if (Array.isArray(value)) return this.jsonPathArrayToStrings(value as Object[]).join(',');
    return this.jsonValueToString(value);
  }

  private formatTimestamp(timestamp: number): string {
    if (!timestamp || Number.isNaN(timestamp)) return '';
    const millis = timestamp < 100000000000 ? timestamp * 1000 : timestamp;
    const date = new Date(millis);
    const pad = (value: number): string => value < 10 ? `0${value}` : String(value);
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
  }

  private evalSourceVariable(rule: string): string | null {
    if (rule === 'source.bookSourceUrl') return this.ctx.get('source.bookSourceUrl') || this.ctx.get('bookSourceUrl');
    if (rule === 'source.bookSourceName') return this.ctx.get('source.bookSourceName') || this.ctx.get('bookSourceName');
    if (rule === 'source.bookSourceGroup') return this.ctx.get('source.bookSourceGroup') || this.ctx.get('bookSourceGroup');
    if (rule === 'source.bookSourceComment') return this.ctx.get('source.bookSourceComment') || this.ctx.get('bookSourceComment');
    if (rule === 'source.getKey()' || rule === 'source.key') {
      return this.ctx.get('source.bookSourceUrl') || this.ctx.get('bookSourceUrl');
    }
    if (/^source\.getVariable\(\s*\)$/.test(rule)) return this.ctx.get('source.variable') || '';
    const getVariable = rule.match(/^source\.getVariable\(\s*["']([^"']+)["']\s*\)$/);
    if (getVariable) return this.ctx.get(`source.variable.${getVariable[1]}`) || this.ctx.get('source.variable') || '';
    return null;
  }

  private replaceSourceCalls(expr: string): string {
    const sourceUrl = this.ctx.get('source.bookSourceUrl') || this.ctx.get('bookSourceUrl');
    const variable = this.ctx.get('source.variable') || '';
    return expr
      .replace(/source\.getKey\(\)|source\.key/g, this.quoteJsValue(sourceUrl))
      .replace(/source\.getVariable\(\s*\)/g, this.quoteJsValue(variable));
  }

  private quoteJsValue(value: string): string {
    return `"${(value || '').replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`;
  }

  // === 后处理 ===

  private stripProcessor(rule: string): string {
    // 先去除 @js: 后缀（如 $.path@js:java.aesBase64DecodeToString(...)）
    const jsSuf = this.findTopLevelProcessor(rule, '@js:');
    let effective = rule;
    if (jsSuf > 0) {
      effective = rule.substring(0, jsSuf);
    }

    const i = this.findTopLevelProcessor(effective, '##');
    if (i < 0) return effective;

    // @put: 和 @get: 标记
    if (rule.includes('@put:{') || rule.includes('@get:{')) {
      return rule; // 保留完整规则，由上层处理
    }
    return effective.substring(0, i);
  }

  private findTopLevelProcessor(rule: string, marker: string): number {
    let templateDepth = 0;
    for (let i = 0; i <= rule.length - marker.length; i++) {
      if (rule.substring(i, i + 2) === '{{') {
        templateDepth++;
        i++;
        continue;
      }
      if (rule.substring(i, i + 2) === '}}' && templateDepth > 0) {
        templateDepth--;
        i++;
        continue;
      }
      if (templateDepth === 0 && rule.substring(i, i + marker.length) === marker) return i;
    }
    return -1;
  }

  private applyProcessor(value: string, rule: string): string {
    if (!value || !rule) return value;

    const jsBlock = rule.match(/<js>([\s\S]*?)<\/js>/i);
    if (jsBlock) {
      const jsValue = this.evalResultJs(jsBlock[1], value);
      if (jsValue) value = jsValue;
    }

    // `@js:` and `##` are two processors of the same extracted value. Remove the
    // JS segment before parsing the replacement rule so its code cannot leak into
    // the replacement text (or consume a following `##` segment).
    let replacementRule = rule;
    const jsIndex = this.findTopLevelProcessor(rule, '@js:');
    if (jsIndex > 0) {
      const replacementIndex = this.findTopLevelProcessor(rule, '##');
      let jsCode = '';
      if (replacementIndex > jsIndex) {
        jsCode = rule.substring(jsIndex + 4, replacementIndex).trim();
        replacementRule = rule.substring(0, jsIndex) + rule.substring(replacementIndex);
      } else {
        jsCode = rule.substring(jsIndex + 4).trim();
        replacementRule = rule.substring(0, jsIndex);
      }
      if (jsCode.startsWith('java.aesBase64DecodeToString')) {
        value = this.applyAesDecrypt(value, jsCode);
        if (!value) return '';
      } else if (jsCode) {
        value = this.evalResultJs(jsCode, value);
      }
    }

    const parts = this.splitReplacementRule(replacementRule);
    if (parts.length < 2) return value;

    try {
      // 原生书源可以串联：`规则##正则1##替换1##正则2##替换2`，按顺序逐对全局替换，落单的最后一个正则删除匹配部分。
      // 结尾 `###`（拆出来的最后一段是 "#"）仍是只处理首个命中的写法；兼容书源保持阅读的语义，不串联。
      if (this.chainReplacements && parts.length >= 4 && parts[parts.length - 1] !== '#') {
        let chained = value;
        for (let i = 1; i < parts.length; i += 2) {
          const replacement = i + 1 < parts.length ? JavaRegexCompat.convertReplacement(parts[i + 1]) : '';
          chained = chained.replace(JavaRegexCompat.compile(parts[i], 'g'), replacement);
        }
        return chained;
      }
      if (parts.length >= 3) {
        const regex = JavaRegexCompat.compile(parts[1], parts.length > 3 ? '' : 'g');
        const replacement = JavaRegexCompat.convertReplacement(parts[2]);
        if (parts.length > 3) {
          // A fourth segment is produced by the trailing `###` marker. Legado applies the
          // replacement only to the first matched substring and returns that substring, rather
          // than returning the surrounding source content.
          const match = regex.exec(value);
          return match ? match[0].replace(regex, replacement) : '';
        }
        return value.replace(regex, replacement);
      }
      return value.replace(JavaRegexCompat.compile(parts[1], 'g'), '');
    } catch (_) {
      return value;
    }
  }

  private splitReplacementRule(rule: string): string[] {
    const parts: string[] = [];
    let start = 0;
    let templateDepth = 0;
    for (let i = 0; i < rule.length - 1; i++) {
      if (rule.substring(i, i + 2) === '{{') {
        templateDepth++;
        i++;
        continue;
      }
      if (rule.substring(i, i + 2) === '}}' && templateDepth > 0) {
        templateDepth--;
        i++;
        continue;
      }
      if (templateDepth === 0 && rule.charAt(i) === '#' && rule.charAt(i + 1) === '#' &&
        rule.charAt(i - 1) !== '\\') {
        parts.push(rule.substring(start, i).replace(/\\##/g, '##'));
        start = i + 2;
        i++;
      }
    }
    parts.push(rule.substring(start).replace(/\\##/g, '##'));
    return parts;
  }

  private applyAesDecrypt(value: string, jsCode: string): string {
    // 解析 java.aesBase64DecodeToString(result, "key", "iv")
    const m = jsCode.match(/java\.aesBase64DecodeToString\(([^)]+)\)/);
    if (!m) return value;
    const args = this.splitArgs(m[1]);
    // args[0] 通常是 result（已由 value 提供），args[1] 是 key，args[2] 是 iv
    if (args.length >= 2) {
      const key = this.stripQuotes(args[1]);
      const transformation = args.length >= 4 ? this.stripQuotes(args[2]) : 'AES/CBC/PKCS5Padding';
      const iv = args.length >= 4 ? this.stripQuotes(args[3]) : (args.length >= 3 ? this.stripQuotes(args[2]) : '');
      return this.js.aesBase64DecodeToString(value, key, iv, transformation);
    }
    return value;
  }

  private splitArgs(args: string): string[] {
    const result: string[] = [];
    let depth = 0;
    let quote = '';
    let start = 0;
    for (let i = 0; i < args.length; i++) {
      const ch = args.charAt(i);
      if (quote) {
        if (ch === quote && args.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '(') depth++;
      if (ch === ')') depth--;
      if (ch === ',' && depth === 0) {
        result.push(args.substring(start, i).trim());
        start = i + 1;
      }
    }
    result.push(args.substring(start).trim());
    return result;
  }

  private stripQuotes(s: string): string {
    const t = s.trim();
    if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) {
      return t.substring(1, t.length - 1);
    }
    return t;
  }

  private findMatchingParen(text: string, openIndex: number): number {
    let depth = 0;
    let quote = '';
    for (let i = openIndex; i < text.length; i++) {
      const ch = text.charAt(i);
      if (quote) {
        if (ch === quote && text.charAt(i - 1) !== '\\') quote = '';
        continue;
      }
      if (ch === '"' || ch === "'") { quote = ch; continue; }
      if (ch === '(') depth++;
      if (ch === ')') { depth--; if (depth === 0) return i; }
    }
    return -1;
  }

  private stripHtml(html: string): string {
    return html
      // CRLF/CR first, otherwise "\r\n<br>" survives the blank-line collapse below.
      .replace(/\r\n?/g, '\n')
      .replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/p>/gi, '\n\n')
      // Treat div blocks as paragraph boundaries. Keeping two newlines prevents
      // later soft-line joining from collapsing separate novel paragraphs.
      .replace(/<\/div>/gi, '\n\n')
      .replace(/<\/li>/gi, '\n')
      .replace(/<[^>]+>/g, '')
      .replace(/&nbsp;/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  private extractOwnText(html: string): string {
    const inner = html.replace(/^<[^>]+>/, '').replace(/<\/[^>]+>\s*$/, '');
    return this.decodeHtmlEntities(inner.replace(/<[^>]+>[\s\S]*?<\/[^>]+>/g, ' ').replace(/<[^>]+>/g, ' '))
      .replace(/\s+/g, ' ').trim();
  }

  private extractTextNodes(html: string): string {
    const inner = html.replace(/^<[^>]+>/, '').replace(/<\/[^>]+>\s*$/, '');
    return inner.split(/<[^>]+>/).map(item => this.decodeHtmlEntities(item).trim())
      .filter(item => item.length > 0).join('\n');
  }

  private decodeHtmlEntities(text: string): string {
    return text
      .replace(/&nbsp;/gi, ' ')
      .replace(/&amp;/gi, '&')
      .replace(/&lt;/gi, '<')
      .replace(/&gt;/gi, '>')
      .replace(/&quot;/gi, '"')
      .replace(/&#39;|&apos;/gi, "'")
      .replace(/&#(\d+);/g, (_: string, value: string) => String.fromCharCode(parseInt(value)))
      .replace(/&#x([0-9a-f]+);/gi, (_: string, value: string) => String.fromCharCode(parseInt(value, 16)));
  }

  private resolveUrl(url: string): string {
    return BookUrlResolver.resolve(url, this.baseUrl);
  }
}
