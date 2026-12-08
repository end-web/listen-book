import { ComicOfflineTranslationService } from '../service/ComicOfflineTranslationService';

/** 阅读窗口管理原生翻译会话的存续与释放。 */
@ComponentV2
export struct ComicOfflineTranslationHost {
  private owner: Object = new Object();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext();
    if (context) ComicOfflineTranslationService.attach(this.owner, context);
  }

  aboutToDisappear(): void {
    ComicOfflineTranslationService.detach(this.owner);
  }

  build() {
    Column().width(0).height(0).hitTestBehavior(HitTestMode.None)
  }
}
