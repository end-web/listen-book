import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { util, url } from '@kit.ArkTS';
import { rcp } from '@kit.RemoteCommunicationKit';
import { DiagnosticLogService } from './DiagnosticLogService';
import { JianjianAiConfig, JianjianAiSettings, JianjianAiMessage, JianjianAiError, JianjianAiErrorCode,
  JianjianAiPrompts, JIANJIAN_PROMPT_MAX_LENGTH } from '../model/JianjianAi';

class ModelEntry { id: string = ''; }
class ModelsResponse { data: ModelEntry[] = []; }
class ReplyMessage { content: string = ''; refusal: string = ''; }
class ReplyChoice { message: ReplyMessage = new ReplyMessage(); finish_reason: string = ''; }
class ChatResponse { choices: ReplyChoice[] = []; }
class ChatRequest {
  model: string = '';
  messages: JianjianAiMessage[] = [];
  stream: boolean = false;
  max_tokens?: number;
  reasoning_effort?: string;
}

/** Each page owns its cancellable connection. Credentials are excluded from exported backups. */
export class JianjianAiService {
  private session: rcp.Session | undefined = undefined;
  private generation: number = 0;

  private static async store(context: common.Context): Promise<relationalStore.RdbStore> {
    const store = await relationalStore.getRdbStore(context, { name: 'jianjian_ai.db',
      securityLevel: relationalStore.SecurityLevel.S2, encrypt: true, allowRebuild: false });
    await store.executeSql('CREATE TABLE IF NOT EXISTS config (id INTEGER PRIMARY KEY, address TEXT, api_key TEXT, model TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS config_names (id INTEGER PRIMARY KEY, name TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS config_reasoning (id INTEGER PRIMARY KEY, effort TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS config_selection (id INTEGER PRIMARY KEY, config_id INTEGER)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS model_cache (id INTEGER PRIMARY KEY, address TEXT, api_key TEXT, models TEXT)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS prompts (id INTEGER PRIMARY KEY, chat_prompt TEXT, book_prompt TEXT)');
    return store;
  }

  static defaultPrompts(context: common.Context): JianjianAiPrompts {
    const prompts = new JianjianAiPrompts();
    prompts.chat = context.resourceManager.getStringSync($r('app.string.jianjian_ai_system_prompt').id);
    prompts.book = context.resourceManager.getStringSync($r('app.string.jianjian_book_system_prompt').id);
    return prompts;
  }

  private static normalizePrompts(context: common.Context, prompts: JianjianAiPrompts): JianjianAiPrompts {
    if (prompts.chat.length > JIANJIAN_PROMPT_MAX_LENGTH || prompts.book.length > JIANJIAN_PROMPT_MAX_LENGTH) {
      throw new JianjianAiError(JianjianAiErrorCode.PROMPT);
    }
    const valid = JianjianAiService.defaultPrompts(context);
    if (prompts.chat.trim()) valid.chat = prompts.chat.trim();
    if (prompts.book.trim()) valid.book = prompts.book.trim();
    return valid;
  }

  static async loadPrompts(context: common.Context): Promise<JianjianAiPrompts> {
    const store = await JianjianAiService.store(context);
    const rows = await store.querySql('SELECT chat_prompt, book_prompt FROM prompts WHERE id = 1');
    try {
      if (!rows.goToFirstRow()) return JianjianAiService.defaultPrompts(context);
      const prompts = new JianjianAiPrompts();
      prompts.chat = rows.getString(0);
      prompts.book = rows.getString(1);
      return JianjianAiService.normalizePrompts(context, prompts);
    } finally { rows.close(); }
  }

  static async savePrompts(context: common.Context, prompts: JianjianAiPrompts): Promise<JianjianAiPrompts> {
    const valid = JianjianAiService.normalizePrompts(context, prompts);
    const store = await JianjianAiService.store(context);
    await store.executeSql('INSERT OR REPLACE INTO prompts (id, chat_prompt, book_prompt) VALUES (1, ?, ?)',
      [valid.chat, valid.book]);
    return valid;
  }

