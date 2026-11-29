import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { FrostedPageHeader } from '../components/FrostedPageHeader';
import { RoleSpeechPanel, RoleSpeechPanelController } from '../components/RoleSpeechPanel';
import { ProfileMenuDestination } from '../components/ProfileMenuDestination';
import { RoleAiService } from '../service/text/RoleAiService';
import { RoleSpeechBook } from '../model/RoleSpeech';
import { AppFont, AppSpace, AppTheme } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';

@ComponentV2
export struct RoleSpeechSettingsPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param book: RoleSpeechBook = new RoleSpeechBook();
  @Local headerHeight: number = WindowUtils.getStatusBarHeightVp() + 56;
  private panelController: RoleSpeechPanelController = new RoleSpeechPanelController();

  build() {
    ProfileMenuDestination({ onBackRequested: (): boolean => this.panelController.back() }) {
      Stack({ alignContent: Alignment.Top }) {
        Column() {
          RoleSpeechPanel({ controller: this.panelController, bookId: this.book.bookId, bookTitle: this.book.bookTitle,
            showBooks: this.book.bookId.length === 0, showSettings: this.book.bookId.length === 0,
            topInset: this.headerHeight, bottomInset: WindowUtils.getBottomSafeVp(),
            onOpenBook: (book: RoleSpeechBook): void => { this.navStack.pushPathByName('roleSpeechSettings', book); },
            onConfigureAi: (): void => {
              this.navStack.pushPathByName('jianjianAiSettings', '', (): void => {
                const context = this.getUIContext().getHostContext();
                if (context) RoleAiService.instance.initialize(context);
              });
            } })
        }.width('100%').height('100%')
        FrostedPageHeader({ onHeightChange: (height: number): void => { this.headerHeight = height; } }) {
          Row({ space: AppSpace.Sm }) {
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor([AppTheme.TextPrimary])
            }.width(40).height(40).backgroundColor(Color.Transparent)
              .accessibilityText($r('app.string.common_back')).onClick((): void => {
                if (this.panelController.back()) return;
                this.navStack.pop();
              })
            Text(this.book.bookId ? $r('app.string.role_cast_title') : $r('app.string.role_speech_title')).fontSize(AppFont.Title)
              .fontWeight(FontWeight.Bold).fontColor(AppTheme.TextPrimary)
          }.width('100%').padding({ left: AppSpace.Sm, right: AppSpace.Md,
            top: WindowUtils.getStatusBarHeightVp() + AppSpace.Sm, bottom: AppSpace.Sm })
        }
      }.width('100%').height('100%').backgroundColor(SecondaryPageTheme.background(AppTheme.SettingsBackground))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
