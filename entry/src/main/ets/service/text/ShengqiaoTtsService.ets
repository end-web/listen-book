import { http } from '@kit.NetworkKit';
import { util, url } from '@kit.ArkTS';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { CustomTtsConfig } from '../../model/CustomTtsConfig';
import { ShengqiaoVoice } from '../../model/ShengqiaoPlugin';
import { ShengqiaoPluginService } from './ShengqiaoPluginService';
import { concatPcm, parseContainerInfo, shengqiaoWave, splitForTts } from './ShengqiaoPcm';
import { ShengqiaoCeliaApp, ShengqiaoCeliaBody, ShengqiaoCeliaProtocol } from './ShengqiaoCeliaProtocol';
import { DiagnosticLogService } from '../DiagnosticLogService';

class ShengqiaoTokenReply {
  access_token: string = '';
  refresh_token: string = '';
  expires_in: number = 0;
}

class ShengqiaoEdgeToken {
  t: string = '';
  r: string = '';
}

export class ShengqiaoFailure extends Error {
  readonly reason: string;
  readonly status: number;
  readonly retryable: boolean;
  constructor(reason: string, status: number = 0, retryable: boolean = false) {
    super(reason); this.reason = reason; this.status = status; this.retryable = retryable;
  }
}

/** 单次合成持有自己的 HTTP 请求，停止试听与朗读时同步取消。 */
export class ShengqiaoSynthesis {
  private cancelled: boolean = false;
  private requests: Set<http.HttpRequest> = new Set<http.HttpRequest>();
  private timeoutSeconds: number;
  private onAudio: ((data: ArrayBuffer, rate: number, fraction: number) => void) | null = null;
  private rejectStream: ((error: ShengqiaoFailure) => void) | null = null;
  private audioBytes: number = 0;
  constructor(timeoutSeconds: number = 30) { this.timeoutSeconds = timeoutSeconds; }

  cancel(): void {
    this.cancelled = true;
    this.rejectStream?.(new ShengqiaoFailure('shengqiao_cancelled'));
    this.requests.forEach((request: http.HttpRequest): void => request.destroy());
    this.requests.clear();
  }

  private check(): void { if (this.cancelled) throw new ShengqiaoFailure('shengqiao_cancelled'); }

  async request(url: string, body: string, headers: Record<string, string>, binary: boolean,
    protocol?: http.HttpProtocol): Promise<string | ArrayBuffer> {
    this.check();
    const request = http.createHttp();
    this.requests.add(request);
    try {
      const options: http.HttpRequestOptions = { method: http.RequestMethod.POST, extraData: body, header: headers,
        expectDataType: binary ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.STRING,
        usingCache: false, usingProtocol: protocol, connectTimeout: this.timeoutSeconds * 1000,
        readTimeout: Math.min(480000, this.timeoutSeconds * 4000), maxLimit: 8 * 1024 * 1024 };
      const response = await request.request(url, options);
      this.check();
      if (response.responseCode !== 200) throw new ShengqiaoFailure('shengqiao_http', response.responseCode);
      if (typeof response.result === 'string' || response.result instanceof ArrayBuffer) return response.result;
      throw new ShengqiaoFailure('shengqiao_audio');
    } catch (error) {
      this.check();
      DiagnosticLogService.failure('tts.shengqiao.request', error,
        `binary=${binary}; timeoutSeconds=${this.timeoutSeconds}; status=${error instanceof ShengqiaoFailure ? error.status : 0}`);
      if (error instanceof ShengqiaoFailure) throw error;
      throw new ShengqiaoFailure('shengqiao_network');
    } finally { this.requests.delete(request); request.destroy(); }
  }

