# 主题套装与制作器

主题套装统一包含配色、页面背景、底部 Tab、功能图标、默认书封和装饰、播放器背景及阅读背景图片。App、网页、Windows 共用字段表与主题包。自制主题沿用 App 当前的材质强度与底栏样式；阅读排版、纸张配色和个人图片继续独立保存，套装提供默认阅读图片；桌面应用图标由原有设置管理。

面向主题作者的操作步骤见 [主题制作说明书](THEME_EDITOR_GUIDE.md)。

交给 AI 生成主题使用 [主题 AI 制作规范](THEME_AI_GUIDE.md)，其中包含完整字段表、浅深默认值、素材要求和 `.jttheme` 打包示例。

## 用户入口

“我的 → 主题与背景 → 套装”展示内置与用户主题。右上角“导入主题”选择文件后进入制作器预览；系统文件管理器打开 `.jttheme` 并选择简听时，App 自动读取该文件并进入同一制作器。导入生成编辑草稿，点击“保存并应用”后保存主题并切换外观，会员权益沿用现有规则。制作主题以当前套装为起点，已保存的自制主题可继续编辑，也可在预览面板删除；删除当前启用主题时先切回默认主题，再清理文件与注册项。制作器提供主题信息、配色、页面背景、底部 Tab、顶部按钮、书房文件夹、功能图标、书封装饰、播放器九组。导出在制作器的主题信息内完成。

原生页面使用 ArkUI V2，窄窗上下排列，宽窗左右排列。网页与 Windows 共用 Vite 页面和 Electron 宿主，支持浅深并列预览与点击预览定位编辑项。

## 主题包

扩展名为 `.jttheme`，内容为 ZIP：

```text
manifest.json
theme.json
assets/
```

`manifest.json`：

```json
{ "format": "jianting.theme", "schemaVersion": 1, "theme": "theme.json" }
```

`theme.json`：

```json
{
  "format": "jianting.theme",
  "schemaVersion": 1,
  "id": "custom-example",
  "name": "我的主题",
  "description": "浅色暖纸，深色暖灰",
  "baseThemeId": "default",
  "light": [{ "key": "color.brand", "value": "#C4475B" }],
  "dark": [{ "key": "color.brand", "value": "#EF8DA0" }]
}
```

颜色采用 `#RRGGBB` 或 `#AARRGGBB`，图片值使用 `assets/文件名`。主题字段用有类型的键值数组承载，ArkTS 通过显式赋值映射到现有语义入口。对外 JSON 属性在混淆配置中保留。

## 钩子

| 主题键 | 含义 |
| --- | --- |
| `color.*` | 页面、表面、文字、图标、品牌、控件、首页和详情颜色 |
| `background.common.*` | 通用背景 |
| `background.home/shelf/record/profile.*` | 四个主页面背景，支持跟随通用 |
| `background.player.*` | 播放器背景：cover、solid、image |
| `background.reader.image` | 阅读背景图片，浅深素材按阅读器实际配色选择 |
| `background.{common/home/shelf/record/profile/player}.image/color/veil/blur/positionX/positionY/scale` | 主页面与播放器的素材、底色、蒙层、模糊与图片裁剪 |
| `background.profileCard` | 我的账号卡图片 |
| `background.coverBackdrop` | 首页与详情书封氛围开关 |
| `tab.home/shelf/record/profile.normal/selected` | 四个 Tab 的常态及选中图片 |
| `tab.normalColor/selectedColor` | Tab 状态配色 |
| `icon.Search/Filter/Grid/List` | 已接入的功能图标 |
| `button.shelf.*` | 书架顶部及书房分组面板的整按钮图片与切换状态 |
| `button.record.*` | 记录页返回、筛选、摘录、历史、编辑／完成／锁定的整按钮图片 |
| `cover.placeholder/localPlaceholder/playerPlaceholder` | 三种默认封面 |
| `cover.title/localTitle/author/authorBackground/label/edge` | 默认封面文字与装饰颜色 |
| `cover.decoration/illustratedPlaceholder` | 边框、书脊与书名排版 |
| `folder.backImage/frontImage` | 书房文件夹背板与前盖图片 |
| `folder.backColor/frontTopColor/frontBottomColor/inkColor` | 文件夹背板、前盖渐变和字母／图标配色 |
| `folder.backEdgeColor/frontEdgeColor/titleColor/countColor/summaryColor` | 文件夹描边、名称、数量及书名摘要配色 |

完整字段与默认值位于 `entry/src/main/resources/rawfile/theme_editor_schema.json`。文案位于 `entry/src/main/resources/base/element/theme_editor.json`，三端直接读取。

字段表共 148 项，涵盖配色 36 项、页面背景 43 项、Tab 10 项、顶部按钮 25 项、书房文件夹 11 项、功能图标 4 项、书封装饰 11 项、播放器 8 项。主题名称与说明在主题信息中设置，材质强度和底栏排列沿用 App 偏好。主页面与播放器的背景编辑项按当前模式展示。书封模式提供底色、模糊与蒙层，图片模式另提供图片焦点与缩放。阅读背景提供独立图片选取项，沿用阅读设置的底色与蒙层。

