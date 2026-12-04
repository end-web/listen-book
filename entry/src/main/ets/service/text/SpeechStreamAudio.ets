import { audio } from '@kit.AudioKit';
import { systemDateTime } from '@kit.BasicServicesKit';
import { NativeSpeechStreamStatus, createSpeechStream, feedSpeechStream, finishSpeechStream,
  startSpeechStream, cancelSpeechStream, readSpeechPcm, speechStreamStatus } from 'libhsda_core.so';

export class SpeechAudioStream {
  private handle: Object = createSpeechStream();
  private bytes: number = 0;
  private pcmDuration: number = 0;
  private estimatedDuration: number = 0;
  cancelled: boolean = false;

  append(data: ArrayBuffer, sampleRate: number = 0, fraction: number = 0): void {
    if (this.cancelled) return;
    this.bytes += data.byteLength;
    if (this.bytes > 8 * 1024 * 1024) throw new Error('TTS audio budget exceeded');
    feedSpeechStream(this.handle, data, sampleRate);
    if (sampleRate > 0) {
      this.pcmDuration += data.byteLength * 1000 / (sampleRate * 2);
      if (fraction > 0) this.estimatedDuration = this.pcmDuration / fraction;
    }
  }

  finish(): void { if (!this.cancelled) finishSpeechStream(this.handle); }
  start(): void { if (!this.cancelled) startSpeechStream(this.handle); }
  status(): NativeSpeechStreamStatus {
    const value = speechStreamStatus(this.handle);
    if (value.duration === 0) value.duration = this.estimatedDuration;
    return value;
  }
  read(buffer: ArrayBuffer): number { return readSpeechPcm(this.handle, buffer); }
  cancel(): void { this.cancelled = true; cancelSpeechStream(this.handle); }
}

class SpeechOutputSpan {
  start: number;
  end: number;
  constructor(start: number, end: number) { this.start = start; this.end = end; }
}

class SpeechOutputSegment {
  stream: SpeechAudioStream;
  spans: SpeechOutputSpan[] = [];
  frames: number = 0;
  endFrame: number = 0;
  constructor(stream: SpeechAudioStream) { this.stream = stream; }

  append(start: number, frames: number): void {
    const previous = this.spans[this.spans.length - 1];
    if (previous !== undefined && previous.end === start) previous.end += frames;
    else this.spans.push(new SpeechOutputSpan(start, start + frames));
    this.frames += frames;
    this.endFrame = start + frames;
  }

  played(frame: number): number {
    let frames = 0;
    for (const span of this.spans) frames += Math.max(0, Math.min(frame, span.end) - span.start);
    return frames;
  }
}

/** Queue prepared speech into one renderer; progress follows audible speech frames. */
export class SpeechPcmOutput {
  private static readonly GAP_LIMIT_MS: number = 60000;
  private renderer: audio.AudioRenderer | null = null;
  private current: SpeechOutputSegment | null = null;
  private queued: SpeechOutputSegment[] = [];
  private segments: Map<SpeechAudioStream, SpeechOutputSegment> = new Map<SpeechAudioStream, SpeechOutputSegment>();
  private rate: number = 0;
  private channels: number = 0;
  private writtenFrames: number = 0;
  private renderedFrames: number = 0;
  private lastFrame: number = 0;
  private gapStarted: number = -1;
  private continuing: boolean = false;
  private speed: number = 1;
  private gain: number = 0;
  private reject: ((error: Error) => void) | null = null;
  private paused: boolean = false;
  private playbackControl: Promise<void> = Promise.resolve();

  setPaused(paused: boolean): Promise<void> {
    this.paused = paused;
    this.gapStarted = -1;
    return this.applyPlaybackState();
  }

  queue(stream: SpeechAudioStream): boolean {
    if (stream.cancelled) return false;
    if (this.segments.has(stream)) return true;
    const status = stream.status();
    if (this.renderer === null || status.rate !== this.rate || status.channels !== this.channels ||
      status.error.length > 0 || status.queued === 0) return false;
    const segment = new SpeechOutputSegment(stream);
    this.segments.set(stream, segment);
    this.queued.push(segment);
    return true;
  }