  async synthesize(config: CustomTtsConfig, text: string,
    onAudio: ((data: ArrayBuffer, rate: number, fraction: number) => void) | null = null): Promise<ArrayBuffer> {
    this.onAudio = onAudio;
    const plugin = ShengqiaoPluginService.instance;
    const voice = plugin.voice(config.modelId);
    if (!plugin.state.active || !voice) throw new ShengqiaoFailure('shengqiao_enable_required');
    const started = Date.now();
    plugin.state.voiceName = voice.name;
    try {
      const result = voice.channel === 'celia' ? await this.celia(text, voice) :
        (voice.channel === 'edge' ? await this.edge(text, voice) : await this.huawei(text, voice));
      this.check();
      plugin.state.elapsedMs = Date.now() - started;
      plugin.state.voiceName = voice.name;
      plugin.state.audioBytes = this.onAudio === null ? result.byteLength : this.audioBytes;
      plugin.state.result = $r('app.string.shengqiao_success');
      return result;
    } catch (error) {
      plugin.state.elapsedMs = Date.now() - started;
      plugin.state.voiceName = voice.name;
      plugin.state.audioBytes = 0;
      if (!this.cancelled) plugin.state.result = ShengqiaoTtsService.errorMessage(error);
      if (error instanceof Error) throw error;
      throw new ShengqiaoFailure('shengqiao_audio');
    }
  }

  private deliverPcm(pcm: Uint8Array, rate: number, first: boolean, fraction: number): void {
    const output = this.onAudio;
    if (output === null) return;
    if (!first) {
      const gap = new ArrayBuffer(Math.round(rate * 0.08) * 2);
      output(gap, rate, 0);
      this.audioBytes += gap.byteLength;
    }
    const data = pcm.buffer.slice(pcm.byteOffset, pcm.byteOffset + pcm.byteLength);
    output(data, rate, fraction);
    this.audioBytes += data.byteLength;
  }

  private async authorizedRequest(channel: string,
    send: (token: string) => Promise<string | ArrayBuffer>): Promise<string | ArrayBuffer> {
    const service = ShengqiaoTtsService.instance;
    let token = channel === 'huawei' ? await service.huaweiToken() : await service.celiaToken();
    try { return await send(token); }
    catch (error) {
      this.check();
      if (!(error instanceof ShengqiaoFailure)) throw new ShengqiaoFailure('shengqiao_network');
      if (error.status !== 401 && error.status !== 403) throw error;
      service.rejectToken(channel, token);
      token = channel === 'huawei' ? await service.huaweiToken() : await service.celiaToken();
      this.check();
      return await send(token);
    }
  }

  private async celia(text: string, voice: ShengqiaoVoice): Promise<ArrayBuffer> {
    const parts: Uint8Array[] = [];
    const chunks = splitForTts(text, 60, 80);
    const total = chunks.reduce((length: number, chunk: string): number => length + chunk.length, 0);
    let completed = 0;
    let first = true;
    for (const chunk of chunks) {
      const headers = ShengqiaoCeliaProtocol.headers('startTTS', '10-0');
      headers['language'] = 'zh';
      headers['person'] = voice.sid;
      headers['modelId'] = voice.sid;
      const body = new ShengqiaoCeliaBody(ShengqiaoCeliaProtocol.deviceId, voice.sid, chunk);
      const response = await this.authorizedRequest('celia', (token: string): Promise<string | ArrayBuffer> => {
        headers['token'] = 'Bearer ' + token;
        return this.request(ShengqiaoCeliaProtocol.host + '/hivoice/v3/tts',
          ShengqiaoCeliaProtocol.multipart(JSON.stringify(body)), headers, true);
      });
      if (!(response instanceof ArrayBuffer)) throw new ShengqiaoFailure('shengqiao_audio');
      const pcm = ShengqiaoCeliaProtocol.audio(new Uint8Array(response));
      if (pcm === null || pcm.length === 0) {
        DiagnosticLogService.info('tts.shengqiao.audio.empty',
          `channel=celia; chars=${chunk.length}; completedChars=${completed}; totalChars=${total}; bytes=${response.byteLength}`);
        throw new ShengqiaoFailure('shengqiao_audio', 200, true);
      }
      completed += chunk.length;
      if (this.onAudio === null) parts.push(pcm);
      else this.deliverPcm(pcm, voice.sampleRate, first, completed / total);
      first = false;
    }
    return this.onAudio === null ? shengqiaoWave(concatPcm(parts, voice.sampleRate, 80), voice.sampleRate) : new ArrayBuffer(0);
  }

  private async huawei(text: string, voice: ShengqiaoVoice): Promise<ArrayBuffer> {
    this.check();
    const chunks = splitForTts(text, 60, 80);
    const total = chunks.reduce((length: number, chunk: string): number => length + chunk.length, 0);
    let completed = 0;
    const parts: Uint8Array[] = [];
    let first = true;
    for (const chunk of chunks) {
      const pcm = await this.huaweiChunk(chunk, voice, 0);
      completed += chunk.length;
      if (this.onAudio === null) parts.push(pcm);
      else this.deliverPcm(pcm, voice.sampleRate, first, completed / total);
      first = false;
    }
    return this.onAudio === null ? shengqiaoWave(concatPcm(parts, voice.sampleRate, 80), voice.sampleRate) : new ArrayBuffer(0);
  }