`background.reader.image` 分别写入 `light`、`dark`，值为 `assets/文件名` 或空字符串。阅读页按当前 `ReaderPalette.isDark` 选择主题版本；当前模式中启用的个人图片优先，其次使用套装图片，最后使用当前纸张。跟随系统进入夜间时，个人白天图片保留在设置中，显示层使用深色套装图片或夜间纸张。套装图片固定居中等比铺满，沿用当前阅读蒙层，初始值为 35%。切换套装保留个人阅读设置。

阅读图片覆盖在线正文、本地文字阅读与 EPUB 应用排版；EPUB「使用文件排版」继续展示文件自己的 CSS 与背景。主题包版本沿用 `schemaVersion: 1`，阅读图片通过既有素材流程导入、保存、导出；空字段保留现有纸张。

右箭头由页面直接使用系统符号，沿用现有尺寸、配色与点击区域。App、网页和 Windows 预览统一移除右箭头图片钩子；旧主题在导入及再次制作时移除 `icon.ChevronRight`，导出仅包含当前主题字段及其引用素材。

顶部按钮使用 `ThemeButtonRole` 与 `AppThemeVisual.buttons` 映射，由 `ImmersiveCircleButton` 在已有点击区域显示完整透明图片，包含图标和底板。图片按原色、方形画布显示，页面保留原有事件及长按逻辑。字段为空时使用原有按钮，各状态分别读取对应字段。App、网页和 Windows 的“顶部按钮”编辑组支持按页面编辑和状态预览。复杂背景及插画使用 PNG／WebP，简洁图标可使用 SVG。

书房视图顶部的概览按钮使用 `button.shelf.overviewExpand` 与 `button.shelf.overviewCollapse`。概览收起时读取展开按钮素材，概览展开时读取收起按钮素材。两项均支持浅色和深色独立配置，字段留空时显示对应的系统箭头。

材质强度与底栏样式归 App 当前偏好管理，应用自制主题时继续沿用。三端制作器只编辑主题内容，导入旧包时忽略 `materialStyle` 和 `verticalBottomTabs`，再次导出只保留当前契约字段。网页预览表达布局关系，原生材质以设备显示为准。

