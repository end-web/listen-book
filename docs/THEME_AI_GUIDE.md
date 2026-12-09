# 简听主题 AI 制作规范

把这份文件与主题风格要求一起交给 AI，即可按当前协议制作简听主题。文档包含当前页面排版、完整的 148 个主题字段、浅深默认值、素材规则、文件结构和打包方法，可独立使用。

适用范围：App、网页及 Windows 主题制作器。套装包含配色、主页面背景、底部 Tab、书架与记录页的顶部按钮、功能图标、默认书封与装饰、播放器背景及阅读背景图片。材质强度与底栏样式沿用 App 当前偏好。阅读器的排版、纸张配色与个人图片继续独立保存，套装提供默认阅读图片；桌面应用图标由应用资源管理。App 保存和应用自制主题沿用现有会员权益。

协议标识为 `jianting.theme`，主题包版本为 `schemaVersion: 1`。本文依据当前项目的字段表及包读写实现整理。

制作时按用途选择素材格式：复杂页面背景、播放器背景、插画和书封优先使用 PNG／WebP；简洁 Tab 与功能图标可使用 SVG。像素画风同样可以通过位图保留，素材性能同时取决于像素尺寸、图形复杂度和 App 渲染方式。

四个 Tab 对应的首页、书架、记录、我的分别拥有独立背景。浅色与深色各制作四张，共八张页面背景成品；四页通过场景、主体和构图区分，整套主题保持统一画风与配色体系。