  private async huaweiChunk(text: string, voice: ShengqiaoVoice, depth: number): Promise<Uint8Array> {
    this.check();
    const service = ShengqiaoTtsService.instance;
    const now = new Date();
    const pad = (value: number): string => value.toString().padStart(2, '0');
    const timestamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}` +
      `${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
    const headers: Record<string, string> = { 'Content-Type': 'application/json; charset=UTF-8',
      'x-country': 'CN', 'x-traceId': service.deviceId.replace('uuid#', '') + '1', 'x-appId': '101', 'x-support-utc': '1',
      'x-appVer': '90551300', 'timestamp': timestamp, 'User-Agent': 'hwread' };
    const response = await this.authorizedRequest('huawei', (token: string): Promise<string | ArrayBuffer> => {
      const body = JSON.stringify(new ShengqiaoHuaweiBody(token, text, voice, service.deviceId, timestamp));
      return this.request(ShengqiaoPluginService.instance.secret(1), body, headers, true);
    });
    if (!(response instanceof ArrayBuffer)) throw new ShengqiaoFailure('shengqiao_audio');
    const data = new Uint8Array(response);
    if (data[0] === 0x7B) {
      const json = util.TextDecoder.create('utf-8').decodeToString(data);
      const code = /"(?:resultCode|errorCode|rtnCode|code)"\s*:\s*"?([A-Za-z0-9_.-]+)"?/.exec(json);
      DiagnosticLogService.info('tts.shengqiao.business.failed',
        `channel=huawei; code=${code === null ? 'unreported' : code[1]}; chars=${text.length}; bytes=${response.byteLength}`);
      throw new ShengqiaoFailure('shengqiao_audio', 200, true);
    }
    const parsed = parseContainerInfo(data, voice.sampleRate);
    const expectedBytes = text.length * voice.sampleRate * 0.12 * 2;
    if (parsed.hasMp3 && (parsed.pcm === null || parsed.pcm.length < expectedBytes)) {
      DiagnosticLogService.info('tts.shengqiao.audio.mixed',
        `channel=huawei; chars=${text.length}; depth=${depth}; pcmBytes=${parsed.pcm?.length ?? 0}; bytes=${response.byteLength}`);
      if (depth >= 2 || text.length < 2) throw new ShengqiaoFailure('shengqiao_audio', 200, true);
      const middle = Math.floor(text.length / 2);
      let cut = -1;
      for (const punctuation of '。！？；，、') {
        const index = text.lastIndexOf(punctuation, middle);
        if (index >= 4 && index < text.length - 4) { cut = index; break; }
      }
      if (cut < 0) cut = middle - 1;
      const left = await this.huaweiChunk(text.substring(0, cut + 1), voice, depth + 1);
      const right = await this.huaweiChunk(text.substring(cut + 1), voice, depth + 1);
      return concatPcm([left, right], voice.sampleRate, 120);
    }
    if (parsed.pcm === null || parsed.pcm.length === 0) {
      DiagnosticLogService.info('tts.shengqiao.audio.empty',
        `channel=huawei; chars=${text.length}; bytes=${response.byteLength}`);
      throw new ShengqiaoFailure('shengqiao_audio', 200, true);
    }
    return parsed.pcm;
  }

  private async edge(text: string, voice: ShengqiaoVoice): Promise<ArrayBuffer> {
    const service = ShengqiaoTtsService.instance;
    let token = await service.edgeToken();
    try { return await this.edgeRequest(text, voice, token); }
    catch (error) {
      this.check();
      if (!(error instanceof ShengqiaoFailure)) throw new ShengqiaoFailure('shengqiao_network');
      if ((error.status !== 401 && error.status !== 403) || this.audioBytes > 0) throw error;
      service.rejectToken('edge', token.t);
      token = await service.edgeToken();
      this.check();
      return await this.edgeRequest(text, voice, token);
    }
  }