Tab 的 SVG 素材在导入、创建草稿及加载已安装主题时解码为 112×112 PNG，原生底栏继续显示原色图片，并保留浅深色与常态／选中状态。转换依据 [ArkUI 背景图片接口](https://gitee.com/openharmony/docs/blob/master/zh-cn/application-dev/reference/apis-arkui/arkui-ts/ts-universal-attributes-background.md)的格式范围，沿用原生 HDS 标签及收展行为。

## App 接入

书房文件夹由 `AppThemeVisual.folder` → `ThemeDocumentResolver` → `ShelfCollectionFolder` 接入。共 11 个 `folder.*` 字段，浅深独立；两张图片复用现有 assets 流程，九项颜色为空时保留原分组色板及套装文字色。背板图片按主体画布铺满，前盖图片按前盖区域铺满，图片自带造型与描边，字母和箭头保持前景绘制。原书封叠放、触摸、悬停和排序继续使用现有逻辑。

App 制作器复用实际文件夹组件，并以局部浅深模式显示资源色；网页与 Windows 共用分层文件夹预览，点击文件夹图片与文字可定位编辑项。文件夹配置随主题选择与颜色模式变化更新，主题包继续使用版本 1。

主题包提供 148 个外观字段，字体、字号、行高、内外边距、卡片尺寸、圆角、区域顺序和列数由原生组件控制。主题设计沿用现有页面结构。[AI 规范的页面排版章节](THEME_AI_GUIDE.md#当前页面排版)记录了排版数值、六个场景的区域结构及素材留白。

布局尺寸以容器 vp 为依据：书籍网格使用 `AdaptiveLayout.bookColumns()`；书房文件夹从 600vp 起增加列数；记录足迹从 840vp 起展开时间和进度列；普通播放器从 600vp 起使用左右分栏；原生制作器从 760vp 起左右排列预览与编辑区。普通书架列表和“我的”在当前 App 中保持单列。

- `ThemeDocument`：三端文档、键值项、编辑草稿和背景模型。
- `ThemePackageService`：图片选择、主题包读写、草稿、保存及自定义主题删除。App 内文件选择与外部授权 URI 共用主题解包入口；启动时从 `filesDir/themes/<id>/` 加载已保存主题。
- `ThemeBundles`：内置工厂和动态主题共同注册，分别建立浅深外观；阅读页可按自身配色选择版本。
- `ThemeDocumentResolver`：语义颜色、图片与背景的明确映射。
- `AppAppearance`：V2 外观状态，发布系统模式和套装更新。
- `ThemeEditorPage / ThemeEditorPreview`：原生编辑及预览，通过 `ThemeEditorRoute` 接收已导入草稿。外部主题文件复用 `FileOpenRouting → EntryAbility → Index` 的冷启动待处理路由与热启动事件，保留原始授权 URI。
- `ThemeBackdropComponent`：页面与播放器图片裁剪、模糊、蒙层。
- `ReaderPage / ReaderBackground`：解析个人图片与套装图片的显示优先级，正文及翻页共用有效图片，保留独立阅读设置；图片组件同时接受沙箱路径与主题文件 URI。
- `MainPage`：常态／选中图标及底部连续背景。
- `SecondaryPageTheme`：已接入的普通二级页面复用“我的”背景与半透明表面。

内置套装使用原有工厂，用户从内置套装创建时将浅深颜色和图片写入草稿，以便完整导出。

旧 `app_backgrounds` 与 `bottom_tab_icons` 数据继续用于旧选择；当前主题制作为新套装时带入已有图片，纸色与雾色预设分别转为浅深渐变素材。新应用记录的 `schemaVersion=2` 表示按套装统一呈现，旧选择记录版本 1 继续使用旧覆盖项。设置页中，自制套装的主题色入口直接打开制作器。

导出时组装主题文档和实际引用的素材，编辑中替换过的素材留在草稿目录，随草稿结束清理。

播放器的章节、进度、封面加载和控制逻辑沿用现有服务。播放器自选背景单独进入背景层。真实书籍封面沿原有链路展示；默认封面及书封装饰由套装控制。

书封主题字段在已接入的 `CoverImage`、`LocalBookCover` 等组件生效；书架与阅听足迹的 `PhysicalBookCover` 当前显式选择默认套装，并绘制自身的书脊和纸页边。播放器前景继续使用白色文字与控制图标，浅深主题的播放器背景均按这一前景设计。

背景与前景内容分层：图片按等比铺满、焦点偏移与缩放裁剪，头图的向下渐变由成品素材承载。背景延伸至系统区域，`WindowUtils` 提供实际安全区与浮动底栏避让，留白放在滚动内容内或列表首尾偏移中。参数作用及计算式见 [背景构图与裁剪](THEME_AI_GUIDE.md#背景构图与裁剪)。

## 网页与 Windows

源码位于 `tools/theme-editor`：

```powershell
npm install
npm run dev
npm run build
npm run setup:desktop
npm run desktop
npm run package:win
```

网页产物位于 `dist/`，Windows 便携版位于 `release/`。GitHub Pages 工作流构建并发布到 `https://hos-book.github.io/HarmonyOS-book/theme-editor/`。主题文件可在三端导入并继续编辑。

网页与 Windows 预览由 `src/preview.js`、`src/preview.css` 绘制首页、书架、记录、我的、播放器、阅读六个场景，结构参照 App 页面和组件。窗口预设为 400×880、834×1112、1280×800，按逻辑尺寸绘制后整体缩放；主页面及播放器背景沿用 `ThemeBackdropComponent` 的裁剪、缩放及焦点算法。阅读预览使用默认羊皮纸／夜间配色、居中铺满图片与 35% 蒙层，点击正文定位图片字段。支持书架三种视图和迷你播放器、底栏排列预览，布局选择仅用于查看效果。

三端共用字段协议，预览各自绘制：App 使用 `ThemeEditorPreview` 简化缩略组件，网页与 Windows 使用 HTML／CSS。网页宽窗中的书架列表双列及“我的”居中限宽属于预览布局；当前原生页面仍按上文的单列与边距规则显示。具体区域、系统字号、安全区及材质效果以原生页面为准。

## 实施依据

使用在线 ArkUI 开发、深浅色适配、ArkTS 语法检查和接口迁移资料，并结合本机 Release SDK 26.0.0.105 声明。最低 API 20，现有高版本材质继续经 `PlatformCompat` 选择。

- [ArkUI 开发](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)
- [深浅色适配](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-dark-light-adaptation/SKILL.md)
- [V2 颜色模式更新](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-dark-light-adaptation/references/compatibility.md)
- [ArkTS 语法检查](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)
- [接口迁移](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-deprecated-interface-checker/SKILL.md)

既有实施记录包含最终接入文件的 ArkTS 静态检查、Release SDK 26.0.0.105 下的 App Debug 完整构建、网页生产构建及 Windows x64 便携版打包，以及 HUAWEI Mate 80 安装启动。相关设备视觉与三端文件交互记录仍待补充。

2026-11-28 的排版文档补充以当前源码为依据，查阅了[窗口尺寸适配](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-screen-window-size/SKILL.md)与[安全区避让](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-avoid-areas/SKILL.md)指南，完成范围为三份主题文档的内容整理与源码核对。具体排版来源见 [AI 规范的维护依据](THEME_AI_GUIDE.md#维护依据与相关文档)，运行呈现以设备结果为准。

2026-11-28 阅读背景图片钩子完成 `background.reader.image`、阅读页有效图片解析、三端图片编辑与阅读预览接入。相关八个 ArkTS 文件的静态诊断错误数为 0，结果含设备能力、异常处理及既有代码警告；App Debug 增量构建、网页生产构建和 Windows x64 便携版打包均已通过。Windows 输出为 `tools/theme-editor/release/JianTing-Theme-Editor-1.0.0.exe`。本次交付覆盖源码与构建结果，实机呈现及三端文件交互留待运行验证。
