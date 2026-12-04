/**
 * 原生书源执行器：按定义依次完成请求、取列表、取字段，全程不经过任何脚本引擎。
 *
 * 网络与选择器通过 NativeRunnerHost 注入，本文件不依赖系统 API，可直接在 Node 回归脚本中加载。
 */

import { CooperativeScheduler } from '../concurrency/CooperativeScheduler';
import type { BookSourceStageRate } from '../http/BookSourceRateLimiter';
import { HttpRetryPolicy } from '../http/HttpRetryPolicy';
import type { HttpRetrySpec } from '../http/HttpRetryPolicy';
import { NativeExpr, NativeExprError, NativeScope } from './NativeExpr';
import { SourceCoverUrl } from './SourceCoverUrl';
import { NativePureRule } from './NativePureRule';
import { NativeJsPrelude } from './NativeJsPrelude';
import { NativeCommentPage } from './NativeCommentPage';
import { ReaderActionHot, ReaderActionMarker } from '../book/ReaderActionMarker';
import { NativeScriptHost, NativeScriptLimits } from './NativeScriptHost';
import type { NativeScriptEngine } from './NativeScriptHost';
import type { NativeBrowserResult } from './NativeSourceInteraction';
import type { NativeExprHost, NativeScriptLibrary, NativeValue } from './NativeExpr';
import type {
  NativeActionSpec, NativeVarSpec, NativeCommentsSpec, NativeHotCommentsSpec, NativeChapterHotSpec, NativeContentSpec, NativeDynamicMenuSpec, NativeFetchSpec, NativeMenuSpec,
  NativeRequestSpec,
  NativeSourceDefinition, NativeStageSpec, NativeTocSpec
} from './NativeSourceSpec';

export interface NativeRequest {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: string;
  webView: boolean;
  /** 网页渲染时要等待出现的元素（CSS 选择器），空串表示不等待。 */
  webWaitFor: string;
  /** 网页渲染的最长等待秒数。 */
  webTimeout: number;
  charset: string;
  retry: number | HttpRetrySpec;
  /** 单请求总等待预算（毫秒），由脚本显式指定；包含限流、跳转和重试。 */
  timeoutMs?: number;
  /** 主请求：遇到验证页时应提示用户去验证。附加请求不触发。 */
  primary: boolean;
  /** 网页渲染后在页面里执行的表达式（脚本的 browser.render），结果作为响应正文。 */
  webJs?: string;
  /** 所在阶段写了自己的 rate：按这个阶段单独排队，不占顶层 rate 的名额。没写时不带，沿用顶层。 */
  stageRate?: BookSourceStageRate;
  /** 脚本请求写了 responseType: 'bytes'：取原始字节，结果放在 NativeResponse.bodyBase64。 */
  binary?: boolean;
}

export interface NativeLoginState {
  ok: boolean;
  name: string;
  message: string;
}

export interface NativeResponse {
  bodyIsSnapshot?: boolean;
  snapshotTruncated?: boolean;
  waitStage?: string;
  errorCode?: string;
  errorStage?: string;
  statusCodeAvailable?: boolean;
  hostWaitMs?: number;
  queueMs?: number;
  renderMs?: number;

  ok: boolean;
  status: number;
  body: string;
  url: string;
  /** Empty when the transport cannot observe the final destination. */
  finalUrl?: string;
  headers?: Record<string, string>;
  /** False for DOM-rendered pages or failures without an HTTP response. */
  headersAvailable?: boolean;
  requestId?: string;
  error: string;
  /** binary 请求的响应字节（Base64），此时 body 为空。 */
  bodyBase64?: string;
}

/** 一条规则的求值记录，供调试页显示。 */
export interface NativeRuleTrace {
  field: string;
  rule: string;
  /** expression | template | selector */
  type: string;
  count: number;
  preview: string;
  error: string;
}

/** 已保存的登录凭据（表单登录得到的）。 */
export interface NativeLoginCredential {
  token: string;
  user: string;
}

export interface NativeLoginResult {
  ok: boolean;
  token: string;
  user: string;
  message: string;
}

/** 一个动作按钮：open 有值时打开网页，否则点击后执行对应序号的请求。 */
export interface NativeActionEntry {
  index: number;
  label: string;
  open: string;
}

export interface NativeRunnerHost extends NativeExprHost {
  healthCheck?: boolean;
  /** 后台纯解析，JSON 进出；返回 null 表示没接手（超限、后台出错），调用方回到本线程解析。 */
  parsePure?(input: string): Promise<string | null>;
  fetch(request: NativeRequest): Promise<NativeResponse>;
  /**
   * 点评论时要重跑正文重建章节上下文，开始和结束各通知一次。
   * 给评论页设了请求额度的宿主据此把这段请求排除在外：脚本书源冷启动时取一章正文就可能用掉十来次请求。
   */
  commentContextRebuild?(active: boolean): void;
  /** 调试时记录规则求值；不调试时不提供。 */
  trace?(entry: NativeRuleTrace): void;
  /** 读取声明式缓存；没有或已过期时返回 undefined。 */
  cacheGet?(key: string): NativeValue;
  cachePut?(key: string, value: NativeValue, ttlSeconds: number): void;
  /** 按列表规则取出元素：JSON 元素返回对象，HTML 元素返回外层 HTML 文本。 */
  selectItems(content: string, rule: string, baseUrl: string): NativeValue[];
  /** 书源 js 字段的执行器；不提供时调用 JS 函数会报“不支持”。 */
  scriptLibrary?(code: string): NativeScriptLibrary;
  evaluateExpression?(code: string, library: string, expression: string, scope: Record<string, NativeValue>,
    template: boolean, cancelled: () => boolean): Promise<NativeValue>;
  /** 脚本阶段的后台引擎；不提供时脚本阶段报“不支持”。 */
  scriptEngine?(code: string): NativeScriptEngine;
  /** 脚本里的 cookie.*：name 为空时读整条 Cookie、删除全部。 */
  cookieGet?(url: string, name: string): string;
  cookieSet?(url: string, value: string): void;
  cookieRemove?(url: string, name: string): void;
  /** 脚本写书源变量后保存全部变量（与书源设置页同一份）。 */
  saveVars?(values: Record<string, NativeValue>): Promise<void>;
  /** 脚本保存登录凭据（与表单登录同一份）。 */
  saveCredential?(token: string, user: string): Promise<void>;
  deviceId?(): string;
  userAgent?(): string;
  /** 脚本的 ui.toast。 */
  toast?(message: string): void;
  /** 脚本的 ui.refreshExplore。 */
  refreshExplore?(): Promise<void>;
  /** 脚本的 browser.verify / browser.open：wait 为 true 时等用户完成并返回页面。 */
  openBrowser?(url: string, title: string, wait: boolean, userAgent?: string): Promise<NativeBrowserResult>;
  /** 非交互场景需要网页验证时，交给应用现有的「去验证」流程。 */
  requestVerification?(url: string, title: string, userAgent?: string): void;
  /**
   * 详情、目录、正文脚本这次能不能弹出网页。书架检查更新、预加载邻章、缓存下载等后台调用返回 false，
   * 用户刚在验证页点了返回的书源在冷却期内也返回 false。不提供时视为可以。
   */
  canInteract?(): boolean;
}

/** 设置页动态选项的结果：失败时 options 为空、error 为原因。 */
export interface NativeVarOptions {
  options: string[];
  error: string;
}

export interface NativeBookRecord {
  name: string;
  author: string;
  kind: string;
  intro: string;
  coverUrl: string;
  wordCount: string;
  lastChapter: string;
  updateTime: string;
  status: string;
  bookUrl: string;
  tocUrl: string;
  /** text | audio | comic | video，空串表示沿用书源类型。 */
  type: string;
  /** 聚合书源里这条结果来自哪个分站；普通书源不写。宿主可以据此按分站分别计搜索上限。 */
  site?: string;
  /** Optional author webpage supplied by the detail stage for host presentation. */
  authorUrl?: string;
  keep: Record<string, string>;
}

export interface NativeBookInput {
  bookUrl: string;
  tocUrl: string;
  name: string;
  author: string;
  kind: string;
  type: string;
  vars: Record<string, NativeValue>;
}

export interface NativeChapterInput {
  url: string;
  title: string;
  index: number;
  /** 目录给出的章节类型；video 表示图文书里的视频章，正文按 video 规则取。 */
  type?: string;
}

export interface NativeChapterRecord {
  title: string;
  url: string;
  isVip: boolean;
  isPay: boolean;
  isVolume: boolean;
  tag: string;
  /** 章节更新时间（文本或时间戳），存进章节变量 updateTime，目录里显示在章节名下方。 */
  updateTime: string;
  /** 章节字数，存进章节变量 wordCount。 */
  wordCount: string;
  /** 章节类型：空或 text 是普通章节，video 是图文书里的视频章。 */
  type: string;
}

export interface NativeMenuEntry {
  title: string;
  /** 空串表示分组标题。 */
  target: string;
}

export interface NativeParagraphComment {
  /** 正文行号（按换行切分后的下标）。 */
  line: number;
  count: number;
  url: string;
  /** 该段热评原文，空串表示没有。 */
  preview?: string;
  likes?: string;
  /** 热评文字里表情代号的图片地址。 */
  emojis?: Record<string, string>;
}

/** 本章说的热评列表、评论条数文字与表情图片地址。 */
export interface NativeChapterHot {
  hots: ReaderActionHot[];
  count: string;
  emojis: Record<string, string>;
}

/** 一段热评：文字、点赞数与表情图片地址。 */
export interface NativeHotEntry {
  text: string;
  likes: string;
  emojis: Record<string, string>;
}

export interface NativeContentResult {
  /** 视频网页回退信息。仅视频专用调用允许没有直链时返回这些信息。 */
  videoPage?: string;
  mediaError?: string;
  /** text | images | audio | video */
  kind: string;
  text: string;
  baseUrl: string;
  paragraphComments: NativeParagraphComment[];
  /** 整章评论页地址，空串表示没有。 */
  chapterCommentUrl: string;
  /** 本章说卡片上的热评原文与点赞数（chapterHot 第一条），没有时不写。 */
  chapterCommentPreview?: string;
  chapterCommentLikes?: string;
  /** 本章说卡片上的评论条数文字与热评列表（chapterHot），没有时不写。 */
  chapterCommentCount?: string;
  chapterCommentHots?: ReaderActionHot[];
  chapterCommentEmojis?: Record<string, string>;
  /** 正文末尾的链接按钮。 */
  links: NativeContentLink[];
  /** 漫画的图片地址（kind 为 images 时）。 */
  images: string[];
  /** 取图片、音频时附带的请求头。 */
  mediaHeaders: Record<string, string>;
  imageDecode: NativeImageDecode | null;
  /** 视频书源写了 content.playlist 时由应用接管播放列表请求；没写时不出现。 */
  playlist?: NativeVideoPlaylist;
}

export interface NativeVideoPlaylist {
  lowLatency: boolean;
}

export interface NativeContentLink {
  label: string;
  /** 要打开的网页；为空时表示这是一个请求动作。 */
  url: string;
  /** 请求动作：已经渲染好的请求，以及请求完成后求提示文字的规则。 */
  request: NativeRequest | null;
  message: string;
}

/** 图片解密参数，密钥与 IV 为十六进制。 */
export interface NativeImageDecode {
  script?: string;
  params?: Record<string, NativeValue>;
  processPlainImages?: boolean;
  algorithm: string;
  key: string;
  iv: string;
  ivPrefixBytes?: number;
}

export class NativeSourceError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'NativeSourceError';
  }
}

interface StagePage {
  scope: NativeScope;
  baseUrl: string;
}

interface InlineParagraph {
  index: number;
  count: number;
  text: string;
  hash: string;
  fallbackUrl: string;
}

interface InlineContext {
  sourceUrl: string;
  savedAt: number;
  values: string;
  paragraphs: InlineParagraph[];
  total: number;
  chapterHash: string;
  chapterUrl: string;
}

/** 详情页的响应，留给紧接着的目录第一页复用（目录与详情是同一个请求时）。 */
interface KeptPage {
  body: string;
  baseUrl: string;
  keptAt: number;
}

/** 一次脚本函数运行的结果。 */
interface ScriptRun {
  value: NativeValue;
  requests: number;
  ms: number;
}

/** loadStage 对响应的处理：keep 记下供之后复用，take 有记下的同一请求时直接用、不再请求。 */
type StageReuse = '' | 'keep' | 'take';

const MENU_STATIC = 'native:menu:';
/** 脚本阶段不写 fields 时，按同名键取值的字段。 */
const BOOK_FIELD_NAMES = ['name', 'author', 'kind', 'intro', 'coverUrl', 'wordCount', 'lastChapter', 'updateTime',
  'status', 'bookUrl', 'tocUrl', 'type', 'site', 'authorUrl'];
const CHAPTER_FIELD_NAMES = ['title', 'url', 'isVip', 'isPay', 'isVolume', 'tag', 'updateTime', 'wordCount', 'type'];
const STAGE_NAMES: Record<string, string> = {
  '搜索': 'search', '发现': 'explore', '详情': 'detail', '目录': 'toc', '正文': 'content', '发现分类': 'menus'
};
const MENU_ITEM = 'native:item:';
/** 可以写自己 rate 的阶段，以及作用域里记当前阶段的名字。 */
const RATE_STAGES = ['search', 'explore', 'detail', 'toc', 'content'];
const STAGE_SCOPE_KEY = '__stage';
const MAX_TOC_PAGES = 1000;
/** 目录或正文的 nextUrl 一次给出多个地址时，剩余分页每批并发请求的页数；书源可用 batch 改为 1～16。 */
const DEFAULT_PAGE_BATCH = 4;
const MAX_PAGE_BATCH = 16;
/** 记下的详情页只在这段时间内、只复用一次；打开书、换源都是取完详情立即取目录。 */
const KEPT_PAGE_TTL_MS = 60 * 1000;
const MAX_KEPT_PAGES = 4;
/** 正文分页最多跟随的页数，以及多页拼接后的正文长度上限（与兼容书源相同的 8 MB）。 */
const MAX_CONTENT_PAGES = 200;
const MAX_CONTENT_CHARS = 8 * 1024 * 1024;
const MAX_LIST_ITEMS = 20000;
const DEFAULT_COMMENT_BUBBLES = 300;
const MAX_COMMENT_BUBBLES = 300;

/**
 * 逐章取字段时让出主线程，节奏与兼容书源的 RuleExecutionService 相同：连续执行约 6 ms 让出一次，
 * 距上次空出整帧超过 50 ms 时改为空出一帧（只让 1 ms 可能仍落在同一个原生定时器任务里）。
 */
class UiPacer {
  private static readonly SLICE_MS: number = CooperativeScheduler.DEFAULT_UI_SLICE_MS;
  private static readonly FRAME_MS: number = 50;
  private sliceStartedAt: number = Date.now();
  private frameYieldedAt: number = Date.now();

  /** 时间片用完时让出；没用完时不产生 await，避免每章多一次微任务。 */
  due(): boolean {
    return Date.now() - this.sliceStartedAt >= UiPacer.SLICE_MS;
  }