  private async edgeRequest(text: string, voice: ShengqiaoVoice, token: ShengqiaoEdgeToken): Promise<ArrayBuffer> {
    this.check();
    const escaped = text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&apos;');
    const content = voice.style ? `<mstts:express-as style="${voice.style}">${escaped}</mstts:express-as>` : escaped;
    const ssml = '<speak xmlns="http://www.w3.org/2001/10/synthesis" xmlns:mstts="http://www.w3.org/2001/mstts" ' +
      `version="1.0" xml:lang="zh-CN"><voice name="${voice.sid}" ` +
      `parameters="enhancePronunciation=true;temperature=0.7">${content}</voice></speak>`;
    const headers: Record<string, string> = { 'Authorization': 'Bearer ' + token.t,
      'Content-Type': 'application/ssml+xml', 'User-Agent': 'okhttp/4.5.0', 'Connection': 'close',
      'X-Microsoft-OutputFormat': 'audio-48khz-192kbitrate-mono-mp3' };
    const endpoint = `https://${token.r}.tts.speech.microsoft.com/cognitiveservices/v1`;
    if (this.onAudio !== null) {
      await this.streamMp3(endpoint, ssml, headers);
      return new ArrayBuffer(0);
    }
    const response = await this.request(endpoint, ssml, headers, true, http.HttpProtocol.HTTP1_1);
    if (!(response instanceof ArrayBuffer)) throw new ShengqiaoFailure('shengqiao_audio');
    if (response.byteLength === 0) throw new ShengqiaoFailure('shengqiao_audio', 200, true);
    return response;
  }

  private async streamMp3(url: string, body: string, headers: Record<string, string>): Promise<void> {
    this.check();
    const request = http.createHttp();
    this.requests.add(request);
    let idleTimer = -1;
    let totalTimer = -1;
    let settled = false;
    try {
      await new Promise<void>((resolve, reject): void => {
        let status = -1;
        let ended = false;
        let bytes = 0;
        let audioBody = false;
        const pending: ArrayBuffer[] = [];
        const head = new Uint8Array(3);
        let headLength = 0;
        const fail = (error: ShengqiaoFailure, reason: string = 'request', cause?: Error): void => {
          if (settled) return;
          if (!this.cancelled) {
            DiagnosticLogService.failure('tts.shengqiao.transfer', cause ?? error,
              `reason=${reason}; failure=${error.reason}; status=${status}; bytes=${bytes}; ended=${ended}; ` +
              `timeoutSeconds=${this.timeoutSeconds}`);
          }
          settled = true;
          reject(error);
        };
        const deliver = (): void => {
          if (status >= 0 && status !== 200) return;
          if (!audioBody && status !== 200) return;
          for (const chunk of pending) {
            this.onAudio?.(chunk, 0, 0);
            this.audioBytes += chunk.byteLength;
          }
          pending.length = 0;
        };
        const finish = (): void => {
          if (settled || !ended || status < 0) return;
          if (status !== 200) { fail(new ShengqiaoFailure('shengqiao_http', status), 'http-status'); return; }
          if (bytes === 0) { fail(new ShengqiaoFailure('shengqiao_audio', 200, true), 'empty-audio'); return; }
          try { deliver(); } catch (error) { fail(new ShengqiaoFailure('shengqiao_audio'), 'stream-feed', error); return; }
          settled = true;
          resolve();
        };
        const resetIdle = (): void => {
          if (idleTimer >= 0) clearTimeout(idleTimer);
          idleTimer = setTimeout((): void => fail(new ShengqiaoFailure('shengqiao_network'), 'idle-timeout'), this.timeoutSeconds * 1000);
        };
        this.rejectStream = fail;
        resetIdle();
        totalTimer = setTimeout((): void => fail(new ShengqiaoFailure('shengqiao_network'), 'transfer-timeout'),
          Math.min(480000, this.timeoutSeconds * 4000));
        request.on('dataReceive', (chunk: ArrayBuffer): void => {
          if (settled || chunk.byteLength === 0) return;
          bytes += chunk.byteLength;
          if (bytes > 8 * 1024 * 1024) { fail(new ShengqiaoFailure('shengqiao_audio'), 'audio-limit'); return; }
          const count = Math.min(3 - headLength, chunk.byteLength);
          head.set(new Uint8Array(chunk, 0, count), headLength);
          headLength += count;
          if (headLength === 3) audioBody = (head[0] === 73 && head[1] === 68 && head[2] === 51) ||
            (head[0] === 255 && (head[1] & 224) === 224);
          pending.push(chunk);
          try { deliver(); } catch (error) { fail(new ShengqiaoFailure('shengqiao_audio'), 'stream-feed', error); return; }
          resetIdle();
        });
        request.on('dataEnd', (): void => { ended = true; finish(); });
        const options: http.HttpRequestOptions = { method: http.RequestMethod.POST, extraData: body, header: headers,
          usingCache: false, usingProtocol: http.HttpProtocol.HTTP1_1, connectTimeout: this.timeoutSeconds * 1000,
          readTimeout: Math.min(480000, this.timeoutSeconds * 4000) };
        request.requestInStream(url, options).then((code: number): void => {
          status = code;
          finish();
        }, (error: Error): void => fail(new ShengqiaoFailure('shengqiao_network'), 'request-error', error));
      });
      this.check();
    } finally {
      settled = true;
      this.rejectStream = null;
      if (idleTimer >= 0) clearTimeout(idleTimer);
      if (totalTimer >= 0) clearTimeout(totalTimer);
      this.requests.delete(request);
      request.destroy();
    }
  }
}

