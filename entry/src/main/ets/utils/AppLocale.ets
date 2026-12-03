import { application } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';

/** 业务文案通过系统资源管理器按应用语言解析。 */
export class AppLocale {
  private static manager: resourceManager.ResourceManager | null = null;

  private static resources(): resourceManager.ResourceManager {
    if (AppLocale.manager === null) {
      AppLocale.manager = application.getApplicationContext().createModuleContext('entry').resourceManager;
    }
    return AppLocale.manager;
  }

  static text(resource: Resource, ...args: Array<string | number>): string {
    return AppLocale.resources().getStringSync(resource.id, ...args);
  }

  /** Worker 返回资源名，由主线程解析为所选语言。 */
  static error(message: string): string {
    return message.startsWith('localized_worker_')
      ? AppLocale.resources().getStringByNameSync(message) : message;
  }
}
