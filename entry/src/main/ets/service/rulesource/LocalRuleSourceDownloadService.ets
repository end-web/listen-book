import { AppLocale } from '../../utils/AppLocale';
import { common } from '@kit.AbilityKit';
import { request } from '@kit.BasicServicesKit';
import { fileIo } from '@kit.CoreFileKit';
import { webview } from '@kit.ArkWeb';
import { CharsetCodec } from '../../utils/CharsetCodec';
import { WebEngineGate } from '../WebEngineGate';
import { LocalRuleWebSession } from './LocalRuleWebSession';

/** Source subscriptions use the same Web/download fallbacks as the upstream importer. */
export class LocalRuleSourceDownloadService {
  static readonly MAX_BYTES: number = 25 * 1024 * 1024;
  private static context: common.Context | undefined = undefined;
  private static controller: webview.WebviewController | undefined = undefined;
  private static complete: ((body: string, error: string) => void) | undefined = undefined;
  private static item: webview.WebDownloadItem | undefined = undefined;

  static attach(controller: webview.WebviewController, context: common.Context): void {
    LocalRuleSourceDownloadService.controller = controller;
    LocalRuleSourceDownloadService.context = context;
  }
  static detach(controller: webview.WebviewController): void {
    if (LocalRuleSourceDownloadService.controller !== controller) return;
    LocalRuleSourceDownloadService.complete?.('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_001')));
    LocalRuleSourceDownloadService.controller = undefined;
    LocalRuleSourceDownloadService.context = undefined;
  }
  private static read(path: string): string {
    const size = fileIo.statSync(path).size;
    if (size <= 0 || size > LocalRuleSourceDownloadService.MAX_BYTES) throw new Error(AppLocale.text($r('app.string.localized_local_rule_source_download_service_002')));
    const file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
    try {
      const bytes = new ArrayBuffer(size);
      const count = fileIo.readSync(file.fd, bytes);
      if (count !== size) throw new Error(AppLocale.text($r('app.string.localized_local_rule_source_download_service_003')));
      return CharsetCodec.decodeBuffer(bytes);
    } finally { fileIo.closeSync(file); }
  }
  private static remove(path: string): void {
    try { fileIo.unlinkSync(path); } catch (_error) {}
  }
  private static async ready(): Promise<void> {
    WebEngineGate.instance.needRuleBrowser = true;
    const deadline = Date.now() + 10000;
    while ((!LocalRuleSourceDownloadService.controller || !LocalRuleSourceDownloadService.context) &&
      Date.now() < deadline) await new Promise<void>(resolve => setTimeout(resolve, 50));
    if (!LocalRuleSourceDownloadService.context) throw new Error(AppLocale.text($r('app.string.localized_local_rule_source_download_service_004')));
  }
  static inspect(): void {
    const controller = LocalRuleSourceDownloadService.controller;
    const complete = LocalRuleSourceDownloadService.complete;
    if (!controller || !complete) return;
    controller.runJavaScript('document.body ? document.body.innerText : ""').then((raw: string): void => {
      if (LocalRuleSourceDownloadService.complete !== complete || raw.length >
        LocalRuleSourceDownloadService.MAX_BYTES * 6) return;
      try {
        const body: string = JSON.parse(raw);
        if (typeof body === 'string' && /^[\s\uFEFF]*[\[{]/.test(body)) {
          JSON.parse(body.replace(/^\uFEFF/, ''));
          complete(body, '');
        }
      } catch (_error) {}
    }).catch((): void => {});
  }
  static async browser(address: string): Promise<string> {
    await LocalRuleSourceDownloadService.ready();
    const controller = LocalRuleSourceDownloadService.controller;
    const context = LocalRuleSourceDownloadService.context;
    if (!controller || !context) throw new Error(AppLocale.text($r('app.string.localized_local_rule_source_download_service_004')));
    const lease = await LocalRuleWebSession.acquire(20000);
    const path = `${context.cacheDir}/source_web_import_${Date.now()}.json`;
    try {
      return await new Promise<string>((resolve, reject) => {
        let settled = false;
        const finish = (body: string, error: string): void => {
          if (settled) return;
          settled = true;
          clearTimeout(timer);
          LocalRuleSourceDownloadService.complete = undefined;
          if (error) reject(new Error(error)); else resolve(body);
        };
        const timer = setTimeout((): void => finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_005'))), 20000);
        LocalRuleSourceDownloadService.complete = finish;
        const delegate = new webview.WebDownloadDelegate();
        delegate.onBeforeDownload((item: webview.WebDownloadItem): void => {
          if (settled) { item.cancel(); return; }
          LocalRuleSourceDownloadService.item = item;
          if (item.getTotalBytes() > LocalRuleSourceDownloadService.MAX_BYTES) {
            finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_006'))); item.cancel(); return;
          }
          try { item.start(path); } catch (_error) { finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_007'))); }
        });
        delegate.onDownloadFinish((item: webview.WebDownloadItem): void => {
          if (settled) return;
          try { finish(LocalRuleSourceDownloadService.read(item.getFullPath() || path), ''); }
          catch (_error) { finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_008'))); }
        });
        delegate.onDownloadUpdated((item: webview.WebDownloadItem): void => {
          if (!settled && item.getReceivedBytes() > LocalRuleSourceDownloadService.MAX_BYTES) {
            finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_006'))); item.cancel();
          }
        });
        delegate.onDownloadFailed((_item: webview.WebDownloadItem): void => finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_007'))));
        try { controller.setDownloadDelegate(delegate); controller.loadUrl(address); }
        catch (_error) { finish('', AppLocale.text($r('app.string.localized_local_rule_source_download_service_009'))); }
      });
    } finally {
      try { LocalRuleSourceDownloadService.item?.cancel(); controller.stop(); } catch (_error) {}
      LocalRuleSourceDownloadService.item = undefined;
      LocalRuleSourceDownloadService.remove(path);
      LocalRuleWebSession.release(lease);
    }
  }
  static async system(address: string): Promise<string> {
    await LocalRuleSourceDownloadService.ready();
    const context = LocalRuleSourceDownloadService.context;
    if (!context) throw new Error(AppLocale.text($r('app.string.localized_local_rule_source_download_service_004')));
    const path = `${context.cacheDir}/source_system_import_${Date.now()}.json`;
    let task: request.DownloadTask | undefined = undefined;
    try {
      task = await request.downloadFile(context, {url:address,filePath:path,background:false,
        enableMetered:true,enableRoaming:true,header:{'Accept':'application/json,text/plain,*/*'}});
      const download = task;
      await new Promise<void>((resolve, reject) => {
        let settled = false;
        const finish = (error: string): void => {
          if (settled) return;
          settled = true;
          clearTimeout(timer);
          try { download.off('complete', onComplete); download.off('fail', onFail); } catch (_error) {}
          if (error) reject(new Error(error)); else resolve();
        };
        const onComplete = (): void => finish('');
        const onFail = (_code: number): void => finish(AppLocale.text($r('app.string.localized_local_rule_source_download_service_010')));
        const timer = setTimeout((): void => finish(AppLocale.text($r('app.string.localized_local_rule_source_download_service_011'))), 20000);
        download.on('complete', onComplete); download.on('fail', onFail);
        download.query().then((info: request.DownloadInfo): void => {
          if (info.status === request.SESSION_SUCCESSFUL) finish('');
          else if (info.status === request.SESSION_FAILED) finish(AppLocale.text($r('app.string.localized_local_rule_source_download_service_010')));
        }).catch((): void => finish(AppLocale.text($r('app.string.localized_local_rule_source_download_service_012'))));
      });
      return LocalRuleSourceDownloadService.read(path);
    } finally {
      try { await task?.delete(); } catch (_error) {}
      LocalRuleSourceDownloadService.remove(path);
    }
  }
}
