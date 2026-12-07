import { CloudDriveFrame } from '../components/CloudDriveFrame';
import { InfinityLoadingIndicator } from '../components/InfinityLoadingIndicator';
import { CloudDriveEntry, CloudDriveRoute } from '../model/CloudDrive';
import { Chapter } from '../model/Book';
import { AppLocale } from '../utils/AppLocale';
import { TextReaderRouteParams } from '../model/TextReading';
import { CloudDriveService } from '../service/clouddrive/CloudDriveService';
import { HomeRecommendationDataSource } from '../utils/HomeRecommendationDataSource';
import { SecondaryPageTheme } from '../theme/SecondaryPageTheme';
import { AppColor, AppFont, AppRadius, AppSpace, AppTheme } from '../theme/Theme';
import { WindowUtils } from '../utils/WindowUtils';

class CloudDrivePlayerRoute {
  bookId: string = '';
  chapterId: string = '';
  progressMs: number = 0;
}

class CloudDriveImportRoute {
  uri: string = '';
  fileType: string = '';
}

@ComponentV2
export struct CloudDriveFilesPage {
  @Param navStack: NavPathStack = new NavPathStack();
  @Param route: CloudDriveRoute = new CloudDriveRoute();
  @Local loading: boolean = true;
  @Local opening: boolean = false;
  @Local count: number = 0;
  @Local message: ResourceStr = '';
  private items: CloudDriveEntry[] = [];
  private data: HomeRecommendationDataSource<CloudDriveEntry> = new HomeRecommendationDataSource<CloudDriveEntry>();
  private alive: boolean = false;

  aboutToAppear(): void { this.alive = true; this.load(); }
  aboutToDisappear(): void { this.alive = false; }

  private async load(): Promise<void> {
    this.loading = true; this.message = '';
    try {
      this.items = await CloudDriveService.instance.list(this.route.mountId, this.route.parent);
      this.data.setItems(this.items); this.count = this.items.length;
    } catch (error) { this.message = error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }
    finally { this.loading = false; }
  }

  private async open(entry: CloudDriveEntry): Promise<void> {
    if (this.opening) return;
    if (entry.directory) {
      const route = new CloudDriveRoute(); route.mountId = this.route.mountId; route.parent = entry;
      this.navStack.pushPathByName('cloudDriveFiles', route); return;
    }
    this.opening = true; this.message = '';
    try {
      if (CloudDriveService.isAudio(entry)) {
        const book = await CloudDriveService.instance.audioBook(this.route.mountId, this.route.parent, this.items);
        const params = new CloudDrivePlayerRoute(); params.bookId = book.id;
        params.chapterId = book.chapters.find((chapter: Chapter): boolean => chapter.originSourceValue === CloudDriveService.instance.locator(entry))?.id ?? '';
        if (this.alive) this.navStack.pushPathByName('player', params);
      } else if (CloudDriveService.extension(entry) === '.zip') {
        this.message = $r('app.string.drive_downloading');
        const file = await CloudDriveService.instance.downloadFile(this.route.mountId, entry);
        if (!this.alive) { await CloudDriveService.instance.releaseFile(file); return; }
        const params = new CloudDriveImportRoute(); params.uri = file.uri; params.fileType = '.zip';
        this.navStack.pushPathByName('import', params, (): void => { CloudDriveService.instance.releaseFile(file); });
      } else if (CloudDriveService.canRead(entry)) {
        const book = await CloudDriveService.instance.readBook(this.route.mountId, entry,
          (message: string): void => { this.message = message; });
        if (this.alive) this.navStack.pushPathByName(book.contentType === 'comic' ? 'comicReader' : 'reader', TextReaderRouteParams.of(book.id));
      } else { this.message = $r('app.string.drive_format_hint'); }
    } catch (error) { this.message = error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }
    finally { this.opening = false; }
  }

  private async setRoot(): Promise<void> {
    try {
      await CloudDriveService.instance.setRoot(this.route.mountId, this.route.parent);
      this.message = $r('app.string.drive_root_saved');
    } catch (error) { this.message = error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }
  }

