import { AppAppearance } from '../model/AppAppearance';
import { AppBackgroundScene } from '../model/AppBackground';
import { AppBackgroundService } from '../service/AppBackgroundService';
import { AppTheme } from './Theme';
import { ThemeBundles } from './ThemeBundles';

/** 普通二级页面与“我的”共用主题背景和半透明内容底色。 */
export class SecondaryPageTheme {
  static get active(): boolean {
    if (AppTheme.resolve().id !== ThemeBundles.DefaultId) return true;
    if (AppTheme.pageBackground('profile').mode !== 'theme') return true;
    const backgrounds: AppBackgroundService = AppBackgroundService.instance;
    return AppAppearance.current.useLegacyThemeOverrides && backgrounds.revision >= 0 &&
      backgrounds.resolve(AppBackgroundScene.Profile).preset !== 'theme';
  }

  static background(plain: ResourceColor = AppTheme.SettingsBackground): ResourceColor {
    return SecondaryPageTheme.active ? Color.Transparent : plain;
  }

  static surface(plain: ResourceStr = AppTheme.Surface): ResourceStr {
    return SecondaryPageTheme.active ? $r('app.color.profile_background_surface') : plain;
  }
}