  private playedFrames(renderer: audio.AudioRenderer): number {
    if (renderer.state === audio.AudioState.STATE_PREPARED) return this.renderedFrames;
    const frame = renderer.getAudioTimestampInfoSync().framePos;
    this.renderedFrames += frame >= this.lastFrame ? frame - this.lastFrame : frame;
    this.lastFrame = frame;
    return this.renderedFrames;
  }

  private write(buffer: ArrayBuffer): audio.AudioDataCallbackResult {
    if (this.paused || !this.continuing) return audio.AudioDataCallbackResult.INVALID;
    const renderer = this.renderer;
    if (renderer === null) return audio.AudioDataCallbackResult.INVALID;
    const frameSize = this.channels * 2;
    while (this.queued.length > 0) {
      const segment = this.queued[0];
      if (segment.stream.cancelled) { this.queued.shift(); this.segments.delete(segment.stream); continue; }
      const used = segment.stream.read(buffer);
      if (used > 0) {
        segment.append(this.writtenFrames, used / frameSize);
        this.writtenFrames += buffer.byteLength / frameSize;
        this.gapStarted = -1;
        return audio.AudioDataCallbackResult.VALID;
      }
      const status = segment.stream.status();
      if (status.done && status.queued === 0) { this.queued.shift(); continue; }
      break;
    }
    const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    if (this.gapStarted < 0) this.gapStarted = now;
    if (now - this.gapStarted >= SpeechPcmOutput.GAP_LIMIT_MS) return audio.AudioDataCallbackResult.INVALID;
    const queuedFrames = this.writtenFrames - this.playedFrames(renderer);
    if (queuedFrames > this.rate * this.speed * 0.2) return audio.AudioDataCallbackResult.INVALID;
    new Uint8Array(buffer).fill(0);
    this.writtenFrames += buffer.byteLength / frameSize;
    return audio.AudioDataCallbackResult.VALID;
  }

  private applyPlaybackState(): Promise<void> {
    const renderer = this.renderer;
    this.playbackControl = this.playbackControl.catch((): void => {}).then(async (): Promise<void> => {
      if (renderer === null || renderer !== this.renderer) return;
      if (this.paused) {
        if (renderer.state === audio.AudioState.STATE_RUNNING) await renderer.pause();
      } else if (renderer.state === audio.AudioState.STATE_PREPARED ||
        renderer.state === audio.AudioState.STATE_PAUSED || renderer.state === audio.AudioState.STATE_STOPPED) {
        await renderer.start();
      }
    });
    return this.playbackControl;
  }

  setSpeed(speed: number): void {
    if (speed === this.speed) return;
    this.speed = speed;
    this.renderer?.setSpeed(speed);
  }

  async setGain(gain: number): Promise<void> {
    if (this.renderer !== null) await this.renderer.setLoudnessGain(gain);
    this.gain = gain;
  }

  private async acquire(rate: number, channels: number, onInterrupt: (event: audio.InterruptEvent) => void,
    onDevice: (event: audio.AudioStreamDeviceChangeInfo) => void): Promise<audio.AudioRenderer> {
    if (this.renderer !== null && this.rate === rate && this.channels === channels) return this.renderer;
    await this.releaseRenderer();
    const options: audio.AudioRendererOptions = {
      streamInfo: { samplingRate: rate, channels: channels,
        sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE, encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW },
      rendererInfo: { usage: audio.StreamUsage.STREAM_USAGE_AUDIOBOOK, rendererFlags: 0 }
    };
    const renderer = await audio.createAudioRenderer(options);
    this.renderer = renderer;
    this.rate = rate;
    this.channels = channels;
    this.writtenFrames = 0;
    this.renderedFrames = 0;
    this.lastFrame = 0;
    renderer.on('audioInterrupt', onInterrupt);
    renderer.on('outputDeviceChangeWithInfo', onDevice);
    renderer.on('writeData', (buffer: ArrayBuffer): audio.AudioDataCallbackResult => {
      return this.write(buffer);
    });
    renderer.setSpeed(this.speed);
    if (this.gain > 0) renderer.setLoudnessGain(this.gain).catch((): void => {});
    return renderer;
  }

