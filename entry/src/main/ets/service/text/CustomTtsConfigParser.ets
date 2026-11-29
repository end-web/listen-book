import { http } from '@kit.NetworkKit';
import { CustomTtsConfig } from '../../model/CustomTtsConfig';
import { SHENGQIAO_PROVIDER } from '../../model/ShengqiaoPlugin';
import { MATCHA_PROVIDER, MATCHA_MODEL_IDS } from '../../model/MatchaTts';
import { ShengqiaoPluginService } from './ShengqiaoPluginService';
import { RoleVoiceMetadata } from './RoleVoiceMetadata';
import { CustomTtsTemplate as LocalRuleTemplate } from './CustomTtsTemplate';
import { LocalRuleQuickJsRequest, LocalRuleQuickJsRuntime } from '../rulesource/LocalRuleQuickJsRuntime';

/** JSON 字典仅透传给系统 HTTP API，不作动态属性访问。 */
class TtsHeaders {}
class TtsBody {}
class TtsImportEntry {
  voiceGender: string = 'pending';
  voiceAges: string[] = [];
  voiceDescription: string = '';
  voiceTraitsSource: string = '';
  provider: string = '';
  modelId: string = '';
  name: string = '';
  group: string = '';
  tier: string = '';
  enabled: boolean = true;
  url: string = '';
  method: string = '';
  body: string | TtsBody = '';
  header: string | TtsHeaders = '';
  loginUrl: string = '';
  loginUi: string = '';
  loginCheckJs: string = '';
  jsLib: string = '';
  jsEngine: string = '';
  contentType: string = '';
}
class TtsUrlOptions {
  method: string = '';
  body: string | TtsBody = '';
  headers: string | TtsHeaders = '';
  bodyJs: string = '';
  charset: string = '';
}

export class CustomTtsConfigParser {
  static readonly DEFAULT_USER_AGENT: string = 'Mozilla/5.0';
  static readonly MAX_CONFIGS: number = 1000;

  static parse(raw: string, installedCatalog: boolean = false): CustomTtsConfig[] {
    if (raw.length > 1024 * 1024) throw new Error('TTS config too large');
    const text = raw.replace(/^\uFEFF/, '').trim();
    let entries: TtsImportEntry[] = JSON.parse(text.startsWith('[') ? text : `[${text}]`);
    if (installedCatalog && Array.isArray(entries)) {
      entries = entries.filter((entry: TtsImportEntry): boolean =>
        entry.provider !== 'local-kokoro' && entry.provider !== 'local-piper');
      if (entries.length === 0) return [];
    }
    if (!Array.isArray(entries) || entries.length === 0 ||
      entries.length > CustomTtsConfigParser.MAX_CONFIGS +
        (installedCatalog ? ShengqiaoPluginService.instance.state.voiceCount + MATCHA_MODEL_IDS.length : 0)) {
      throw new Error('Invalid TTS config count');
    }
    return entries.map((entry: TtsImportEntry): CustomTtsConfig => {
      if (entry && entry.provider === MATCHA_PROVIDER) {
        if (!installedCatalog) throw new Error('Matcha voices require an installed model');
        const voice = new CustomTtsConfig();
        voice.provider = MATCHA_PROVIDER; voice.modelId = entry.modelId;
        voice.id = `matcha:${entry.modelId}`; voice.enabled = entry.enabled !== false;
        CustomTtsConfigParser.copyVoiceTraits(entry, voice);
        return voice;
      }
      if (entry && entry.provider === SHENGQIAO_PROVIDER) {
        if (!installedCatalog) throw new Error('Shengqiao voices require the installed plugin');
        const voice = new CustomTtsConfig();
        voice.provider = SHENGQIAO_PROVIDER; voice.modelId = entry.modelId;
        voice.id = `shengqiao:${entry.modelId}`; voice.enabled = entry.enabled !== false;
        CustomTtsConfigParser.copyVoiceTraits(entry, voice);
        return voice;
      }
      return CustomTtsConfigParser.normalize(entry);
    });
  }