class ShengqiaoHuaweiUser {
  accessToken: string;
  accountType: number = 0;
  rcmMode: number = 1;
  userId: string = '1';
  constructor(token: string) { this.accessToken = token; }
}
class ShengqiaoHuaweiConfig {
  volume: number = 200;
  outputEncoderFormat: number = 0;
  pitch: number = 100;
  type: number = 2;
  sampleRate: number;
  speed: number = 116;
  playSpeed: string = '1.0';
  constructor(rate: number) { this.sampleRate = rate; }
}
class ShengqiaoCoordinate { spChapterId: string = ''; dompos: string = ''; chapterFilePath: string = ''; bookId: string = ''; }
class ShengqiaoHuaweiData {
  config: ShengqiaoHuaweiConfig;
  coordinate: ShengqiaoCoordinate = new ShengqiaoCoordinate();
  speakerId: string;
  text: string;
  constructor(text: string, voice: ShengqiaoVoice) {
    this.config = new ShengqiaoHuaweiConfig(voice.sampleRate); this.speakerId = voice.sid; this.text = text;
  }
}
class ShengqiaoHuaweiApp {
  appId: string = '101'; appVer: string = '90551300'; beId: string = '10010001';
  country: string = 'CN'; i18n: string = 'zh_CN'; packageName: string = 'com.huawei.hwread.dz';
}
class ShengqiaoHuaweiDevice {
  deviceId: string; uuid: string; deviceIdType: string = '11'; emuiVer: string = '0';
  handsetManufacturer: string = 'HUAWEI'; hansetBrand: string = 'HUAWEI'; romVer: string = 'V417IR release-keys';
  terminalType: string = 'DCO-AL00';
  constructor(id: string) { this.deviceId = id; this.uuid = id; }
}
class ShengqiaoHuaweiBody {
  userInfo: ShengqiaoHuaweiUser;
  data: ShengqiaoHuaweiData;
  reqTimestamp: string;
  appInfo: ShengqiaoHuaweiApp = new ShengqiaoHuaweiApp();
  deviceInfo: ShengqiaoHuaweiDevice;
  constructor(token: string, text: string, voice: ShengqiaoVoice, id: string, timestamp: string) {
    this.userInfo = new ShengqiaoHuaweiUser(token); this.data = new ShengqiaoHuaweiData(text, voice);
    this.deviceInfo = new ShengqiaoHuaweiDevice(id); this.reqTimestamp = timestamp;
  }
}

/** 华为令牌续期与微软换票沿用声桥协议，播放倍速由现有播放器处理。 */
export class ShengqiaoTtsService {
  static readonly instance: ShengqiaoTtsService = new ShengqiaoTtsService();
  static readonly REDIRECT: string = 'http://localhost:9382/callback';
  readonly deviceId: string = 'uuid#' + util.generateRandomUUID(false).replace(/-/g, '');
  private access: string = '';
  private accessExpires: number = 0;
  private credentialUsed: string = '';
  private huaweiPending: Promise<string> | null = null;
  private edgeAccess: ShengqiaoEdgeToken | null = null;
  private edgeExpires: number = 0;
  private edgePending: Promise<ShengqiaoEdgeToken> | null = null;
  private celiaAccess: string = '';
  private celiaExpires: number = 0;
  private celiaPending: Promise<string> | null = null;
  private playbackActive: boolean = false;
  private edgeRefreshTimer: number = -1;
  private oauthState: string = '';

