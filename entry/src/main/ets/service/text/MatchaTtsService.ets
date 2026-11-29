import { worker, MessageEvents } from '@kit.ArkTS';
import { MatchaWorkerRequest, MatchaWorkerResponse } from '../../model/MatchaWorkerMessage';
import { MatchaModelService } from './MatchaModelService';

/** 依次合成朗读与预读片段，复用最近三个音色的模型 Worker。 */
export class MatchaTtsService {
  static readonly instance: MatchaTtsService = new MatchaTtsService();
  private static readonly MODEL_CAPACITY: number = 3;
  private hosts: Map<string, worker.ThreadWorker> = new Map<string, worker.ThreadWorker>();
  private chain: Promise<void> = Promise.resolve();

  synthesize(modelId: string, text: string, cancelled: () => boolean): Promise<MatchaWorkerResponse> {
    const task = this.chain.then(async (): Promise<MatchaWorkerResponse> => {
      if (cancelled()) throw new Error('TTS cancelled');
      const directory = MatchaModelService.instance.directory(modelId);
      const host = await this.acquireHost(modelId);
      if (cancelled()) throw new Error('TTS cancelled');
      const result = await new Promise<MatchaWorkerResponse>((resolve, reject): void => {
        host.onmessage = (event: MessageEvents): void => {
          const response: MatchaWorkerResponse = event.data;
          if (response.error) reject(new Error(response.error));
          else resolve(response);
        };
        host.onerror = (): void => { reject(new Error('matcha_synthesis_failed')); };
        host.onexit = (): void => {
          if (this.hosts.get(modelId) === host) this.hosts.delete(modelId);
          reject(new Error('matcha_worker_closed'));
        };
        const request = new MatchaWorkerRequest();
        request.directory = directory; request.text = text;
        host.postMessage(request);
      });
      if (cancelled()) throw new Error('TTS cancelled');
      return result;
    });
    this.chain = task.then((): void => {}, (): void => {});
    return task;
  }

  private async acquireHost(modelId: string): Promise<worker.ThreadWorker> {
    const cached = this.hosts.get(modelId);
    if (cached !== undefined) {
      this.hosts.delete(modelId);
      this.hosts.set(modelId, cached);
      return cached;
    }
    if (this.hosts.size >= MatchaTtsService.MODEL_CAPACITY) {
      for (const oldestId of this.hosts.keys()) {
        await this.closeHost(oldestId);
        break;
      }
    }
    const host = new worker.ThreadWorker('entry/ets/workers/MatchaTtsWorker.ets', { name: 'MatchaTts' });
    this.hosts.set(modelId, host);
    return host;
  }

  release(): Promise<void> {
    const task = this.chain.then(async (): Promise<void> => {
      for (const modelId of this.hosts.keys()) await this.closeHost(modelId);
    });
    this.chain = task.then((): void => {}, (): void => {});
    return task;
  }

  private closeHost(modelId: string): Promise<void> {
    const host = this.hosts.get(modelId);
    this.hosts.delete(modelId);
    if (host === undefined) return Promise.resolve();
    return new Promise<void>((resolve, reject): void => {
      host.onexit = (): void => resolve();
      host.onerror = (): void => reject(new Error('matcha_worker_closed'));
      const request = new MatchaWorkerRequest();
      request.shutdown = true;
      host.postMessage(request);
    });
  }
}

export class MatchaSynthesis {
  private cancelled: boolean = false;
  cancel(): void { this.cancelled = true; }

  synthesize(modelId: string, text: string): Promise<MatchaWorkerResponse> {
    return MatchaTtsService.instance.synthesize(modelId, text, (): boolean => this.cancelled);
  }
}
