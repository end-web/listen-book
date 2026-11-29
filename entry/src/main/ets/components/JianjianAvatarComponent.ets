import { webview } from '@kit.ArkWeb';
import { hilog } from '@kit.PerformanceAnalysisKit';

/** Rive 负责角色动作，ArkUI 宿主负责点击、拖动与贴边。 */
@ComponentV2
export struct JianjianAvatarComponent {
  @Param running: boolean = false;
  @Param reacting: boolean = false;
  @Param reactionIndex: number = -1;
  @Param dragging: boolean = false;
  @Param lookX: number = 48;
  @Param lookY: number = 56;
  private controller: webview.WebviewController = new webview.WebviewController();
  private attached: boolean = false;
  private readonly origin: string = 'https://jianjian.local.invalid/';
  private readonly files: string[] = ['index.html', 'companion.js', 'rive.js', 'rive.wasm', 'cat.riv'];

  aboutToDisappear(): void {
    if (this.attached) {
      this.controller.runJavaScript('window.jianjian.dispose()').catch((): void => {});
    }
    this.attached = false;
  }

  @Monitor('running', 'reacting', 'reactionIndex', 'dragging')
  private syncAnimation(): void {
    if (!this.attached) return;
    this.controller.runJavaScript(
      `window.jianjian.update(${this.running},${this.reacting},${this.reactionIndex},${this.dragging})`
    ).catch((error: Error): void => {
      hilog.warn(0xFF00, 'Jianjian', 'Rive animation update failed: %{public}s', error.message);
    });
  }

  @Monitor('lookX', 'lookY')
  private syncLook(): void {
    if (!this.attached) return;
    this.controller.runJavaScript(`window.jianjian.look(${this.lookX},${this.lookY})`)
      .catch((): void => {});
  }

  private resource(url: string): WebResourceResponse {
    const response = new WebResourceResponse();
    const path = url.startsWith(this.origin) ? url.substring(this.origin.length) : '';
    if (this.files.includes(path)) {
      response.setResponseCode(200);
      response.setReasonMessage('OK');
      response.setResponseMimeType(path.endsWith('.html') ? 'text/html' :
        path.endsWith('.js') ? 'text/javascript' : path.endsWith('.wasm') ? 'application/wasm' :
          'application/octet-stream');
      response.setResponseData($rawfile('jianjian/' + path));
    } else {
      response.setResponseCode(403);
      response.setReasonMessage('Forbidden');
      response.setResponseMimeType('text/plain');
      response.setResponseData('');
    }
    response.setResponseEncoding('utf-8');
    return response;
  }

  build() {
    Web({ src: this.origin + 'index.html', controller: this.controller, incognitoMode: true })
      .width(96).height(112)
      .backgroundColor(Color.Transparent)
      .javaScriptAccess(true).fileAccess(false).domStorageAccess(false).databaseAccess(false)
      // Rive 通过 Blob 解码内嵌贴图，保留图片加载能力。
      .onlineImageAccess(true).mixedMode(MixedMode.None)
      .horizontalScrollBarAccess(false).verticalScrollBarAccess(false)
      .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
      .onInterceptRequest((event): WebResourceResponse => this.resource(event?.request.getRequestUrl() ?? ''))
      .onLoadIntercept((event): boolean => event?.data.getRequestUrl() !== this.origin + 'index.html')
      .onPageEnd((): void => {
        this.attached = true;
        this.syncAnimation();
        this.syncLook();
      })
  }
}