  async play(stream: SpeechAudioStream, onStart: () => void,
    onProgress: ((position: number, duration: number) => void) | null,
    beforePlay: () => Promise<boolean>, onInterrupt: (event: audio.InterruptEvent) => void,
    onDevice: (event: audio.AudioStreamDeviceChangeInfo) => void,
    onBuffering: (buffering: boolean) => void): Promise<void> {
    stream.start();
    let timer = -1;
    let status = stream.status();
    while (status.rate === 0 || (status.queued === 0 && (this.segments.get(stream)?.frames ?? 0) === 0)) {
      if (stream.cancelled) throw new Error('TTS cancelled');
      if (status.error) throw new Error(status.error);
      if (status.done) throw new Error('TTS audio empty');
      await new Promise<void>((resolve): void => { setTimeout(resolve, 20); });
      status = stream.status();
    }
    if (!await beforePlay()) throw new Error('TTS focus cancelled');
    if (stream.cancelled) throw new Error('TTS cancelled');
    const renderer = await this.acquire(status.rate, status.channels, onInterrupt, onDevice);
    if (stream.cancelled) throw new Error('TTS cancelled');
    let segment = this.segments.get(stream);
    if (segment === undefined) {
      segment = new SpeechOutputSegment(stream);
      this.segments.set(stream, segment);
      this.queued.push(segment);
    }
    const playback = segment;
    this.current = playback;
    this.continuing = true;
    let started = false;
    let buffering = false;
    try {
      await this.applyPlaybackState();
      if (stream.cancelled) throw new Error('TTS cancelled');
      await new Promise<void>((resolve, reject): void => {
        this.reject = reject;
        const poll = (): void => {
          try {
            if (stream.cancelled) throw new Error('TTS cancelled');
            const status = stream.status();
            if (status.error) throw new Error(status.error);
            if (this.paused) {
              timer = setTimeout((): void => { poll(); }, 100);
              return;
            }
            const frame = this.playedFrames(renderer);
            const position = playback.played(frame);
            if (!started && position > 0) { started = true; onStart(); }
            if (started && status.duration > 0) onProgress?.(position * 1000 / status.rate, status.duration);
            const waiting = started && !status.done && position >= playback.frames;
            if (waiting !== buffering) { buffering = waiting; onBuffering(waiting); }
            if (status.done && status.queued === 0 && playback.frames > 0 && frame >= playback.endFrame) {
              onProgress?.(status.duration, status.duration);
              resolve();
              return;
            }
            timer = setTimeout((): void => { poll(); }, 20);
          } catch (error) { reject(error instanceof Error ? error : new Error(String(error))); }
        };
        poll();
      });
    } finally {
      if (timer >= 0) clearTimeout(timer);
      if (this.current === playback) this.current = null;
      this.segments.delete(stream);
      this.reject = null;
    }
  }

  cancel(): void {
    this.continuing = false;
    this.current?.stream.cancel();
    this.current = null;
    for (const segment of this.segments.values()) segment.stream.cancel();
    this.queued = [];
    this.segments.clear();
    this.gapStarted = -1;
    this.reject?.(new Error('TTS cancelled'));
  }

  private async releaseRenderer(): Promise<void> {
    const renderer = this.renderer;
    this.renderer = null;
    await this.playbackControl.catch((): void => {});
    if (renderer !== null) await renderer.release();
  }

  async release(): Promise<void> { this.cancel(); this.paused = false; await this.releaseRenderer(); }
}
