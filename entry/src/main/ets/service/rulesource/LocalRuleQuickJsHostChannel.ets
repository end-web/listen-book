import { AppLocale } from '../../utils/AppLocale';
import { taskpool, util } from '@kit.ArkTS';
import { waitRuleHostReply, notifyRuleHostReply } from 'libhsda_core.so';

/** JSON-only mailbox for one bounded task. Never shared with another source or execution. */
export class LocalRuleQuickJsHostReply {
  value: string = 'null';
  error: string = '';
}

export class LocalRuleQuickJsHostChannel {
  readonly control: Int32Array = new Int32Array(new SharedArrayBuffer(16));
  readonly response: Uint8Array = new Uint8Array(new SharedArrayBuffer(8 * 1024 * 1024));
  error: string = '';
  private closed: boolean = false;
  private busy: boolean = false;
  private startedAt: number = Date.now();
  private handler: (name: string, payload: string) => Promise<string>;
  private check: () => void;

  constructor(handler: (name: string, payload: string) => Promise<string>, check: () => void) {
    this.handler = handler;
    this.check = check;
  }

  tick(): void {
    if (this.closed) return;
    try {
      if (Date.now() - this.startedAt >= 16 * 60 * 1000) throw new Error(AppLocale.text($r('app.string.localized_local_rule_quick_js_host_channel_001')));
      this.check();
    } catch (error) {
      this.error = error instanceof Error ? error.message : AppLocale.text($r('app.string.localized_light_source_sandbox_003'));
      this.close();
    }
  }

  async answer(sequence: number, name: string, payload: string): Promise<void> {
    this.tick();
    if (this.closed) return;
    if (this.busy || sequence !== Atomics.load(this.control, 3) || name.length > 128 ||
      payload.length > 4 * 1024 * 1024) {
      this.error = AppLocale.text($r('app.string.localized_local_rule_quick_js_host_channel_002'));
      this.close();
      return;
    }
    this.busy = true;
    const reply = new LocalRuleQuickJsHostReply();
    try {
      reply.value = await this.handler(name, payload);
    } catch (error) {
      reply.error = error instanceof Error ? error.message : AppLocale.text($r('app.string.localized_local_rule_quick_js_host_channel_003'));
    }
    this.busy = false;
    this.tick();
    if (this.closed) return;
    const encoded = new util.TextEncoder().encodeInto(JSON.stringify(reply));
    if (encoded.length > this.response.length) {
      this.error = AppLocale.text($r('app.string.localized_local_rule_quick_js_host_channel_004'));
      this.close();
      return;
    }
    this.response.set(encoded);
    Atomics.store(this.control, 2, encoded.length);
    Atomics.store(this.control, 1, 1);
    notifyRuleHostReply();
  }

  close(): void {
    this.closed = true;
    Atomics.store(this.control, 0, 1);
    notifyRuleHostReply();
  }

  /** The taskpool worker resumes when a reply or cancellation is published. */
  static call(control: Int32Array, response: Uint8Array, name: string, payload: string): string {
    if (Atomics.load(control, 0) !== 0) throw new Error('localized_worker_002');
    Atomics.store(control, 1, 0);
    const sequence = Atomics.add(control, 3, 1) + 1;
    taskpool.Task.sendData(sequence, name, payload);
    const startedAt = Date.now();
    while (Atomics.load(control, 1) === 0) {
      const remainingMs = 15 * 60 * 1000 - (Date.now() - startedAt);
      if (Atomics.load(control, 0) !== 0 || remainingMs <= 0) {
        Atomics.store(control, 0, 1);
        throw new Error('localized_worker_003');
      }
      waitRuleHostReply(control, remainingMs);
    }
    if (Atomics.load(control, 0) !== 0) throw new Error('localized_worker_002');
    const length = Atomics.load(control, 2);
    if (length < 0 || length > response.length) throw new Error('localized_worker_004');
    return util.TextDecoder.create('utf-8').decodeToString(response.subarray(0, length));
  }
}