  async yield(): Promise<void> {
    if (Date.now() - this.frameYieldedAt >= UiPacer.FRAME_MS) {
      await CooperativeScheduler.yieldToNextUiFrame();
      this.frameYieldedAt = Date.now();
    } else {
      await CooperativeScheduler.yieldToEventLoop();
    }
    this.sliceStartedAt = Date.now();
  }
}

export class NativeSourceRunner {
  private static inlineContexts: Map<string, InlineContext> = new Map<string, InlineContext>();
  /**
   * 点评论时上下文已经不在内存里（应用重开、超过 5 分钟、被别的章节挤掉），要重跑一次正文把它建回来。
   * 这次重跑只为拿上下文：不取热评和本章说（省请求，也不必等），建好的上下文直接留在本运行器上，
   * 不依赖共享表——预读别的章节会把表里最旧的一条挤掉。失败原因也记下来，交给点击方显示。
   */
  private contextRebuild: boolean = false;
  private rebuiltContext: InlineContext | null = null;
  private rebuildFailure: string = '';
  /** 热评请求整体最多等这么久，超过的段落只显示气泡。 */
  private static readonly HOT_COMMENT_WAIT_MS: number = 4000;

  static clearCommentContexts(sourceUrl: string): void {
    NativeSourceRunner.inlineContexts.forEach((context: InlineContext, key: string): void => {
      if (context.sourceUrl === sourceUrl) NativeSourceRunner.inlineContexts.delete(key);
    });
  }
  private static keptPages: Map<string, KeptPage> = new Map<string, KeptPage>();
  private definition: NativeSourceDefinition;
  private host: NativeRunnerHost;
  private expr: NativeExpr;
  private varValues: Record<string, string>;
  private cancelled: () => boolean = (): boolean => false;
  /** 搜索脚本每调用一次 ui.emitSearch，解析出的那批书籍就交给它；由宿主在搜索前设置。 */
  private partialSearchListener: ((books: NativeBookRecord[]) => void) | null = null;
  private credential: NativeLoginCredential = { token: '', user: '' };
  /** 已保存的全部书源变量，包括没有在 vars 里声明、由脚本写入的键。 */
  private storedVars: Record<string, NativeValue>;
  /** 脚本的 temp：只在这个运行器（一次操作）里有效。 */
  private temp: Map<string, NativeValue> = new Map();
  /** 详情阶段脚本用 keep() 记下的书籍变量。 */
  private scriptKeep: Record<string, string> | null = null;
  private engine: NativeScriptEngine | null = null;

  constructor(definition: NativeSourceDefinition, host: NativeRunnerHost, storedVars: Record<string, NativeValue> = {}) {
    this.definition = definition;
    this.host = host;
    this.expr = new NativeExpr(host).loadLibrary(definition.lib).loadScript(NativeSourceRunner.scriptOf(definition, host));
    this.varValues = NativeSourceRunner.resolveVars(definition, storedVars);
    this.storedVars = Object.assign({}, storedVars || {});
  }

  private static scriptOf(definition: NativeSourceDefinition, host: NativeRunnerHost): NativeScriptLibrary | null {
    const code = definition.js || '';
    if (!code.trim()) return null;
    if (host.scriptLibrary) return host.scriptLibrary(code);
    // 宿主没有脚本引擎时，调用 JS 函数给出明确原因，而不是“没有这个内置函数”。
    return {
      has: (): boolean => true,
      call: (name: string): NativeValue => {
        throw new NativeExprError(`当前环境不支持 JS 函数库，无法调用 “${name}”`);
      }
    };
  }

  /** 表单登录保存下来的凭据，规则里通过 login.token / login.user 读取。 */
  setCredential(credential: NativeLoginCredential): NativeSourceRunner {
    this.credential = { token: credential.token || '', user: credential.user || '' };
    return this;
  }

  /** 表单登录：用用户填写的值发登录请求。 */
  async submitLogin(form: Record<string, string>): Promise<NativeLoginResult> {
    const login = this.definition.login;
    if (login && login.script) return await this.scriptLogin(String(login.script).trim(), form);
    const submit = login ? login.submit : undefined;
    if (!submit) return { ok: false, token: '', user: '', message: '该书源没有配置表单登录' };
    const scope = (await this.baseScope()).set('form', form);
    const response = await this.host.fetch((await this.buildRequest(submit, scope, '')));
    if (!response.ok || !response.body) {
      return { ok: false, token: '', user: '', message: this.describeFailure('登录', response) };
    }
    const page = this.responseScope(scope, response.body, response.url);
    const ok = NativeExpr.isTruthy((await this.value(submit.ok, page, false, 'login.submit.ok')));
    const message = submit.message ?
      NativeExpr.toText((await this.value(submit.message, page, false, 'login.submit.message'))).trim() : '';
    if (!ok) return { ok: false, token: '', user: '', message: message || '登录失败' };
    return {
      ok: true,
      token: submit.token ? NativeExpr.toText((await this.value(submit.token, page, false, 'login.submit.token'))).trim() : '',
      user: submit.user ? NativeExpr.toText((await this.value(submit.user, page, false, 'login.submit.user'))).trim() : '',
      message: message
    };
  }

  /**
   * 脚本登录：函数拿到 ctx.form，自己发请求，成功时调用 login.save(令牌, 用户名)。返回值可以是提示文字，
   * 或 { ok, message }；没有明确给出 ok 时，以是否保存了凭据为准。密码只在这次调用里使用，不会保存。
   */
  private async scriptLogin(fn: string, form: Record<string, string>): Promise<NativeLoginResult> {
    const scope = (await this.baseScope()).set('form', form);
    const before = this.credential.token;
    const ctx = this.scriptContext(scope, 'login');
    ctx['form'] = form;
    let value: NativeValue;
    try {
      value = (await this.runScriptFunction(fn, ctx, 'login.script', scope, true, null)).value;
    } catch (e) {
      return { ok: false, token: '', user: '', message: `登录失败：${(e as Error).message}` };
    }
    const saved = !!this.credential.token && this.credential.token !== before;
    const explicit = value && typeof value === 'object' && !Array.isArray(value) && value['ok'] !== undefined;
    const ok = explicit ? NativeExpr.isTruthy(value['ok']) : saved;
    const message = NativeSourceRunner.scriptMessage(value);
    return {
      ok: ok,
      token: ok ? this.credential.token : '',
      user: ok ? this.credential.user : '',
      message: message || (ok ? '' : '登录失败')
    };
  }

  /** 脚本返回值里给用户看的提示：字符串本身，或对象的 message。 */
  private static scriptMessage(value: NativeValue): string {
    if (typeof value === 'string') return value.trim();
    if (value && typeof value === 'object' && !Array.isArray(value) && value['message'] !== undefined) {
      return NativeExpr.toText(value['message']).trim();
    }
    return '';
  }

  /**
   * 书源设置页的动态选项：vars 里写了 optionsScript 的变量，运行对应函数取选项列表。
   * 函数失败时给出原因，设置页退回到 options 里写死的选项。
   */
  async varOptions(key: string = ''): Promise<Record<string, NativeVarOptions>> {
    const result: Record<string, NativeVarOptions> = {};
    const specs = (this.definition.vars || []).filter((item: NativeVarSpec): boolean =>
      !!item.optionsScript && (!key || item.key === key));
    if (specs.length === 0) return result;
    const scope = await this.baseScope();
    for (const item of specs) {
      const fn = String(item.optionsScript).trim();
      const ctx = this.scriptContext(scope, 'options');
      ctx['key'] = item.key;
      try {
        const value: NativeValue = (await this.runScriptFunction(fn, ctx, `vars.${item.key}`, scope, true, null)).value;
        const options = (Array.isArray(value) ? value : []).map((option: NativeValue): string => NativeExpr.toText(option).trim())
          .filter((option: string): boolean => !!option);
        result[item.key] = options.length > 0 ? { options: options, error: '' } :
          { options: [], error: '没有拿到选项' };
      } catch (e) {
        result[item.key] = { options: [], error: (e as Error).message };
      }
    }
    return result;
  }

  /** 表单登录的辅助请求（发送验证码等），返回提示文字。 */
  async sendLoginCode(form: Record<string, string>): Promise<string> {
    const spec = this.definition.login ? this.definition.login.sendCode : undefined;
    if (!spec) return '该书源没有配置这个操作';
    return await this.performAction(spec, (await this.baseScope()).set('form', form), 'login.sendCode', { form: form });
  }

