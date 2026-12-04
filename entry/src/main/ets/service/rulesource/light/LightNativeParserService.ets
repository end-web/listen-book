import { AppLocale } from '../../../utils/AppLocale';
import { taskpool } from '@kit.ArkTS';
import { parseNativeRule } from './LightNativeParserWorker';

/** Bounded queue; parsing owns no application state and never falls back to the UI thread. */
export class LightNativeParserService {
  private static active: number = 0;
  private static waiters: Array<() => void> = [];
  private static pending: number = 0;

  static async run(input: string, cancelled: () => boolean, priority: number): Promise<string> {
    if (cancelled()) throw new Error(AppLocale.text($r('app.string.localized_light_native_parser_service_001')));
    if (input.length > 8 * 1024 * 1024) throw new Error(AppLocale.text($r('app.string.localized_light_native_parser_service_002')));
    if (LightNativeParserService.pending >= 16) throw new Error(AppLocale.text($r('app.string.localized_light_native_parser_service_003')));
    LightNativeParserService.pending++;
    await LightNativeParserService.acquire();
    try {
      if (cancelled()) throw new Error(AppLocale.text($r('app.string.localized_light_native_parser_service_001')));
      const result = String(await taskpool.execute(new taskpool.Task(parseNativeRule, input),
        priority === 2 ? taskpool.Priority.HIGH : taskpool.Priority.LOW));
      if (cancelled()) throw new Error(AppLocale.text($r('app.string.localized_light_native_parser_service_001')));
      return result;
    } finally {
      LightNativeParserService.pending--;
      const next = LightNativeParserService.waiters.shift();
      if (next !== undefined) next();
      else LightNativeParserService.active--;
    }
  }

  private static async acquire(): Promise<void> {
    if (LightNativeParserService.active < 2) {
      LightNativeParserService.active++;
      return;
    }
    await new Promise<void>((resolve: () => void): void => {
      LightNativeParserService.waiters.push(resolve);
    });
  }
}
