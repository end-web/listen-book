import { Book } from '../model/Book';
import { ShelfRecentBook } from '../model/ShelfCollection';
import { ReadingJourneyService, ReadingJourneySummary } from '../service/ReadingJourneyService';
import { AppTheme, AppColor } from '../theme/Theme';

@ComponentV2
export struct ShelfWelcome {
  @Require @Param recent: ShelfRecentBook;
  @Param journey: ReadingJourneySummary = new ReadingJourneySummary();
  @Event onBook: (book: Book) => void = () => {};

  private heading(): Resource {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const last = new Date(this.recent.updatedAt);
    last.setHours(0, 0, 0, 0);
    if (today.getTime() - last.getTime() >= 2 * 86400000) {
      return $r('app.string.journey_shelf_return');
    }
    return this.journey.activeDays > 0 ? ReadingJourneyService.greeting(this.journey) :
      $r('app.string.journey_ready');
  }

  build() {
    Column({ space: 8 }) {
      Text(this.heading()).fontSize(14).lineHeight(23).fontColor(AppTheme.TextSecondary)
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text(this.recent.book.contentType === 'text' || this.recent.book.contentType === 'comic' ?
            $r('app.string.journey_shelf_book', this.recent.book.title) :
            $r('app.string.journey_shelf_listen', this.recent.book.title)).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.TextPrimary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          if (this.recent.chapterTitle) {
            Text(this.recent.chapterTitle).fontSize(12).fontColor(AppTheme.TextSecondary).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        SymbolGlyph($r('sys.symbol.arrow_right')).fontSize(18).fontColor([AppColor.Brand])
      }.width('100%').constraintSize({ minHeight: 48 }).onClick((): void => this.onBook(this.recent.book))
        .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.BUTTON)
    }.width('100%').padding({ top: 4, bottom: 20 }).alignItems(HorizontalAlign.Start)
  }
}
