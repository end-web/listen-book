import { common } from '@kit.AbilityKit';
import { translateComicOffline, cancelComicOffline, releaseComicOffline } from 'libhsda_core.so';
import { ComicTranslationText } from '../model/ComicTranslation';
import { MembershipState } from '../model/MembershipState';
import { ComicTranslationModelService } from './ComicTranslationModelService';

/** 复用本地 Marian 模型，原生后台完成分词、生成和推理。 */
export class ComicOfflineTranslationService {
  static readonly MODEL: string = 'opus-four-directions-q8-v2';
  private static owner: Object | null = null;
  private static context: common.Context | null = null;
  private static serial: number = 0;
  private static busy: boolean = false;
  private static idleTimer: number = -1;

  static supported(): boolean { return canIUse('SystemCapability.AI.OCR.TextRecognition'); }

  static attach(owner: Object, context: common.Context): void {
    if (ComicOfflineTranslationService.busy && ComicOfflineTranslationService.owner !== null &&
      ComicOfflineTranslationService.owner !== owner) return;
    ComicOfflineTranslationService.owner = owner;
    ComicOfflineTranslationService.context = context;
  }

  static detach(owner: Object): void {
    if (ComicOfflineTranslationService.owner !== owner) return;
    ComicOfflineTranslationService.owner = null;
    ComicOfflineTranslationService.context = null;
    if (ComicOfflineTranslationService.busy) cancelComicOffline(ComicOfflineTranslationService.serial);
    else ComicOfflineTranslationService.releaseModels();
  }

  private static releaseModels(): void {
    clearTimeout(ComicOfflineTranslationService.idleTimer);
    ComicOfflineTranslationService.idleTimer = -1;
    releaseComicOffline().catch((): void => {});
  }

  static validateDirection(direction: string): void {
    if (!['ja-zh', 'ko-zh', 'en-zh', 'zh-en'].includes(direction)) throw new Error('comic_offline_language');
  }

  static async translate(items: ComicTranslationText[], direction: string,
    isActive: () => boolean): Promise<ComicTranslationText[]> {
    const active = (): boolean => isActive() && MembershipState.current.hasAccess;
    ComicOfflineTranslationService.validateDirection(direction);
    if (!active()) throw new Error('comic_ai_cancelled');
    if (ComicOfflineTranslationService.busy) throw new Error('comic_offline_busy');
    if (items.length > 128 || items.some((item: ComicTranslationText): boolean => item.text.length > 2000) ||
      items.reduce((sum: number, item: ComicTranslationText): number => sum + item.text.length, 0) > 16000) {
      throw new Error('comic_ai_translate_too_large');
    }
    ComicOfflineTranslationService.busy = true;
    clearTimeout(ComicOfflineTranslationService.idleTimer);
    ComicOfflineTranslationService.idleTimer = -1;
    const id = ++ComicOfflineTranslationService.serial;
    let timer: number = -1;
    let completed = false;
    let cancellation = '';
    try {
      const readyDeadline = Date.now() + 10000;
      while (ComicOfflineTranslationService.context === null && Date.now() < readyDeadline && active()) {
        await new Promise<void>((resolve): void => { setTimeout(resolve, 100); });
      }
      if (!active()) throw new Error('comic_ai_cancelled');
      const context = ComicOfflineTranslationService.context;
      const owner = ComicOfflineTranslationService.owner;
      if (context === null || owner === null) throw new Error('comic_offline_unavailable');
      const models: string[] = direction === 'ja-zh' ? ['ja-en', 'en-zh'] :
        direction === 'ko-zh' ? ['ko-en', 'en-zh'] : [direction];
      const directories = models.map((model: string): string => {
        const config = ComicTranslationModelService.localPath(context, `models/${model}/config.json`);
        if (!config) throw new Error('comic_offline_model_missing');
        return config.substring(0, config.lastIndexOf('/'));
      });
      const deadline = Date.now() + 180000;
      timer = setInterval((): void => {
        if (!active() || ComicOfflineTranslationService.owner !== owner) cancellation = 'comic_ai_cancelled';
        else if (Date.now() >= deadline) cancellation = 'comic_offline_timeout';
        if (cancellation) cancelComicOffline(id);
      }, 100);
      const texts: string[] = await translateComicOffline(id, directories, models,
        items.map((item: ComicTranslationText): string => item.text));
      if (!active() || ComicOfflineTranslationService.owner !== owner) throw new Error('comic_ai_cancelled');
      if (cancellation) throw new Error(cancellation);
      if (texts.length !== items.length || texts.some((text: string): boolean => !text.trim() || text.length > 2000)) {
        throw new Error('comic_ai_translate_invalid_response');
      }
      completed = true;
      return texts.map((text: string, index: number): ComicTranslationText => new ComicTranslationText(items[index].id, text));
    } catch (error) {
      if (cancellation) throw new Error(cancellation);
      throw error instanceof Error ? error : new Error('comic_offline_failed');
    } finally {
      clearInterval(timer);
      ComicOfflineTranslationService.busy = false;
      if (completed && ComicOfflineTranslationService.owner !== null) {
        ComicOfflineTranslationService.idleTimer = setTimeout((): void => {
          ComicOfflineTranslationService.releaseModels();
        }, 60000);
      } else ComicOfflineTranslationService.releaseModels();
    }
  }
}
