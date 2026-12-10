import { UIContext } from '@kit.ArkUI';
import { Book } from '../model/Book';
import { LocalRuleSource } from '../model/LocalRuleSource';
import { AppColor } from '../theme/Theme';
import { SourceDataService } from './SourceDataService';

export class BookSourcePromptService {
  static async needsSwitch(book: Book): Promise<boolean> {
    if (book.id.startsWith('import_')) return false;
    const source = await SourceDataService.getSourceByUrl(book.sourceUrl);
    return source === undefined || (source instanceof LocalRuleSource && !source.canExecute());
  }

  static async confirmSwitch(uiContext: UIContext, book: Book): Promise<boolean> {
    const result = await uiContext.getPromptAction().showDialog({
      title: $r('app.string.book_source_switch_required_title'),
      message: $r('app.string.book_source_switch_required_message', book.title),
      buttons: [
        { text: $r('app.string.common_cancel'), color: $r('sys.color.font_secondary') },
        { text: $r('app.string.source_switch_title'), color: AppColor.Brand }
      ]
    });
    return result.index === 1;
  }
}