  private async showAll(): Promise<void> {
    try {
      const provider = await CloudDriveService.instance.provider(this.route.mountId);
      const route = new CloudDriveRoute(); route.mountId = this.route.mountId; route.parent = await provider.root();
      this.navStack.pushPathByName('cloudDriveFiles', route);
    } catch (error) { this.message = error instanceof Error ? error.message : $r('app.string.drive_request_failed'); }
  }

  private actions(): void {
    if (this.opening || this.loading) return;
    this.getUIContext().showActionSheet({ title: $r('app.string.drive_manage'), message: '', sheets: [
      { title: AppLocale.text($r('app.string.drive_set_root')), action: (): void => { this.setRoot(); } },
      { title: AppLocale.text($r('app.string.drive_show_all')), action: (): void => { this.showAll(); } },
      { title: AppLocale.text($r('app.string.drive_retry')), action: (): void => { this.load(); } }
    ] });
  }

  private icon(entry: CloudDriveEntry): Resource {
    return entry.directory ? $r('sys.symbol.folder') : CloudDriveService.isAudio(entry) ?
      $r('sys.symbol.headphones') : $r('sys.symbol.doc_text');
  }

  private detail(entry: CloudDriveEntry): ResourceStr {
    if (entry.directory) return $r('app.string.drive_folder');
    if (entry.size < 1024) return String(entry.size) + ' B';
    if (entry.size < 1024 * 1024) return (entry.size / 1024).toFixed(1) + ' KB';
    return (entry.size / 1024 / 1024).toFixed(1) + ' MB';
  }

  build() {
    CloudDriveFrame({ navStack: this.navStack, pageTitle: this.route.parent.name, actionIcon: $r('sys.symbol.more'),
      actionLabel: $r('app.string.drive_manage'), onAction: (): void => { this.actions(); } }) {
      Text(this.route.parent.path).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).width('100%')
        .padding({ left: AppSpace.Md, right: AppSpace.Md, top: AppSpace.Sm, bottom: AppSpace.Sm }).maxLines(2)
      if (this.message || this.opening) {
        Row({ space: AppSpace.Sm }) {
          if (this.opening) { InfinityLoadingIndicator({ indicatorSize: 20 }) }
          Text(this.message).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary).layoutWeight(1)
        }.width('100%').padding(AppSpace.Md)
      }
      if (this.loading) {
        Column() { InfinityLoadingIndicator({ indicatorSize: 32 }) }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.count === 0) {
        Column({ space: AppSpace.Md }) {
          Text($r('app.string.drive_folder_empty')).fontSize(AppFont.Body).fontColor(AppTheme.TextSecondary)
          Button($r('app.string.drive_retry')).fontColor(AppColor.Brand).backgroundColor(SecondaryPageTheme.surface())
            .onClick((): void => { this.load(); })
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: AppSpace.Sm }) {
          LazyForEach(this.data, (entry: CloudDriveEntry): void => {
            ListItem() {
              Row({ space: AppSpace.Md }) {
                SymbolGlyph(this.icon(entry)).fontSize(28).fontColor([AppColor.Brand])
                Column({ space: AppSpace.Xs }) {
                  Text(entry.name).fontSize(AppFont.BodyL).fontColor(AppTheme.TextPrimary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.detail(entry)).fontSize(AppFont.Caption).fontColor(AppTheme.TextSecondary)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                if (entry.directory) { SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([AppTheme.TextSecondary]) }
              }.width('100%').height(88).padding(AppSpace.Md).backgroundColor(SecondaryPageTheme.surface()).borderRadius(AppRadius.Lg)
            }.enabled(!this.opening).onClick((): void => { this.open(entry); })
          }, (entry: CloudDriveEntry): string => entry.driveId + ':' + entry.id)
        }.width('100%').constraintSize({ maxWidth: 760 }).layoutWeight(1).scrollBar(BarState.Off)
          .padding({ left: AppSpace.Md, right: AppSpace.Md }).contentStartOffset(AppSpace.Sm)
          .contentEndOffset(WindowUtils.getBottomSafeVp() + AppSpace.Xl)
      }
    }
  }
}