  /** 每次发送读取已保存提示词；正文片段仍由阅读页按已读边界筛选。 */
  static async conversationPrompt(context: common.Context, bookMode: boolean, evidence: string = ''): Promise<string> {
    const prompts = await JianjianAiService.loadPrompts(context);
    if (!bookMode) return prompts.chat;
    return prompts.book + '\n\n' +
      context.resourceManager.getStringSync($r('app.string.jianjian_prompt_evidence').id) + '\n' + evidence;
  }

  static async loadConfig(context: common.Context): Promise<JianjianAiConfig> {
    return (await JianjianAiService.loadSettings(context)).selected();
  }

  static async loadSettings(context: common.Context): Promise<JianjianAiSettings> {
    const store = await JianjianAiService.store(context);
    const rows = await store.querySql('SELECT c.id, COALESCE(n.name, c.model), c.address, c.api_key, c.model, ' +
      'CASE WHEN c.id = s.config_id THEN 1 ELSE 0 END, COALESCE(r.effort, \'high\') FROM config c ' +
      'LEFT JOIN config_names n ON c.id = n.id LEFT JOIN config_selection s ON s.id = 1 ' +
      'LEFT JOIN config_reasoning r ON c.id = r.id ORDER BY c.id');
    try {
      const settings = new JianjianAiSettings();
      while (rows.goToNextRow()) {
        const config = new JianjianAiConfig();
        config.id = rows.getLong(0);
        config.name = rows.getString(1);
        config.address = rows.getString(2);
        config.apiKey = rows.getString(3);
        config.model = rows.getString(4);
        config.reasoningEffort = rows.getString(6);
        settings.configs.push(config);
        if (rows.getLong(5) === 1) settings.selectedId = config.id;
      }
      if (settings.selectedId === 0) settings.selectedId = settings.configs[0]?.id ?? 0;
      return settings;
    } finally { rows.close(); }
  }

  static async saveConfig(context: common.Context, config: JianjianAiConfig): Promise<JianjianAiConfig> {
    const valid = JianjianAiService.normalize(config, true);
    const store = await JianjianAiService.store(context);
    if (valid.id === 0) {
      const values: relationalStore.ValuesBucket = { 'address': valid.address, 'api_key': valid.apiKey, 'model': valid.model };
      valid.id = await store.insert('config', values);
    } else {
      await store.executeSql('UPDATE config SET address = ?, api_key = ?, model = ? WHERE id = ?',
        [valid.address, valid.apiKey, valid.model, valid.id]);
    }
    await store.executeSql('INSERT OR REPLACE INTO config_names (id, name) VALUES (?, ?)', [valid.id, valid.name]);
    await store.executeSql('INSERT OR REPLACE INTO config_reasoning (id, effort) VALUES (?, ?)',
      [valid.id, valid.reasoningEffort]);
    await store.executeSql('INSERT OR IGNORE INTO config_selection (id, config_id) SELECT 1, id FROM config ORDER BY id LIMIT 1');
    return valid;
  }

  static async selectConfig(context: common.Context, id: number): Promise<void> {
    const store = await JianjianAiService.store(context);
    await store.executeSql('INSERT OR REPLACE INTO config_selection (id, config_id) SELECT 1, id FROM config WHERE id = ?', [id]);
  }

  static async deleteConfig(context: common.Context, id: number): Promise<void> {
    const store = await JianjianAiService.store(context);
    await store.executeSql('DELETE FROM model_cache WHERE id = ?', [id]);
    await store.executeSql('DELETE FROM config_names WHERE id = ?', [id]);
    await store.executeSql('DELETE FROM config_reasoning WHERE id = ?', [id]);
    await store.executeSql('DELETE FROM config WHERE id = ?', [id]);
    await store.executeSql('DELETE FROM config_selection WHERE config_id = ?', [id]);
    await store.executeSql('INSERT OR IGNORE INTO config_selection (id, config_id) SELECT 1, id FROM config ORDER BY id LIMIT 1');
  }