  authorizationUrl(): string {
    this.oauthState = util.generateRandomUUID(false);
    return 'https://oauth-login.cloud.huawei.com/oauth2/v3/authorize?client_id=' +
      encodeURIComponent(ShengqiaoPluginService.instance.secret(3)) + '&response_type=code&redirect_uri=' +
      encodeURIComponent(ShengqiaoTtsService.REDIRECT) + '&scope=openid%20profile&access_type=offline&state=' + this.oauthState;
  }

  async completeAuthorization(callback: string): Promise<void> {
    const callbackUrl = url.URL.parseURL(callback);
    const code = callbackUrl.params.get('code');
    if (!code || callbackUrl.params.get('state') !== this.oauthState) throw new ShengqiaoFailure('shengqiao_login_failed');
    await this.tokenRequest('grant_type=authorization_code&code=' + encodeURIComponent(code) +
      '&redirect_uri=' + encodeURIComponent(ShengqiaoTtsService.REDIRECT));
    this.oauthState = '';
  }

  private async tokenRequest(grant: string, refreshCredential: string = ''): Promise<string> {
    const plugin = ShengqiaoPluginService.instance;
    const body = grant + '&client_id=' + encodeURIComponent(plugin.secret(3)) + '&client_secret=' + encodeURIComponent(plugin.secret(0));
    const headers: Record<string, string> = { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8', 'User-Agent': 'Mozilla/5.0' };
    const raw = await new ShengqiaoSynthesis().request(plugin.secret(2), body, headers, false);
    if (typeof raw !== 'string') throw new ShengqiaoFailure('shengqiao_login_failed');
    const token: ShengqiaoTokenReply = JSON.parse(raw);
    const refresh = token.refresh_token || refreshCredential;
    if (!token.access_token || !refresh) throw new ShengqiaoFailure('shengqiao_login_failed');
    if (token.refresh_token) await plugin.saveCredential(token.refresh_token);
    this.access = token.access_token;
    this.credentialUsed = refresh;
    this.accessExpires = Date.now() + Number(token.expires_in) * 1000;
    return this.access;
  }

  async huaweiToken(): Promise<string> {
    const credential = ShengqiaoPluginService.instance.refreshCredential();
    if (!credential) throw new ShengqiaoFailure('shengqiao_login_required');
    if (this.credentialUsed === credential && this.access && Date.now() < this.accessExpires - 300000) return this.access;
    if (this.huaweiPending === null) this.huaweiPending = this.tokenRequest('grant_type=refresh_token&refresh_token=' + encodeURIComponent(credential), credential);
    try { return await this.huaweiPending; }
    finally { this.huaweiPending = null; }
  }

  async celiaToken(): Promise<string> {
    if (this.celiaAccess && Date.now() < this.celiaExpires) return this.celiaAccess;
    if (this.celiaPending === null) this.celiaPending = this.fetchCeliaToken();
    try { return await this.celiaPending; }
    finally { this.celiaPending = null; }
  }

  private async fetchCeliaToken(): Promise<string> {
    const plugin = ShengqiaoPluginService.instance;
    const body = new ShengqiaoCeliaApp(plugin.secret(5), plugin.secret(6));
    const raw = await new ShengqiaoSynthesis().request(ShengqiaoCeliaProtocol.host + '/auth/v3/generateToken',
      ShengqiaoCeliaProtocol.multipart(JSON.stringify(body)), ShengqiaoCeliaProtocol.headers('generateToken', ''), false);
    if (typeof raw !== 'string') throw new ShengqiaoFailure('shengqiao_login_failed');
    const token = /"accessToken"\s*:\s*"([^"]+)"/.exec(raw);
    if (token === null) throw new ShengqiaoFailure('shengqiao_login_failed');
    this.celiaAccess = token[1];
    this.celiaExpires = Date.now() + 12 * 60 * 60 * 1000;
    return this.celiaAccess;
  }

  async edgeToken(refresh: boolean = false): Promise<ShengqiaoEdgeToken> {
    if (!refresh && this.edgeAccess !== null && Date.now() < this.edgeExpires) return this.edgeAccess;
    if (this.edgePending === null) this.edgePending = this.fetchEdgeToken();
    try { return await this.edgePending; }
    finally { this.edgePending = null; }
  }

  rejectToken(channel: string, token: string): void {
    if (channel === 'edge' && this.edgeAccess?.t === token) this.edgeExpires = 0;
    else if (channel === 'huawei' && this.access === token) this.accessExpires = 0;
    else if (channel === 'celia' && this.celiaAccess === token) this.celiaExpires = 0;
    DiagnosticLogService.info('tts.shengqiao.token.reject', `channel=${channel}`);
  }

  setPlaybackActive(active: boolean, modelId: string = ''): void {
    this.playbackActive = active && ShengqiaoPluginService.instance.voice(modelId)?.channel === 'edge';
    if (this.edgeRefreshTimer >= 0) clearTimeout(this.edgeRefreshTimer);
    this.edgeRefreshTimer = -1;
    if (this.playbackActive && this.edgeAccess !== null) this.scheduleEdgeRefresh();
  }

  private scheduleEdgeRefresh(): void {
    if (!this.playbackActive) return;
    if (this.edgeRefreshTimer >= 0) clearTimeout(this.edgeRefreshTimer);
    this.edgeRefreshTimer = setTimeout((): void => {
      this.edgeRefreshTimer = -1;
      if (!this.playbackActive) return;
      this.edgeToken(true).then((): void => {
        DiagnosticLogService.info('tts.shengqiao.token.renewed', 'channel=edge');
      }).catch((): void => {
        DiagnosticLogService.info('tts.shengqiao.token.renew.failed', 'channel=edge');
      });
    }, Math.max(1000, this.edgeExpires - Date.now() - 60000));
  }

  private async fetchEdgeToken(): Promise<ShengqiaoEdgeToken> {
    const url = 'https://dev.microsofttranslator.com/apps/endpoint?api-version=1.0';
    const id = util.generateRandomUUID(false).replace(/-/g, '');
    const date = new Date().toUTCString();
    const message = ('MSTranslatorAndroidApp' + encodeURIComponent(url.split('://')[1]) + date + id).toLowerCase();
    const generator = cryptoFramework.createSymKeyGenerator('HMAC');
    const key = await generator.convertKey({ data: new util.Base64Helper().decodeSync(ShengqiaoPluginService.instance.secret(4)) });
    const signer = cryptoFramework.createMac('SHA256');
    await signer.init(key);
    await signer.update({ data: new util.TextEncoder().encodeInto(message) });
    const signature = new util.Base64Helper().encodeToStringSync((await signer.doFinal()).data);
    const headers: Record<string, string> = { 'Accept-Language': 'zh-Hans', 'X-ClientVersion': '4.0.530a 5fe1dc6c',
      'X-UserId': id, 'X-HomeGeographicRegion': 'zh-Hans-CN', 'X-ClientTraceId': id,
      'X-MT-Signature': `MSTranslatorAndroidApp::${signature}::${date}::${id}`, 'User-Agent': 'okhttp/4.5.0',
      'Content-Type': 'application/json; charset=utf-8' };
    const raw = await new ShengqiaoSynthesis().request(url, '{}', headers, false);
    if (typeof raw !== 'string') throw new ShengqiaoFailure('shengqiao_login_failed');
    const token: ShengqiaoEdgeToken = JSON.parse(raw);
    if (!token.t || !token.r) throw new ShengqiaoFailure('shengqiao_login_failed');
    this.edgeAccess = token; this.edgeExpires = Date.now() + 8 * 60 * 1000;
    this.scheduleEdgeRefresh();
    return token;
  }

  static errorMessage(error: Error): ResourceStr {
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_http') return $r('app.string.shengqiao_http', error.status);
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_login_failed') return $r('app.string.shengqiao_login_failed');
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_network') return $r('app.string.tts_error_network');
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_login_required') return $r('app.string.shengqiao_login_required');
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_enable_required') return $r('app.string.shengqiao_enable_required');
    if (error instanceof ShengqiaoFailure && error.reason === 'shengqiao_audio') return $r('app.string.shengqiao_audio_error');
    return $r('app.string.shengqiao_operation_failed');
  }
}