  /** 书源设置页里可用的动作按钮。 */
  async actions(): Promise<NativeActionEntry[]> {
    const specs = this.definition.actions || [];
    if (specs.length === 0) return [];
    const scope = await this.baseScope();
    const entries: NativeActionEntry[] = [];
    for (let i = 0; i < specs.length; i++) {
      const spec = specs[i];
      if (spec.when && !NativeExpr.isTruthy((await this.value(spec.when, scope, false, `actions[${i}].when`)))) continue;
      const label = NativeExpr.toText((await this.template(spec.label, scope))).trim();
      if (!label) continue;
      const open = spec.open ? NativeExpr.resolveUrl(NativeExpr.toText((await this.template(spec.open, scope))).trim(),
        this.definition.url) : '';
      entries.push({ index: i, label: label, open: /^https?:\/\//i.test(open) ? open : '' });
    }
    return entries;
  }

  /** 执行一个动作按钮，返回提示文字。 */
  async runAction(index: number): Promise<string> {
    const spec = (this.definition.actions || [])[index];
    if (!spec) return '没有这个操作';
    return await this.performAction(spec, await this.baseScope(), `actions[${index}]`);
  }

  /** 执行正文里的请求按钮：请求在取正文时已经渲染好，这里只发出并求提示文字。 */
  async runLinkAction(request: NativeRequest, messageSpec: string): Promise<string> {
    const scope = await this.baseScope();
    const response = await this.host.fetch(request);
    if (!response.ok) return this.describeFailure('操作', response);
    if (!messageSpec) return '已完成';
    const page = this.responseScope(scope, response.body || '', response.url || request.url);
    return NativeExpr.toText((await this.value(messageSpec, page, false, 'content.links.message'))).trim() || '已完成';
  }

  private async performAction(spec: NativeActionSpec, scope: NativeScope, field: string,
    extra: Record<string, NativeValue> = {}): Promise<string> {
    if (spec.script) {
      const fn = String(spec.script).trim();
      const ctx = this.scriptContext(scope, 'action');
      ctx['action'] = NativeExpr.toText((await this.template(spec.label || '', scope))).trim();
      for (const key of Object.keys(extra)) ctx[key] = extra[key];
      try {
        const run = await this.runScriptFunction(fn, ctx, field, scope, true, null);
        return NativeSourceRunner.scriptMessage(run.value) || '已完成';
      } catch (e) {
        return `操作失败：${(e as Error).message}`;
      }
    }
    const request = (await this.buildRequest(spec, scope, ''));
    if (!request.url) return '操作没有可用的地址';
    const response = await this.host.fetch(request);
    if (!response.ok) return this.describeFailure('操作', response);
    if (!spec.message) return '已完成';
    const page = this.responseScope(scope, response.body || '', response.url || request.url);
    return NativeExpr.toText((await this.value(spec.message, page, false, `${field}.message`))).trim() || '已完成';
  }

  setCancelCheck(check: () => boolean): NativeSourceRunner {
    this.cancelled = check;
    return this;
  }

  /** 搜索脚本每调用一次 ui.emitSearch，那批页面按 search 的 list、fields 解析后交给 listener，不等脚本返回。 */
  setPartialSearchListener(listener: ((books: NativeBookRecord[]) => void) | null): NativeSourceRunner {
    this.partialSearchListener = listener;
    return this;
  }

  /**
   * 合并默认值与已保存的值；已保存的值不在选项内时回退到默认值。
   * 写了 optionsScript 的变量不按静态 options 校验：选项来自脚本（如测速得到的线路），保存的值以设置页为准。
   */
  static resolveVars(definition: NativeSourceDefinition, stored: Record<string, NativeValue>): Record<string, string> {
    const values: Record<string, string> = {};
    for (const item of definition.vars || []) {
      const options = Array.isArray(item.options) ? item.options.map((option: string | number): string => String(option)) : [];
      const fallback = item.default !== undefined ? String(item.default) : (options.length > 0 ? options[0] : '');
      const saved = stored && stored[item.key] !== undefined && stored[item.key] !== null ? String(stored[item.key]) : '';
      const open = options.length === 0 || !!item.optionsScript;
      values[item.key] = saved && (open || options.indexOf(saved) >= 0) ? saved : fallback;
    }
    return values;
  }

  /**
   * 按各变量的 when 判断现在该显示哪些：表达式只读得到 vars（当前值），求值出错时照常显示，
   * 避免一条写错的条件把设置项藏起来改不了。没写 when 的总是显示。
   */
  static visibleVars(definition: NativeSourceDefinition, stored: Record<string, NativeValue>): NativeVarSpec[] {
    const all = definition.vars || [];
    if (!all.some((item: NativeVarSpec): boolean => typeof item.when === 'string')) return all.slice();
    const values = NativeSourceRunner.resolveVars(definition, stored);
    const expr = new NativeExpr({
      jsonPath: (): NativeValue[] => [],
      select: (): string[] => [],
      digest: (): string => ''
    });
    const scope = new NativeScope().set('vars', values as Record<string, NativeValue>);
    return all.filter((item: NativeVarSpec): boolean => {
      if (typeof item.when !== 'string') return true;
      try {
        return NativeExpr.isTruthy(expr.evaluate(item.when.trim().replace(/^=/, ''), scope));
      } catch (e) {
        return true;
      }
    });
  }

  async search(key: string, page: number = 1): Promise<NativeBookRecord[]> {
    const stage = this.scripted(this.requireStage(this.definition.search, '搜索'), BOOK_FIELD_NAMES);
    const scope = (await this.baseScope('search')).set('key', key).set('page', page);
    const listener = this.partialSearchListener;
    // 脚本在后台线程里同步等宿主，而解析一批可能要用脚本引擎本身求字段表达式，所以不在宿主调用里解析：
    // 先排进队列让脚本继续搜下一个站，各批按顺序解析后交给 listener，最后的结果等队列清空后再读。
    let partial: Promise<void> = Promise.resolve();
    // 没有监听者（例如校验、调试）时 ui.emitSearch 是空操作，脚本不必区分宿主。
    const emit = stage.script ? async (value: NativeValue): Promise<void> => {
      if (!listener) return;
      partial = partial.then(async (): Promise<void> => {
        if (this.cancelled()) return;
        const page = await this.finishStage(stage, this.scriptPage(value, scope), '搜索');
        const books = await this.readBooks(stage, page, 'search');
        if (books.length > 0 && !this.cancelled()) listener(books);
      }).catch((e: Error): void => {
        this.traceScript('search', String(stage.script || ''), 'emitSearch', '', e.message);
      });
    } : null;
    const loaded = await this.loadStage(stage, scope, '', '搜索', '', emit);
    await partial;
    return (await this.readBooks(stage, loaded, 'search'));
  }

  /** 用书源声明的检查接口确认登录状态。 */
  async checkLogin(): Promise<NativeLoginState> {
    const check = this.definition.login ? this.definition.login.check : undefined;
    if (!check) return { ok: false, name: '', message: '该书源没有配置登录检查' };
    const scope = (await this.baseScope());
    const request = (await this.buildRequest(check, scope, ''));
    const response = await this.host.fetch(request);
    if (!response.ok || !response.body) {
      return { ok: false, name: '', message: this.describeFailure('登录检查', response) };
    }
    const pageScope = this.responseScope(scope, response.body, response.url || request.url);
    const ok = NativeExpr.isTruthy((await this.value(check.ok, pageScope)));
    return {
      ok: ok,
      name: ok && check.name ? NativeExpr.toText((await this.value(check.name, pageScope))).trim() : '',
      message: ok ? '' : '未登录或登录已失效'
    };
  }

  async exploreMenus(): Promise<NativeMenuEntry[]> {
    const explore = this.requireStage(this.definition.explore, '发现');
    const scope = (await this.baseScope('explore'));
    const entries: NativeMenuEntry[] = [];
    const menus = explore.menus || [];
    let sampleCount = 0;
    for (let i = 0; i < menus.length; i++) {
      if (this.cancelled()) throw new Error('Source validation cancelled');
      const menu = menus[i];
      if (menu.when && !NativeExpr.isTruthy((await this.value(menu.when, scope)))) continue;
      const title = NativeExpr.toText((await this.template(menu.title || '', scope)));
      if (!title) continue;
      entries.push({ title: title, target: menu.url ? `${MENU_STATIC}${i}` : '' });
      if (menu.url) sampleCount++;
      if (this.host.healthCheck === true && sampleCount >= 8) return entries;
    }
    const dynamic = explore.dynamicMenus ? NativeSourceRunner.scriptedMenus(explore.dynamicMenus) : undefined;
    if (dynamic && dynamic.script) {
      // 脚本分类：函数的返回值当作页面，之后的 list、title、target 照常求值。
      let page: StagePage | null = null;
      try {
        page = await this.loadScriptStage(dynamic, scope, '发现分类');
      } catch (e) {
        if (entries.length === 0) throw e;
      }
      if (page) {
        // 返回的是“名称::地址”文本（与兼容书源的 exploreUrl 相同）时，拆成分类数组。
        if (!(explore.dynamicMenus && explore.dynamicMenus.list) && page.scope.get('data') === null) {
          page.scope.set('__items', NativeSourceRunner.menuTextItems(NativeExpr.toText(page.scope.get('body'))));
        }
        await this.readMenuItems(dynamic, page.scope, page.baseUrl, entries);
      }
    } else if (dynamic) {
      const request = await this.buildRequest(dynamic, scope, '');
      if (request.url) {
        const response = await this.host.fetch(request);
        if (!response.ok || !response.body) {
          if (entries.length === 0) throw new NativeSourceError(this.describeFailure('发现分类', response));
        } else {
          const baseUrl = response.url || request.url;
          await this.readMenuItems(dynamic, this.responseScope(scope, response.body, baseUrl), baseUrl, entries);
        }
      }
    }
    return entries;
  }

  private async readMenuItems(dynamic: NativeDynamicMenuSpec, pageScope: NativeScope, baseUrl: string,
    entries: NativeMenuEntry[]): Promise<void> {
    let sampleCount = entries.filter(entry => !!entry.target).length;
    if (this.host.healthCheck === true && sampleCount >= 8) return;
    const items = await this.listItems(dynamic.list || '', pageScope, baseUrl);
    for (const item of items) {
      if (this.cancelled()) throw new Error('Source validation cancelled');
      const itemScope = pageScope.child().set('item', item);
      const title = NativeExpr.toText(await this.value(dynamic.title || '', itemScope)).trim();
      if (!title) continue;
      // 目标地址里通常带页码，到真正打开分类时再渲染，这里只记下条目本身。
      const hasTarget = NativeExpr.isTruthy(await this.value(dynamic.target || '', itemScope.child().set('page', 1)));
      entries.push({ title: title, target: hasTarget ? MENU_ITEM + JSON.stringify(item) : '' });
      if (hasTarget) sampleCount++;
      if (this.host.healthCheck === true && sampleCount >= 8) return;
    }
  }

  /** “名称::地址”文本按行或 && 分成分类；没有 :: 的是分组标题。 */
  private static menuTextItems(text: string): NativeValue[] {
    const items: NativeValue[] = [];
    for (const part of text.split(/&&|\r?\n/)) {
      const line = part.trim();
      if (!line) continue;
      const at = line.indexOf('::');
      const title = (at < 0 ? line : line.substring(0, at)).trim();
      const url = at < 0 ? '' : line.substring(at + 2).trim();
      if (!title) continue;
      items.push(url ? { title: title, url: url } : { title: title });
    }
    return items;
  }

  /** 脚本分类没写 list、title、target 时：返回数组的每项一条，按 title、url 取，url 里的 {{page}} 换成页码。 */
  private static scriptedMenus(dynamic: NativeDynamicMenuSpec): NativeDynamicMenuSpec {
    if (!dynamic.script) return dynamic;
    return Object.assign({}, dynamic, {
      list: dynamic.list || '= __items',
      title: dynamic.title || '$.title',
      target: dynamic.target || "= replaceText(str($.url ?? ''), '{{page}}', str(page))"
    });
  }

  async explore(target: string, page: number = 1): Promise<NativeBookRecord[]> {
    const explore = this.scripted(this.requireStage(this.definition.explore, '发现'), BOOK_FIELD_NAMES);
    const scope = (await this.baseScope('explore')).set('page', page);
    let url = '';
    let title = '';
    let menuItem: NativeValue = null;
    let menu: NativeMenuSpec | undefined = undefined;
    if (target.startsWith(MENU_STATIC)) {
      menu = (explore.menus || [])[Number(target.substring(MENU_STATIC.length))];
      url = menu && menu.url ? NativeExpr.toText((await this.template(menu.url, scope))) : '';
      title = menu ? NativeExpr.toText((await this.template(menu.title || '', scope))) : '';
    } else if (target.startsWith(MENU_ITEM) && explore.dynamicMenus) {
      let item: NativeValue = null;
      try {
        item = JSON.parse(target.substring(MENU_ITEM.length));
      } catch (e) {
        item = null;
      }
      const dynamic = NativeSourceRunner.scriptedMenus(explore.dynamicMenus);
      url = NativeExpr.toText(await this.value(dynamic.target || '', scope.child().set('item', item)));
      menuItem = item;
    }
    // 站点分页有固定上限（越界返回 404）时，到页就停，不再发请求；返回空列表宿主就认为到底了。
    const maxPage = menu && menu.maxPage !== undefined ? menu.maxPage : explore.maxPage;
    if (maxPage !== undefined && page > maxPage) {
      if (this.host.trace) {
        this.host.trace({ field: '发现请求', rule: `maxPage ${maxPage}`, type: 'limit', count: 0,
          preview: `第 ${page} 页超过 maxPage，不再请求`, error: '' });
      }
      return [];
    }
    if (!url) throw new NativeSourceError('发现分类没有可用的地址');
    const stage: NativeStageSpec = Object.assign({}, explore, {
      url: '= __url', headers: Object.assign({}, explore.headers || {}, menu && menu.headers ? menu.headers : {})
    });
    // 静态分类可以各用各的请求方法和请求体，一个书源对接请求方式不同的几个接口。
    if (menu && menu.method !== undefined) stage.method = menu.method;
    if (menu && menu.body !== undefined) stage.body = menu.body;
    if (menu && menu.list !== undefined) stage.list = menu.list;
    if (menu && menu.fields !== undefined) stage.fields = menu.fields;
    const loaded = await this.loadStage(stage,
      scope.child().set('__url', url).set('__title', title).set('__menuItem', menuItem), '', '发现');
    return (await this.readBooks(stage, loaded, 'explore'));
  }

  async detail(book: NativeBookInput): Promise<NativeBookRecord> {
    const stage = this.scripted(this.definition.detail || {}, BOOK_FIELD_NAMES);
    const scope = (await this.baseScope('detail')).set('book', book);
    this.scriptKeep = stage.script ? {} : null;
    let loaded: StagePage;
    let scriptKeep: Record<string, string> = {};
    try {
      loaded = await this.loadStage(stage, scope, book.bookUrl, '详情', 'keep');
      scriptKeep = this.scriptKeep || {};
    } finally {
      this.scriptKeep = null;
    }
    await this.runExtraFetches(this.definition.detail ? this.definition.detail.fetch : undefined, loaded);
    const record = (await this.readBook(stage.fields || {}, loaded.scope, loaded.baseUrl, 'detail'));
    if (!record.bookUrl) record.bookUrl = book.bookUrl;
    for (const key of Object.keys(scriptKeep)) record.keep[key] = scriptKeep[key];
    const keep = this.definition.detail ? this.definition.detail.keep : undefined;
    if (keep) {
      for (const key of Object.keys(keep)) {
        record.keep[key] = NativeExpr.toText((await this.value(keep[key], loaded.scope, false, `detail.keep.${key}`)));
      }
    }
    return record;
  }

  async toc(book: NativeBookInput, limit: number = 0, requireComplete: boolean = false): Promise<NativeChapterRecord[]> {
    const stage = this.scripted(this.requireStage(this.definition.toc, '目录'), CHAPTER_FIELD_NAMES);
    const chapters: NativeChapterRecord[] = [];
    const visited: Set<string> = new Set();
    const defaultUrl = book.tocUrl || book.bookUrl;
    const nextStage: NativeStageSpec = Object.assign({}, stage, { url: '= __url' });
    const pageScope = async (page: number, url: string): Promise<NativeScope> =>
      (await this.baseScope('toc')).set('book', book).set('page', page).child().set('__url', url);
    const pacer = new UiPacer();
    let nextUrl = '';
    for (let page = 1; page <= MAX_TOC_PAGES; page++) {
      if (this.cancelled()) return [];
      const loaded = await this.loadStage(page === 1 ? stage : nextStage, await pageScope(page, nextUrl),
        defaultUrl, '目录', page === 1 ? 'take' : '');
      visited.add(loaded.baseUrl);
      const full = await this.appendTocPage(stage, loaded, chapters, limit, pacer);
      if (this.cancelled()) return [];
      if (full) {
        if (requireComplete) throw new Error('目录超过章节数量限制，已保留原书源');
        break;
      }
      // 脚本阶段自己处理翻页。
      if (!stage.nextUrl || stage.script) break;
      const pending = (await this.nextUrls(stage.nextUrl, loaded, 'toc.nextUrl')).filter((url: string): boolean => !visited.has(url));
      if (pending.length === 0) break;
      if (requireComplete && pending.length > MAX_TOC_PAGES - page) {
        throw new Error('目录超过分页限制，已保留原书源');
      }
      if (pending.length === 1) {
        nextUrl = pending[0];
        visited.add(nextUrl);
        continue;
      }
      // 一次给出多个地址表示“剩余全部目录页”：按列出顺序分批并发请求，不再跟随这些页自己的 nextUrl。
      const listed = pending.slice(0, MAX_TOC_PAGES - page);
      const batchSize = this.batchSize(stage.batch);
      for (let offset = 0; offset < listed.length; offset += batchSize) {
        if (this.cancelled()) return [];
        const batch = listed.slice(offset, offset + batchSize);
        const pages = await Promise.all((await Promise.all(batch.map(async (url: string, index: number): Promise<StagePage> =>
          (await this.loadStage(nextStage, await pageScope(page + offset + index + 1, url), defaultUrl, '目录'))))));
        for (const listedPage of pages) {
          const listedFull = await this.appendTocPage(stage, listedPage, chapters, limit, pacer);
          if (this.cancelled()) return [];
          if (listedFull) {
            if (requireComplete) throw new Error('目录超过章节数量限制，已保留原书源');
            return stage.reverse === true ? chapters.reverse() : chapters;
          }
        }
      }
      break;
    }
    return stage.reverse === true ? chapters.reverse() : chapters;
  }

  /** 把一页目录的章节追加到 chapters；到达条数上限或已取消时返回 true。 */
  private async appendTocPage(stage: NativeTocSpec, loaded: StagePage, chapters: NativeChapterRecord[],
    limit: number, pacer: UiPacer): Promise<boolean> {
    const fields = stage.fields || {};
    const items = await this.listItems(stage.list || '', loaded.scope, loaded.baseUrl, 'toc.list');
    let selectorValues: Record<string, NativeValue>[] = [];
    for (let itemIndex = 0; itemIndex < items.length; itemIndex++) {
      const item = items[itemIndex];
      if (pacer.due()) {
        await pacer.yield();
        if (this.cancelled()) return true;
      }
      const itemScope = loaded.scope.child().set('item', item).set('index', chapters.length);
      if (itemIndex % 16 === 0) selectorValues = await this.readSelectorFields(fields, CHAPTER_FIELD_NAMES,
        loaded.scope, items.slice(itemIndex, itemIndex + 16), 'toc');
      const selected = selectorValues[itemIndex % 16] || {};
      const read = (name: string): Promise<NativeValue> => this.selectorField(selected, fields, name, itemScope, 'toc');
      const title = NativeExpr.toText((await read('title'))).trim();
      if (!title) continue;
      const isVolume = NativeExpr.isTruthy((await read('isVolume')));
      const url = NativeExpr.resolveUrl(
        this.firstLine(this.first((await read('url')))), loaded.baseUrl);
      if (!url && !isVolume) continue;
      chapters.push({
        title: title,
        url: url,
        isVip: NativeExpr.isTruthy((await read('isVip'))),
        isPay: NativeExpr.isTruthy((await read('isPay'))),
        isVolume: isVolume,
        tag: fields['tag'] === undefined ? '' :
          NativeExpr.toText((await read('tag'))).trim(),
        updateTime: fields['updateTime'] === undefined ? '' :
          NativeExpr.toText((await read('updateTime'))).trim(),
        wordCount: fields['wordCount'] === undefined ? '' :
          NativeExpr.toText((await read('wordCount'))).trim(),
        type: fields['type'] === undefined ? '' :
          NativeExpr.toText((await read('type'))).trim().toLowerCase()
      });
      if (chapters.length >= MAX_LIST_ITEMS || (limit > 0 && chapters.length >= limit)) return true;
    }
    return false;
  }

  /** nextUrl 的结果：一个地址是下一页；列表或多行文本是剩余全部分页。已补全、去重。 */
  private async nextUrls(spec: NativeValue, loaded: StagePage, field: string): Promise<string[]> {
    const raw = (await this.value(spec, loaded.scope, false, field));
    const values: NativeValue[] = Array.isArray(raw) ? raw : NativeExpr.toText(raw).split(/\r?\n/);
    const urls: string[] = [];
    for (const value of values) {
      const text = NativeExpr.toText(value).trim();
      const url = text ? NativeExpr.resolveUrl(text, loaded.baseUrl) : '';
      if (url && urls.indexOf(url) < 0) urls.push(url);
    }
    return urls;
  }

  /** 分页列表每批并发请求的页数：书源的 batch，没写或不合法时用默认值。 */
  private batchSize(batch: number | undefined): number {
    return Math.max(1, Math.min(Math.floor(Number(batch)) || DEFAULT_PAGE_BATCH, MAX_PAGE_BATCH));
  }

  /**
   * 图文正文里的 <img> 改写成漫画图片同样的“地址,{选项}”写法，宿主下载这张图时就会套用 content.imageDecode
   * 和 mediaHeaders。取地址的属性顺序与宿主一致（懒加载属性优先于 src）；已经带选项的、段评/点击控件
   * （ident、onclick）和没有地址的标签保持原样。选项里的引号写成实体，宿主取地址前会先还原实体。
   */
  static attachInlineImageOptions(html: string, headers: Record<string, string>, decode: NativeImageDecode): string {
    const names = ['data-original', 'data-src', 'data-url', 'data-lazy-src', 'data-echo', 'src', 'data-r-src'];
    let index = 0;
    return html.replace(/<img\b[^>]*>/gi, (tag: string): string => {
      if (/\s(?:ident|onclick)\s*=/i.test(tag)) return tag;
      let url = '';
      for (const name of names) {
        const match = new RegExp(`\\s${name}\\s*=\\s*(?:"([^"]*)"|'([^']*)'|([^\\s>]+))`, 'i').exec(tag);
        url = match ? (match[1] ?? match[2] ?? match[3] ?? '').trim() : '';
        if (url) break;
      }
      if (!url || /^(?:javascript:|about:|#)/i.test(url) || /,\s*\{[\s\S]*\}$/.test(url)) return tag;
      const options: Record<string, Object> = {};
      if (Object.keys(headers).length > 0) options['headers'] = headers;
      options['decode'] = decode;
      options['imageIndex'] = index++;
      const json = JSON.stringify(options).replace(/&/g, '&amp;').replace(/"/g, '&quot;');
      return `<img src="${url.replace(/"/g, '&quot;')},${json}">`;
    });
  }

  /** 把一页正文（文本或图片）追加到结果里，返回追加的字符数。 */
  private async appendContentPage(stage: NativeContentSpec, kind: string, loaded: StagePage, parts: string[],
    imageUrls: string[]): Promise<number> {
    if (kind === 'images') {
      let added = 0;
      const images = (await this.value(stage.images, loaded.scope, true, 'content.images'));
      for (const image of Array.isArray(images) ? images : [images]) {
        const url = NativeExpr.resolveUrl(NativeExpr.toText(image).trim(), loaded.baseUrl);
        if (url) {
          imageUrls.push(url);
          const tag = `<img src="${url.replace(/"/g, '%22')}">`;
          parts.push(tag);
          added += tag.length;
        }
      }
      return added;
    }
    const text = (await this.value(stage.text, loaded.scope, false, 'content.text'));
    const added = Array.isArray(text) ?
      text.map((line: NativeValue): string => NativeExpr.toText(line)).join('\n') : NativeExpr.toText(text);
    parts.push(added);
    return added.length;
  }

  async content(book: NativeBookInput, chapter: NativeChapterInput,
    allowVideoPage: boolean = false): Promise<NativeContentResult> {
    const stage = this.scriptedContent(this.requireStage(this.definition.content, '正文'));
    // 图文书里的视频章（目录标了 type: video）按视频取，其余章节仍按书籍类型。
    const chapterType = String(chapter.type || '').toLowerCase();
    const bookType = chapterType === 'video' ? 'video' : String(book.type || this.definition.type || 'text').toLowerCase();
    const kind = bookType === 'video' && (stage.video || stage.videoPage) ? 'video' : (bookType === 'audio' && stage.audio ? 'audio' :
      ((bookType === 'comic' || bookType === 'image') && stage.images ? 'images' :
        (stage.text ? 'text' : (stage.images ? 'images' : (stage.audio ? 'audio' : 'video')))));
    const empty = (baseUrl: string): NativeContentResult => ({
      kind: kind, text: '', baseUrl: baseUrl, paragraphComments: [], chapterCommentUrl: '', links: [],
      images: [], mediaHeaders: {}, imageDecode: null
    });
    if (this.cancelled()) return empty('');
    const pageScope = async (page: number, url: string): Promise<NativeScope> =>
      (await this.baseScope('content')).set('book', book).set('chapter', chapter).set('page', page).child().set('__url', url);
    const firstPage = await this.loadStage(stage, await pageScope(1, ''), chapter.url, '正文');
    const firstBase = firstPage.baseUrl;
    await this.runExtraFetches(stage.fetch, firstPage);
    if (kind === 'audio' || kind === 'video') {
      let videoPage = '';
      if (kind === 'video' && allowVideoPage && stage.videoPage) {
        try {
          const page = this.firstLine(this.first((await this.value(stage.videoPage,
            firstPage.scope, false, 'content.videoPage')))).trim();
          const resolved = page ? NativeExpr.resolveUrl(page, firstPage.baseUrl) : '';
          if (/^https?:\/\/[^\s/?#@]+(?:[/?#][^\s]*)?$/i.test(resolved) && !/[\r\n\\]/.test(resolved)) {
            videoPage = resolved;
          }
        } catch (_) {
          // 可选网页规则失败不能阻断正常的视频直链。
        }
      }
      let audio = '';
      let mediaError = '';
      try {
        audio = this.firstLine(this.first((await this.value(kind === 'audio' ? stage.audio : stage.video,
          firstPage.scope, false, `content.${kind}`))));
      } catch (error) {
        if (!videoPage) throw error;
        mediaError = (error as Error).message || '视频地址解析失败';
      }
      if (!audio) {
        mediaError = mediaError || (await this.mediaFailure(stage, firstPage, kind));
        if (!videoPage) throw new NativeSourceError(mediaError);
      }
      const media: NativeContentResult = {
        kind: kind, text: audio ? NativeExpr.resolveUrl(audio, firstPage.baseUrl) : '', baseUrl: firstPage.baseUrl,
        videoPage: videoPage, mediaError: mediaError,
        paragraphComments: [], chapterCommentUrl: '', links: [], images: [],
        mediaHeaders: (await this.renderHeaders(stage.mediaHeaders, firstPage.scope)), imageDecode: null
      };
      if (kind === 'video' && stage.playlist) media.playlist = { lowLatency: stage.playlist.lowLatency !== false };
      return media;
    }
    const parts: string[] = [];
    const imageUrls: string[] = [];
    let size = (await this.appendContentPage(stage, kind, firstPage, parts, imageUrls));
    const visited: Set<string> = new Set([firstBase, NativeExpr.resolveUrl(chapter.url, this.definition.url)]);
    const nextStage: NativeStageSpec = Object.assign({}, stage, { url: '= __url' });
    let loaded = firstPage;
    let page = 1;
    let skipped = 0;
    while (stage.nextUrl && !stage.script) {
      if (this.cancelled()) return empty(firstBase);
      const pending = (await this.nextUrls(stage.nextUrl, loaded, 'content.nextUrl'))
        .filter((url: string): boolean => !visited.has(url));
      if (pending.length === 0) break;
      if (page >= MAX_CONTENT_PAGES || size >= MAX_CONTENT_CHARS) {
        skipped = pending.length;
        break;
      }
      if (pending.length === 1) {
        visited.add(pending[0]);
        page++;
        loaded = await this.loadStage(nextStage, await pageScope(page, pending[0]), chapter.url, '正文');
        visited.add(loaded.baseUrl);
        await this.runExtraFetches(stage.fetch, loaded);
        size += (await this.appendContentPage(stage, kind, loaded, parts, imageUrls));
        continue;
      }
      // 一次给出多个地址表示“本章剩余全部分页”：按列出顺序分批并发请求，不再跟随这些页自己的 nextUrl。
      const listed = pending.slice(0, MAX_CONTENT_PAGES - page);
      skipped = pending.length - listed.length;
      const batchSize = this.batchSize(stage.batch);
      for (let offset = 0; offset < listed.length; offset += batchSize) {
        if (this.cancelled()) return empty(firstBase);
        if (size >= MAX_CONTENT_CHARS) {
          skipped += listed.length - offset;
          break;
        }
        const batch = listed.slice(offset, offset + batchSize);
        const pages = await Promise.all((await Promise.all(batch.map(async (url: string, index: number): Promise<StagePage> =>
          (await this.loadStage(nextStage, await pageScope(page + offset + index + 1, url), chapter.url, '正文'))))));
        for (const listedPage of pages) {
          await this.runExtraFetches(stage.fetch, listedPage);
          size += (await this.appendContentPage(stage, kind, listedPage, parts, imageUrls));
        }
      }
      break;
    }
    if (skipped > 0 && this.host.trace) {
      this.host.trace({
        field: 'content.nextUrl', rule: NativeExpr.toText(stage.nextUrl), type: 'limit', count: skipped, preview: '',
        error: `本章分页超过 ${MAX_CONTENT_PAGES} 页或正文超过 8 MB，后面 ${skipped} 页没有获取`
      });
    }
    let text = parts.join('\n');
    if (kind === 'text') {
      for (const rule of stage.replace || []) {
        if (!rule || !rule.pattern) continue;
        text = text.replace(new RegExp(rule.pattern, rule.flags === undefined ? 'g' : rule.flags), rule.with || '');
      }
    }
    const result: NativeContentResult = {
      kind: kind, text: text, baseUrl: firstBase, paragraphComments: [], chapterCommentUrl: '', links: [],
      images: imageUrls, mediaHeaders: (await this.renderHeaders(stage.mediaHeaders, firstPage.scope)),
      imageDecode: null
    };
    // 图文正文里的插图同样适用：只在正文确实带 <img> 时求值，免得没有图的章节因密钥规则取不到值而失败。
    const inlineImages = kind === 'text' && /<img\b/i.test(text);
    if ((kind === 'images' || inlineImages) && stage.imageDecode && firstPage) {
      const decode = stage.imageDecode;
      if (decode.script !== undefined) {
        const params = (await this.renderDeep(decode.params || {}, firstPage.scope)) as Record<string, NativeValue>;
        if (JSON.stringify(params).length > 16384) {
          throw this.fieldError('content.imageDecode.params', '', new Error('参数不能超过 16384 字符'));
        }
        result.imageDecode = { algorithm: '', key: '', iv: '', script: decode.script.trim(),
          params: params, processPlainImages: decode.processPlainImages === true };
      } else {
        const toHex = (value: NativeValue): string => {
          const bytes: number[] = Array.isArray(value) ? value : this.expr.evaluate('bytes(__text)',
            new NativeScope().set('__text', NativeExpr.toText(value)));
          return bytes.map((byte: number): string => ((byte & 255) < 16 ? '0' : '') + (byte & 255).toString(16)).join('');
        };
        let key = '';
        if (decode.keyEncoding !== undefined) {
          const value = NativeExpr.toText((await this.template(decode.key || '', firstPage.scope)));
          if (decode.keyEncoding === 'hex') {
            if (!/^(?:[a-f0-9]{2})+$/i.test(value)) {
              throw this.fieldError('content.imageDecode.key', '', new Error('keyEncoding:hex 需要完整的十六进制字节'));
            }
            key = value.toLowerCase();
          } else {
            key = toHex(value);
          }
        } else {
          key = toHex((await this.value(decode.key || '', firstPage.scope, false, 'content.imageDecode.key')));
        }
        if (!key) throw this.fieldError('content.imageDecode.key', '',
          new Error('密钥求值为空；固定密钥请声明 keyEncoding，或用 = 开头的字符串表达式'));
        if (decode.keyEncoding !== undefined || decode.ivPrefixBytes !== undefined) {
          const sizes = /^aes\//i.test(decode.algorithm || '') ? [16, 24, 32] : [24];
          if (!sizes.includes(key.length / 2)) throw this.fieldError('content.imageDecode.key', '',
            new Error(`密钥长度应为 ${sizes.join('/')} 字节，当前为 ${key.length / 2} 字节`));
        }
        result.imageDecode = {
          algorithm: NativeExpr.toText((await this.template(decode.algorithm || '', firstPage.scope))).trim(),
          key: key,
          iv: decode.iv ? toHex((await this.value(decode.iv, firstPage.scope, false, 'content.imageDecode.iv'))) : ''
        };
        if (decode.ivPrefixBytes !== undefined) result.imageDecode.ivPrefixBytes = decode.ivPrefixBytes;
      }
      if (inlineImages && result.imageDecode) {
        result.text = NativeSourceRunner.attachInlineImageOptions(result.text, result.mediaHeaders, result.imageDecode);
      }
    }
    if (kind === 'text' && firstPage) {
      const links = stage.links || [];
      for (let i = 0; i < links.length; i++) {
        const link = links[i];
        if (link.when && !NativeExpr.isTruthy((await this.value(link.when, firstPage.scope, false,
          `content.links[${i}].when`)))) {
          continue;
        }
        const label = NativeExpr.toText((await this.template(link.label, firstPage.scope))).trim();
        if (!label) continue;
        if (link.request && link.request.url) {
          const request = (await this.buildRequest(link.request, firstPage.scope, ''));
          if (/^https?:\/\//i.test(request.url)) {
            result.links.push({ label: label, url: '', request: request, message: link.message || '' });
          }
          continue;
        }
        const url = NativeExpr.resolveUrl(NativeExpr.toText((await this.template(link.url || '', firstPage.scope))).trim(),
          firstPage.baseUrl);
        if (/^https?:\/\//i.test(url)) result.links.push({ label: label, url: url, request: null, message: '' });
      }
    }
    if (kind === 'text' && stage.comments && firstPage && text.trim()) {
      // 评论只是附加信息，任何一步失败都不影响正文。
      try {
        await this.collectComments(stage.comments, firstPage, text, result, book, chapter);
      } catch (e) {
        result.paragraphComments = [];
        result.chapterCommentUrl = '';
        if (this.contextRebuild) this.rebuildFailure = e instanceof Error ? e.message : String(e);
        if (this.host.trace) this.host.trace({ field: 'content.comments', rule: '', type: 'error', count: 0,
          preview: '', error: e instanceof Error ? e.message : String(e) });
      }
    }
    return result;
  }

  /** hot 规则里某一行的热评：值是文字，或 { text, likes, emojis }。 */
  private static hotEntry(hot: NativeValue, key: string): NativeHotEntry {
    if (!hot || typeof hot !== 'object') return { text: '', likes: '', emojis: {} };
    return NativeSourceRunner.hotValue((hot as Record<string, NativeValue>)[key]);
  }

  /** 一条热评的值：文字，或 { text, likes, emojis }（emojis 是 { 代号: 图片地址 } 或 [{ token, url }]）。 */
  static hotValue(value: NativeValue): NativeHotEntry {
    if (typeof value === 'string' || typeof value === 'number') return { text: String(value), likes: '', emojis: {} };
    if (!value || typeof value !== 'object' || Array.isArray(value)) return { text: '', likes: '', emojis: {} };
    const record = value as Record<string, NativeValue>;
    const text = typeof record['text'] === 'string' ? record['text'] as string : '';
    const likes = record['likes'];
    return {
      text: text,
      likes: typeof likes === 'string' || typeof likes === 'number' ? String(likes) : '',
      emojis: ReaderActionMarker.normalizeEmojis(record['emojis'] as Object, [text])
    };
  }

  /**
   * 评论最多的前 top 段各发一个热评请求，同时发出，最多等 HOT_COMMENT_WAIT_MS；到时还没回来的段落不显示卡片。
   * 返回 { 行号: { text, likes } }。
   */
  private async fetchHotComments(spec: NativeHotCommentsSpec, counts: NativeValue, lines: string[],
    scope: NativeScope): Promise<Record<string, NativeValue>> {
    const result: Record<string, NativeValue> = {};
    if (!counts || typeof counts !== 'object') return result;
    if (spec.when && !NativeExpr.isTruthy(await this.value(spec.when, scope))) return result;
    const record = counts as Record<string, NativeValue>;
    const candidates: InlineParagraph[] = [];
    for (const key of Object.keys(record)) {
      const line = Number(key);
      const count = Math.floor(NativeExpr.toNumber(record[key]));
      if (!Number.isInteger(line) || line < 0 || line >= lines.length || count <= 0) continue;
      const plain = lines[line].replace(/<[^>]+>/g, '').trim();
      if (!plain) continue;
      candidates.push({ index: line, count: count, text: plain.length > 90 ? plain.substring(0, 90) : plain,
        hash: '', fallbackUrl: '' });
    }
    candidates.sort((a: InlineParagraph, b: InlineParagraph): number => b.count - a.count || a.index - b.index);
    const top = Number.isInteger(spec.top) ? Math.max(1, Math.min(12, spec.top as number)) : 6;
    const work = candidates.slice(0, top).map(async (para: InlineParagraph): Promise<void> => {
      const paraScope = scope.child().set('para', { index: para.index, count: para.count, text: para.text });
      const response = await this.fetchValue(spec.request, paraScope);
      if (response === null || this.cancelled()) return;
      paraScope.set('res', response);
      // text 也可以直接给 { text, likes, emojis }。
      const raw = await this.value(spec.text, paraScope);
      const entry: NativeHotEntry = raw && typeof raw === 'object' && !Array.isArray(raw) ?
        NativeSourceRunner.hotValue(raw) : { text: NativeExpr.toText(raw), likes: '', emojis: {} };
      const text = entry.text.trim();
      if (!text) return;
      const likes = spec.likes ? NativeExpr.toText(await this.value(spec.likes, paraScope)).trim() : entry.likes;
      const found: Record<string, NativeValue> = { text: text, likes: likes };
      if (Object.keys(entry.emojis).length > 0) found['emojis'] = entry.emojis as Record<string, NativeValue>;
      result[String(para.index)] = found;
    }).map((task: Promise<void>): Promise<void> => task.catch((): void => {}));
    if (work.length === 0) return result;
    let timer = -1;
    await Promise.race([
      Promise.all(work),
      new Promise<void>((resolve): void => {
        timer = setTimeout(resolve, NativeSourceRunner.HOT_COMMENT_WAIT_MS);
      })
    ]);
    if (timer >= 0) clearTimeout(timer);
    if (this.host.trace) this.host.trace({ field: 'content.comments.hot', rule: spec.text, type: 'hot-comments',
      count: Object.keys(result).length, preview: `${Object.keys(result).length}/${work.length} 段取到热评`, error: '' });
    // 超时后仍在进行的请求会继续写入；交出去的是这一刻的副本。
    return Object.assign({}, result);
  }

  /** 评论条数的显示文字：纯数字（含 1.2万、999+）补“条评论”，其他文字原样。 */
  static chapterCountText(value: NativeValue): string {
    if (value === null || value === undefined) return '';
    if (typeof value === 'number') return Number.isFinite(value) && value > 0 ? `${Math.floor(value)}条评论` : '';
    const text = String(value).trim();
    if (!text || /^0+$/.test(text)) return '';
    return /^\d+(?:\.\d+)?[万wWkK千]?\+?$/.test(text) ? `${text}条评论` : text;
  }

  /**
   * chapterHot 的结果：文字、{ text, likes, user, emojis }、它们的列表，或 { count, items, emojis }。
   * 规则里单独写的 likes / user 只补给“结果只是一条文字”的情况。
   */
  static chapterHotValue(value: NativeValue, likes: string = '', user: string = ''): NativeChapterHot {
    const found: NativeChapterHot = { hots: [], count: '', emojis: {} };
    const rawEmojis: NativeValue[] = [];
    const one = (entry: NativeValue): void => {
      const hot = new ReaderActionHot();
      if (typeof entry === 'string' || typeof entry === 'number') {
        hot.text = String(entry);
      } else if (entry && typeof entry === 'object' && !Array.isArray(entry)) {
        const record = entry as Record<string, NativeValue>;
        hot.text = typeof record['text'] === 'string' ? record['text'] as string : '';
        const entryLikes = record['likes'];
        hot.likes = typeof entryLikes === 'string' || typeof entryLikes === 'number' ? String(entryLikes) : '';
        hot.user = typeof record['user'] === 'string' ? record['user'] as string : '';
        if (record['emojis']) rawEmojis.push(record['emojis']);
      }
      found.hots.push(hot);
    };
    if (Array.isArray(value)) {
      (value as NativeValue[]).slice(0, ReaderActionMarker.MAX_HOT_ITEMS * 2).forEach(one);
    } else if (value && typeof value === 'object' && Array.isArray((value as Record<string, NativeValue>)['items'])) {
      const record = value as Record<string, NativeValue>;
      (record['items'] as NativeValue[]).slice(0, ReaderActionMarker.MAX_HOT_ITEMS * 2).forEach(one);
      found.count = NativeSourceRunner.chapterCountText(record['count']);
      if (record['emojis']) rawEmojis.push(record['emojis']);
    } else {
      one(value);
      if (typeof value === 'string' || typeof value === 'number') {
        found.hots[0].likes = likes;
        found.hots[0].user = user;
      }
    }
    found.hots = ReaderActionMarker.normalizeHots(found.hots);
    const texts = found.hots.map((hot: ReaderActionHot): string => hot.text);
    for (const raw of rawEmojis) {
      const map = ReaderActionMarker.normalizeEmojis(raw as Object, texts);
      for (const token of Object.keys(map)) {
        if (found.emojis[token] === undefined) found.emojis[token] = map[token];
      }
    }
    return found;
  }

  /** 本章说的热评与评论条数。任何失败、超时都返回空，不影响正文。 */
  private async fetchChapterHot(spec: string | NativeChapterHotSpec, scope: NativeScope): Promise<NativeChapterHot> {
    const empty: NativeChapterHot = { hots: [], count: '', emojis: {} };
    try {
      if (typeof spec === 'string') return NativeSourceRunner.chapterHotValue(await this.value(spec, scope));
      if (spec.when && !NativeExpr.isTruthy(await this.value(spec.when, scope))) return empty;
      const work = (async (): Promise<NativeChapterHot> => {
        const hotScope = scope.child();
        const response = await this.fetchValue(spec.request, hotScope);
        if (response === null || this.cancelled()) return empty;
        hotScope.set('res', response);
        const raw = await this.value(spec.text, hotScope);
        const likes = spec.likes ? NativeExpr.toText(await this.value(spec.likes, hotScope)).trim() : '';
        const user = spec.user ? NativeExpr.toText(await this.value(spec.user, hotScope)).trim() : '';
        const found = NativeSourceRunner.chapterHotValue(raw, likes, user);
        if (spec.count) {
          const count = NativeSourceRunner.chapterCountText(await this.value(spec.count, hotScope));
          if (count) found.count = count;
        }
        return found;
      })();
      let timer = -1;
      const found = await Promise.race([
        work,
        new Promise<NativeChapterHot>((resolve): void => {
          timer = setTimeout((): void => resolve(empty), NativeSourceRunner.HOT_COMMENT_WAIT_MS);
        })
      ]);
      if (timer >= 0) clearTimeout(timer);
      return found;
    } catch (_) {
      return empty;
    }
  }

  private async collectComments(spec: NativeCommentsSpec, page: StagePage, text: string,
    result: NativeContentResult, book: NativeBookInput, chapter: NativeChapterInput): Promise<void> {
    if (spec.when && !NativeExpr.isTruthy((await this.value(spec.when, page.scope)))) return;
    const scope = page.scope.child();
    scope.set('stats', spec.stats ? await this.fetchValue(spec.stats, scope) : null);
    // 本章说热评与段落热评同时请求。
    const noChapterHot: NativeChapterHot = { hots: [], count: '', emojis: {} };
    const chapterHotTask: Promise<NativeChapterHot> = spec.chapterHot && !this.contextRebuild ?
      this.fetchChapterHot(spec.chapterHot, scope) : Promise.resolve(noChapterHot);
    const inline = !!(spec.page || spec.chapterPage);
    const contextKey = inline ? this.inlineKey(book, chapter) : '';
    const context: InlineContext = { sourceUrl: this.definition.url, savedAt: Date.now(), values: '', paragraphs: [], total: 0,
      chapterHash: inline ? this.host.digest('SHA256', text) : '', chapterUrl: '' };
    let total = 0;
    if ((spec.paragraphUrl || spec.page || spec.chapterPage) && spec.counts) {
      const counts = (await this.value(spec.counts, scope));
      const lines = text.split('\n');
      // 热评只是卡片上的附加文字，取不到时照常显示气泡。
      let hot: NativeValue = null;
      try {
        if (this.contextRebuild) {
          hot = null;
        } else if (typeof spec.hot === 'string' && spec.hot) {
          hot = await this.value(spec.hot, scope);
        } else if (spec.hot && typeof spec.hot === 'object') {
          hot = await this.fetchHotComments(spec.hot, counts, lines, scope);
        }
      } catch (_) {
        hot = null;
      }
      const limit = Math.max(1, Math.min(Number(spec.max) || DEFAULT_COMMENT_BUBBLES, MAX_COMMENT_BUBBLES));
      const keys = counts && typeof counts === 'object' ? Object.keys(counts) : [];
      keys.sort((a: string, b: string): number => Number(a) - Number(b));
      for (const key of keys) {
        const line = Number(key);
        const count = Math.floor(NativeExpr.toNumber(counts[key]));
        if (!Number.isInteger(line) || count <= 0) continue;
        total += count;
        if (line < 0 || line >= lines.length ||
          (inline ? context.paragraphs.length : result.paragraphComments.length) >= limit) continue;
        const plain = lines[line].replace(/<[^>]+>/g, '').trim();
        if (!plain) continue;
        const para = { index: line, count: count, text: plain.length > 90 ? plain.substring(0, 90) : plain };
        const candidate = spec.paragraphUrl ? NativeExpr.resolveUrl(
          NativeExpr.toText((await this.template(spec.paragraphUrl, scope.child().set('para', para)))).trim(), page.baseUrl) : '';
        const fallback = /^https?:\/\//i.test(candidate) ? candidate : '';
        const hash = spec.page ? this.host.digest('SHA256', plain) : '';
        context.paragraphs.push({ index: line, count: count, text: para.text, hash: hash, fallbackUrl: fallback });
        const url = spec.page ? `${NativeCommentPage.SCHEME}${contextKey}/${line}/${hash}` : fallback;
        if (url) {
          const comment: NativeParagraphComment = { line: line, count: count, url: url };
          const hotEntry = NativeSourceRunner.hotEntry(hot, key);
          if (hotEntry.text) {
            comment.preview = hotEntry.text;
            if (hotEntry.likes) comment.likes = hotEntry.likes;
            if (Object.keys(hotEntry.emojis).length > 0) comment.emojis = hotEntry.emojis;
          }
          result.paragraphComments.push(comment);
        }
      }
    }
    if (spec.chapterUrl) {
      const url = NativeExpr.resolveUrl(
        NativeExpr.toText((await this.template(spec.chapterUrl, scope.child().set('total', total)))).trim(), page.baseUrl);
      if (/^https?:\/\//i.test(url)) result.chapterCommentUrl = url;
    }
    if (inline) {
      context.total = total;
      context.chapterUrl = result.chapterCommentUrl;
      context.values = JSON.stringify(scope.snapshot());
      if (NativeCommentPage.bytes(JSON.stringify(context)) > 2 * 1024 * 1024) throw new Error('内联评论上下文超过 2 MiB');
      if (spec.chapterPage) result.chapterCommentUrl = `${NativeCommentPage.SCHEME}${contextKey}/-1/${context.chapterHash}`;
      NativeSourceRunner.inlineContexts.forEach((value: InlineContext, id: string): void => {
        if (Date.now() - value.savedAt >= 5 * 60 * 1000) NativeSourceRunner.inlineContexts.delete(id);
      });
      NativeSourceRunner.inlineContexts.delete(contextKey);
      if (NativeSourceRunner.inlineContexts.size >= 4) {
        const oldest = NativeSourceRunner.inlineContexts.keys().next();
        if (!oldest.done) NativeSourceRunner.inlineContexts.delete(oldest.value);
      }
      NativeSourceRunner.inlineContexts.set(contextKey, context);
      if (this.contextRebuild) this.rebuiltContext = context;
    }
    const chapterHot = await chapterHotTask;
    if (result.chapterCommentUrl && chapterHot.hots.length > 0) {
      result.chapterCommentPreview = chapterHot.hots[0].text;
      if (chapterHot.hots[0].likes) result.chapterCommentLikes = chapterHot.hots[0].likes;
      result.chapterCommentHots = chapterHot.hots;
      if (Object.keys(chapterHot.emojis).length > 0) result.chapterCommentEmojis = chapterHot.emojis;
    }
    if (result.chapterCommentUrl && chapterHot.count) result.chapterCommentCount = chapterHot.count;
  }

  private inlineKey(book: NativeBookInput, chapter: NativeChapterInput): string {
    // 点击时新建的运行器读的是保存后的变量，这里按同样的解析结果算：默认值补齐、数字存成文本、
    // 键的先后顺序都不该让刚生成的入口失效。
    const saved = this.savedVars();
    const vars = Object.assign(saved, NativeSourceRunner.resolveVars(this.definition, saved));
    // 宿主把阅读进度也保存在 book.vars；正文显示、翻页和朗读会更新它们，不能使评论入口失效。
    // 仅排除明确的进度字段，书源 keep 的业务变量仍参与校验，并保持传给规则的 book 不变。
    const bookVars: Record<string, NativeValue> = Object.assign({}, book.vars);
    for (const name of ['readStarted', 'lastReadTime', 'readProgressChapterIndex', 'readProgressPageCount',
      'readProgressCharOffsetV2', 'readProgressCharOffsetChapterV2', 'readProgressScrollAnchorV1', 'lastReadPageText', 'lastReadPageImage',
      'ttsReadChapterIndex', 'ttsReadOffsetStart', 'ttsReadOffsetEnd']) delete bookVars[name];
    const bookIdentity = { bookUrl: book.bookUrl, tocUrl: book.tocUrl, name: book.name, author: book.author,
      kind: book.kind, type: book.type, vars: NativeSourceRunner.sortedKeys(bookVars) };
    return this.host.digest('SHA256',
      JSON.stringify([this.definition, NativeSourceRunner.sortedKeys(vars), this.credential, bookIdentity, chapter]));
  }

  /** 对象键按固定顺序重建，数组顺序和值类型不变。 */
  private static sortedKeys(value: NativeValue): NativeValue {
    if (Array.isArray(value)) return value.map((item: NativeValue): NativeValue => NativeSourceRunner.sortedKeys(item));
    if (!value || typeof value !== 'object') return value;
    const result: Record<string, NativeValue> = {};
    for (const key of Object.keys(value).sort()) result[key] = NativeSourceRunner.sortedKeys(value[key]);
    return result;
  }

  /** Cache contains only bounded chapter context. HTML and page.fetch are always evaluated on a click. */
  async commentPage(book: NativeBookInput, chapter: NativeChapterInput, action: string): Promise<NativeCommentPage> {
    const match = /^legado-native-page:([a-f0-9]{64})\/(-1|\d{1,7})\/([a-f0-9]{64})$/.exec(action || '');
    if (!match || match[1] !== this.inlineKey(book, chapter)) throw new Error('评论入口已失效，请刷新本章');
    const key = match[1];
    const line = Number(match[2]);
    let context = NativeSourceRunner.inlineContexts.get(key);
    if (!context || Date.now() - context.savedAt >= 5 * 60 * 1000) {
      NativeSourceRunner.inlineContexts.delete(key);
      this.contextRebuild = true;
      this.rebuiltContext = null;
      this.rebuildFailure = '';
      if (this.host.commentContextRebuild) this.host.commentContextRebuild(true);
      try {
        await this.content(book, chapter);
      } finally {
        this.contextRebuild = false;
        if (this.host.commentContextRebuild) this.host.commentContextRebuild(false);
      }
      context = this.rebuiltContext || NativeSourceRunner.inlineContexts.get(key);
    }
    if (this.cancelled()) throw new Error('已取消');
    const comments = this.definition.content?.comments;
    const spec = line < 0 ? comments?.chapterPage : comments?.page;
    // 重建时评论数据没取到：把真实原因交出去，重试就能好的情况不必让读者去刷新本章。
    if (!context && this.rebuildFailure) throw new Error(`评论加载失败：${this.rebuildFailure}`);
    if (!context || !spec) throw new Error('评论上下文不可用，请刷新本章');
    const para = context.paragraphs.find((item: InlineParagraph): boolean => item.index === line);
    if ((line >= 0 && (!para || para.hash !== match[3])) || (line < 0 && context.chapterHash !== match[3])) {
      throw new Error('正文段落已变化，请刷新本章后打开评论');
    }
    const result = new NativeCommentPage();
    result.fallbackUrl = line < 0 ? context.chapterUrl : (para?.fallbackUrl || '');
    const scope = new NativeScope();
    const values = JSON.parse(context.values) as Record<string, NativeValue>;
    for (const name of Object.keys(values)) scope.set(name, values[name]);
    scope.set('total', context.total);
    if (para) scope.set('para', { index: para.index, count: para.count, text: para.text });
    try {
      for (const name of Object.keys(spec.fetch || {})) {
        if (this.cancelled()) throw new Error('已取消');
        const requestSpec = spec.fetch![name];
        if (requestSpec.when && !NativeExpr.isTruthy(await this.value(requestSpec.when, scope))) {
          scope.set(name, null);
          continue;
        }
        const request = await this.buildRequest(requestSpec, scope, '');
        const response = await this.host.fetch(request);
        if (!response.ok) throw new Error(response.error || `评论请求失败：HTTP ${response.status}`);
        let data: NativeValue = response.body;
        try { data = JSON.parse(response.body); } catch (_) { }
        scope.set(name, data);
      }
      const html = await this.template(spec.html, scope);
      if (typeof html !== 'string') throw new Error('内联页面 HTML 求值结果必须是字符串');
      if (!html.trim()) throw new Error('书源没有返回评论页面');
      if (NativeCommentPage.bytes(html) > NativeCommentPage.MAX_HTML) throw new Error('内联页面 HTML 超过 256 KiB');
      result.html = html;
      result.dataJson = JSON.stringify(await this.renderDeep(spec.data || {}, scope));
      if (NativeCommentPage.bytes(result.dataJson) > NativeCommentPage.MAX_DATA) throw new Error('内联页面 data 超过 64 KiB');
      result.title = NativeExpr.toText(await this.template(spec.title || '评论', scope)).substring(0, 192) || '评论';
      if (this.cancelled()) throw new Error('已取消');
      if (this.host.trace) this.host.trace({ field: 'content.comments.page', rule: spec.html, type: 'inline-page',
        count: 1, preview: `HTML ${NativeCommentPage.bytes(result.html)} bytes / data ${NativeCommentPage.bytes(result.dataJson)} bytes`, error: '' });
      return result;
    } catch (error) {
      if (this.cancelled()) throw new Error('已取消');
      result.html = '';
      result.dataJson = '{}';
      result.error = error instanceof Error ? error.message : String(error);
      if (!result.fallbackUrl) throw new Error(result.error);
      return result;
    }
  }

  /** 发一个附加请求：响应是 JSON 时返回解析后的对象，否则返回文本；失败返回 null。 */
  private async fetchValue(spec: NativeRequestSpec, scope: NativeScope): Promise<NativeValue> {
    const request = (await this.buildRequest(spec, scope, ''));
    if (!request.url) return null;
    try {
      const response = await this.host.fetch(request);
      if (!response.ok || !response.body) return null;
      try {
        return JSON.parse(response.body);
      } catch (e) {
        return response.body;
      }
    } catch (e) {
      return null;
    }
  }

  private requireStage<T>(stage: T | undefined, label: string): T {
    if (!stage) throw new NativeSourceError(`该书源没有配置${label}`);
    return stage;
  }

  /**
   * 一次请求实际带的请求头：顶层 headers 按当前作用域求值，再叠上这次请求自己的请求头，同名（不分大小写）以后者为准。
   * 值为空的不发送。lenient 时求值出错的顶层请求头直接略过（取 cache 时后面的缓存名还没有值）。
   */
  private async requestHeaders(own: Record<string, string>, scope: NativeScope, lenient: boolean = false): Promise<Record<string, string>> {
    const merged: Record<string, string> = {};
    const top: Record<string, string> = this.definition.headers || {};
    for (const name of Object.keys(top)) {
      let value: string;
      try {
        value = NativeExpr.toText(await this.template(top[name], scope));
      } catch (e) {
        if (lenient) continue;
        throw this.fieldError(`headers.${name}`, top[name], e);
      }
      if (value) merged[name] = value;
    }
    for (const name of Object.keys(own)) {
      const lower = name.toLowerCase();
      for (const key of Object.keys(merged)) {
        if (key.toLowerCase() === lower) delete merged[key];
      }
      merged[name] = own[name];
    }
    return merged;
  }

  private async renderHeaders(headers: Record<string, string> | undefined, scope: NativeScope): Promise<Record<string, string>> {
    const rendered: Record<string, string> = {};
    for (const name of Object.keys(headers || {})) {
      const value = NativeExpr.toText((await this.template((headers as Record<string, string>)[name], scope)));
      if (value) rendered[name] = value;
    }
    return rendered;
  }

  /** 声明式缓存：有效期内直接复用，否则发请求取值并保存。结果按名称绑定到求值环境。 */
  private async applyCaches(scope: NativeScope): Promise<void> {
    const caches = this.definition.cache;
    if (!caches) return;
    for (const name of Object.keys(caches)) {
      const spec = caches[name];
      let value: NativeValue = null;
      if (!spec.when || NativeExpr.isTruthy((await this.value(spec.when, scope)))) {
        // 变量变了（换服务器、换账号）缓存就不该再用，所以把变量值算进键里。
        const key = `${name}\n${JSON.stringify(this.varValues)}`;
        const cached = this.host.cacheGet ? this.host.cacheGet(key) : undefined;
        if (cached !== undefined && cached !== null) {
          value = cached;
        } else {
          // 后面的缓存还没取到，引用它们的顶层请求头这次先不带。
          const request = await this.buildRequest(spec, scope, '', false, '', true);
          if (request.url) {
            // 缓存取不到时照常往下走（值为 null），但调试记录里要看得到原因。
            let failure = '';
            try {
              const response = await this.host.fetch(request);
              if (response.ok && response.body) {
                value = (await this.value(spec.value, this.responseScope(scope, response.body, response.url || request.url),
                  false, `cache.${name}.value`));
              } else {
                failure = response.error || (response.ok ? '响应为空' : `HTTP ${response.status}`);
              }
            } catch (e) {
              value = null;
              // 取值规则出错时 fieldError 已经记过一条。
              if (!(e instanceof NativeSourceError)) failure = e instanceof Error ? e.message : String(e);
            }
            if (failure && this.host.trace) {
              this.host.trace({ field: `cache.${name}.url`, rule: NativeExpr.toText(spec.url), type: this.ruleType(spec.url),
                count: 0, preview: '', error: failure });
            }
            if (value !== null && value !== undefined && value !== '' && this.host.cachePut) {
              const ttl = Math.max(1, Math.min(Number(spec.ttl) || 600, 7 * 24 * 3600));
              this.host.cachePut(key, value, ttl);
            }
          }
        }
      }
      scope.set(name, value === undefined ? null : value);
    }
  }

  async effectiveUserAgent(): Promise<string> {
    const headers = await this.requestHeaders({}, await this.baseScope());
    for (const name of Object.keys(headers)) {
      if (name.toLowerCase() === 'user-agent') return headers[name];
    }
    return this.host.userAgent ? this.host.userAgent() : '';
  }

  /**
   * 阶段写了自己的 rate 时返回它（按阶段单独排队），否则为 null，请求沿用顶层 rate。
   * 发现分类（dynamicMenus）属于发现阶段；登录、按钮、cache 等不属于任何阶段，总是用顶层。
   */
  private stageRate(stageName: string): BookSourceStageRate | null {
    const stage = stageName === 'menus' ? 'explore' : stageName;
    if (RATE_STAGES.indexOf(stage) < 0) return null;
    const spec = (this.definition as NativeValue as Record<string, NativeValue>)[stage];
    if (!spec || typeof spec !== 'object' || Array.isArray(spec)) return null;
    const rate = (spec as Record<string, NativeValue>)['rate'];
    if (rate === undefined || rate === null) return null;
    return { stage: stage, rate: String(rate).trim() };
  }

  /** stage 是 search / explore / detail / toc / content 时记进作用域，这个阶段里建的请求按它的 rate 排队。 */
  private async baseScope(stage: string = ''): Promise<NativeScope> {
    const scope = new NativeScope()
      .set('vars', this.varValues)
      .set('source', { url: this.definition.url, name: this.definition.name })
      .set('key', '')
      .set('page', 1)
      .set('book', null)
      .set('chapter', null)
      .set('item', null)
      .set('index', 0)
      .set('body', '')
      .set('data', null)
      .set('baseUrl', this.definition.url)
      .set('login', this.credential)
      .set('form', {});
    await this.applyCaches(scope);
    (await this.applyLets(this.definition.let, scope));
    const child = scope.child();
    if (stage) child.set(STAGE_SCOPE_KEY, stage);
    return child;
  }

  private async applyLets(lets: Record<string, NativeValue> | undefined, scope: NativeScope): Promise<void> {
    if (!lets) return;
    for (const name of Object.keys(lets)) scope.set(name, (await this.value(lets[name], scope, false, `let.${name}`)));
  }

  /** 请求一个阶段的页面并准备好求值环境；地址渲染为空时不发请求。reuse 见 StageReuse。 */
  private async loadStage(stage: NativeStageSpec, scope: NativeScope, defaultUrl: string, label: string,
    reuse: StageReuse = '', emit: ((value: NativeValue) => Promise<void>) | null = null): Promise<StagePage> {
    if (stage.script) {
      return (await this.finishStage(stage, await this.loadScriptStage(stage, scope, label, emit), label));
    }
    const request = (await this.buildRequest(stage, scope, defaultUrl, true, `${STAGE_NAMES[label] || label}.url`));
    this.traceRule(`${STAGE_NAMES[label] || label}.url`, stage.url === undefined ? '(默认地址)' : stage.url,
      request.url, false);
    let body = '';
    let baseUrl = request.url || NativeExpr.toText(scope.get('baseUrl'));
    if (request.url) {
      const key = reuse ? this.keptPageKey(request) : '';
      const kept = reuse === 'take' ? NativeSourceRunner.takeKeptPage(key) : null;
      if (kept) {
        body = kept.body;
        baseUrl = kept.baseUrl;
        if (this.host.trace) {
          this.host.trace({
            field: `${label}请求`, rule: request.url, type: 'reuse', count: 1,
            preview: '与详情是同一个请求，复用详情页响应，未重新请求', error: ''
          });
        }
      } else {
        const response = await this.host.fetch(request);
        if (!response.ok || !response.body) throw new NativeSourceError(this.describeFailure(label, response));
        body = response.body;
        baseUrl = response.url || request.url;
        if (reuse === 'keep') NativeSourceRunner.keepPage(key, body, baseUrl);
      }
    }
    return (await this.finishStage(stage, { scope: this.responseScope(scope, body, baseUrl), baseUrl: baseUrl }, label));
  }

  /** 页面到手之后：阶段的 let 与 fail。 */
  private async finishStage(stage: NativeStageSpec, page: StagePage, label: string): Promise<StagePage> {
    (await this.applyLets(stage.let, page.scope));
    if (stage.fail) {
      const failure = NativeExpr.toText((await this.value(stage.fail, page.scope, false, 'fail'))).trim();
      if (failure && failure !== 'false') throw new NativeSourceError(`${label}接口返回失败：${failure}`);
    }
    return page;
  }

  /**
   * 脚本阶段：在后台运行 js 里的函数，它的返回值就是这个阶段的“页面”。字符串当作原文，数组或对象当作
   * 已解析的 JSON，page(body, url) 带上页面地址。之后的 list、fields 等规则照常在上面求值。
   */
  /**
   * 在后台运行 js 里的函数 fn(ctx)。interactive 表示用户主动发起的操作，可以弹出网页；搜索、发现不行。
   * 出错时抛出原始原因，由调用方加上是哪个阶段、哪个按钮。
   */
  private async runScriptFunction(fn: string, ctx: Record<string, NativeValue>, stageName: string, scope: NativeScope,
    interactive: boolean, keep: Record<string, string> | null,
    emit: ((value: NativeValue) => Promise<void>) | null = null, background: boolean = false): Promise<ScriptRun> {
    const limits = NativeScriptLimits.of(this.definition.scriptLimits ? this.definition.scriptLimits.requests : undefined);
    const scriptHost = new NativeScriptHost({
      host: this.host,
      sourceUrl: this.definition.url,
      stage: stageName,
      fn: fn,
      limits: limits,
      cancelled: this.cancelled,
      builtin: (name: string, args: NativeValue[]): NativeValue => this.expr.callBuiltin(name, args, scope),
      getVar: (key: string): NativeValue => this.getVar(key),
      setVar: async (key: string, value: NativeValue): Promise<void> => (await this.setVar(key, value)),
      temp: this.temp,
      credential: (): NativeValue => ({ token: this.credential.token, user: this.credential.user }),
      saveCredential: async (token: string, user: string): Promise<void> => (await this.saveCredential(token, user)),
      keep: keep,
      emit: emit ?? undefined,
      interactive: interactive,
      background: background,
      requestHeaders: (own: Record<string, string>): Promise<Record<string, string>> => this.requestHeaders(own, scope),
      charset: String(this.definition.charset || '').trim(),
      stageRate: this.stageRate(stageName) ?? undefined
    });
    const startedAt = Date.now();
    try {
      const value: NativeValue = await this.scriptEngine().run(fn, ctx, scriptHost.handler(), {
        cpuMs: limits.cpuMs, wallMs: limits.wallMs, cancelled: this.cancelled,
        pausedMs: (): number => scriptHost.pausedMs,
        timing: (cpuMs: number, wallMs: number): void => this.traceScript(stageName, fn, 'timing',
          `计算 ${cpuMs} ms · 总耗时 ${wallMs} ms · 网页交互等待 ${scriptHost.pausedMs} ms`, '')
      });
      return { value: value, requests: scriptHost.requestCount, ms: Date.now() - startedAt };
    } catch (e) {
      const message = e instanceof Error ? e.message : String(e);
      this.traceScript(stageName, fn, 'return', '', message);
      throw new Error(message);
    }
  }

  private async loadScriptStage(stage: NativeStageSpec, scope: NativeScope, label: string,
    emit: ((value: NativeValue) => Promise<void>) | null = null): Promise<StagePage> {
    const fn = String(stage.script || '').trim();
    const stageName = STAGE_NAMES[label] || label;
    const interactive = stageName === 'detail' || stageName === 'toc' || stageName === 'content';
    // 设置页按钮、登录脚本总是用户点出来的，不受这里限制；阶段脚本还要看这次是不是后台调用。
    const background = interactive && !!this.host.canInteract && !this.host.canInteract();
    let run: ScriptRun;
    try {
      run = await this.runScriptFunction(fn, this.scriptContext(scope, stageName), stageName, scope, interactive,
        stageName === 'detail' ? this.scriptKeep : null, emit, background);
    } catch (e) {
      throw new NativeSourceError(`${label}脚本 ${fn}：${(e as Error).message}`);
    }
    const page = this.scriptPage(run.value, scope);
    const data = page.scope.get('data');
    this.traceScript(stageName, fn, 'return', `${Array.isArray(data) ? `${data.length} 项` :
      (data !== null ? '对象' : `${NativeExpr.toText(page.scope.get('body')).length} 字`)}，请求 ${run.requests} 次，` +
      `${run.ms} ms`, '');
    return page;
  }

  /** 脚本返回值（或 ui.emitSearch 交出的一批）当作页面：字符串是原文，数组或对象是已解析的 JSON，page() 带地址。 */
  private scriptPage(value: NativeValue, scope: NativeScope): StagePage {
    let baseUrl = NativeExpr.toText(scope.get('baseUrl')) || this.definition.url;
    let pageScope: NativeScope;
    if (NativeJsPrelude.isPage(value) || typeof value === 'string') {
      const body = typeof value === 'string' ? value : NativeExpr.toText(value['body']);
      const pageUrl = typeof value === 'string' ? '' : NativeExpr.toText(value['url']).trim();
      if (pageUrl) baseUrl = NativeExpr.resolveUrl(pageUrl, this.definition.url);
      pageScope = this.responseScope(scope, body, baseUrl);
    } else {
      pageScope = scope.child().set('body', value === null || value === undefined ? '' : JSON.stringify(value))
        .set('data', value === undefined ? null : value).set('item', value === undefined ? null : value)
        .set('baseUrl', baseUrl);
    }
    const data = pageScope.get('data');
    pageScope.set('__items', Array.isArray(data) ? data : (data === null || data === undefined ? [] : [data]));
    return { scope: pageScope, baseUrl: baseUrl };
  }

  /** 传给脚本函数的 ctx：与规则里可用的名字一致。 */
  private scriptContext(scope: NativeScope, stageName: string): Record<string, NativeValue> {
    const ctx: Record<string, NativeValue> = { stage: stageName };
    for (const name of ['key', 'page', 'book', 'chapter', 'source', 'login', 'baseUrl']) ctx[name] = scope.get(name);
    for (const name of Object.keys(this.definition.cache || {}).concat(Object.keys(this.definition.let || {}))) {
      ctx[name] = scope.get(name);
    }
    ctx['vars'] = this.savedVars();
    ctx['url'] = scope.has('__url') ? NativeExpr.toText(scope.get('__url')) : '';
    ctx['title'] = scope.has('__title') ? NativeExpr.toText(scope.get('__title')) : '';
    ctx['menu'] = scope.has('__menuItem') ? scope.get('__menuItem') : null;
    return ctx;
  }

  private scriptEngine(): NativeScriptEngine {
    if (this.engine) return this.engine;
    const code = this.definition.js || '';
    if (!code.trim()) throw new NativeSourceError('阶段写了 script，但书源没有 js');
    if (!this.host.scriptEngine) throw new NativeSourceError('当前环境不支持脚本阶段');
    this.engine = this.host.scriptEngine(code);
    return this.engine;
  }

  private getVar(key: string): NativeValue {
    if (Object.prototype.hasOwnProperty.call(this.varValues, key)) return this.varValues[key];
    const value = this.storedVars[key];
    return value === undefined ? null : value;
  }

  private async setVar(key: string, value: NativeValue): Promise<void> {
    if (!key) throw new Error('变量名不能为空');
    this.storedVars[key] = value;
    if (Object.prototype.hasOwnProperty.call(this.varValues, key)) {
      this.varValues[key] = value === null || value === undefined ? '' : NativeExpr.toText(value);
    }
    if (!this.host.saveVars) throw new Error('当前环境不支持保存书源变量');
    await this.host.saveVars(this.savedVars());
  }

  /** 交给宿主保存的变量：脚本写入的键保持原值，声明变量取当前文本值。 */
  private savedVars(): Record<string, NativeValue> {
    return Object.assign({}, this.storedVars, this.varValues);
  }

  private async saveCredential(token: string, user: string): Promise<void> {
    if (!this.host.saveCredential) throw new Error('当前环境不支持保存登录凭据');
    await this.host.saveCredential(token, user);
    this.credential = { token: token, user: user };
  }

  /** 脚本阶段没写 list、fields 时：返回的数组每项一条，字段按同名键取值。 */
  private scripted<T extends NativeStageSpec>(stage: T, fieldNames: string[]): T {
    if (!stage.script) return stage;
    const copy = Object.assign({}, stage) as T;
    if (!copy.list) copy.list = '= __items';
    if (!copy.fields) {
      const fields: Record<string, NativeValue> = {};
      for (const name of fieldNames) fields[name] = `$.${name}`;
      copy.fields = fields;
    }
    return copy;
  }

  /** 脚本正文没写 text、images、audio、video 时：返回字符串即正文，返回对象时按同名键取。 */
  private scriptedContent(stage: NativeContentSpec): NativeContentSpec {
    if (!stage.script || stage.text || stage.images || stage.audio || stage.video) return stage;
    return Object.assign({}, stage, {
      text: '= data != null ? $.text : body',
      images: '= data != null ? $.images : []',
      audio: '= data != null ? $.audio : body',
      video: '= data != null ? $.video : body',
      videoPage: stage.videoPage || '= data != null ? $.videoPage : ""'
    });
  }

  private traceScript(stageName: string, fn: string, rule: string, preview: string, error: string): void {
    if (!this.host.trace) return;
    this.host.trace({ field: `${stageName}.script ${fn}`, rule: rule, type: 'script', count: 1, preview: preview, error: error });
  }

  /** 请求的完整特征：书源加上地址、方法、请求头、请求体与取页方式，全部相同才算同一个请求。 */
  private keptPageKey(request: NativeRequest): string {
    return JSON.stringify([this.definition.url, this.definition.name, request.url, request.method, request.headers,
      request.body, request.webView, request.webWaitFor, request.charset]);
  }

  private static keepPage(key: string, body: string, baseUrl: string): void {
    const pages = NativeSourceRunner.keptPages;
    pages.delete(key);
    while (pages.size >= MAX_KEPT_PAGES) pages.delete(pages.keys().next().value as string);
    pages.set(key, { body: body, baseUrl: baseUrl, keptAt: Date.now() });
  }

  private static takeKeptPage(key: string): KeptPage | null {
    const kept = NativeSourceRunner.keptPages.get(key);
    if (!kept) return null;
    NativeSourceRunner.keptPages.delete(key);
    return Date.now() - kept.keptAt <= KEPT_PAGE_TTL_MS ? kept : null;
  }

  private responseScope(scope: NativeScope, body: string, baseUrl: string): NativeScope {
    let data: NativeValue = null;
    const trimmed = body.trim();
    if (trimmed && (trimmed[0] === '{' || trimmed[0] === '[')) {
      try {
        data = JSON.parse(trimmed);
      } catch (e) {
        data = null;
      }
    }
    return scope.child().set('body', body).set('data', data).set('item', data === null ? body : data)
      .set('baseUrl', baseUrl);
  }

  private describeFailure(label: string, response: NativeResponse): string {
    if (!response.ok) {
      // 状态码正常却被判为失败（例如拿到的是验证页）时，以给出的原因为准。
      const succeededStatus = response.status >= 200 && response.status < 300;
      return response.status > 0 && !(succeededStatus && response.error) ?
        `${label}请求失败（HTTP ${response.status}）` : `${label}请求失败：${response.error || '网络异常'}`;
    }
    return `${label}接口返回空响应`;
  }

  private async buildRequest(spec: NativeRequestSpec, scope: NativeScope, defaultUrl: string,
    primary: boolean = false, urlField: string = '', lenientSourceHeaders: boolean = false): Promise<NativeRequest> {
    let rawUrl: string;
    try {
      rawUrl = spec.url === undefined ? defaultUrl : NativeExpr.toText((await this.template(spec.url, scope)));
    } catch (error) {
      throw this.fieldError(urlField, spec.url, error);
    }
    const url = NativeExpr.resolveUrl(rawUrl.trim(), this.definition.url);
    const headers: Record<string, string> = {};
    for (const name of Object.keys(spec.headers || {})) {
      const value = NativeExpr.toText((await this.template((spec.headers as Record<string, string>)[name], scope)));
      if (value) headers[name] = value;
    }
    let body = '';
    if (spec.body !== undefined && spec.body !== null) {
      body = typeof spec.body === 'string' ? NativeExpr.toText((await this.template(spec.body, scope))) :
        JSON.stringify((await this.renderDeep(spec.body, scope)));
    }
    // 请求方法也按模板求值，可以随分类、变量切换 GET/POST。
    const rendered = spec.method ? NativeExpr.toText((await this.template(spec.method, scope))).trim() : '';
    const method = (rendered || (body ? 'POST' : 'GET')).toUpperCase();
    if (!/^[A-Z]+$/.test(method)) throw new NativeSourceError(`请求方法无效：${rendered}`);
    const web = spec.webView && typeof spec.webView === 'object' ? spec.webView : null;
    const stageRate = this.stageRate(scope.has(STAGE_SCOPE_KEY) ? NativeExpr.toText(scope.get(STAGE_SCOPE_KEY)) : '');
    const request: NativeRequest = {
      url: url, method: method, headers: await this.requestHeaders(headers, scope, lenientSourceHeaders), body: body,
      webView: spec.webView === true || !!web,
      webWaitFor: web && web.waitFor ? String(web.waitFor).trim() : '',
      webTimeout: Math.max(3, Math.min(Number(web && web.timeout) || 15, 60)),
      charset: String(spec.charset || this.definition.charset || '').trim(),
      retry: HttpRetryPolicy.parse(spec.retry),
      primary: primary
    };
    if (stageRate) request.stageRate = stageRate;
    return request;
  }

  private async renderDeep(value: NativeValue, scope: NativeScope): Promise<NativeValue> {
    if (typeof value === 'string') return (await this.template(value, scope));
    if (Array.isArray(value)) return (await Promise.all(value.map(async (item: NativeValue): Promise<NativeValue> => (await this.renderDeep(item, scope)))));
    if (value && typeof value === 'object') {
      const out: Record<string, NativeValue> = {};
      for (const key of Object.keys(value)) out[key] = (await this.renderDeep(value[key], scope));
      return out;
    }
    return value;
  }

  private async runExtraFetches(fetches: Record<string, NativeFetchSpec> | undefined,
    loaded: StagePage): Promise<void> {
    if (!fetches) return;
    for (const name of Object.keys(fetches)) {
      const spec: NativeFetchSpec = fetches[name];
      let result: NativeValue = null;
      // 附加请求只是补充数据，失败时变量为 null，由规则自行决定如何降级。
      if (!spec.when || NativeExpr.isTruthy((await this.value(spec.when, loaded.scope)))) {
        result = await this.fetchValue(spec, loaded.scope);
      }
      loaded.scope.set(name, result);
    }
  }

  /** 音频/视频地址为空时的原因：书源写的 mediaError 优先，否则取附加请求、主请求里第一个报错的 code/message。 */
  private async mediaFailure(stage: NativeContentSpec, loaded: StagePage, kind: string): Promise<string> {
    const label = kind === 'audio' ? '音频' : '视频';
    if (stage.mediaError) {
      const custom = NativeExpr.toText((await this.value(stage.mediaError, loaded.scope, false, 'content.mediaError'))).trim();
      if (custom) return custom;
    }
    const responses: NativeValue[] = Object.keys(stage.fetch || {})
      .map((name: string): NativeValue => loaded.scope.get(name));
    responses.push(loaded.scope.get('data'));
    for (const response of responses) {
      const reason = NativeSourceRunner.apiFailure(response);
      if (reason) return `${label}接口返回失败：${reason}`;
    }
    return `正文规则没有返回${label}地址`;
  }

  private static apiFailure(value: NativeValue): string {
    if (!value || typeof value !== 'object' || Array.isArray(value)) return '';
    const record = value as Record<string, NativeValue>;
    let code: NativeValue = null;
    for (const key of ['code', 'status_code', 'err_no']) {
      if (record[key] !== undefined && record[key] !== null) {
        code = record[key];
        break;
      }
    }
    if (code === null || code === 0 || code === '0' || code === 200) return '';
    let message = '';
    for (const key of ['message', 'msg', 'error', 'err_tips']) {
      message = NativeExpr.toText(record[key] === undefined ? null : record[key]).trim();
      if (message) break;
    }
    const codeText = NativeExpr.toText(code);
    return message ? `${message}（code=${codeText}）` : `code=${codeText}`;
  }

  /** Group pure HTML fields while each field retains its own evaluation context. */
  private async readSelectorFields(fields: Record<string, NativeValue>, names: string[], scope: NativeScope,
    items: NativeValue[] | null, prefix: string): Promise<Record<string, NativeValue>[]> {
    if (!this.host.parsePure) return [];
    const rules: Record<string, NativeValue> = {};
    for (const name of names) {
      const rule = fields[name];
      if (typeof rule !== 'string' || !rule.trim()) continue;
      const text = rule.trim();
      if (name === 'type' && /^(text|audio|comic|image|video)$/i.test(text) && prefix !== 'toc') continue;
      if (text.startsWith('=') || !NativePureRule.isPure(text)) return [];
      rules[name] = text;
    }
    if (Object.keys(rules).length === 0) return [];
    const contents = items || [scope.get('item')];
    if (contents.some(item => typeof item !== 'string')) return [];
    const result = await this.host.parsePure(JSON.stringify({kind:'selectBatch', rule:'',
      contents, rules, baseUrl:NativeExpr.toText(scope.get('baseUrl'))}));
    return result === null ? [] : JSON.parse(result) as Record<string, NativeValue>[];
  }

  private async selectorField(selected: Record<string, NativeValue>, fields: Record<string, NativeValue>,
    name: string, scope: NativeScope, prefix: string): Promise<NativeValue> {
    if (!Object.prototype.hasOwnProperty.call(selected, name)) {
      return this.value(fields[name], scope, false, prefix + '.fields.' + name);
    }
    const result = selected[name] as Record<string, NativeValue>;
    if (result.failed) throw this.fieldError(prefix + '.fields.' + name, fields[name], new Error(String(result.error)));
    this.traceRule(prefix + '.fields.' + name, fields[name], result.value, false, scope);
    return result.value;
  }

  private async readBooks(stage: NativeStageSpec, loaded: StagePage, prefix: string): Promise<NativeBookRecord[]> {
    const books: NativeBookRecord[] = [];
    const sample = this.host.healthCheck === true && (prefix === 'search' || prefix === 'explore');
    const sampleLimit = prefix === 'search' ? 1 : 4;
    const batchSize = sample ? sampleLimit : 16;
    const fields: Record<string, NativeValue> = sample ? {} : stage.fields || {};
    if (sample) for (const name of ['name', 'author', 'bookUrl', 'tocUrl', 'type', 'site']) {
      const rule = stage.fields?.[name];
      if (rule !== undefined) fields[name] = rule;
    }
    const items = (await this.listItems(stage.list || '', loaded.scope, loaded.baseUrl, `${prefix}.list`));
    let scriptValues: Record<string, NativeValue>[] = [];
    let selectorValues: Record<string, NativeValue>[] = [];
    for (let i = 0; i < (sample ? Math.min(30, items.length) : items.length); i++) {
      if (this.cancelled()) throw new Error('Source validation cancelled');
      if (i % batchSize === 0) {
        scriptValues = await this.readScriptFields(fields, loaded.scope, items.slice(i, sample ? Math.min(i + batchSize, 30) : i + batchSize), i, prefix);
        selectorValues = await this.readSelectorFields(fields, BOOK_FIELD_NAMES, loaded.scope,
          items.slice(i, sample ? Math.min(i + batchSize, 30) : i + batchSize), prefix);
      }
      const itemScope = loaded.scope.child().set('item', items[i]).set('index', i);
      const book = (await this.readBook(fields, itemScope, loaded.baseUrl, prefix,
        scriptValues[i % batchSize] || {}, selectorValues[i % batchSize] || {}));
      if (book.name && book.bookUrl) books.push(book);
      if (sample && books.length >= sampleLimit) break;
    }
    return books;
  }

  /** Batch isolated field expressions so a page does not serialize the full response once per field. */
  private async readScriptFields(fields: Record<string, NativeValue>, scope: NativeScope,
    items: NativeValue[] | null, offset: number, prefix: string): Promise<Record<string, NativeValue>[]> {
    if (!this.host.evaluateExpression) return [];
    const pairs: string[] = [];
    for (const name of BOOK_FIELD_NAMES) {
      const rule = fields[name];
      if (typeof rule !== 'string' || !rule.trim().startsWith('=')) continue;
      const expression = rule.trim().substring(1);
      if (this.expr.requiresScript(expression)) pairs.push(`${JSON.stringify(name)}:(${expression})`);
    }
    if (!pairs.length) return [];
    const record = `{${pairs.join(',')}}`;
    try {
      if (!items) return [(await this.expression(record, scope)) as Record<string, NativeValue>];
      let rows = '__nativeRows';
      while (scope.has(rows) || record.indexOf(rows) >= 0) rows += '_';
      let row = '__nativeRow';
      while (scope.has(row) || record.indexOf(row) >= 0 || row === rows) row += '_';
      const batch = items.map((item: NativeValue, index: number): NativeValue => ({ item, index: offset + index }));
      // Nested scopes preserve the ordinary item/index semantics, including JSONPath and native callbacks.
      // Parentheses keep the record an object expression in both NativeExpr and JavaScript hosts.
      const expression = `map(${rows}, ${row} => map([${row}.item], item => map([${row}.index], index => (${record}))[0])[0])`;
      return (await this.expression(expression, scope.child().set(rows, batch))) as Record<string, NativeValue>[];
    } catch (error) {
      throw this.fieldError(`${prefix}.fields`, record, error);
    }
  }

  private async readBook(fields: Record<string, NativeValue>, scope: NativeScope, baseUrl: string,
    prefix: string, scriptValues?: Record<string, NativeValue>, selectorValues?: Record<string, NativeValue>): Promise<NativeBookRecord> {
    const scripted = scriptValues || (await this.readScriptFields(fields, scope, null, 0, prefix))[0] || {};
    const selected = selectorValues || (await this.readSelectorFields(fields, BOOK_FIELD_NAMES, scope, null, prefix))[0] || {};
    const read = async (name: string): Promise<NativeValue> => {
      if (!Object.prototype.hasOwnProperty.call(scripted, name)) {
        return await this.selectorField(selected, fields, name, scope, prefix);
      }
      const value = scripted[name];
      this.traceRule(`${prefix}.fields.${name}`, fields[name], value, false, scope);
      return value;
    };
    const text = async (name: string): Promise<string> => {
      const value = await read(name);
      return (Array.isArray(value) ? value.map((part: NativeValue): string => NativeExpr.toText(part).trim())
        .filter((part: string): boolean => !!part).join(',') : NativeExpr.toText(value)).trim();
    };
    const url = async (name: string): Promise<string> => NativeExpr.resolveUrl(this.firstLine(this.first(
      (await read(name)))), baseUrl);
    const typeSpec = fields['type'];
    const literalType = typeof typeSpec === 'string' && /^(text|audio|comic|image|video)$/i.test(typeSpec.trim());
    if (this.host.healthCheck === true && (prefix === 'search' || prefix === 'explore')) {
      return {
        name: await text('name'), author: await text('author'), bookUrl: await url('bookUrl'),
        tocUrl: await url('tocUrl'), site: fields['site'] === undefined ? '' : await text('site'),
        type: (literalType ? String(typeSpec).trim() : await text('type')).toLowerCase(),
        kind: '', intro: '', coverUrl: '', wordCount: '', lastChapter: '', updateTime: '',
        status: '', authorUrl: '', keep: {}
      };
    }
    const coverHeaders = Object.assign({},
      SourceCoverUrl.cleanHeaders((await this.renderHeaders(this.definition.headers, scope))),
      SourceCoverUrl.cleanHeaders((await this.renderHeaders(this.definition.coverHeaders, scope))));
    const cover = await url('coverUrl');
    return {
      name: (await text('name')),
      author: (await text('author')),
      kind: (await text('kind')),
      intro: (await text('intro')),
      coverUrl: this.definition.coverDecode || Object.keys(coverHeaders).length > 0 ?
        SourceCoverUrl.wrap(cover, this.definition.url, coverHeaders) : cover,
      wordCount: (await text('wordCount')),
      lastChapter: (await text('lastChapter')),
      updateTime: (await text('updateTime')),
      status: (await text('status')),
      bookUrl: (await url('bookUrl')),
      tocUrl: (await url('tocUrl')),
      type: (literalType ? String(typeSpec).trim() : (await text('type'))).toLowerCase(),
      site: fields['site'] === undefined ? '' : (await text('site')),
      authorUrl: fields['authorUrl'] === undefined ? '' : (await url('authorUrl')),
      keep: {}
    };
  }

  /**
   * 地址类字段只取第一项：选择器命中多个元素时，非列表求值会把结果按行拼起来（简介等文本需要这样），
   * 而地址里不会有换行，取第一行与兼容书源“地址取第一个”的行为一致。
   */
  private firstLine(value: NativeValue): string {
    for (const line of NativeExpr.toText(value).split(/\r?\n/)) {
      const text = line.trim();
      if (text) return text;
    }
    return '';
  }

  private first(value: NativeValue): NativeValue {
    return Array.isArray(value) ? (value.length > 0 ? value[0] : '') : value;
  }

  private async expression(text: string, scope: NativeScope, template: boolean = false): Promise<NativeValue> {
    if (this.host.evaluateExpression && this.expr.requiresScript(text, template)) {
      return this.host.evaluateExpression(this.definition.js || '', this.definition.lib || '', text, scope.snapshot(),
        template, this.cancelled);
    }
    // 小型纯表达式直接求值；含函数库循环或 JS 调用时复用上面的有界后台宿主。
    return template ? this.expr.render(text, scope) : this.expr.evaluate(text, scope);
  }

  private async listItems(rule: string, scope: NativeScope, baseUrl: string, field: string = ''): Promise<NativeValue[]> {
    const spec = (rule || '').trim();
    if (!spec) return [];
    let items: NativeValue[];
    try {
      if (spec.startsWith('=')) {
        const value = (await this.expression(spec.substring(1), scope));
        items = Array.isArray(value) ? value : (value === null || value === undefined || value === '' ? [] : [value]);
      } else {
        const current = scope.get('item');
        const jsonItems = this.jsonRule(spec, current, true);
        const content = typeof current === 'string' ? current : NativeExpr.toText(current);
        items = jsonItems !== null ? (jsonItems as NativeValue[]) :
          (await this.parsePure<NativeValue[]>({ kind: 'items', content, rule: spec, baseUrl })) ??
            this.host.selectItems(content, spec, baseUrl);
      }
    } catch (e) {
      throw this.fieldError(field, spec, e);
    }
    this.traceRule(field, spec, items, true);
    return items.length > MAX_LIST_ITEMS ? items.slice(0, MAX_LIST_ITEMS) : items;
  }

  /** 给求值错误补上是哪条规则出的错，并记入调试信息。 */
  private fieldError(field: string, spec: NativeValue, error: NativeValue): Error {
    const message = error instanceof Error ? error.message : String(error);
    if (!field) return error instanceof Error ? error : new NativeSourceError(message);
    if (this.host.trace) {
      this.host.trace({
        field: field, rule: typeof spec === 'string' ? spec : NativeExpr.toText(spec),
        type: this.ruleType(spec), count: 0, preview: '', error: message
      });
    }
    return new NativeSourceError(`规则 ${field} 出错：${message}`);
  }

  private ruleType(spec: NativeValue): string {
    if (typeof spec !== 'string') return 'literal';
    const text = spec.trim();
    return text.startsWith('=') ? 'expression' : (text.indexOf('{{') >= 0 ? 'template' : 'selector');
  }

  /** 调试时记录一条规则的结果。列表里只记第一个元素的字段，避免上千条重复记录。 */
  private traceRule(field: string, spec: NativeValue, result: NativeValue, isList: boolean, scope?: NativeScope): void {
    if (!field || !this.host.trace || spec === undefined || spec === null || spec === '') return;
    if (scope && Number(scope.get('index')) > 0) return;
    const text = NativeExpr.toText(Array.isArray(result) && isList ? result[0] : result);
    this.host.trace({
      field: field, rule: typeof spec === 'string' ? spec : NativeExpr.toText(spec), type: this.ruleType(spec),
      count: Array.isArray(result) ? result.length : (text ? 1 : 0),
      preview: text.length > 300 ? `${text.substring(0, 300)}…` : text, error: ''
    });
  }

  /** 模板位置（地址、请求头、标题）：= 开头按表达式，其余按 {{ }} 模板。 */
  private async template(spec: NativeValue, scope: NativeScope): Promise<NativeValue> {
    if (typeof spec !== 'string') return spec;
    const text = spec.trim();
    if (text.startsWith('=')) return (await this.expression(text.substring(1), scope));
    return (await this.expression(spec, scope, true));
  }

  /** 字段位置的求值。field 给出规则在定义里的位置，出错时用来定位，调试时用来记录。 */
  private async value(spec: NativeValue, scope: NativeScope, list: boolean = false, field: string = ''): Promise<NativeValue> {
    let result: NativeValue;
    try {
      result = (await this.rawValue(spec, scope, list));
    } catch (e) {
      throw this.fieldError(field, spec, e);
    }
    this.traceRule(field, spec, result, list, scope);
    return result;
  }

  /** 字段位置：= 开头按表达式，含 {{ }} 按模板，其余按选择器规则在当前元素上取值。 */
  private async rawValue(spec: NativeValue, scope: NativeScope, list: boolean = false): Promise<NativeValue> {
    if (spec === undefined || spec === null || spec === '') return list ? [] : '';
    if (typeof spec !== 'string') return spec;
    const text = spec.trim();
    if (text.startsWith('=')) return (await this.expression(text.substring(1), scope));
    if (text.indexOf('{{') >= 0) return (await this.expression(spec, scope, true));
    const current = scope.get('item');
    const jsonValue = this.jsonRule(text, current, list);
    if (jsonValue !== null) return jsonValue;
    const content = typeof current === 'string' ? current : NativeExpr.toText(current);
    const baseUrl = NativeExpr.toText(scope.get('baseUrl'));
    const found: string[] = (await this.parsePure<string[]>({ kind: 'select', content, rule: text, baseUrl, list })) ??
      this.host.select(content, text, baseUrl, list);
    return list ? found : (found.length > 0 ? found[0] : '');
  }

  /** 纯选择器交给宿主的后台解析；宿主没接、规则带脚本或后台没接手时返回 null，由调用方在本线程解析。 */
  private async parsePure<T>(request: Record<string, NativeValue>): Promise<T | null> {
    if (!this.host.parsePure || !NativePureRule.isPure(String(request.rule))) return null;
    const output = await this.host.parsePure(JSON.stringify(request));
    return output === null ? null : JSON.parse(output) as T;
  }

  /**
   * 纯 JSONPath 规则（可用 || 写备选）直接在对象上取值，免去把每个元素反复序列化再解析。
   * 不是这种写法时返回 null，交给完整的选择器引擎。
   */
  private jsonRule(rule: string, current: NativeValue, list: boolean): NativeValue {
    if (current === null || typeof current !== 'object') return null;
    if (!/^\$[.\[]/.test(rule) || /##|&&|%%|@|<|\{/.test(rule)) return null;
    for (const path of rule.split('||')) {
      const matches = this.host.jsonPath(current, path.trim());
      if (matches.length === 0) continue;
      if (list) return matches;
      const texts = matches.map((item: NativeValue): string => NativeExpr.toText(item));
      if (texts.some((item: string): boolean => !!item)) return matches.length === 1 ? matches[0] : texts.join('\n');
    }
    return list ? [] : '';
  }
}