  /** 模型目录与服务地址、凭据绑定，保存在同一加密库中；刷新由用户主动触发。 */
  static async loadCachedModels(context: common.Context, config: JianjianAiConfig): Promise<string[]> {
    if (!config.address || !config.apiKey) return [];
    const valid = JianjianAiService.normalize(config);
    const store = await JianjianAiService.store(context);
    const rows = await store.querySql('SELECT models FROM model_cache WHERE id = ? AND address = ? AND api_key = ?',
      [valid.id, valid.address, valid.apiKey]);
    try {
      if (!rows.goToFirstRow()) return [];
      const models: string[] = JSON.parse(rows.getString(0));
      return Array.isArray(models) ? JianjianAiService.modelIds(models) : [];
    } catch (_error) { return []; }
    finally { rows.close(); }
  }

  static async saveCachedModels(context: common.Context, config: JianjianAiConfig, models: string[]): Promise<void> {
    const valid = JianjianAiService.normalize(config);
    const store = await JianjianAiService.store(context);
    await store.executeSql('INSERT OR REPLACE INTO model_cache (id, address, api_key, models) VALUES (?, ?, ?, ?)',
      [valid.id, valid.address, valid.apiKey, JSON.stringify(JianjianAiService.modelIds(models))]);
  }

  private static modelIds(models: string[]): string[] {
    const ids: Set<string> = new Set<string>();
    for (const id of models) {
      if (typeof id === 'string' && id.trim() && id.length <= 512 && !/[\r\n]/.test(id)) ids.add(id.trim());
    }
    return Array.from(ids).sort();
  }

  static normalize(config: JianjianAiConfig, requireModel: boolean = false): JianjianAiConfig {
    const valid = new JianjianAiConfig();
    valid.id = config.id;
    valid.name = config.name.trim() || config.model.trim();
    valid.reasoningEffort = config.reasoningEffort;
    try {
      const parsed = url.URL.parseURL(config.address.trim());
      if (!['https:', 'http:'].includes(parsed.protocol) || !parsed.hostname || parsed.username || parsed.password ||
        parsed.search || parsed.hash || config.address.length > 2048) throw new Error('Invalid address');
      let path = parsed.pathname.replace(/\/+$/, '');
      // Accept an API base or a pasted endpoint, preserving provider-specific prefixes.
      path = path.replace(/\/(chat\/completions|models)$/, '');
      valid.address = parsed.origin + path;
      valid.apiKey = config.apiKey.trim();
      valid.model = config.model.trim();
      if (!valid.apiKey || valid.apiKey.length > 4096 || /[\r\n]/.test(valid.apiKey)) throw new Error('Invalid key');
    } catch (_error) { throw new JianjianAiError(JianjianAiErrorCode.CONFIG); }
    if (requireModel && (!valid.model || valid.model.length > 512 || /[\r\n]/.test(valid.model))) {
      throw new JianjianAiError(JianjianAiErrorCode.MODEL);
    }
    return valid;
  }

  static isDeepSeek(address: string): boolean {
    return ['https://api.deepseek.com', 'https://api.deepseek.com/v1'].includes(address.replace(/\/+$/, ''));
  }

  static parseModels(body: string): string[] {
    try {
      const response: ModelsResponse = JSON.parse(body);
      if (!response || !Array.isArray(response.data)) throw new Error('Invalid models');
      const ids: string[] = [];
      for (const entry of response.data) {
        if (entry) ids.push(entry.id);
      }
      return JianjianAiService.modelIds(ids);
    } catch (_error) { throw new JianjianAiError(JianjianAiErrorCode.INVALID); }
  }

  static parseReply(body: string): string {
    try {
      const response: ChatResponse = JSON.parse(body);
      if (!response || !Array.isArray(response.choices) || !response.choices.length) throw new Error('Invalid choices');
      const message = response.choices[0]?.message;
      const text = message && typeof message.content === 'string' ? message.content.trim() : '';
      const refusal = message && typeof message.refusal === 'string' ? message.refusal.trim() : '';
      DiagnosticLogService.info('ai.reply', `choices=${response.choices.length}; ` +
        `finish=${response.choices[0]?.finish_reason}; contentLength=${text.length}; refusalLength=${refusal.length}`);
      if (!text && !refusal) throw new Error('Empty reply');
      if ((text || refusal).length > 32000) throw new JianjianAiError(JianjianAiErrorCode.TOO_LARGE);
      return text || refusal;
    } catch (error) {
      if (error instanceof JianjianAiError) throw error;
      throw new JianjianAiError(JianjianAiErrorCode.INVALID);
    }
  }