[AI 提示词](#直接复制给-ai-的提示词) · [阅读背景图片](#阅读背景图片) · [页面排版](#当前页面排版) · [背景构图与裁剪](#背景构图与裁剪) · [窗口适配与预览](#窗口适配与预览) · [完整字段表](#完整字段表148-项) · [打包方法](#打包方法)

## 直接复制给 AI 的提示词

将下面的提示词连同本文件一起发送，方括号内填写自己的要求。

```text
请依据随附《简听主题 AI 制作规范》，为简听制作一套可导入的 .jttheme 主题。

主题名称：[例如：林间微光]
主题标识：[例如：custom-forest-glow]
风格关键词：[例如：森林、晨雾、柔和、手绘]
浅色主色：[例如：苔绿搭配暖米白]
深色主色：[例如：松墨绿搭配柔金色]
背景整体风格：[例如：PNG／WebP 低对比植物插画，四页统一手绘质感，中部为文字和卡片留出空间]
首页背景：[例如：林间晨光，枝叶围合，远处为开阔林地]
书架背景：[例如：木屋书房，窗边书桌与书柜，突出收藏氛围]
记录背景：[例如：山间步道，石阶与沿途植物，表达阅听足迹]
我的背景：[例如：静谧庭院，树影与休憩长椅，表达个人空间]
四页深色背景：[例如：沿用各页独立场景，分别绘制月光森林、暖灯书房、星夜山路、夜色庭院]
Tab 图标：[例如：首页、书架、记录、我的，透明底简洁双态图标]
功能图标：[例如：与 Tab 使用统一线条和配色]
顶部按钮：[例如：书架与记录页分别绘制透明 PNG，图标和底板合成整按钮，切换状态单独绘制]
默认书封：[例如：PNG／WebP 暖纸与叶片插画，由 App 叠加书名]
播放器背景：[例如：PNG／WebP 独立夜林插画；也可选跟随书封或纯色]
阅读背景：[例如：浅色暖纸与深色墨纸，轻量叶纹位于边缘，正文区域保持平缓]
材质强度与底栏样式：沿用 App 当前设置。

请完成以下交付：
1. 设计浅色和深色两套配置，分别写入 light、dark。每种模式都为首页、书架、记录、我的创作四张独立背景，共交付八张背景成品。四页各自具有明确的主体、场景与空间布局，风格与配色协调；同一页的浅深版本保持场景连续性。
2. 将 baseThemeId 设为 "default"，依据完整字段表填写每组 148 个字段，每个 key 出现一次。图片字段按实际使用的素材填写，采用内置效果时填空字符串。
3. 所有主题字段的 value 使用字符串；顶层字段按下方协议填写。材质强度与底栏样式由 App 当前设置决定。
4. 复杂背景、播放器插画和默认书封优先交付 PNG／WebP。像素画、密集纹理及由大量图形组成的插画，在制作端合成为位图后入包；已有 SVG 创作源稿在导出阶段栅格化。
5. 四个 Tab 分别提供常态和选中图片，保持统一画布、视觉大小和对齐方式；图标保留原色。简洁图标可使用少量路径或基础图形组成的静态 SVG，细节丰富的图标使用透明 PNG／WebP。每张 SVG 的根节点必须同时声明明确的 width、height 和 viewBox，例如 width="48" height="48" viewBox="0 0 48 48"；修复已有 SVG 时，按 viewBox 的第三、第四项分别补齐缺少的宽、高属性。
6. 按目标显示区域、裁剪和缩放需求选择素材像素尺寸。纯色背景直接使用主题字段；固定装饰、纹理和插画阴影合入素材。
7. 图片路径统一使用 assets/文件名，素材直接放在 assets 目录中。light、dark 两组都将 background.home.mode、background.shelf.mode、background.record.mode、background.profile.mode 设为 "image"，各自的 .image 填写对应页面与模式的独立素材路径，并按画面配置 .color、.veil、.blur、.positionX、.positionY、.scale。采用 background-home-light.png 等按页面与模式命名的文件；theme.json 引用实际导出的图片格式。图标、按钮等素材可按实际外观在浅深模式间共享。
8. 按本文协议生成 manifest.json、theme.json 和引用的所有素材，打包为 主题名称.jttheme。
9. 书架和记录页顶部按钮使用 button.shelf.*、button.record.* 独立字段。每张透明 PNG／WebP 包含完整图标和底板。浅深模式及搜索展开、书房概览展开／收起、已选分组、视图切换、编辑／完成／锁定等状态按字段表分别制作。相同外观的状态可引用同一素材。
10. 提供可下载的 .jttheme 文件、设计说明和手机导入步骤。设计说明逐页列出场景、构图、浅深素材路径与背景参数，说明四个 Tab 各自的视觉特点。
11. 按本文“当前页面排版”安排素材留白，保留 App 的标题、书籍、卡片、统计和播控区域。字号、行高、间距、圆角、列数与页面结构沿用当前 App；主题 JSON 使用完整字段表中的现有键。页面文字与交互控件由 App 绘制，背景图片负责场景、纹理和装饰。
12. 背景采用等比铺满与裁剪，分别考虑窄窗、宽窗和横向窗口的可见区域。头图风格在成品素材内完成向下渐变至纯色，背景底色与渐变终点配合。播放器采用白色前景，浅深两套背景都为标题和播控保留清晰区域。
13. 阅读图片使用 background.reader.image，浅深素材分别写入 light、dark；需要保留现有纸张时填写空字符串。图片按阅读器实际配色选择，居中等比铺满，叠加已有阅读蒙层。阅读正文、字号和配色由阅读设置管理，个人阅读图片优先。设计时为连续正文、章节标题和页眉页脚留出清晰区域。
14. 书房文件夹通过 folder.* 的 11 个字段配置背板、前盖和配色。分层素材分别填入 backImage、frontImage，字母与箭头由 App 叠加；图片留空沿用组件造型，颜色留空沿用分组配色与套装文字色。

当前环境具备文件生成能力时，请直接生成并提供主题文件。
当前环境仅支持文本时，请给出完整 manifest.json、完整 theme.json、位图素材生成或栅格化脚本、简洁 SVG 图标源码和打包脚本，并列出依赖与执行命令。脚本应生成主题引用的全部 PNG／WebP 素材，再打包为 .jttheme；将尚待用户执行的步骤写清楚。
创作范围覆盖主页面、Tab、顶部按钮、功能图标、默认书封、播放器背景与阅读背景图片；材质呈现沿用 App 当前设置，阅读排版与配色沿用自身设置。
```

## 四个 Tab 的独立背景设计

四个 Tab 指首页、书架、记录、我的的页面背景；底部 Tab 图标继续分别提供常态与选中态。四页背景采用独立画面，页面差异体现在主体、场景和空间布局，文件命名、裁剪位置与调色承担辅助作用。

以下为“林间微光”的设计示例，实际场景可根据主题风格调整：

| 页面 | 场景与构图 | 浅色素材 | 深色素材 |
| --- | --- | --- | --- |
| 首页 `home` | 林间晨光／月光森林；枝叶围合，远景开阔，为推荐内容留出空间 | `assets/background-home-light.png` | `assets/background-home-dark.png` |
| 书架 `shelf` | 木屋书房／暖灯书房；窗边书桌与书柜布置在边缘，书封区域清晰 | `assets/background-shelf-light.png` | `assets/background-shelf-dark.png` |
| 记录 `record` | 山间步道／星夜山路；石阶引导视线，统计与足迹区域使用平缓纹理 | `assets/background-record-light.png` | `assets/background-record-dark.png` |
| 我的 `profile` | 静谧庭院／夜色庭院；树影与长椅环绕，账号与功能区域保持简洁 | `assets/background-profile-light.png` | `assets/background-profile-dark.png` |

在 `light` 和 `dark` 中分别填写四页完整的 `background.页面.*` 参数，四页的 `mode` 均使用 `"image"`。每个 `.image` 引用该页、该模式的专属成品；`.color`、`.veil`、`.blur`、`.positionX`、`.positionY`、`.scale` 依据对应画面设置。八张成品随主题包一并交付。

`background.common.*` 保留通用背景配置；四页独立效果由各自的 `background.home.*`、`background.shelf.*`、`background.record.*`、`background.profile.*` 决定。播放器继续使用 `background.player.*` 单独配置。

## 阅读背景图片

阅读背景使用独立图片钩子 `background.reader.image`。在 `light` 中填写 `assets/background-reader-light.png`，在 `dark` 中填写 `assets/background-reader-dark.png`；两组均可填写空字符串以沿用现有纸张。图片随主题包的 `assets/` 一起导入、保存和导出，主题包版本继续为 `schemaVersion: 1`。

显示顺序为当前阅读模式中启用的个人图片、对应配色的套装图片、当前阅读纸张。浅深选择依据阅读器实际配色，App 外观与阅读器各自选择自己的模式。阅读器跟随系统进入夜间时，个人白天图片保存在设置中，显示层使用 `dark` 套装图片或夜间纸张；当前模式字段为空时沿用纸张。

套装图片固定居中、等比铺满，并叠加当前阅读底色与阅读蒙层；蒙层初始值为 35%。该钩子只提供图片，缩放、焦点、模糊和独立底色参数属于主页面及播放器背景协议。个人图片继续沿用已有的图片模式与蒙层设置，套装应用和切换保留个人设置。

钩子覆盖在线正文、本地文字阅读与 EPUB 的应用排版。EPUB「使用文件排版」继续展示书内 CSS、图片与背景。字体、字号、行距、页边距、正文颜色及阅读进度沿用阅读器设置。

三端在“页面背景 → 阅读”选择浅深图片，并通过“阅读”预览查看连续正文上的效果。预览采用浅色羊皮纸／深色夜间配色与 35% 蒙层，实际阅读采用用户当前设置。素材宜使用低对比纸纹或轻量边缘装饰，为章节标题、连续正文和页眉页脚保留平缓区域，并考虑横向窗口的居中裁剪。

## 当前页面排版

书房文件夹使用 `folder.backImage` 和 `folder.frontImage` 两层图片。建议背板画布为 1000×740，前盖画布为 1000×422；透明 PNG／WebP 的轮廓与留白由素材表达。背板位于书封下方，前盖位于书封上方，前盖从主体高度的 43% 开始，占主体高度的 57%，随原展开动效旋转。素材按各自区域铺满，组件继续绘制字母与箭头；需要融入素材时可将 `folder.inkColor` 设为透明色。名称、数量、摘要保留在主体下方。

`folder.backColor`、`folder.frontTopColor`、`folder.frontBottomColor` 分别设置背板和前盖渐变，`folder.inkColor` 控制字母、箭头与空文件夹图标；另有背板／前盖描边、名称、数量和摘要颜色。图片优先替换对应层的颜色与描边。字段为空沿用分组默认配色，文字沿用套装语义色。所有字段支持浅深独立配置，11 项随主题包读写，版本保持为 1。

本节依据 2026-11-28 工作区中的页面与组件整理，描述当前 App 的排版及素材制作空间。主题设计在这些区域内安排配色、图案与视觉重心；页面位置和尺寸继续由 App 负责。

### 排版与主题字段的分工

| 内容 | 当前控制方式 | 制作时的表达方式 |
| --- | --- | --- |
| 页面底色、已接入的文字与卡片配色 | `color.*` 语义字段 | 分别配置浅深颜色，并结合真实页面查看效果 |
| 主页面与播放器背景图及其可见部分 | 对应背景字段的模式、图片、底色、蒙层、模糊、位置和缩放 | 在图片中安排主体与装饰，使用背景参数调整取景 |
| 阅读背景图片 | `background.reader.image`，结合阅读器配色与蒙层 | 制作浅深纸张图片，按居中铺满安排正文留白 |
| Tab、功能图标、顶部整按钮、默认书封 | 对应图片及配色字段 | 按组件显示区域制作素材，保留常态与选中态的视觉中心 |
| 字号、字体、行高、文字行数、卡片圆角与内外边距 | 页面和组件代码、系统字体设置 | 在设计说明中标注现有尺寸，素材为文字和控件留出空间 |
| 页面区域顺序、书架视图、网格列数、播放器分栏 | 现有布局及用户偏好 | 按当前结构设计，并查看窗口变化后的构图 |
| 材质强度、底栏排列、阅读正文排版 | App 对应设置 | 沿用用户当前选择 |

颜色字段作用于已经接入该字段的组件。书架和记录中的部分文字直接采用系统主次文字色，播放器采用白色文字与控制图标，“我的”菜单入口保留各自的彩色图标底板；设计时将这些前景与主题背景一同考虑。

### 文字层级与行距

布局尺寸以下文的 vp 为准，字号按当前 `fontSize` 设定值列示；位图尺寸采用 px。系统字体设置参与实际文字显示，素材中的文字留白应兼顾长书名与字号变化。

| 共用字号 | 当前值 | 用途 |
| --- | --- | --- |
| `AppFont.Caption` | 12 | 作者、进度、说明与辅助信息 |
| `AppFont.Body` | 14 | 普通正文、网格书名、设置说明 |
| `AppFont.BodyL` | 16 | 列表书名、菜单项主标题 |
| `AppFont.Title` | 18 | 内容板块标题、常用二级页标题 |
| `AppFont.TitleL` | 22 | 较大标题与重点数值 |
| `AppFont.Display` | 28 | 展示型标题与数字 |

页面还使用以下明确的局部字号：

| 区域 | 当前文字排版 |
| --- | --- |
| 书架与记录顶部标题 | 26，加粗；标题栏高度 56vp |
| 首页板块标题与推荐条目 | 板块标题 18；横排推荐书名 16、作者 12；网格书名 14，通常显示一行并以省略号收尾 |
| 书架网格与列表 | 网格书名 14、进度 12；列表书名 16、中等字重、最多两行，作者 14，辅助信息 12 |
| 记录每日一句 | 小标题 14；正文 15、行高 23、首行缩进 30fp；出处 12，按文字宽度排在右侧或下一行 |
| 阅听足迹 | 书名 16、中等字重；章节 12；类型、窄窗时间及进度 11 |
| 我的 | 账号名 20、中等字重；菜单项主标题 16、说明 12；分组说明 14 |
| 播放器 | 章节标题 20、加粗、最多两行；普通播放作者 14，朗读／字幕头部作者 12 |

普通标题与短说明使用组件自然行高。书架列表简介为 14，另加 4vp 行间距，最多两行；朗读段落使用 16、行高 26。设计说明应保留这些局部规则，背景中的装饰文字与 App 动态文字分开安排。

### 间距、圆角与卡片比例

| 项目 | 当前规则 |
| --- | --- |
| 共用间距 | `AppSpace` 依次为 4、8、12、16、24、32vp |
| 共用圆角 | `AppRadius` 依次为 4、8、12、16、24vp，胶囊使用大圆角 |
| 主页面水平留白 | 首页内容、普通书架、记录、我的通常为左右各 16vp；书房内容为左右各 20vp |
| 书架网格 | 列间距 12vp、行间距 16vp；封面与文字之间 8vp；书体宽高比 0.7 |
| 书架列表卡片 | 卡片间距 12vp、内边距 16vp、圆角 16vp；封面宽 80vp，书体宽高比 0.7；右侧文字与封面间距 12vp |
| 我的账号及菜单卡片 | 圆角 16vp，卡片组间距 24vp；头像 56×56vp；菜单图标底板 28×28vp、圆角 7vp；菜单行高度至少 56vp |
| 阅听足迹条目 | 封面区域 48×68vp；普通行高 88vp，宽窗行高 92vp；日期分隔行高 36vp |
| 顶部整按钮 | 主工具栏 36×36vp，书房分组面板 30×30vp；素材完整包含图标与底板 |
| 自制主题 Tab 图片 | 原生底栏图片容器为 28×28vp，标签字号 12；SVG 转换使用的 112×112px 是图片画布尺寸 |
| 物理书封 | `PhysicalBookCover` 使用 0.7 宽高比、1.2vp 圆角、2vp 纸页边与自身书脊效果 |

首页轮播和部分推荐条目沿用真实书封比例，未知尺寸时使用 0.75 占位比例。普通播放器大封面为 1:1、圆角 16vp；朗读和字幕头部改用 64／72vp 的方形小封面、圆角 12vp。

### 六个场景的区域顺序与构图

| 页面 | 当前区域顺序 | 素材安排 |
| --- | --- | --- |
| 首页 `home` | 顶部搜索与来源入口 → 频道／分类 → 推荐轮播与内容板块，或分类书籍网格 | 搜索与来源入口高 40vp，所在行高 56vp。上部与两侧可放轻量场景元素，推荐书封和文字后方保留平缓底色；内容数量由当前来源决定 |
| 书架 `shelf` | 56vp 标题与工具栏 → 搜索／类型筛选 → 网格、列表或书房 | 网格按连续书封区留白；列表按横向图文卡片留白。书房为日期与问候 → 最近阅听 → 文件夹分组，背景与这些组件共同构图 |
| 记录 `record` | 56vp 标题与工具栏 → 每日一句 → 累计／连续阅听胶囊 → 活动图 → 足迹筛选 → 按日期排列的记录 | 上部引用文字、统计胶囊和图表共享背景，中下部容纳连续记录；为小字号时间与进度保留清晰底色 |
| 我的 `profile` | 原生标题栏 → 账号卡 → 书源、设置、内容、系统及支持等菜单组 | 头像与账号信息占卡片左侧和中部，卡片图片以边缘装饰为主；菜单文字及右箭头由 App 绘制 |
| 播放器 `player` | 48vp 顶部操作行 → 封面与章节信息 → 进度 → 播放控制 → 底部功能入口 | 普通播放突出封面，朗读／字幕模式将空间交给正文。白字与按钮区域使用较平缓、偏暗的背景；浅色主题中的播放器同样保留这一前景关系 |
| 阅读 `reader` | 阅读页眉 → 章节标题与连续正文 → 阅读页脚；菜单按操作显示 | 中部为长段文字保留平缓底色，装饰集中在边缘。正文默认字号 18、行高倍率 1.9，实际值和页边距跟随阅读设置；套装图片居中铺满 |

页面背景作为独立底层覆盖视口，前景列表在其上滚动。装饰主体可放在内容边缘、顶部空隙或较平缓的底部区域；页面标题、真实书籍、统计数值和按钮保留为 App 动态内容。

`background.profileCard` 是账号卡内部的独立图片，按居中铺满裁剪。账号行与会员入口共同决定卡片高度，绘制时在中部保留可扩展的干净区域。通过 `SecondaryPageTheme` 接入的普通二级页面复用“我的”背景与半透明卡片；设计 `profile` 背景时同时考虑设置项的阅读清晰度。

### 默认书封的文字区域

`LocalBookCover` 以封面左上角为坐标起点，按组件自身宽高安排文字：

| 区域 | 位置与尺寸 | 文字 |
| --- | --- | --- |
| 书名 | 左侧约 14%、顶部 22%、宽度 72%、高度 32% | 居中、加粗、最多三行；字号取 `min(28, 封面宽度 × 0.125)` |
| 作者 | 左侧约 16%、顶部 66%、宽度 68%、高度 14% | 居中、最多两行；字号取 `min(18, 封面宽度 × 0.085)`，有作者时显示作者底色 |

为上述区域预留低纹理空间，背景可在上缘、下缘与侧边加入题签或插画。主题默认书封用于接入主题封面的组件；书架及阅听足迹使用的 `PhysicalBookCover` 当前显式采用默认套装书封和自身装饰。真实书籍封面继续来自书籍数据。

## 背景构图与裁剪

### 图片怎样进入页面

`ThemeBackdropComponent` 先按视口等比铺满图片，再叠加缩放、位置、模糊与蒙层。设视口为 `W × H`，图片原始尺寸为 `Iw × Ih`，模糊参数为 `b`，缩放百分比为 `s`，水平及垂直位置为 `px`、`py`，当前实现为：

```text
k = max((W + 4b) / Iw, (H + 4b) / Ih) × s / 100
显示宽度 = Iw × k
显示高度 = Ih × k
左偏移 = (W - 显示宽度) × px / 100
上偏移 = (H - 显示高度) × py / 100
```

`positionX` 的 0／50／100 分别将图片左侧／中部／右侧与视口对齐，`positionY` 同理对应顶部／中部／底部。位置调整作用于图片取景；前景标题、卡片和按钮继续按页面布局排列。图片在某个方向刚好贴合视口时，该方向的位置参数呈现相同取景。

`scale: "100"` 表示完成铺满后的起始尺寸，增加缩放会进一步放大并裁去边缘。模糊处理会预先放大图片，为模糊边缘预留空间。竖版图进入横向窗口时，应优先保证中部主体和外围渐变仍能组成完整场景。

### 头图、底色与蒙层

头图风格在成品图片中完成“上部插画 → 渐变 → 下部纯色”的连续过渡，纯色区域随整张图片一起参与铺满裁剪。`background.页面.color` 作为图片下方的底色，可与渐变终点使用同一颜色；透明图片区域会露出该底色。渐变过渡本身由素材承载。

主页面浅色模式的蒙层为白色，深色模式为 `#0D0D0D`；播放器始终使用暗色蒙层。`veil` 控制蒙层强度，同时影响素材和底色的最终观感。分别配置浅深成品，并使对应模式下的文字区域、渐变终点和底色协调。

### 系统安全区与底部连续背景

背景延伸至顶部与底部系统区域，文字和交互控件按当前安全区避让。状态栏高度、底部手势区域与左右避让值由 `WindowUtils` 获取；为背景绘图时保留可裁剪的边缘。

主 Tab 内容的基础底部避让为“底部安全区 + 4vp 底部间隔 + 60vp 浮动底栏 + 12vp 内容间隔”。API 24+ 且上下排列偏好生效时，再增加 72vp。避让放在滚动内容内部或列表尾部偏移中，页面底图连续延伸到系统底部区域。

记录页的统计胶囊保留沉浸材质，并按实际高度的一半设置圆角与外层裁剪；素材配合这种无外溢阴影的效果。底部 Tab 和迷你播放器继续由 App 绘制，页面背景提供连续的场景与底色。

## 窗口适配与预览

以下 `W` 为页面传入布局计算的容器宽度。折叠、旋转和分屏后按新的可用尺寸重新排版。

| 区域 | 当前尺寸规则 |
| --- | --- |
| 首页分类网格、书架网格 | `W < 320vp` 为 2 列；`320 ≤ W < 600vp` 为 3 列；`W ≥ 600vp` 为 `max(4, floor((W - 32) / 144))` 列 |
| 书房文件夹 | `W < 600vp` 为 2 列；其余为 `max(3, floor(W / 220))` 列，列间距 16vp；最近阅听从窄窗轮播切换为宽窗并排 |
| 普通书架列表 | 当前 App 使用单列卡片，文字区随容器展开 |
| 记录足迹 | `W ≥ 840vp` 时在左侧增加独立时间列、右侧增加进度区域，并将行高从 88vp 调至 92vp |
| 我的 | 当前 App 按容器宽度显示单列账号卡和菜单组，左右各留 16vp |
| 普通播放器 | `W ≥ 600vp` 时封面与文字／播控左右排列，栏间距 32vp；封面综合可用高度、窗口宽度及右栏空间确定，上限 320vp |
| 朗读／字幕播放器 | 沿用紧凑图文头部与正文区域，宽窗同样优先给正文和控制区分配空间 |
| App 主题制作器 | 宽度达到 760vp 时预览与编辑区左右排列，预览栏占 38%；窄窗上下排列 |

播放器将宽度小于 360vp 或高度小于 760vp 的窗口视为紧凑布局，水平内边距取 16vp，其余取 24vp；紧凑大封面再结合可用高度收缩。几何尺寸由容器驱动，背景素材通过裁剪与留白适应这些布局。

网页与 Windows 目前提供 400×880、834×1112、1280×800 三种逻辑画布，对应手机、平板和电脑预览，显示时再按编辑器空间缩放。这些是预览预设；主题素材像素尺寸按实际清晰度和裁剪需求选择。

App 的 `ThemeEditorPreview` 使用简化缩略组件；网页与 Windows 使用独立 HTML／CSS 绘制。网页宽窗中的书架列表为双列、“我的”内容居中限宽，而当前 App 对应页面采用上表的单列及边距规则。制作器适合查看素材、配色和取景关系，原生材质、真实书封、系统字号与最终页面布局以 App 为准。

三端均提供首页、书架、记录、我的、播放器、阅读六个预览场景。阅读预览使用示例正文与默认阅读配色，查看图片叠加 35% 蒙层后的清晰度；个人图片与具体书籍排版在 App 阅读页查看。

## 交付物与包结构

`.jttheme` 是 ZIP 压缩文件，扩展名为 `.jttheme`。压缩包根层直接放置 `manifest.json`、`theme.json` 与 `assets/`。下面的素材名称仅展示命名方式，实际素材由设计方案决定。

```text
林间微光.jttheme
├── manifest.json
├── theme.json
└── assets/
    ├── background-home-light.png
    ├── background-home-dark.png
    ├── background-shelf-light.png
    ├── background-shelf-dark.png
    ├── background-record-light.png
    ├── background-record-dark.png
    ├── background-profile-light.png
    ├── background-profile-dark.png
    ├── background-reader-light.png
    ├── background-reader-dark.png
    ├── player-light.png
    ├── player-dark.png
    ├── tab-home-normal.svg
    ├── tab-home-selected.svg
    ├── tab-shelf-normal.svg
    ├── tab-shelf-selected.svg
    ├── tab-record-normal.svg
    ├── tab-record-selected.svg
    ├── tab-profile-normal.svg
    ├── tab-profile-selected.svg
    ├── icon-search.svg
    ├── icon-filter.svg
    ├── icon-grid.svg
    ├── icon-list.svg
    ├── button-shelf-search.png
    ├── button-shelf-search-active.png
    ├── button-shelf-overview-expand.png
    ├── button-shelf-overview-collapse.png
    ├── button-record-filter.png
    ├── button-record-filter-active.png
    ├── cover-default.png
    ├── cover-local.png
    └── cover-player.png
```

`manifest.json` 内容固定为：

```json
{
  "format": "jianting.theme",
  "schemaVersion": 1,
  "theme": "theme.json"
}
```

两个 JSON 文件使用 UTF-8 编码和标准 JSON 语法。包结构是压缩内容的根目录；制作目录的名称留在包外。

## theme.json 顶层字段

| 字段 | JSON 类型 | 取值与用途 |
| --- | --- | --- |
| `format` | 字符串 | 固定 `"jianting.theme"` |
| `schemaVersion` | 数字 | 固定 `1` |
| `id` | 字符串 | 主题标识，建议 `custom-英文短名`，如 `custom-forest-glow`；App 导入时生成本地标识 |
| `name` | 字符串 | 用户看到的主题名称 |
| `description` | 字符串 | 主题说明 |
| `baseThemeId` | 字符串 | AI 新主题使用 `"default"`，其上叠加本文件定义的字段 |
| `light` | 数组 | 浅色字段，元素为 `{"key":"字段名","value":"字段值"}` |
| `dark` | 数组 | 深色字段，格式与 `light` 相同 |

`light` 与 `dark` 分别读取各自的字段。生成完整主题时，按后文 148 项表格分别填写两组，使用表中浅色值与深色值作为创作起点。每组内每个键保留一条，图片可按实际设计填入路径或空字符串。

所有字段项的 `value` 都是字符串，例如 `"40"`、`"true"`、`"0"`。顶层的 `schemaVersion` 使用数字。材质强度与底栏样式由 App 当前偏好管理；旧包携带的 `materialStyle`、`verticalBottomTabs` 在导入时忽略，再次导出时移除。

主题包的版本为 `1`。App 内部外观选择记录的版本属于另一份存储协议。

## 结构示例

下面展示顶层结构与常用字段的写法。正式交付按完整字段表补齐浅深两组，并提供每个图片引用对应的素材。

```json
{
  "format": "jianting.theme",
  "schemaVersion": 1,
  "id": "custom-forest-glow",
  "name": "林间微光",
  "description": "暖纸苔绿的白昼，松墨柔金的夜色",
  "baseThemeId": "default",
  "light": [
    { "key": "color.brand", "value": "#50765B" },
    { "key": "color.textPrimary", "value": "#27372D" },
    { "key": "background.common.mode", "value": "solid" },
    { "key": "background.common.image", "value": "" },
    { "key": "background.common.color", "value": "#F3F1E6" },
    { "key": "background.common.veil", "value": "0" },
    { "key": "background.home.mode", "value": "image" },
    { "key": "background.home.image", "value": "assets/background-home-light.png" },
    { "key": "background.home.color", "value": "#F3F1E6" },
    { "key": "background.home.veil", "value": "20" },
    { "key": "background.home.blur", "value": "0" },
    { "key": "background.home.positionX", "value": "50" },
    { "key": "background.home.positionY", "value": "40" },
    { "key": "background.home.scale", "value": "100" },
    { "key": "background.shelf.mode", "value": "image" },
    { "key": "background.shelf.image", "value": "assets/background-shelf-light.png" },
    { "key": "background.shelf.color", "value": "#F0E8DA" },
    { "key": "background.shelf.veil", "value": "25" },
    { "key": "background.shelf.blur", "value": "0" },
    { "key": "background.shelf.positionX", "value": "50" },
    { "key": "background.shelf.positionY", "value": "50" },
    { "key": "background.shelf.scale", "value": "100" },
    { "key": "background.record.mode", "value": "image" },
    { "key": "background.record.image", "value": "assets/background-record-light.png" },
    { "key": "background.record.color", "value": "#EAF0E4" },
    { "key": "background.record.veil", "value": "25" },
    { "key": "background.record.blur", "value": "0" },
    { "key": "background.record.positionX", "value": "50" },
    { "key": "background.record.positionY", "value": "55" },
    { "key": "background.record.scale", "value": "100" },
    { "key": "background.profile.mode", "value": "image" },
    { "key": "background.profile.image", "value": "assets/background-profile-light.png" },
    { "key": "background.profile.color", "value": "#F4EEDC" },
    { "key": "background.profile.veil", "value": "20" },
    { "key": "background.profile.blur", "value": "0" },
    { "key": "background.profile.positionX", "value": "50" },
    { "key": "background.profile.positionY", "value": "45" },
    { "key": "background.profile.scale", "value": "100" },
    { "key": "background.player.mode", "value": "cover" },
    { "key": "background.player.color", "value": "#253E30" },
    { "key": "background.reader.image", "value": "assets/background-reader-light.png" },
    { "key": "background.player.blur", "value": "40" },
    { "key": "background.player.veil", "value": "70" },
    { "key": "tab.home.normal", "value": "assets/tab-home-normal.svg" },
    { "key": "tab.home.selected", "value": "assets/tab-home-selected.svg" },
    { "key": "tab.normalColor", "value": "#68766A" },
    { "key": "tab.selectedColor", "value": "#50765B" },
    { "key": "button.shelf.search", "value": "assets/button-shelf-search.png" },
    { "key": "button.shelf.searchActive", "value": "assets/button-shelf-search-active.png" },
    { "key": "button.shelf.overviewExpand", "value": "assets/button-shelf-overview-expand.png" },
    { "key": "button.shelf.overviewCollapse", "value": "assets/button-shelf-overview-collapse.png" },
    { "key": "button.record.filter", "value": "assets/button-record-filter.png" },
    { "key": "button.record.filterActive", "value": "assets/button-record-filter-active.png" },
    { "key": "cover.decoration", "value": "2" },
    { "key": "cover.illustratedPlaceholder", "value": "true" }
  ],
  "dark": [
    { "key": "color.brand", "value": "#B6C997" },
    { "key": "color.textPrimary", "value": "#E9EDDF" },
    { "key": "background.common.mode", "value": "solid" },
    { "key": "background.common.image", "value": "" },
    { "key": "background.common.color", "value": "#17231B" },
    { "key": "background.common.veil", "value": "0" },
    { "key": "background.home.mode", "value": "image" },
    { "key": "background.home.image", "value": "assets/background-home-dark.png" },
    { "key": "background.home.color", "value": "#17231B" },
    { "key": "background.home.veil", "value": "25" },
    { "key": "background.home.blur", "value": "0" },
    { "key": "background.home.positionX", "value": "50" },
    { "key": "background.home.positionY", "value": "40" },
    { "key": "background.home.scale", "value": "100" },
    { "key": "background.shelf.mode", "value": "image" },
    { "key": "background.shelf.image", "value": "assets/background-shelf-dark.png" },
    { "key": "background.shelf.color", "value": "#282219" },
    { "key": "background.shelf.veil", "value": "30" },
    { "key": "background.shelf.blur", "value": "0" },
    { "key": "background.shelf.positionX", "value": "50" },
    { "key": "background.shelf.positionY", "value": "50" },
    { "key": "background.shelf.scale", "value": "100" },
    { "key": "background.record.mode", "value": "image" },
    { "key": "background.record.image", "value": "assets/background-record-dark.png" },
    { "key": "background.record.color", "value": "#192623" },
    { "key": "background.record.veil", "value": "30" },
    { "key": "background.record.blur", "value": "0" },
    { "key": "background.record.positionX", "value": "50" },
    { "key": "background.record.positionY", "value": "55" },
    { "key": "background.record.scale", "value": "100" },
    { "key": "background.profile.mode", "value": "image" },
    { "key": "background.profile.image", "value": "assets/background-profile-dark.png" },
    { "key": "background.profile.color", "value": "#25251C" },
    { "key": "background.profile.veil", "value": "25" },
    { "key": "background.profile.blur", "value": "0" },
    { "key": "background.profile.positionX", "value": "50" },
    { "key": "background.profile.positionY", "value": "45" },
    { "key": "background.profile.scale", "value": "100" },
    { "key": "background.player.mode", "value": "cover" },
    { "key": "background.player.color", "value": "#18261D" },
    { "key": "background.reader.image", "value": "assets/background-reader-dark.png" },
    { "key": "background.player.blur", "value": "40" },
    { "key": "background.player.veil", "value": "70" },
    { "key": "tab.home.normal", "value": "assets/tab-home-normal.svg" },
    { "key": "tab.home.selected", "value": "assets/tab-home-selected.svg" },
    { "key": "tab.normalColor", "value": "#B0B8AA" },
    { "key": "tab.selectedColor", "value": "#B6C997" },
    { "key": "button.shelf.search", "value": "assets/button-shelf-search.png" },
    { "key": "button.shelf.searchActive", "value": "assets/button-shelf-search-active.png" },
    { "key": "button.shelf.overviewExpand", "value": "assets/button-shelf-overview-expand.png" },
    { "key": "button.shelf.overviewCollapse", "value": "assets/button-shelf-overview-collapse.png" },
    { "key": "button.record.filter", "value": "assets/button-record-filter.png" },
    { "key": "button.record.filterActive", "value": "assets/button-record-filter-active.png" },
    { "key": "cover.decoration", "value": "2" },
    { "key": "cover.illustratedPlaceholder", "value": "true" }
  ]
}
```

## 颜色与素材约定

- 颜色格式为 `#RRGGBB` 或 `#AARRGGBB`。八位写法的前两位是透明度，`00` 表示全透明，`FF` 表示完全实色；`#80FFFFFF` 表示约半透明白色。
- 图片字段填写包内相对路径，例如 `assets/tab-home-selected.svg`。路径使用正斜杠，大小写与实际文件名保持一致。
- 素材直接放在 `assets/` 这一层目录，文件名建议使用英文字母、数字与连字符。
- 协议支持 PNG、JPEG、WebP 和 SVG。制作时按下表选择格式：复杂画面使用位图，简洁图标可使用 SVG。
- 包内所有 SVG 的根节点必须显式声明 `width`、`height` 和 `viewBox`。该要求覆盖浅深模式、常态与选中态的 Tab 图标及功能图标；宽高使用明确的正数，已有素材按下方尺寸修复示例补齐。
- 图片格式转换通过实际渲染或编码完成，再同步修改字段引用和文件名。例如将首页浅色 SVG 插画栅格化为 PNG 后，字段填写 `assets/background-home-light.png`。
- 图片字段为空字符串时使用基础套装或对应控件原有表现。选择图片背景时，同时填写对应的 `.image` 素材路径。
- 四个主页面背景按页面与浅深模式分别提供，共八张独立成品。图标、顶部按钮等素材可根据实际外观在浅深模式间共享，分享包内放入两组字段实际引用的全部文件。
- 素材尺寸属于设计选择：Tab 和功能图标建议方形透明画布；页面背景重点考虑窗口裁剪；在线及本地默认书封建议竖版，播放器默认书封建议方形。主体位置可通过背景参数调整。

## 素材格式与绘制成本

| 素材用途 | 推荐交付格式 | 制作方式 |
| --- | --- | --- |
| 主页面、播放器的复杂背景 | PNG／WebP | 将插画、像素块、纹理与固定装饰合成为一张位图 |
| 默认书封、账号卡插画 | PNG／WebP | 在制作端完成细节绘制，按展示比例导出 |
| 简洁 Tab、搜索、筛选等图标 | SVG 或透明 PNG／WebP | SVG 采用少量路径或基础图形，统一画布和视觉中心 |
| 细节丰富的图标 | 透明 PNG／WebP | 保留透明背景，将复杂图形合成为位图 |
| 书架与记录页顶部整按钮 | 透明 PNG／WebP | 将图标和底板合成一张方形画布，保留外围透明区域；每个按钮及状态分别引用 |
| 纯色背景 | 主题字段 | 使用 `mode: "solid"` 与对应 `color`，直接表达底色 |

主题包体积反映压缩后的存储大小。SVG 还包含待解析和绘制的图形；大量矩形、路径或装饰即使压缩得很小，仍会增加渲染工作。复杂插画优先在制作端完成栅格化，让 App 加载最终位图。SVG 创作源稿可单独保留，主题包放入字段实际引用的成品素材。

简洁 SVG 使用明确的 `width`、`height`、`viewBox`、颜色和自包含的静态路径。密集像素块、重复纹理、复杂滤镜及多层固定装饰统一在导出阶段合成为 PNG／WebP。像素画可先在目标像素网格绘制，再以整数倍、最近邻方式放大并导出 PNG 或无损 WebP，以保留清晰方块边缘。

位图像素尺寸依据目标显示区域、裁剪比例和缩放需求确定；更大的像素面积也会增加解码后的内存占用。固定的插画阴影与柔化效果可合入成品图片，主题中的实时 `blur` 按需要设置。主题包协议继续使用原有字段和参数范围，以上规则用于指导素材制作。

具备图片生成能力的 AI 直接输出位图素材。仅输出文本的 AI 应提供能生成这些位图的完整脚本；以 SVG 作为中间源稿时，脚本包含栅格化步骤、依赖和运行命令，再将生成的 PNG／WebP 与 JSON 一起打包。交付说明应区分已生成的文件和等待用户运行的脚本。

素材选择用于降低绘制开销；实际滑动流畅度还取决于 App 的布局、刷新与图片渲染实现，效果以设备呈现为准。

## SVG 尺寸与已有主题修复

HarmonyOS ImageKit 的 SVG 解码要求根节点显式设置 `width` 和 `height`。`viewBox` 描述绘图坐标范围，`width`、`height` 指定图片尺寸。主题导入与制作器的图片转换链路依赖这些属性；缺少宽高可能引发解码失败，表现为导入失败或制作器加载报错。

新制作的 SVG 同时写齐三个属性。例如，48×48 图标的完整声明如下：

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <path d="M8 22L24 8L40 22V40H8Z" fill="#292724"/>
</svg>
```

修复已有主题时，读取每张 SVG 根节点的 `viewBox="minX minY W H"`，将第三项 `W` 填入缺少的 `width`，将第四项 `H` 填入缺少的 `height`。保留已有尺寸、原始 `viewBox`、颜色与绘图路径。例如：

| 原始 viewBox | 补齐的尺寸属性 |
| --- | --- |
| `0 0 24 24` | `width="24" height="24"` |
| `0 0 32 32` | `width="32" height="32"` |
| `0 0 48 48` | `width="48" height="48"` |

将补齐后的 SVG 放回包内原素材路径，沿用 `theme.json` 的引用，再将根层的 `manifest.json`、`theme.json` 和 `assets/` 重新打包为 `.jttheme`。浏览器预览与 App 解码各自使用对应的图片处理链路，交付素材统一遵循上述显式尺寸要求。

## 字段的实际作用

背景参数采用 `background.场景.参数`。通用场景为 `common`，四个主页面为 `home`、`shelf`、`record`、`profile`，播放器为 `player`。阅读场景 `reader` 使用独立的 `image` 字段，显示规则见[阅读背景图片](#阅读背景图片)。以下模式与参数表适用于通用、主页面和播放器。

| 场景 | 可用模式 | 作用 |
| --- | --- | --- |
| 通用 | `theme` / `solid` / `image` | 采用基础套装背景、纯色或图片 |
| 四个主页面 | `common` / `theme` / `solid` / `image` | 跟随通用，或单独采用基础套装、纯色、图片 |
| 播放器 | `cover` / `solid` / `image` | 跟随当前书封、纯色或自选图片 |

页面选择 `common` 时，整组背景参数取自 `background.common.*`。页面的独立参数在选择 `solid` 或 `image` 时使用。`theme` 使用基础套装背景，并由其已接入的 `color.*` 字段参与配色。

后文完整字段表保留编辑器的实际默认值，四个主页面的默认模式为 `"common"`。按本规范生成 AI 主题时，将浅深两组中的四个页面模式填写为 `"image"`，引用各页独立素材，并填写对应参数，以实现四页各异的背景。

| 参数 | 数值范围 | 含义 |
| --- | --- | --- |
| `color` | 颜色字符串 | 背景底色 |
| `veil` | 0–90 | 蒙层强度；主页面浅色模式用白色蒙层、深色模式用暗色蒙层；播放器使用暗色蒙层 |
| `blur` | 0–60 | 图片或播放器书封背景的模糊强度 |
| `positionX` | 0–100 | 图片水平位置：0 左、50 中、100 右 |
| `positionY` | 0–100 | 图片垂直位置：0 上、50 中、100 下 |
| `scale` | 100–180 | 图片缩放百分比；100 为填满背景后的基础大小 |

播放器 `cover` 模式读取当前书籍封面，使用底色、模糊与蒙层；`solid` 使用底色与蒙层；`image` 另使用包内图片、水平位置、垂直位置和缩放。播放器文字及控制区域采用 App 原有呈现，背景设计需为文字与按钮留出清晰区域。

四个 Tab 分别配置 `.normal` 与 `.selected` 图片。图片保留素材原色，`tab.normalColor` 与 `tab.selectedColor` 作用于文字和系统符号。选中图片为空时沿用常态图片；两张图片均为空时沿用基础图标。双态素材宜使用一致的画布和视觉中心。

功能图标的精确键名是 `icon.Search`、`icon.Filter`、`icon.Grid`、`icon.List`，大小写按字段表填写。右箭头统一采用系统符号，尺寸与配色由页面设置决定；旧主题中的 `icon.ChevronRight` 在导入及再次导出时移除。

## 顶部整按钮的绘制与状态

`button.shelf.*` 与 `button.record.*` 接管对应按钮的完整外观。图片包含图标、底板、描边及固定装饰，透明部分露出页面背景。App 按素材原色、等比包含方式显示，主题素材自己决定轮廓。主工具栏使用 36 vp 方形区域，书房分组面板的按钮使用 30 vp 方形区域；图片按目标设备像素密度准备清晰的方形画布。

App 保留原有点击范围、菜单、搜索展开、长按和编辑逻辑，按下时降低整张图片的透明度作为反馈。字段留空时显示对应状态的原有按钮；记录筛选的原有中心图标继续读取 `icon.Filter`。状态需要相同外观时，在各状态字段填写同一素材路径。

书架的 `searchActive` 用于搜索展开或已输入关键词，`groupActive` 用于已选分组，`groupManage` 用于书房模式的分组管理。书房概览收起时，搜索右侧的按钮使用 `overviewExpand`，留空显示向下箭头。概览展开时使用 `overviewCollapse`，留空显示向上箭头。`viewList`、`viewCollection`、`viewGrid` 表示点击后切换到的目标视图。`add`、`expand`、`collapse`、`close` 用于书房分组面板顶部。

记录的 `filterActive` 用于已选择内容类型，`edit`、`done`、`locked` 分别对应编辑入口、完成编辑和编辑锁定。`back` 用于独立记录页面的返回按钮，`history` 用于历史入口及其返回操作。

三端制作器在“顶部按钮”中按书架和记录分组，点击字段下方“状态预览”可查看该状态的整按钮效果。每个字段分别配置浅色与深色素材。主题包继续使用版本 1，旧主题按其已有字段呈现。

`cover.placeholder`、`cover.localPlaceholder`、`cover.playerPlaceholder` 分别提供在线书、本地书与播放器的默认封面。真实书籍封面沿用书籍数据。`cover.decoration` 使用字符串 `"0"` 简洁、`"1"` 边框、`"2"` 书脊；`cover.illustratedPlaceholder` 控制默认书封的书名排版。

`background.profileCard` 提供“我的”账号卡图片。`background.coverBackdrop` 控制首页与详情的书封氛围效果，播放器背景由 `background.player.*` 单独配置。

## 完整字段表（148 项）

表中浅色值与深色值来自制作器字段表，用于完整新主题的默认起点。它们表示编辑默认值；省略字段时，App 会按基础套装及对应控件的规则呈现。AI 交付时填齐两组字段，便于明确表达整个主题。

“颜色”采用前述颜色格式；“图片”采用 `assets/文件名` 或 `""`。数值与开关在 `value` 中也使用字符串。

### 配色（36 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `color.background` | 页面底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `color.surface` | 卡片底色 | 颜色 | `"#FFFFFF"` | `"#25272A"` |
| `color.settingsBackground` | 设置页底色 | 颜色 | `"#F5F3EF"` | `"#18191B"` |
| `color.profileMenuSurface` | 我的菜单底色 | 颜色 | `"#FFFFFF"` | `"#25272A"` |
| `color.textPrimary` | 主要文字 | 颜色 | `"#292724"` | `"#F1EFEB"` |
| `color.textSecondary` | 次要文字 | 颜色 | `"#77736D"` | `"#B0ABA3"` |
| `color.textTertiary` | 辅助文字 | 颜色 | `"#A5A099"` | `"#817C76"` |
| `color.iconPrimary` | 主要图标 | 颜色 | `"#3B3732"` | `"#ECE7E1"` |
| `color.iconSecondary` | 辅助图标 | 颜色 | `"#888179"` | `"#AAA298"` |
| `color.divider` | 分隔线 | 颜色 | `"#1A63584A"` | `"#26FFFFFF"` |
| `color.appDivider` | 内容分隔线 | 颜色 | `"#1A63584A"` | `"#26FFFFFF"` |
| `color.brand` | 主题色 | 颜色 | `"#C4475B"` | `"#EF8DA0"` |
| `color.brandHover` | 主题悬停色 | 颜色 | `"#B74052"` | `"#E38295"` |
| `color.brandPressed` | 主题按下色 | 颜色 | `"#A33547"` | `"#CC7183"` |
| `color.brandDisabled` | 主题弱化色 | 颜色 | `"#66C4475B"` | `"#66EF8DA0"` |
| `color.brandSoft` | 主题浅底色 | 颜色 | `"#22C4475B"` | `"#22EF8DA0"` |
| `color.brandDark` | 主题深色 | 颜色 | `"#983747"` | `"#C46C7D"` |
| `color.onBrand` | 主题色上的文字 | 颜色 | `"#FFFFFF"` | `"#251519"` |
| `color.controlFallback` | 控件底色 | 颜色 | `"#E6FFFFFF"` | `"#DB282A2D"` |
| `color.controlTint` | 控件光感色 | 颜色 | `"#44FFFFFF"` | `"#22FFFFFF"` |
| `color.stroke` | 材质描边 | 颜色 | `"#66FFFFFF"` | `"#22FFFFFF"` |
| `color.shadow` | 阴影颜色 | 颜色 | `"#1A302820"` | `"#44000000"` |
| `color.homeTop` | 首页渐变顶部 | 颜色 | `"#F2E6DA"` | `"#272421"` |
| `color.homeMid` | 首页渐变中部 | 颜色 | `"#F7F2EB"` | `"#1D1D20"` |
| `color.homeBottom` | 首页渐变底部 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `color.statusScrim` | 状态栏蒙层 | 颜色 | `"#88F7F4EF"` | `"#88161719"` |
| `color.floatingMask` | 底部渐隐色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `color.homeAccent` | 首页强调色 | 颜色 | `"#C4475B"` | `"#EF8DA0"` |
| `color.homeAccentSoft` | 首页强调浅色 | 颜色 | `"#22C4475B"` | `"#22EF8DA0"` |
| `color.homeControl` | 首页控件底色 | 颜色 | `"#BBFFFFFF"` | `"#BB2C2B2D"` |
| `color.homeSurface` | 首页卡片底色 | 颜色 | `"#DFFFFFFF"` | `"#DD27282B"` |
| `color.homeShadow` | 首页阴影 | 颜色 | `"#183C3025"` | `"#44000000"` |
| `color.progressTrack` | 进度轨道 | 颜色 | `"#246B6055"` | `"#33FFFFFF"` |
| `color.detailTop` | 详情顶部蒙层 | 颜色 | `"#443B3025"` | `"#AA141414"` |
| `color.detailMid` | 详情中部蒙层 | 颜色 | `"#CCF7F4EF"` | `"#CC161719"` |
| `color.detailBottom` | 详情底部 | 颜色 | `"#F7F4EF"` | `"#161719"` |

### 页面背景（43 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `background.common.mode` | 通用背景 | `"theme"` 跟随基础套装 / `"solid"` 纯色 / `"image"` 图片 | `"theme"` | `"theme"` |
| `background.common.image` | 通用图片 | 图片 | `""` | `""` |
| `background.common.color` | 通用底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `background.common.veil` | 通用蒙层 | `"0"`–`"90"` | `"0"` | `"0"` |
| `background.common.blur` | 通用模糊 | `"0"`–`"60"` | `"0"` | `"0"` |
| `background.common.positionX` | 通用水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.common.positionY` | 通用垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.common.scale` | 通用缩放 | `"100"`–`"180"` | `"100"` | `"100"` |
| `background.home.mode` | 首页背景 | `"common"` 跟随通用 / `"theme"` 跟随基础套装 / `"solid"` 纯色 / `"image"` 图片 | `"common"` | `"common"` |
| `background.home.image` | 首页图片 | 图片 | `""` | `""` |
| `background.home.color` | 首页底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `background.home.veil` | 首页蒙层 | `"0"`–`"90"` | `"0"` | `"0"` |
| `background.home.blur` | 首页模糊 | `"0"`–`"60"` | `"0"` | `"0"` |
| `background.home.positionX` | 首页水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.home.positionY` | 首页垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.home.scale` | 首页缩放 | `"100"`–`"180"` | `"100"` | `"100"` |
| `background.shelf.mode` | 书架背景 | `"common"` 跟随通用 / `"theme"` 跟随基础套装 / `"solid"` 纯色 / `"image"` 图片 | `"common"` | `"common"` |
| `background.shelf.image` | 书架图片 | 图片 | `""` | `""` |
| `background.shelf.color` | 书架底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `background.shelf.veil` | 书架蒙层 | `"0"`–`"90"` | `"0"` | `"0"` |
| `background.shelf.blur` | 书架模糊 | `"0"`–`"60"` | `"0"` | `"0"` |
| `background.shelf.positionX` | 书架水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.shelf.positionY` | 书架垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.shelf.scale` | 书架缩放 | `"100"`–`"180"` | `"100"` | `"100"` |
| `background.record.mode` | 记录背景 | `"common"` 跟随通用 / `"theme"` 跟随基础套装 / `"solid"` 纯色 / `"image"` 图片 | `"common"` | `"common"` |
| `background.record.image` | 记录图片 | 图片 | `""` | `""` |
| `background.record.color` | 记录底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `background.record.veil` | 记录蒙层 | `"0"`–`"90"` | `"0"` | `"0"` |
| `background.record.blur` | 记录模糊 | `"0"`–`"60"` | `"0"` | `"0"` |
| `background.record.positionX` | 记录水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.record.positionY` | 记录垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.record.scale` | 记录缩放 | `"100"`–`"180"` | `"100"` | `"100"` |
| `background.profile.mode` | 我的背景 | `"common"` 跟随通用 / `"theme"` 跟随基础套装 / `"solid"` 纯色 / `"image"` 图片 | `"common"` | `"common"` |
| `background.profile.image` | 我的图片 | 图片 | `""` | `""` |
| `background.profile.color` | 我的底色 | 颜色 | `"#F7F4EF"` | `"#161719"` |
| `background.profile.veil` | 我的蒙层 | `"0"`–`"90"` | `"0"` | `"0"` |
| `background.profile.blur` | 我的模糊 | `"0"`–`"60"` | `"0"` | `"0"` |
| `background.profile.positionX` | 我的水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.profile.positionY` | 我的垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.profile.scale` | 我的缩放 | `"100"`–`"180"` | `"100"` | `"100"` |
| `background.profileCard` | 我的账号卡图片 | 图片 | `""` | `""` |
| `background.reader.image` | 阅读背景图片 | 图片；按阅读配色选择浅深素材 | `""` | `""` |
| `background.coverBackdrop` | 书封氛围背景 | `"true"` / `"false"` | `"true"` | `"true"` |

### 底部 Tab（10 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `tab.home.normal` | 首页常态图标 | 图片 | `""` | `""` |
| `tab.home.selected` | 首页选中图标 | 图片 | `""` | `""` |
| `tab.shelf.normal` | 书架常态图标 | 图片 | `""` | `""` |
| `tab.shelf.selected` | 书架选中图标 | 图片 | `""` | `""` |
| `tab.record.normal` | 记录常态图标 | 图片 | `""` | `""` |
| `tab.record.selected` | 记录选中图标 | 图片 | `""` | `""` |
| `tab.profile.normal` | 我的常态图标 | 图片 | `""` | `""` |
| `tab.profile.selected` | 我的选中图标 | 图片 | `""` | `""` |
| `tab.normalColor` | Tab 常态颜色 | 颜色 | `"#77736D"` | `"#B0ABA3"` |
| `tab.selectedColor` | Tab 选中颜色 | 颜色 | `"#C4475B"` | `"#EF8DA0"` |

### 顶部按钮（25 项）

全部为图片字段，浅深默认值均为 `""`。填写包内透明图片路径，主工具栏与分组面板的用途见前文。

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `button.shelf.search` | 书架搜索 | 图片 | `""` | `""` |
| `button.shelf.searchActive` | 书架搜索展开或已输入 | 图片 | `""` | `""` |
| `button.shelf.overviewExpand` | 展开书房概览（概览收起时显示） | 图片 | `""` | `""` |
| `button.shelf.overviewCollapse` | 收起书房概览（概览展开时显示） | 图片 | `""` | `""` |
| `button.shelf.filter` | 书架状态筛选 | 图片 | `""` | `""` |
| `button.shelf.group` | 书架分组 | 图片 | `""` | `""` |
| `button.shelf.groupActive` | 书架已选分组 | 图片 | `""` | `""` |
| `button.shelf.groupManage` | 书房分组管理 | 图片 | `""` | `""` |
| `button.shelf.import` | 书架本地导入 | 图片 | `""` | `""` |
| `button.shelf.updates` | 书架更新 | 图片 | `""` | `""` |
| `button.shelf.viewList` | 书架切换列表 | 图片 | `""` | `""` |
| `button.shelf.viewCollection` | 书架切换书房 | 图片 | `""` | `""` |
| `button.shelf.viewGrid` | 书架切换网格 | 图片 | `""` | `""` |
| `button.shelf.add` | 书房分组添加书籍 | 图片 | `""` | `""` |
| `button.shelf.expand` | 书房分组展开 | 图片 | `""` | `""` |
| `button.shelf.collapse` | 书房分组收起 | 图片 | `""` | `""` |
| `button.shelf.close` | 书房分组关闭 | 图片 | `""` | `""` |
| `button.record.back` | 记录页返回 | 图片 | `""` | `""` |
| `button.record.filter` | 记录内容筛选 | 图片 | `""` | `""` |
| `button.record.filterActive` | 记录内容已筛选 | 图片 | `""` | `""` |
| `button.record.excerpt` | 记录摘录 | 图片 | `""` | `""` |
| `button.record.history` | 记录历史 | 图片 | `""` | `""` |
| `button.record.edit` | 记录编辑 | 图片 | `""` | `""` |
| `button.record.done` | 记录编辑完成 | 图片 | `""` | `""` |
| `button.record.locked` | 记录编辑锁定 | 图片 | `""` | `""` |

### 书房文件夹（11 项）

各字段浅深默认值为空字符串。图片为空沿用组件造型；颜色为空沿用分组配色、现有描边及套装文字色。

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `folder.backImage` | 背板图片 | 图片 | `""` | `""` |
| `folder.frontImage` | 前盖图片 | 图片 | `""` | `""` |
| `folder.backColor` | 背板颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.frontTopColor` | 前盖渐变起色 | 颜色或空字符串 | `""` | `""` |
| `folder.frontBottomColor` | 前盖渐变终色 | 颜色或空字符串 | `""` | `""` |
| `folder.inkColor` | 字母与图标颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.backEdgeColor` | 背板描边颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.frontEdgeColor` | 前盖描边颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.titleColor` | 文件夹名称颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.countColor` | 书籍数量颜色 | 颜色或空字符串 | `""` | `""` |
| `folder.summaryColor` | 书名摘要颜色 | 颜色或空字符串 | `""` | `""` |

### 功能图标（4 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `icon.Search` | 搜索图标 | 图片 | `""` | `""` |
| `icon.Filter` | 筛选图标 | 图片 | `""` | `""` |
| `icon.Grid` | 网格图标 | 图片 | `""` | `""` |
| `icon.List` | 列表图标 | 图片 | `""` | `""` |

### 书封装饰（11 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `cover.placeholder` | 默认书封 | 图片 | `""` | `""` |
| `cover.localPlaceholder` | 本地默认书封 | 图片 | `""` | `""` |
| `cover.playerPlaceholder` | 播放默认书封 | 图片 | `""` | `""` |
| `cover.title` | 书名颜色 | 颜色 | `"#FFF4E6"` | `"#FFF4E6"` |
| `cover.localTitle` | 本地书名颜色 | 颜色 | `"#493E35"` | `"#E9DFD2"` |
| `cover.author` | 作者颜色 | 颜色 | `"#64584B"` | `"#CDC0AF"` |
| `cover.authorBackground` | 作者底色 | 颜色 | `"#00000000"` | `"#00000000"` |
| `cover.label` | 标签底色 | 颜色 | `"#AA493E35"` | `"#AA493E35"` |
| `cover.edge` | 书封边缘 | 颜色 | `"#776B5D"` | `"#BFB2A0"` |
| `cover.decoration` | 书封装饰 | `"0"` 简洁 / `"1"` 边框 / `"2"` 书脊 | `"0"` | `"0"` |
| `cover.illustratedPlaceholder` | 默认书封显示书名 | `"true"` / `"false"` | `"false"` | `"false"` |

### 播放器背景（8 项）

| 字段 key | 中文含义 | 格式或取值 | 浅色默认值 | 深色默认值 |
| --- | --- | --- | --- | --- |
| `background.player.mode` | 播放器背景 | `"cover"` 跟随书封 / `"solid"` 纯色 / `"image"` 图片 | `"cover"` | `"cover"` |
| `background.player.image` | 播放器图片 | 图片 | `""` | `""` |
| `background.player.color` | 播放器底色 | 颜色 | `"#3B4650"` | `"#3B4650"` |
| `background.player.veil` | 播放器蒙层 | `"0"`–`"90"` | `"70"` | `"70"` |
| `background.player.blur` | 播放器模糊 | `"0"`–`"60"` | `"40"` | `"40"` |
| `background.player.positionX` | 播放器水平位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.player.positionY` | 播放器垂直位置 | `"0"`–`"100"` | `"50"` | `"50"` |
| `background.player.scale` | 播放器缩放 | `"100"`–`"180"` | `"100"` | `"100"` |

## 打包方法

将生成文件放入工作目录，例如：

```text
theme-source/
├── manifest.json
├── theme.json
└── assets/
pack_theme.py
```

将以下内容保存为同级的 `pack_theme.py`，在该目录执行 `python pack_theme.py`。脚本使用 Python 标准库，把两个 JSON 与素材直接写入 ZIP 根层，输出 `forest-glow.jttheme`；输出文件名可按主题名称调整。

```python
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path("theme-source")
output = Path("forest-glow.jttheme")

with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
    archive.write(root / "manifest.json", "manifest.json")
    archive.write(root / "theme.json", "theme.json")
    for asset in (root / "assets").iterdir():
        if asset.is_file():
            archive.write(asset, "assets/" + asset.name)

print(output.resolve())
```

也可使用 ZIP 工具，选中 `theme-source` 内的 `manifest.json`、`theme.json`、`assets` 三项进行压缩，再将扩展名改为 `.jttheme`。以包内根层直接显示这三项为准。

## 导入与继续编辑

1. 网页或 Windows 制作器：点击“导入主题”，选择 AI 生成的 `.jttheme`，切换浅深预览并查看首页、书架、记录、我的与播放器。
2. 手机：在系统文件管理器中打开 `.jttheme`，选择“简听”，App 自动读取主题并进入制作器预览。也可进入“我的 → 主题与背景”，点击右上角“导入主题”并选择文件。
3. 根据预览调整素材位置、缩放、配色和蒙层，点击“保存并应用”。自制主题使用现有会员权益。
4. 调整后的主题可再次导出，并在三个制作端继续编辑。

网页与 Windows 预览表达配色、素材和布局关系，原生材质及实际书封效果以 App 显示为准。

## 维护依据与相关文档

本规范的字段、默认值与格式来源：

- [三端共用字段表](../entry/src/main/resources/rawfile/theme_editor_schema.json)
- [中文字段与选项文案](../entry/src/main/resources/base/element/theme_editor.json)
- [主题文档模型](../entry/src/main/ets/model/ThemeDocument.ets)
- [App 字段映射](../entry/src/main/ets/theme/ThemeDocumentResolver.ets)
- [阅读背景显示](../entry/src/main/ets/components/ReaderBackground.ets)、[阅读页有效图片与配色](../entry/src/main/ets/pages/ReaderPage.ets)、[阅读配色模型](../entry/src/main/ets/model/ReaderTheme.ets)
- [App 主题包读写](../entry/src/main/ets/service/ThemePackageService.ets)
- [网页及 Windows 主题包读写](../tools/theme-editor/src/package.js)

排版章节的项目依据：

- [字号、间距与圆角](../entry/src/main/ets/theme/Theme.ets)、[容器尺寸规则](../entry/src/main/ets/utils/AdaptiveLayout.ets)、[安全区与底栏避让](../entry/src/main/ets/utils/WindowUtils.ets)
- [首页](../entry/src/main/ets/pages/HomePage.ets)、[书架](../entry/src/main/ets/pages/FavoritePage.ets)、[记录](../entry/src/main/ets/pages/ReadingStatsPage.ets)、[我的](../entry/src/main/ets/pages/ProfilePage.ets)、[播放器](../entry/src/main/ets/pages/PlayerPage.ets)
- [书房布局](../entry/src/main/ets/components/ShelfCollectionView.ets)、[物理书封](../entry/src/main/ets/components/PhysicalBookCover.ets)、[本地书封文字](../entry/src/main/ets/components/LocalBookCover.ets)
- [背景裁剪](../entry/src/main/ets/components/ThemeBackdropComponent.ets)、[二级页主题](../entry/src/main/ets/theme/SecondaryPageTheme.ets)、[统计胶囊](../entry/src/main/ets/components/ImmersiveSummaryTag.ets)
- [原生缩略预览](../entry/src/main/ets/components/ThemeEditorPreview.ets)、[网页预览结构](../tools/theme-editor/src/preview.js)、[网页预览样式](../tools/theme-editor/src/preview.css)

本次查阅的在线指南为[窗口尺寸适配](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-screen-window-size/SKILL.md)与[安全区避让](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-avoid-areas/SKILL.md)，并参考其[断点规则](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-screen-window-size/references/breakpoint_system.md)和[背景延伸说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/06-solutions/multi-device/hmos-multidevice-avoid-areas/references/safe_area_api.md)。指南用于解释容器适配与背景／内容分层；本节具体数值来自项目源码。本次完成源码与文档核对，设备呈现继续以实际运行结果为准。

人工操作步骤见 [主题制作说明书](THEME_EDITOR_GUIDE.md)，接入说明见 [主题套装与制作器](THEME_BUNDLE_PLAN.md)，开发构建见 [编辑器工程说明](../tools/theme-editor/README.md)。本文件已包含 AI 制作主题所需的完整字段定义。

