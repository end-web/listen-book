import { worker, MessageEvents } from '@kit.ArkTS';
import { MatchaWorkerRequest, MatchaWorkerResponse } from '../../model/MatchaWorkerMessage';
import { MatchaModelService } from './MatchaModelService';

/** 依次合成当前朗读与预读片段，切换音色时释放前一个模型的 Worker。 */
export class MatchaTtsService {
  static readonly instance: MatchaTtsService = new MatchaTtsService();
  private host: worker.ThreadWorker | null = null;
  private modelId: string = '';
  private chain: Promise<void> = Promise.resolve();

  synthesize(modelId: string, text: string, cancelled: () => boolean): Promise<MatchaWorkerResponse> {
    const task = this.chain.then(async (): Promise<MatchaWorkerResponse> => {
      if (cancelled()) throw new Error('TTS cancelled');
      const directory = MatchaModelService.instance.directory(modelId);
      if (this.modelId !== modelId) await this.closeHost();
      if (cancelled()) throw new Error('TTS cancelled');
      if (this.host === null) {
        this.host = new worker.ThreadWorker('entry/ets/workers/MatchaTtsWorker.ets', { name: 'MatchaTts' });
        this.modelId = modelId;
      }
      const host = this.host;
      const result = await new Promise<MatchaWorkerResponse>((resolve, reject): void => {
        host.onmessage = (event: MessageEvents): void => {
          const response: MatchaWorkerResponse = event.data;
          if (response.error) reject(new Error(response.error));
          else resolve(response);
        };
        host.onerror = (): void => { reject(new Error('matcha_synthesis_failed')); };
        host.onexit = (): void => {
          if (this.host === host) { this.host = null; this.modelId = ''; }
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

  release(): Promise<void> {
    const task = this.chain.then((): Promise<void> => this.closeHost());
    this.chain = task.then((): void => {}, (): void => {});
    return task;
  }

  private closeHost(): Promise<void> {
    const host = this.host;
    this.host = null; this.modelId = '';
    if (host === null) return Promise.resolve();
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