  async listModels(config: JianjianAiConfig): Promise<string[]> {
    this.cancel();
    const valid = JianjianAiService.normalize(config);
    return JianjianAiService.parseModels(await this.send(valid, '/models', 'GET', '', this.generation));
  }

  async chat(context: common.Context, messages: JianjianAiMessage[], prompt: string,
    onSelected: (config: JianjianAiConfig) => void = (): void => {}, structured: boolean = false): Promise<string> {
    this.cancel();
    const generation = this.generation;
    const settings = await JianjianAiService.loadSettings(context);
    this.checkGeneration(generation);
    if (settings.configs.length === 0) throw new JianjianAiError(JianjianAiErrorCode.CONFIG);
    const request = new ChatRequest();
    request.messages = [new JianjianAiMessage('system', structured ? prompt : prompt + '\n\n' +
      '回复使用纯文本，保留段落和引用编号；标题单独成行，要点使用普通编号或短横线。' +
      '正文直接呈现段落、标题和引用，使用普通文字排版。')];
    // Bound conversation independently of displayed history. Book mode supplies only its bounded, user-invoked evidence.
    let characters = 0;
    const recent: JianjianAiMessage[] = [];
    for (let index = messages.length - 1; index >= 0 && recent.length < 20; index--) {
      const item = messages[index];
      if (!['user', 'assistant'].includes(item.role) || !item.content.trim()) continue;
      if (characters + item.content.length > 24000) break;
      recent.unshift(new JianjianAiMessage(item.role, item.content));
      characters += item.content.length;
    }
    while (recent.length > 0 && recent[0].role !== 'user') recent.shift();
    if (!recent.length || recent[recent.length - 1].role !== 'user') throw new JianjianAiError(JianjianAiErrorCode.INVALID);
    request.messages.push(...recent);
    const start = settings.configs.findIndex((config: JianjianAiConfig): boolean => config.id === settings.selectedId);
    let lastError = new JianjianAiError(JianjianAiErrorCode.SERVER);
    for (let offset = 0; offset < settings.configs.length; offset++) {
      this.checkGeneration(generation);
      const config = JianjianAiService.normalize(settings.configs[(start + offset) % settings.configs.length], true);
      request.model = config.model;
      request.max_tokens = config.address === 'https://api.anthropic.com/v1' ? 4096 : undefined;
      request.reasoning_effort = JianjianAiService.isDeepSeek(config.address) ? config.reasoningEffort : undefined;
      let reply: string;
      DiagnosticLogService.info('ai.chat.start', `model=${config.model}; effort=${request.reasoning_effort ?? 'default'}; structured=${structured}`);
      try {
        reply = JianjianAiService.parseReply(await this.send(config, '/chat/completions', 'POST',
          JSON.stringify(request), generation, 300000));
      } catch (error) {
        this.checkGeneration(generation);
        DiagnosticLogService.failure('ai.chat.failed', error,
          `model=${config.model}; fallback=${offset + 1 < settings.configs.length}`);
        if (error instanceof JianjianAiError && [JianjianAiErrorCode.AUTH, JianjianAiErrorCode.ENDPOINT,
          JianjianAiErrorCode.LIMIT, JianjianAiErrorCode.NETWORK, JianjianAiErrorCode.SERVER,
          JianjianAiErrorCode.INVALID, JianjianAiErrorCode.TOO_LARGE].includes(error.code)) {
          lastError = error;
          continue;
        }
        throw error instanceof Error ? error : new Error(String(error));
      }
      this.checkGeneration(generation);
      if (config.id !== settings.selectedId) {
        await JianjianAiService.selectConfig(context, config.id);
        this.checkGeneration(generation);
      }
      onSelected(config);
      DiagnosticLogService.info('ai.chat.complete', `model=${config.model}; replyLength=${reply.length}`);
      return reply;
    }
    throw lastError;
  }

  private checkGeneration(generation: number): void {
    if (generation !== this.generation) throw new JianjianAiError(JianjianAiErrorCode.CANCELLED);
  }