  private static normalize(entry: TtsImportEntry): CustomTtsConfig {
    if (!entry || typeof entry.name !== 'string' || !entry.name.trim() || entry.name.length > 100 ||
      typeof entry.url !== 'string' || entry.url.length > 32768 || entry.jsLib || entry.jsEngine ||
      entry.loginUrl || entry.loginUi || entry.loginCheckJs) throw new Error('Unsupported TTS config');
    const config = new CustomTtsConfig();
    CustomTtsConfigParser.copyVoiceTraits(entry, config);
    config.name = entry.name.trim();
    const prefix = config.name.match(/^\d*\s*\[([^\]·]+)(?:·[^\]]*)?\]/);
    config.group = typeof entry.group === 'string' && entry.group.trim() ? entry.group.trim().slice(0, 64) :
      (prefix !== null ? prefix[1].trim() : '');
    config.tier = typeof entry.tier === 'string' ? entry.tier.trim().toLowerCase().slice(0, 32) : '';
    config.enabled = entry.enabled !== false;
    config.url = entry.url.trim();
    config.method = typeof entry.method === 'string' && entry.method.trim() ? entry.method.trim().toUpperCase() : 'GET';
    if (entry.body !== undefined && entry.body !== null) {
      config.body = typeof entry.body === 'string' ? entry.body : JSON.stringify(entry.body);
    }
    config.contentType = typeof entry.contentType === 'string' ? entry.contentType : '';
    if (entry.header) config.header = CustomTtsConfigParser.normalizeHeaders(entry.header);
    const optionsAt = CustomTtsConfigParser.optionsIndex(config.url);
    if (optionsAt >= 0) {
      const options: TtsUrlOptions = JSON.parse(config.url.substring(optionsAt + 1));
      if (!options || options.bodyJs || (options.charset && !/^utf-?8$/i.test(options.charset))) {
        throw new Error('Unsupported TTS options');
      }
      config.url = config.url.substring(0, optionsAt).trim();
      if (typeof options.method === 'string' && options.method.trim()) config.method = options.method.trim().toUpperCase();
      if (options.body !== undefined && options.body !== null) {
        config.body = typeof options.body === 'string' ? options.body : JSON.stringify(options.body);
      }
      if (options.headers) {
        const extra = CustomTtsConfigParser.normalizeHeaders(options.headers);
        config.header = CustomTtsConfigParser.mergeHeaders(config.header, extra);
      }
    }
    // 轻页原生 @URL 是 POST，查询串移动为表单请求体。
    if (config.url.startsWith('@')) {
      config.method = 'POST';
      config.url = config.url.substring(1);
      const queryAt = config.url.indexOf('?');
      if (queryAt > 0 && !config.body) {
        config.body = config.url.substring(queryAt + 1);
        config.url = config.url.substring(0, queryAt);
      }
    }
    const headers: TtsHeaders = JSON.parse(config.header);
    if (!headers || typeof headers !== 'object' || Array.isArray(headers) || config.header.length > 16384 ||
      (config.method !== 'GET' && config.method !== 'POST') || config.body.length > 65536 ||
      !/^https?:\/\/[^\s/@]+(?::\d+)?(?:[/?#]|$)/i.test(config.url) ||
      !/\{\{[\s\S]*?\b(speakText|text)\b[\s\S]*?\}\}/.test(config.url + config.body)) {
      throw new Error('Invalid HTTP TTS template');
    }
    CustomTtsConfigParser.templateExpression(config.url, false);
    CustomTtsConfigParser.templateExpression(config.body, false);
    // 无 id 的轻页配置也能稳定去重；不同请求体中的音色独立保留。
    config.id = JSON.stringify([config.name, config.url, config.body]);
    return config;
  }

  private static copyVoiceTraits(entry: TtsImportEntry, config: CustomTtsConfig): void {
    config.voiceGender = RoleVoiceMetadata.gender(entry.voiceGender);
    config.voiceAges = Array.isArray(entry.voiceAges) ?
      entry.voiceAges.filter((age: string): boolean => RoleVoiceMetadata.ages.includes(age)) : [];
    config.voiceDescription = typeof entry.voiceDescription === 'string' ? entry.voiceDescription.trim() : '';
    config.voiceTraitsSource = entry.voiceTraitsSource === 'manual' ? 'manual' : '';
  }

  private static mergeHeaders(first: string, second: string): string {
    const a = first.trim().slice(1, -1).trim();
    const b = second.trim().slice(1, -1).trim();
    return `{${a}${a && b ? ',' : ''}${b}}`;
  }

  /** 兼容 JSON 字典和逐行 Name: Value；冒号后的 URL、令牌等内容原样保留。 */
  private static normalizeHeaders(value: string | TtsHeaders): string {
    const text = typeof value === 'string' ? value.trim() : JSON.stringify(value);
    if (text.length > 16384) throw new Error('TTS headers too large');
    if (!text) return '{}';
    if (text.startsWith('{')) {
      const headers: TtsHeaders = JSON.parse(text);
      if (!headers || typeof headers !== 'object' || Array.isArray(headers)) throw new Error('Invalid TTS headers');
      return JSON.stringify(headers);
    }
    const fields: string[] = [];
    for (const line of text.split(/\r?\n/)) {
      if (!line.trim()) continue;
      const colon = line.indexOf(':');
      const name = line.substring(0, colon).trim();
      const content = line.substring(colon + 1).trim();
      if (colon <= 0 || !/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(name) || /[\r\n]/.test(content)) {
        throw new Error('Invalid TTS header line');
      }
      fields.push(`${JSON.stringify(name)}:${JSON.stringify(content)}`);
    }
    return `{${fields.join(',')}}`;
  }

  private static optionsIndex(value: string): number {
    for (let index = 0; index < value.length; index++) {
      if (value.substring(index, index + 2) === '{{') {
        const end = LocalRuleTemplate.end(value, index + 2);
        if (end < 0) throw new Error('Invalid TTS template');
        index = end + 1;
      } else if (value.charAt(index) === ',' && /^\s*\{/.test(value.substring(index + 1))) return index;
    }
    return -1;
  }

  private static templateExpression(template: string, encodeText: boolean): string {
    const parts: string[] = [];
    let position = 0;
    let count = 0;
    while (position < template.length) {
      const start = template.indexOf('{{', position);
      if (start < 0) { parts.push(JSON.stringify(template.substring(position))); break; }
      const end = LocalRuleTemplate.end(template, start + 2);
      if (end < 0 || ++count > 64) throw new Error('Invalid TTS template');
      parts.push(JSON.stringify(template.substring(position, start)));
      const code = template.substring(start + 2, end).trim();
      parts.push(encodeText && /^(speakText|text)$/.test(code) ? `encodeURIComponent(${code})` : `String((${code}))`);
      position = end + 2;
    }
    return parts.length > 0 ? parts.join('+') : '""';
  }

  static async expand(template: string, text: string, speed: number, jsonBody: boolean): Promise<string> {
    if (!template.includes('{{')) return template;
    const input = jsonBody ? JSON.stringify(text).slice(1, -1) : text;
    const request = new LocalRuleQuickJsRequest();
    request.sourceUrl = 'custom-tts-template';
    request.timeoutMs = 100;
    request.memoryLimitBytes = 2 * 1024 * 1024;
    request.maxPendingJobs = 0;
    request.script = `(()=>{const speakText=${JSON.stringify(input)},text=speakText;` +
      `const speed=${speed},rate=speed,speechRate=speed,speakSpeed=${Math.max(0, Math.min(20, Math.round(speed * 10)))},` +
      `speakSpeedPercent=${Math.round(speed * 100)};` +
      'const java={encodeURI:(v)=>encodeURIComponent(String(v)),encodeURIComponent:(v)=>encodeURIComponent(String(v))};' +
      `return ${CustomTtsConfigParser.templateExpression(template, !jsonBody)};})()`;
    const result = await LocalRuleQuickJsRuntime.execute(request);
    if (!result.success || result.value.length > 128 * 1024) throw new Error('TTS template failed');
    return result.value;
  }

  static usesSpeed(config: CustomTtsConfig): boolean {
    return /\{\{[^}]*\b(speakSpeed|speakSpeedPercent|speechRate|speed|rate)\b[^}]*\}\}/.test(config.url + config.body);
  }

  static synthesisSpeed(config: CustomTtsConfig, speed: number): number {
    const template = config.url + config.body;
    const legacy = /\{\{[^}]*\bspeakSpeed\b[^}]*\}\}/.test(template);
    const direct = /\{\{[^}]*\b(speakSpeedPercent|speechRate|speed|rate)\b[^}]*\}\}/.test(template);
    return legacy && !direct ? Math.min(2, speed) : speed;
  }

  static async requestOptions(config: CustomTtsConfig, text: string, speed: number): Promise<http.HttpRequestOptions> {
    const structured = /^[\s]*[\[{]/.test(config.body);
    let headers = config.header;
    // 与书源 HTTP 请求一样提供兼容的默认客户端标识；用户声明的 UA 优先。
    if (!/"user-agent"\s*:/i.test(headers)) {
      headers = CustomTtsConfigParser.mergeHeaders(headers,
        `{"User-Agent":${JSON.stringify(CustomTtsConfigParser.DEFAULT_USER_AGENT)}}`);
    }
    if (!/"content-type"\s*:/i.test(headers) && config.method === 'POST') {
      headers = CustomTtsConfigParser.mergeHeaders(headers, structured ? '{"Content-Type":"application/json; charset=utf-8"}' :
        '{"Content-Type":"application/x-www-form-urlencoded; charset=utf-8"}');
    }
    const options: http.HttpRequestOptions = {
      method: config.method === 'POST' ? http.RequestMethod.POST : http.RequestMethod.GET,
      header: JSON.parse(headers), expectDataType: http.HttpDataType.ARRAY_BUFFER,
      usingCache: false, connectTimeout: 15000, readTimeout: 45000, maxLimit: 8 * 1024 * 1024
    };
    if (config.method === 'POST') options.extraData = await CustomTtsConfigParser.expand(config.body, text, speed, structured);
    return options;
  }
}
