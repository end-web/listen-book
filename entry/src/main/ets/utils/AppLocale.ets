import { application } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';

/** 业务文案通过系统资源管理器按应用语言解析。 */
export class AppLocale {
  private static manager: resourceManager.ResourceManager | null = null;
  private static language: string | undefined = undefined;
  private static strings: Map<number, string> = new Map<number, string>();
  private static errors: Map<string, string> = new Map<string, string>();

  /** 按当前生效语言复用固定文案，语言变化后重新解析。 */
  static updateLanguage(language: string | undefined): void {
    if (language !== undefined && language !== AppLocale.language) {
      AppLocale.language = language;
      AppLocale.manager = null;
      AppLocale.strings.clear();
      AppLocale.errors.clear();
    }
  }

  private static resources(): resourceManager.ResourceManager {
    if (AppLocale.manager === null) {
      AppLocale.manager = application.getApplicationContext().createModuleContext('entry').resourceManager;
    }
    return AppLocale.manager;
  }

  static text(resource: Resource, ...args: Array<string | number>): string {
    if (args.length > 0) {
      return AppLocale.resources().getStringSync(resource.id, ...args);
    }
    const cached: string | undefined = AppLocale.strings.get(resource.id);
    if (cached !== undefined) return cached;
    const text: string = AppLocale.resources().getStringSync(resource.id);
    AppLocale.strings.set(resource.id, text);
    return text;
  }

  /** Worker 返回资源名，由主线程解析为所选语言。 */
  static error(message: string): string {
    if (message.startsWith('localized_worker_')) {
      const cached: string | undefined = AppLocale.errors.get(message);
      if (cached !== undefined) return cached;
      const text: string = AppLocale.resources().getStringByNameSync(message);
      AppLocale.errors.set(message, text);
      return text;
    }
    return message;
  }
}