  cancel(): void {
    this.generation++;
    this.session?.close();
    this.session = undefined;
  }

  private async send(config: JianjianAiConfig, path: string, method: string, body: string, generation: number,
    transferMs: number = 60000): Promise<string> {
    const session = rcp.createSession();
    this.session = session;
    const headers: Record<string, string> = { 'Authorization': `Bearer ${config.apiKey}`,
      'Content-Type': 'application/json', 'Accept': 'application/json' };
    if (config.address === 'https://api.anthropic.com/v1') {
      headers['x-api-key'] = config.apiKey;
      headers['anthropic-version'] = '2023-06-01';
    }
    const request = new rcp.Request(config.address + path, method, headers, body || undefined);
    request.configuration = { transfer: { autoRedirect: false, timeout: { connectMs: 15000, transferMs: transferMs } },
      security: { remoteValidation: 'system' } };
    const chunks: Uint8Array[] = [];
    let total: number = 0;
    let oversized: boolean = false;
    request.destination = (chunk: ArrayBuffer): void => {
      total += chunk.byteLength;
      if (total > 2 * 1024 * 1024) { oversized = true; session.close(); return; }
      chunks.push(new Uint8Array(chunk));
    };
    try {
      const response = await session.fetch(request);
      if (generation !== this.generation) throw new JianjianAiError(JianjianAiErrorCode.CANCELLED);
      if (oversized) throw new JianjianAiError(JianjianAiErrorCode.TOO_LARGE);
      const status = response.statusCode;
      DiagnosticLogService.info('ai.http.response', `model=${config.model}; status=${status}; bytes=${total}`);
      if (status === 401 || status === 403) throw new JianjianAiError(JianjianAiErrorCode.AUTH, status);
      if (status === 404 || status === 405) throw new JianjianAiError(JianjianAiErrorCode.ENDPOINT, status);
      if (status === 429) throw new JianjianAiError(JianjianAiErrorCode.LIMIT, status);
      if (status < 200 || status >= 300) throw new JianjianAiError(JianjianAiErrorCode.SERVER, status);
      const bytes = new Uint8Array(total);
      let offset: number = 0;
      for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
      return util.TextDecoder.create('utf-8').decodeToString(bytes);
    } catch (error) {
      if (generation !== this.generation) throw new JianjianAiError(JianjianAiErrorCode.CANCELLED);
      if (oversized) throw new JianjianAiError(JianjianAiErrorCode.TOO_LARGE);
      if (error instanceof JianjianAiError) throw error;
      DiagnosticLogService.failure('ai.http.transport', error, `model=${config.model}; bytes=${total}`);
      throw new JianjianAiError(JianjianAiErrorCode.NETWORK);
    } finally {
      session.close();
      if (this.session === session) this.session = undefined;
    }
  }

  static errorText(error: Error): ResourceStr {
    const code = error instanceof JianjianAiError ? error.code : JianjianAiErrorCode.SERVER;
    switch (code) {
      case JianjianAiErrorCode.CONFIG: return $r('app.string.jianjian_ai_config_invalid');
      case JianjianAiErrorCode.MODEL: return $r('app.string.jianjian_ai_choose_model');
      case JianjianAiErrorCode.AUTH: return $r('app.string.jianjian_ai_auth_error');
      case JianjianAiErrorCode.ENDPOINT: return $r('app.string.jianjian_ai_endpoint_error');
      case JianjianAiErrorCode.LIMIT: return $r('app.string.jianjian_ai_limit_error');
      case JianjianAiErrorCode.NETWORK: return $r('app.string.jianjian_ai_network_error');
      case JianjianAiErrorCode.INVALID: return $r('app.string.jianjian_ai_response_error');
      case JianjianAiErrorCode.TOO_LARGE: return $r('app.string.jianjian_ai_too_large');
      case JianjianAiErrorCode.CANCELLED: return $r('app.string.jianjian_ai_cancelled');
      case JianjianAiErrorCode.PROMPT: return $r('app.string.jianjian_prompt_too_long', JIANJIAN_PROMPT_MAX_LENGTH);
      default: return $r('app.string.jianjian_ai_server_error', error instanceof JianjianAiError ? error.status : 0);
    }
  }
}
