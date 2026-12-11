# 1.1.42 更新日志（2026-12-11）

本次更新聚焦书架搜索、分组打开速度及主题加载体验。

1. 优化书架搜索，集中整理书名、作者、朗读者及分组检索数据，连续输入停顿后统一筛选，清空和点击搜索立即生效。
2. 搜索结果打开分组时携带当前搜索条件，分组刷新与返回书架继续保留搜索词，分组名称匹配时展示整组书籍。
3. 分组面板优先展示主题背景与加载动画，入场完成后逐行补齐首屏书籍，后续进度整理聚焦当前分组。
4. 完善主题套装及自选图片的首帧加载，加载层与书单展示共用背景，优化打开分组时的视觉衔接。
5. 共用 ∞ 加载动画沿用主题强调色，优化最近阅听与书房预览的默认封面文字布局。

## 发布配置

- 版本代码：1052001，构建号：1；使用 Release SDK 26.0.0.105、现有发布签名及会员购买配置。
- 邀测绑定全部现有测试组，开启平台发布通知，关闭上架自检及自检报告通知，即刻生效，测试期为 7 天。
- 当前应用代码、资源及文档一并提交，设计素材继续保留本地。
- 发布归档目录：`artifacts/releases/1.1.42-1052001/`。
- 发布参考在线 [发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)、[构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)与 [ArkTS 检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)。

## 构建与邀测记录

- 13 个变更 ArkTS 文件静态检查完成，错误数为 0，保留现有警告。
- Release APP 构建通过，耗时 2 分 37.018 秒，采用 `product=release`、`buildMode=release`。
- 包内版本为 1.1.42 / 1052001 / 1，`debug=false`、`apiReleaseType=Release`、SDK 为 26.0.0.105；兼容 API 20、目标 API 26，设备声明为 phone、tablet、2in1、wearable。
- 软件包解析完成，`successStatus=0`；邀测提交返回 `ret.code=0`，版本 ID：`2103035538897414912`，软件包 ID：`2103037594911683200`。提交后回读为 1.1.42 / 1052001，状态码为 7，平台继续处理发布。
- 全部两组已绑定：简听外部体验 398 人、内测组 2 人，共 400 人；两组均为 `bind=1`。版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送，实际开放与送达以平台结果为准。
- 邀测创建与更新均设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检查询显示该版本暂无自检任务。测试期为北京时间 2026-12-11 15:20:53 至 2026-12-18 15:20:53，即刻生效配置已保存。
- 发布签名 APP、混淆映射、包元数据、五项更新说明及脱敏发布回执已保存于本版本归档目录，回执为 `release-receipt.json`。执行复用支持当前服务账号的本机发布 CLI。
- 在线索引、根目录及发布、工具、ArkTS 分支已读取；构建与检查技能子目录查询返回 HTTP 429，技能正文已通过原始文档地址读取。Context7 连接失败，发布参数依据已读技能、CLI 帮助与平台回读资料。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/681405400c3ad0049eccdb7b139ac2cc)。

---

# 1.1.41 更新日志（2026-12-11）

本次更新聚焦阅读设置、会员入口、界面文案与主题书封转场。

1. 阅读页面的设置新增“段评图标”开关，支持显示或隐藏段尾图标，保存本机偏好。
2. 简简配置纳入会员权益，词元配置入口与会员开通跳转统一整理。
3. 模型管理更名为“本地模型管理”，字幕、多角色朗读、多章预识别及会员能力统一采用“智能”文案，桌面文字统一称为“桌面字幕”。
4. 优化隐藏书架“解锁方式”的紧凑布局，完善阅读文字选区与角色面板交互。
5. 修复主题默认书封打开书籍时的浅色闪帧，保留现有翻书动画。
6. 移除朗读与音色试听的音频合成提示，保留角色智能分析的文本生成说明。

## 发布配置

- 版本代码：1051001，构建号：1；采用 Release SDK 26.0.0.105、现有发布签名及会员购买配置。
- 邀测与正式版共用发布签名 APP；邀测绑定全部现有测试组，开启平台发布通知，关闭上架自检及自检报告通知，即刻生效，测试期为 7 天。
- 当前应用代码、资源与文档一并提交，设计素材与历史截图继续保留本地。
- 发布归档目录：`artifacts/releases/1.1.41-1051001/`。
- 发布流程参考本轮已读取的在线 [发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[正式发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/launch.md)与对应版本接口说明。

## 构建与发布记录

- Release APP 构建通过，耗时 2 分 42.310 秒，采用 `product=release`、`buildMode=release`。
- 包内版本为 1.1.41 / 1051001 / 1，`debug=false`、`apiReleaseType=Release`，SDK 为 26.0.0.105；兼容 API 20、目标 API 26，设备声明为 phone、tablet、2in1、wearable。
- 软件包解析完成，`successStatus=0`。正式版与邀测共用软件包 ID：`2102894855960177408`。
- 正式版提交返回 `ret.code=0`，版本 ID：`2095756618560970496`。提交后回读为 1.1.41 / 1051001，状态码为 12，全网发布，平台继续处理审核。正式版更新说明包含 1.1.40 与本次的累计更新。
- 邀测提交返回 `ret.code=0`，版本 ID：`2102893914615742016`。提交后回读为 1.1.41 / 1051001，状态码为 7，平台继续处理发布。
- 全部两组已绑定：简听外部体验 397 人、内测组 2 人，共 399 人；两组均为 `bind=1`。版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送，实际开放与送达以平台结果为准。
- 邀测创建与更新已设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检查询显示该版本暂无自检任务。测试期为北京时间 2026-12-11 10:36:55 至 2026-12-18 10:36:55。
- 发布签名 APP、混淆映射、正式版与邀测更新说明及脱敏发布回执已保存于本版本归档目录。继续复用支持当前服务账号的本机发布 CLI，正式提交按接口规范补齐 `appId` Query 参数。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/45d468758c7164d756ff10c69ebb4d6e)。

---

# 1.1.40 更新日志（2026-12-10）

本次更新聚焦书单迁移、封面主题、失效书源换源及生成合成内容标识。

1. 新增书单导入与导出，兼容安卓阅读及轻页书籍信息，支持预览勾选、按分组整理和选择导出范围。
2. 书单列表在书名前展示实体书封；空封面采用当前主题素材，并显示书名与作者。
3. 修复导入主题的书封应用及书单封面保存，保留已有手动封面设置。
4. 原书源失效、已删除或地址为空时，小说、漫画、书籍详情及有声播放器提示换源，接入现有选源面板。
5. 精简书架欢迎区域，整理书房文案与最近书籍的续读、续听入口。
6. 简简聊天、阅读 AI 面板及朗读试听增加生成合成提示，复制模型回复时携带内容标识。

## 发布配置

- 版本代码：1050001，构建号：1；采用 Release SDK 26.0.0.105、现有发布签名及会员购买配置。
- 邀测绑定全部现有测试组，开启平台发布通知，关闭上架自检及自检报告通知，即刻生效，测试期为 7 天。
- 当前应用代码、资源与文档一并提交；设计过程素材继续保留本地。
- 发布归档目录：`artifacts/releases/1.1.40-1050001/`。
- 22 个变更 ArkTS 文件完成静态检查，错误数为 0，保留 586 条警告和 5 条接口提示。
- Release APP 构建通过，耗时 5 分 29.480 秒，采用 `product=release`、`buildMode=release`。
- 包内版本为 1.1.40 / 1050001 / 1，`debug=false`、`apiReleaseType=Release`、SDK 版本为 26.0.0.105，兼容 API 20、目标 API 26。
- 软件包解析完成，`successStatus=0`；邀测提交返回 `ret.code=0`，已提交审核。版本 ID：`2102383563440657024`，软件包 ID：`2102386814647073792`；提交后回读为 1.1.40 / 1050001，状态码为 7，平台继续处理发布。
- 全部两组均已绑定：简听外部体验 392 人、内测组 1 人，共 393 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送，实际开放与送达以平台结果为准。
- 创建及更新已设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检查询显示该版本暂无自检任务。测试时间为北京时间 2026-12-10 17:48:00 至 2026-12-17 17:48:00。
- 发布签名 APP、混淆映射、六项更新说明与发布回执已保存于本版本归档目录。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/023be0681776ace4adb7eb74198f82fd)。
- 本轮读取在线 [发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)、[构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)与 [ArkTS 检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，执行复用本机已有发布 CLI 与 Release DevEco 工具。

---

# 1.1.39 更新日志（2026-12-09）

本次汇总北京时间 2026 年 12 月 7—9 日更新，集中完善藏书管理、阅读摘录、阅听记录、AI 配置与主题体验。

1. 隐藏书架新增密码、人脸验证与安全设置，完善私密藏书管理。
2. 本地导入支持选择文件夹，自动读取子目录中的电子书与音频，并按文件夹整理书架分组和音频章节。
3. 书架新增欢迎与最近书籍的续读、续听入口，优化书房概览及阅听记录入口。
4. 电子书与漫画新增书名胶囊，整理顶部工具栏与带图标菜单，优化仿真翻页、亮度调节和控件显隐动画。
5. 优化正文分页、段首缩进、全文搜索、评论定位与文字选区，完善 EPUB 处理及 MOBI 混合格式插图提取。
6. 阅读摘录采用暖纸卡片样式，支持字体、边框与正文编辑；图片分享支持长摘录分页，完善复制、分享与删除入口。
7. 成就馆新增勋章寄语、获得日期、下一站进度及纪念卡分享，展示基于本机记录的阅读旅程。
8. 单书阅听历史采用日历手账布局，按每次阅听展示起止时间、时长与位置；新增近七日阅听小结，完善简简陪伴反馈。
9. AI 配置新增 DeepSeek、GPT、Claude、Kimi、千问与自定义服务快捷切换；DeepSeek 支持思考强度选择。
10. 阅读与朗读位置独立保存，完善声桥长句合成、多角色朗读衔接、音频临时中断续播及播放状态显示。
11. 主题新增书架文件夹配色与素材配置，完善应用内、网页及桌面编辑器预览和主题包导入，更新默认图标与备用图标。
12. 优化详情页进入与返回动画、漫画榜单信息匹配及离线翻译，提升书源解析、后台处理和阅听统计效率。

## 发布配置

- 版本代码：1049001，构建号：1；使用 Release SDK 26.0.0.105、现有发布签名及会员购买配置。
- 正式版与邀测版共用同一份发布签名 APP，更新说明按渠道字数要求呈现上述合并内容。
- 邀测覆盖全部现有测试组，开启平台发布通知，关闭上架自检及自检报告通知，即刻生效，测试期为 7 天。
- 当前应用代码、资源及文档一并提交；桃源主题与设计过程文件保留本地。
- 发布归档目录：`artifacts/releases/1.1.39-1049001/`。

## 构建与发布记录

- 24 个变更 ArkTS 文件完成静态诊断，错误数为 0；Release APP 构建成功，耗时 2 分 52.754 秒，`product=release`、`buildMode=release`。
- 包内版本为 1.1.39 / 1049001 / 1，`debug=false`、`apiReleaseType=Release`，SDK 版本为 26.0.0.105；最低 API 20、目标 API 26，设备声明为 phone、tablet、2in1、wearable。
- 正式版已提交审核，平台显示“预审中”（状态码 5），选择审核通过立即上架；版本 ID：`2095756618560970496`。备案申报采用中国大陆服务器，主办单位及实名主体资料沿用播客应用；平台给出备案匹配提醒后，已按授权继续提交并获得受理状态。
- 邀测提交返回 `ret.code=0`，平台显示“正在审核”（状态码 4）；版本 ID：`2101634110521913984`。正式版与邀测共用软件包 ID：`2101633879122117376`，软件包解析结果为 `successStatus=0`。
- 两个现有测试组均已绑定：简听外部体验 378 人、内测组 1 人，共 379 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送，实际送达以平台结果为准。
- 邀测创建和更新已设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；平台表单显示自检关闭，自检查询显示该版本暂无自检任务。测试时间为北京时间 2026-12-09 16:52:54 至 2026-12-16 16:52:54。
- 发布签名 APP、混淆映射、正式版与邀测更新说明及发布回执已存入本版本归档目录。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/ee18007c65368bc9355ba70ecb573edb)。
- 已读取在线 [发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[正式发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/launch.md)、[构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)及 [ArkTS 检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，执行复用本机发布 CLI、Release DevEco 工具及 AGC 控制台。

---

# 1.1.38 更新日志（2026-12-09）

本次更新聚焦藏书隐私、文件夹导入、主题编辑及阅听体验。

1. 隐藏书架新增密码与人脸验证，支持安全设置及密码管理，保护私密藏书。
2. 本地导入支持选择文件夹，递归读取电子书与音频，按文件夹名称自动整理书架分组和音频章节。
3. 主题新增书架文件夹配色与前后景素材配置，应用内及桌面主题编辑器同步提供文件夹预览。
4. 优化主题编辑器的图标、按钮、颜色和深浅色预览，完善主题包导入与资源说明。
5. 优化电子书段首缩进、正文分页、评论定位及文字选区，调整阅读亮度条呈现。
6. 完善默认音频模式的临时中断续播，优化漫画榜单作品信息匹配。

## 发布配置

- 版本代码：1048001，构建号：1；沿用 Release SDK 26.0.0.105、现有发布签名和会员购买配置。
- 邀测覆盖全部现有测试组，开启平台发布通知，关闭上架自检与自检报告通知，选择即刻生效，测试期为 7 天。
- 应用、主题编辑器及文档累积改动一并提交；桃源主题交付目录保留本地。
- 发布归档目录：`artifacts/releases/1.1.38-1048001/`。

## 构建与发布记录

- Release APP 构建成功，`product=release`、`buildMode=release`，耗时 3 分 16.808 秒；包内版本为 1.1.38 / 1048001，`debug=false`、`apiReleaseType=Release`、SDK 版本为 26.0.0.105。
- 全部测试组已绑定：简听外部体验 370 人、内测组 1 人，共 371 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送。
- 版本配置保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`，平台查询显示自检任务为空；测试时间为北京时间 2026-12-09 10:39:26 至 2026-12-16 10:39:26。
- 软件包解析完成，`successStatus=0`；邀测提交返回 `ret.code=0`。版本 ID：`2101444695753279168`，软件包 ID：`2101446496812564032`；提交后回读为 1.1.38 / 1048001，状态码为 7，平台继续处理发布。
- 发布签名 APP、混淆映射、六项更新说明及发布回执已存入本版本归档目录。通知随平台发布流程发送，实际开放与送达以平台结果为准。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/36a9318e4f2ffabdb21a228da754bc15)。
- 本轮完成 Release 编译及包内版本、SDK 渠道与设备声明读取；设备交互效果由测试组继续反馈。
- 已读取在线 [邀测发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)、[构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)及 [ArkTS 检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，执行复用本机现有发布 CLI 与 Release DevEco 工具。

---

# 1.1.37 更新日志（2026-12-08）

本次更新聚焦页面衔接、阅读控件、应用外观与后台处理。

1. 播放页、电子书和漫画进入详情统一采用淡入淡出，标题与正文同步显现，返回原页衔接更自然。
2. 电子书与漫画的顶部按钮、亮度条加入柔和显隐动画；亮度条采用更细的沉浸光感胶囊，保留宽触控区域。
3. 更新默认应用图标与多款备用图标，优化阅听勋章资源和外观呈现。
4. 优化长章节分页、全文搜索与 EPUB 数据处理，复用排版和文本计算结果。
5. 优化书源 HTML 批量解析、后台任务唤醒及阅听统计更新，减少重复处理。
6. 漫画离线翻译接入原生计算，完善分词、译文生成、文字识别与绘制流程。

## 发布配置

- 版本代码：1047001，构建号：1；沿用 Release SDK 26.0.0.105、现有发布签名和会员购买配置。
- 邀测复用简听外部体验及内测组，提交时分别为 363 人、1 人，共 364 人；开启平台发布通知，关闭上架自检与自检报告通知，选择即刻生效，测试期为 7 天。
- 应用代码、资源及文档累积改动一并提交；桃源主题交付目录保留在本地。
- 发布归档目录：`artifacts/releases/1.1.37-1047001/`。

## 构建与发布记录

- Release APP 构建成功，`product=release`、`buildMode=release`，耗时 3 分 5 秒；包内版本为 1.1.37 / 1047001，`debug=false`、`apiReleaseType=Release`、SDK 版本为 26.0.0.105。
- 软件包解析完成，`successStatus=0`；邀测提交返回 `ret.code=0`。版本 ID：`2100992995787545152`，软件包 ID：`2100994520064752704`；提交后回读版本为 1.1.37 / 1047001，状态码为 7，平台继续处理发布。
- 两个既有测试组均已绑定，`bind=1`；版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送。实际开放与送达以平台结果为准。
- 已保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`，平台查询显示自检任务为空。测试时间为北京时间 2026-12-08 19:41:24 至 2026-12-15 19:41:24。
- 邀测中文名称、介绍及六项更新说明已同步，并关联 12 月 8 日更新的隐私政策协议 `2100867141795322624`。
- 发布签名 APP、混淆映射、正式更新说明与发布回执已存入本版本归档目录。
- [打开本版邀测](https://appgallery.huawei.com/apptest/join/7e1a4782f6f8daab8d290fb4482eda89)。
- 已读取在线 [邀测发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)及[版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)。当前在线索引、根目录及发布技能目录已读取；执行复用本机现有发布 CLI 与 DevEco 工具。

---

# 1.1.36 更新日志（2026-12-07）

本次更新聚焦 AI 配置、连续朗读与阅读体验。

1. AI 配置新增 DeepSeek、GPT、Claude、Kimi、千问与自定义服务快捷标签，切换时保留各项填写内容和模型列表，配置更便捷。
2. DeepSeek 新增“关闭、低、高、最高”思考强度选择，聊天、阅读分析与角色配音共用所选设置。
3. 阅读位置与朗读位置独立保存，退出听书后回到原有阅读位置，优化阅读与收听之间的切换。
4. 优化声桥华为阅读音色的长句合成、音频处理与重试，改善多角色朗读衔接及播放按钮状态。
5. 完善 MOBI 混合格式电子书的图片识别与提取，提升正文插图兼容性。
6. 优化书籍详情首次打开、封面展开与返回动画，改善页面背景衔接及单行底栏布局。

## 发布配置

- 版本代码：1046001，构建号：1；沿用 Release SDK 26.0.0.105、现有发布签名和会员购买配置。
- 邀请测试覆盖全部现有测试组，开启平台发布通知，关闭上架自检与自检报告通知，选择即刻生效，测试期为 7 天。
- 发布归档目录：`artifacts/releases/1.1.36-1046001/`。

## 构建与发布记录

- Release APP 构建成功，`product=release`、`buildMode=release`，耗时 6 分 52 秒。构建工具等待达到 300 秒后，后台进程继续编译；本轮 Hvigor 报告记录 `BUILD SUCCESSFUL`，打包与发布签名任务均为 `success`。
- 文件级 ArkTS 服务返回初始化中；完整 Release 编译已完成代码与资源编译。本轮设备交互效果由测试组继续反馈。
- 软件包解析完成，`successStatus=0`，邀测提交返回 `ret.code=0`。版本 ID：`2100170412427065600`，软件包 ID：`2100176384621064512`；提交后回读为 1.1.36 / 1046001，状态码为 7，平台继续处理发布。
- 全部测试组已绑定：简听外部体验 356 人、内测组 1 人，共 357 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送。实际开放与送达以平台结果为准。
- 已保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`，平台查询显示自检任务为空。测试时间为北京时间 2026-12-07 16:35:56 至 2026-12-14 16:35:56。
- 发布签名 APP、混淆映射、正式更新说明与发布回执已存入本版本归档目录。
- 已读取在线 [邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)、[版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)、[构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)与 [ArkTS 检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，使用本机现有工具执行。

---

# 1.1.35 更新日志（2026-12-04）

本次更新聚焦书源校验效率、连续朗读及阅读体验。

1. 优化书源校验效率，提前采样搜索结果与发现分类，减少重复解析和额外请求，提升批量校验期间的界面响应。
2. 完善书源校验超时与取消机制，搜索、发现、详情、目录及正文共用单源总时限，及时结束长时间等待并保留校验结果。
3. 优化文字朗读的音频预取、段落衔接和跨章播放，完善暂停续播及声桥登录凭据续期，提升连续收听体验。
4. 朗读字幕支持手动浏览，停止操作 5 秒后自动回到当前朗读位置；优化加载提示布局，保持正文区域稳定。
5. 书房新增概览折叠入口，可统一收起日期、问候和最近阅听，并记住显示偏好。
6. 电子书字距支持 -5 至 10 的调节范围，步长为 0.5，调整排版时保留阅读位置。
7. 优化书籍封面展开、返回收缩及书房概览过渡，改善阅读入口与页面衔接。

## 发布配置

- 版本代码：1045001，构建号：1；采用 Release SDK 26.0.0.105 与现有发布签名，沿用会员购买配置。
- 邀请测试覆盖全部现有测试组，开启平台发布通知，关闭上架自检与自检报告通知，选择即刻生效。
- 发布归档目录：`artifacts/releases/1.1.35-1045001/`。

## 构建与发布记录

- 书源优化已完成 Debug 编译；文件级 ArkTS 服务仍返回旧 `healthCheck` 类型诊断，完整编译已通过。
- 单源总时限为 30 秒，声明限速的源为 50 秒；发现菜单最多采样 8 个有效分类，发现书籍最多采样 4 本。
- Release APP 构建成功，`product=release`、`buildMode=release`，耗时 127.763 秒，退出码为 0；平台软件包解析返回 `successStatus=0`。
- 邀测提交返回 `ret.code=0`；版本 ID：`2098046808235241408`，软件包 ID：`2098050047512944384`。提交后回读为 1.1.35 / 1045001，状态码为 4，当前已提交审核。
- 全部测试组已绑定：简听外部体验 338 人、内测组 1 人，共 339 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送。
- 保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`；平台查询确认自检任务为空。即刻生效的测试开始时间为北京时间 2026-12-04 18:15:34，结束时间为 2026-12-11 18:15:34；实际开放以平台审核结果为准。
- 发布签名 APP、混淆映射、正式更新说明及发布回执已存入本版本归档目录。
- 本轮依用户安排完成构建与邀测提交，实际批量耗时及设备交互效果由测试组继续反馈。
- 发布流程使用本机 `hmos-connect-api-cli-skill` 内嵌工具，并参考在线 [邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)与 [版本接口说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/commands/test.md)。

---

# 1.1.34 更新日志（2026-12-03）

本次整理北京时间 2026 年 12 月 1—3 日更新，并纳入首页搜索入口与设置页的追加优化；正式版与邀测版共用更新说明。

1. 新增可选聚合首页，集中展示推荐、小说、听书和漫画，提供横向榜单、瀑布流书卡与下拉刷新。
2. 新增应用语言选择，支持跟随系统、简体中文与 English，覆盖应用界面、阅读器、播放器和桌面卡片。
3. 新增画中画字幕，支持调整文字大小、文字颜色和背景颜色；预览与窗口实时刷新，跟随实际播放内容更新，并接入系统播放控制。
4. 桌面歌词使用系统实现，保留显示、隐藏、锁定和解锁入口，阅读悬浮条继续在应用内展示。
5. 优化具体书源首页的封面展开与返回收缩，详情内容分层浮现，改善背景淡入淡出、圆角、封面接续及顶部按钮定位。
6. 优化文字朗读起播、续播、音频焦点与后台播放准备；本地情感音色按倍速准备约 15 秒可播音频，改善连续播放衔接。
7. 优化系统音色跨段播放状态，已预合成的下一段继续显示播放状态，实际等待时显示加载提示。
8. 首页迷你播放器、桌面卡片和系统播控保留最近播放书籍，完善暂停、结束朗读与重新打开后的书籍和位置恢复。
9. 优化有声书定时停止及前后台计时衔接，保留智能章尾停止设置。
10. 完善朗读前的华为账号登录授权，统一阅读页与播放器入口及继续播放流程。
11. 首页、榜单与聚合首页的搜索入口统一使用系统放大镜，主题切换时保持清晰的搜索标识。
12. 优化设置页外观与主题模式布局，精简分组标题。

## 发布配置

- 版本代码：1044001，构建号：1；沿用 Release SDK 26.0.0.105、现有发布签名和会员购买配置。
- 正式版提交华为应用市场审核，沿用全量发布配置；审核说明准确描述当前华为账号授权流程，身份认证要求由平台复核。
- 邀测覆盖全部现有测试组并开启发布通知，沿用约 30 天测试期、关闭上架自检与自检报告通知的设置。
- 发布归档目录：`artifacts/releases/1.1.34-1044001/`。

## 构建与发布记录

- 本轮两个 ETS 文件已完成 ArkTS 静态检查，错误为 0；SettingsPage 保留未使用符号与异常处理提示。
- Release SDK 26.0.0.105 的 APP 构建成功，`product=release`、`buildMode=release`，耗时 100.681 秒，进程退出码为 0；保留系统能力、组件 ID 与 HAR 混淆等现有编译提示。
- 正式渠道先撤回 1.1.33 的在审版本，再绑定 1.1.34 并提交；撤回与提交接口均返回 `ret.code=0`。版本 ID 为 `2095756618560970496`，软件包 ID 为 `2097309577107212288`；提交后回读为 `1.1.34` / `1044001`，状态码为 12。
- 邀测软件包解析完成，`successStatus=0`，提交接口返回 `ret.code=0`。版本 ID 为 `2097299978752892672`，软件包 ID 为 `2097303219272194368`；提交后回读为 `1.1.34` / `1044001`，状态码为 4。
- 全部现有测试组均已绑定：简听外部体验 308 人、内测组 1 人，共 309 人；两组均为 `bind=1`，版本与测试任务均保存 `needNotify=1`，通知随平台发布流程发送。实际开放与送达以平台结果为准。
- 邀测时间为北京时间 2026-12-03 17:28:20 至 2027-01-02 23:59:59；本轮保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`。
- 双渠道均保存相同的 12 项、566 字更新说明。发布签名 APP、混淆映射、更新说明与发布回执保存在本版本归档目录。
- 正式审核说明准确描述华为账号 profile 授权与朗读路径，并申请审核通过后立即全量上架；身份认证要求由平台继续复核。本轮设备交互体验待邀测反馈。
- 本轮采用在线 [开发者中心发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[正式发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/launch.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/scene/inviteTest.md)及 [构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)，使用本机现有发布 CLI 与项目构建工具。

---

# 1.1.33 更新日志（2026-12-03）

本次整理北京时间 2026 年 12 月 1—3 日更新，正式版与邀测版共用更新说明。

1. 新增可选聚合首页，集中展示推荐、小说、听书和漫画，提供横向榜单、瀑布流书卡与下拉刷新。
2. 新增应用语言选择，支持跟随系统、简体中文与 English，覆盖应用界面、阅读器、播放器和桌面卡片。
3. 新增画中画字幕，支持调整文字大小、文字颜色和背景颜色；预览与窗口实时刷新，跟随实际播放内容更新，并接入系统播放控制。
4. 桌面歌词使用系统实现，保留显示、隐藏、锁定和解锁入口，阅读悬浮条继续在应用内展示。
5. 优化具体书源首页的封面展开与返回收缩，详情内容分层浮现，改善背景淡入淡出、圆角、封面接续及顶部按钮定位。
6. 优化文字朗读起播、续播、音频焦点与后台播放准备；本地情感音色按倍速准备约 15 秒可播音频，改善连续播放衔接。
7. 优化系统音色跨段播放状态，已预合成的下一段继续显示播放状态，实际等待时显示加载提示。
8. 首页迷你播放器、桌面卡片和系统播控保留最近播放书籍，完善暂停、结束朗读与重新打开后的书籍和位置恢复。
9. 优化有声书定时停止及前后台计时衔接，保留智能章尾停止设置。
10. 完善朗读前的华为账号登录授权，统一阅读页与播放器入口及继续播放流程。

## 发布配置

- 版本代码：1043001，构建号：1；沿用 Release SDK 26.0.0.105 与现有发布签名，会员购买继续开放。
- 正式版提交华为应用市场审核，沿用全量发布配置。
- 邀测绑定全部现有测试组并开启 AGC 发布通知，设置约 30 天测试期，关闭上架自检和自检报告通知；实际开放时间由 AGC 发布流程决定。
- 发布归档目录：`artifacts/releases/1.1.33-1043001/`。

## 构建与发布记录

- 已将本轮追加的画中画字幕设置与刷新调整纳入发布包；Release SDK 26.0.0.105 的第二轮 APP 构建通过，`product=release`、`buildMode=release`，耗时 151.417 秒，退出码为 0。保留系统能力、组件 ID 与 HAR 混淆等现有编译提示。
- 本轮四个 ETS 文件已执行静态检查，跨文件方法诊断与当前源码声明存在差异；对应方法已在源码中确认，整套代码由本轮 Release 编译通过确认。
- 正式版提交接口返回 `ret.code=0`；版本 ID 为 `2095756618560970496`，软件包 ID 为 `2097207652407883712`，解析完成状态为 `successStatus=0`。提交后回读为 `1.1.33` / `1043001`，状态码为 12；审核说明已申请审核通过后立即全量上架。
- 邀测提交接口返回 `ret.code=0`；版本 ID 为 `2097194717266620160`，软件包 ID 为 `2097206534038665152`，解析完成状态为 `successStatus=0`。提交后回读为 `1.1.33` / `1043001`，状态码为 4。
- 全部现有测试组均已绑定：简听外部体验 306 人、内测组 1 人，共 307 人；两组均为 `bind=1`，发布通知为 `needNotify=1`，由 AGC 发布流程发送。实际开放与通知送达以 AGC 为准。
- 测试时间为北京时间 2026-12-03 13:54:33 至 2027-01-02 23:59:59；更新保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`。独立生效设置接口返回枚举校验错误 `203489281`；邀测配置与提交接口均成功，生效时间由平台流程决定。
- 双渠道使用相同的 494 字更新说明。最新发布签名 APP、混淆映射、更新说明与平台回执已保存于本版本归档目录。
- 调试版本已安装并启动 HUAWEI Mate 80；封面动态观感、画中画字幕及英文多设备布局继续由实机反馈确认。
- 正式版 1.1.32 的审核意见涉及朗读前的身份认证；当前阅读页与播放器已接入华为账号登录授权，审核说明已准确描述 profile 授权流程，身份认证要求由平台继续复核。
- 本次沿用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)与 [双渠道发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)，使用项目构建工具执行发布构建。

---

# 1.1.32 更新日志（2026-12-01）

沿用 1.1.31 的 22 项累计更新，追加播放优化；正式版与邀测版使用相同发布签名 APP。

23. 优化文字朗读起播与续播，统一音频焦点、媒体会话和后台播放准备，合成与角色识别等待同步显示缓冲状态。
24. 本地情感音色的普通朗读与多角色模式共用约 15 秒实际播放时长的开播缓冲，按当前倍速准备音频，改善连续播放衔接。
25. 首页迷你播放器、桌面卡片和系统播控保留最近主动播放的书籍，完善暂停、结束朗读、重启后的书籍和位置恢复。

## 发布配置

- 版本代码：1042001，构建号：1；使用 Release SDK 26.0.0.105 和现有发布签名。
- 桌面歌词沿用系统版本；新闪控窗代码继续保留，待 FLOAT_VIEW 权限审批通过后启用。本次应用清单沿用现有权限集合。
- 正式版全量发布，审核通过后立即上架；邀测即刻生效，测试期 30 天。
- 邀测绑定全部现有外部体验组和内部测试组，开启发布通知；上架自检与自检报告通知沿用关闭设置。
- 发布归档目录：`artifacts/releases/1.1.32-1042001/`。

## 构建与发布记录

- 2026-12-01 使用 Release SDK 26.0.0.105 和现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 194.571 秒，进程退出码为 0。18 个修改或新增 ETS 文件已完成静态检查；保留系统能力、API 兼容性、组件 ID 与 HAR 混淆等现有提示。实机播放体验待后续验证。
- 双渠道共用 953 字累计更新说明，涵盖 25 项更新；桌面歌词沿用系统版本。FLOAT_VIEW 权限后台状态为申请中，待审批通过后启用新闪控窗。
- 正式版本 ID 为 `2095756618560970496`，软件包 ID 为 `2095757068165238976`；软件包解析完成，`successStatus=0`，提交接口返回 `ret.code=0`。提交后回读为 `1.1.32` / `1042001`，状态码为 12；已上架版本为 1.1.30。
- 即时改上架接口返回 `204144712`，说明当前版本状态限制该操作；提交说明已明确审核通过后立即全量上架。实际审核与生效时间以 AGC 为准。
- 邀测版本 ID 为 `2095755356352290560`，软件包 ID 为 `2095756605944556928`；软件包解析完成，`successStatus=0`，提交接口返回 `ret.code=0`。提交后回读版本为 `1.1.32` / `1042001`，状态码为 7，平台继续处理发布。
- 全部现有测试组均已绑定：简听外部体验 300 人、内测组 1 人，共 301 人；两组均为 `bind=1`，发布通知为 `needNotify=1`，由 AGC 发布流程发送。实际开放与通知送达状态以 AGC 为准。
- 邀测时间为北京时间 2026-12-01 14:14:33 至 2026-12-31 23:59:59；更新保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`。
- 发布签名 APP、混淆映射、累计更新说明与发布回执已保存在本版本归档目录。
- 本轮采用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[双渠道发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)和 [ArkTS/ArkUI 编码指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)，通过项目 `build_project` 工具构建；临时发布 CLI 为正式提交接口补齐 `appId` 查询参数。

---

# 1.1.31 邀测更新日志（2026-11-30）

沿用此前 20 项累计更新说明，追加模型管理与主题预览优化。

1. 新增主题制作与导入导出，支持在 App、网页和 Windows 制作配色、背景、导航图标、顶部按钮及播放器外观。
2. 支持从系统文件管理器打开主题包，完善主题预览、图标显示和保存应用体验。
3. 新增漫画智能去水印，修复漫画着色与 AI 字幕模型导入问题，完善模型管理及反馈。
4. AI 配置支持多套服务切换，优化账号列表、编辑页、模型选择与多角色对白识别。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善单本记忆、暂停续听和跨章播放；最高倍速依系统能力提供。
6. 优化首页榜单加载与滑动、书架和阅听记录，改善阅读工具栏、迷你播放器及封面转场。
7. 完善书源解析、简繁搜索、段评与下载，优化 EPUB、MOBI 等电子书导入、正文处理和全文搜索。
8. 更新简简猫咪动画与聊天头像，优化拖动互动、气泡和页面衔接。
9. 统一设置等二级页面的背景、卡片与标题栏，完善深浅色展示、底部衔接及声桥布局。
10. 修复声桥微软音色试听与连续朗读，优化解码、连接稳定性和跨章衔接。
11. 正式版与邀测版开放会员购买，按权益显示订阅、购买、升级及管理入口。
12. 新增 8 款本地情感音色，支持总包与单音色导入、统一或独立启停，用于试听、日常朗读及多角色配音。
13. 优化连续朗读与首句起读，按配置合并文本，提前准备下一章音频，完善 HTTP 音色导入与章节衔接。
14. 更新书源公共内核，完善正文链接、段评与漫画加载，复用图片尺寸信息，改善阅读响应。
15. 启动页加载动画更新为品牌色心电图，亮线从左向右流动并带渐淡尾迹。
16. 新增 AI 多章预识别，默认提前 3 章，可调为 1–10 章；逐章识别人物与对白，复用角色配音，为新人物选声。
17. 优化多角色起播，先准备当前位置起约半章的对白与首批音频，播放期间继续识别后续内容；本地音色按约 15 秒可播时长准备。
18. 完善暂停续播，保留声音位置、角色结果与已准备音频；实际等待 AI 识别时显示专属提示，改善角色切换及章节衔接。
19. 完善角色配音管理，进入时读取保存结果；支持按书重新识别、AI 重新配音与试听，细分准备和保存提示，已识别书籍按最近保存时间排序。
20. 章节预缓存默认为 3 章，新增“3章”快捷选项，沿用已有自定义配置。
21. 模型管理布局更紧凑，情感音色默认收起，导入后自动展开。
22. 主题顶部显示整行应用套装，底部导出、编辑、删除等宽排列，删除使用红色；支持直接导出主题包。

## 发布配置

- 版本代码：1041001，构建号：1，发布渠道为邀请测试。
- 沿用现有发布签名、Release SDK 26.0.0.105 与会员购买配置。
- 绑定全部现有邀测组，开启发布通知，即刻生效，测试期 30 天；上架自检与自检报告通知保持关闭。
- 发布归档目录：`artifacts/releases/1.1.31-1041001/`。

## 构建与发布记录

- 2026-11-30 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 129.693 秒，进程退出码为 0。保留系统能力、组件 ID 与 HAR 混淆等现有编译警告。
- 本轮六个界面 ETS 文件已完成 ArkTS 静态检查，错误为 0；实机界面与主题导出交互待邀测反馈，设备安装后因锁屏启动失败。
- 归档保留完整 22 项累计更新说明，邀测提交文案压缩为 939 字，覆盖相同更新要点。
- 邀测版本 ID 为 `2094626382297457216`，软件包 ID 为 `2094627249562066688`，解析完成状态为 `successStatus=0`；提交接口返回 `ret.code=0`，提交后回读为 `1.1.31` / `1041001`，状态码为 7。
- 全部现有测试组均已绑定：简听外部体验 294 人、内测组 1 人，共 295 人；两组均为 `bind=1`，发布通知为 `needNotify=1`，由 AGC 发布流程发送。实际开放与通知送达状态以 AGC 为准。
- 测试时间为北京时间 2026-11-30 00:50:37 至 2026-12-30 23:59:59；更新保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`，自检报告查询返回当前版本暂无自检任务。
- 发布签名 APP、混淆映射、完整累计说明、邀测提交文案及发布回执保存于本版本归档目录；正式渠道沿用现有提交版本。
- 已清理历史临时发布资料、猫咪预览图片及浏览器临时记录；独立书源模块工作树中的开发内容继续保留。
- 本轮使用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及其 [邀测发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)，通过项目 `build_project` 工具构建。

---

# 1.1.30 更新日志（2026-11-29）

保留此前主题、情感音色和阅听体验更新，追加多章预识别、起播及角色配音管理优化；正式版与邀测版沿用相同 20 项更新要点，按各渠道字数限制提交。

1. 新增主题制作与导入导出，支持在 App、网页和 Windows 制作配色、背景、导航图标、顶部按钮及播放器外观。
2. 支持从系统文件管理器打开主题包，完善主题预览、图标显示和保存应用体验。
3. 新增漫画智能去水印，修复漫画着色与 AI 字幕模型导入问题，完善模型管理及反馈。
4. AI 配置支持多套服务切换，优化账号列表、编辑页、模型选择与多角色对白识别。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善单本记忆、暂停续听和跨章播放；最高倍速依系统能力提供。
6. 优化首页榜单加载与滑动、书架和阅听记录，改善阅读工具栏、迷你播放器及封面转场。
7. 完善书源解析、简繁搜索、段评与下载，优化 EPUB、MOBI 等电子书导入、正文处理和全文搜索。
8. 更新简简猫咪动画与聊天头像，优化拖动互动、气泡和页面衔接。
9. 统一设置等二级页面的背景、卡片与标题栏，完善深浅色展示、底部衔接及声桥布局。
10. 修复声桥微软音色试听与连续朗读，优化解码、连接稳定性和跨章衔接。
11. 正式版与邀测版开放会员购买，按权益显示订阅、购买、升级及管理入口。
12. 新增 8 款本地情感音色，支持总包与单音色导入、统一或独立启停，用于试听、日常朗读及多角色配音。
13. 优化连续朗读与首句起读，按配置合并文本，提前准备下一章音频，完善 HTTP 音色导入与章节衔接。
14. 更新书源公共内核，完善正文链接、段评与漫画加载，复用图片尺寸信息，改善阅读响应。
15. 启动页加载动画更新为品牌色心电图，亮线从左向右流动并带渐淡尾迹。
16. 新增 AI 多章预识别，默认提前 3 章，可调为 1–10 章；逐章识别人物与对白，复用角色配音，为新人物选声。
17. 优化多角色起播，先准备当前位置起约半章的对白与首批音频，播放期间继续识别后续内容；本地音色按约 15 秒可播时长准备。
18. 完善暂停续播，保留声音位置、角色结果与已准备音频；实际等待 AI 识别时显示专属提示，改善角色切换及章节衔接。
19. 完善角色配音管理，进入时读取保存结果；支持按书重新识别、AI 重新配音与试听，细分准备和保存提示，已识别书籍按最近保存时间排序。
20. 章节预缓存默认为 3 章，新增“3章”快捷选项，沿用已有自定义配置。

## 发布配置

- 版本代码：1040001，构建号：1。
- 正式版与邀测版共用发布签名 APP，沿用 Release SDK 26.0.0.105 与现有会员购买配置。
- 正式版沿用全量发布及审核通过后上架的安排。
- 邀测绑定全部现有测试组并开启发布通知，沿用关闭上架自检与自检报告通知的设置，即刻生效，测试期 30 天。
- 发布归档目录：`artifacts/releases/1.1.30-1040001/`。

## 构建与发布记录

- 2026-11-29 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 316.031 秒，构建进程退出码为 0。MCP 等待达到 300 秒上限后，原编译进程继续完成，构建日志记录 `BUILD SUCCESSFUL`。
- 本轮 11 个修改的 ETS 文件完成静态检查，保留系统能力、异常处理、布局与废弃接口等现有提示；本轮实机听感与交互验证待邀测反馈。
- 邀测版本 ID 为 `2094591591946688832`，软件包 ID 为 `2094593737475791168`；提交接口返回 `ret.code=0`，提交后回读状态码为 4，版本为 `1.1.30` / `1040001`。
- 全部现有测试组均已绑定：简听外部体验 294 人、内测组 1 人，共 295 人；两组 `bind=1`，发布通知为 `needNotify=1`，通知由 AGC 发布流程发送。
- 邀测更新保存 `onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`，测试时间为北京时间 2026-11-29 23:44:15 至 2026-12-29 23:59:59。
- 正式版沿用版本 ID `2092847865977155328`，替换 1.1.28 软件包与更新说明；新版软件包 ID 为 `2094595783079800576`，解析状态为 `successStatus=0`，提交接口返回 `ret.code=0`。提交后回读为 `1.1.30` / `1040001`，状态码为 12，实际审核与上架时间以 AGC 为准。
- 正式版说明为 990 字，邀测说明为 1021 字，均保留相同 20 项更新要点；分别遵循平台 1000 字与 1024 字限制。
- 发布签名 APP、混淆映射、累计更新说明及提交回执保存在本版本归档目录。
- 本轮采用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[双渠道发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)及 [Hvigor 构建指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)，通过项目 `build_project` 完成构建；任务临时 CLI 为正式提交接口补齐 `appId` 查询参数。

---

# 1.1.29 邀测更新日志（2026-11-29）

1. 优化 AI 多角色朗读：开播前完成当前整章对白识别，播放期间提前识别下一章，持续复用已有角色与配音。
2. 优化本地情感音色连续朗读，复用近期使用的音色模型，按实际可播时长准备音频，改善人物切换与章节衔接。
3. 优化暂停续播，保留当前声音位置、角色结果与已准备音频，继续播放直接衔接当前片段。
4. 完善角色配音管理，支持失效音色自动重配、按所选书籍重新识别与试听，保存后同步刷新人物资料。
5. 已识别书籍按最近保存时间排序，优化角色编辑返回与布局，以及开屏心电图流动动画。

## 发布配置

- 版本代码：1039001，构建号：1，发布渠道为邀请测试。
- 沿用现有发布签名与 Release SDK 26.0.0.105，会员购买继续开放。
- 覆盖全部现有测试组并开启发布通知，沿用关闭上架自检和自检报告通知的配置，即刻生效，邀测期 30 天。
- 发布归档目录：`artifacts/releases/1.1.29-1039001/`。
- 多章预识别设置处于方案阶段；本版本提前识别下一章。

## 构建与发布记录

- 暂停续播相关四个 ETS 文件已完成静态检查，Debug HAP 已覆盖安装并启动 Mate 80；实际连续朗读与暂停续播听感待邀测反馈。
- 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 4 分 25.255 秒。构建保留现有平台能力、组件 ID 与 HAR 混淆警告，开屏组件静态检查零诊断。
- AGC 邀测版本 ID 为 `2094522634661290752`，软件包 ID 为 `2094523308820143872`；软件包解析完成，`successStatus=0`，邀测提交接口返回 `ret.code=0`，提交后回读状态码为 7。
- 全部现有测试组已绑定：简听外部体验 292 人、内测组 1 人，发布通知配置为 `needNotify=1`。实际开放与通知送达由 AGC 发布流程处理。
- 创建与更新沿用 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检报告接口确认该版本暂无自检任务。
- 邀测时间为北京时间 2026-11-29 21:24:21 至 2026-12-29 23:59:59。
- 发布签名 APP、混淆映射、更新说明及提交回执保存在本版本归档目录。
- 本轮采用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及其[邀测发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)。

---

# 1.1.28 更新日志（2026-11-29）

保留 1.1.27 的 11 项更新说明，追加情感音色、连续朗读、书源与漫画加载、心电图开屏动画。

1. 新增主题制作与导入导出，支持在 App、网页和 Windows 制作浅深配色、页面背景、导航图标、顶部按钮及播放器外观。
2. 支持从系统文件管理器直接打开主题包，完善主题预览、背景衔接、图标显示和保存应用体验。
3. 新增漫画智能去水印，修复漫画着色与 AI 字幕模型导入问题，完善模型管理及处理反馈。
4. AI 配置支持保存多套服务并选择当前使用项，优化账号列表、独立编辑页和模型选择，以及多角色对白识别与章节预处理。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善单本记忆、音频共存、暂停续听和跨章播放；最高倍速依设备系统能力提供。
6. 优化首页榜单加载与滑动、书架和阅听记录展示，改善阅读工具栏、迷你播放器及书籍封面的转场。
7. 完善书源解析、请求调度、简繁搜索、段评展示与下载，优化 EPUB、MOBI 等电子书导入、正文处理和全文搜索。
8. 更新简简猫咪陪伴动画与聊天头像，优化拖动互动、陪伴气泡和页面衔接。
9. 统一设置等二级页面的主题背景、卡片与标题栏，完善深浅色展示、滚动底部衔接及声桥管理布局。
10. 修复声桥微软音色试听与连续朗读，优化音频解码、连接稳定性和跨章音频衔接。
11. 正式版与邀测版统一开放会员购买，按当前权益显示订阅、购买、升级及管理入口。
12. 新增 8 款本地情感音色，支持八合一总包与单音色导入、统一或独立启停，并可用于试听、日常朗读及多角色配音。
13. 优化连续朗读与首句起读，按合成配置合并文本，提前准备下一章内容，完善 HTTP 音色导入与音频衔接。
14. 更新书源公共内核，完善正文链接文字保留、段评处理与漫画图片加载，复用图片尺寸信息，改善阅读响应。
15. 启动页底部加载动画更新为品牌色心电图，亮线从左向右流动并带渐淡短尾迹。

## 发布配置

- 版本代码：1038001，构建号：1，沿用现有发布签名与 Release SDK 26.0.0.105。
- 正式版与邀测版共用发布签名 APP，会员购买沿用当前开放配置。
- 邀测绑定全部现有测试组并开启发布通知，关闭上架自检与自检报告通知，测试开始时间采用提交当日时间，测试期沿用 30 天安排。
- 正式版沿用全量发布，审核通过后上架。
- 发布归档目录：`artifacts/releases/1.1.28-1038001/`。

## 构建与发布记录

- 2026-11-29 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 137.324 秒。构建保留平台能力、组件 ID 与 HAR 混淆相关警告。
- 按用户确认撤回正式版 1.1.27 的审核，替换 1.1.28 软件包并重新提交，接口返回 `ret.code=0`。正式版本 ID 为 `2092847865977155328`，软件包 ID 为 `2094390558779825216`，提交后回读状态码为 12。
- 邀测版本 ID 为 `2094387222647175168`，软件包 ID 为 `2094387979106650112`，提交接口返回 `ret.code=0`，提交后回读状态码为 7。两渠道软件包解析均完成，`successStatus=0`。
- 全部现有测试组均已绑定：简听外部体验 291 人、内测组 1 人。发布通知为 `needNotify=1`，由 AGC 发布流程发送。
- 创建与更新邀测均设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检报告查询确认当前版本暂无自检任务。
- 邀测时间为北京时间 2026-11-29 16:59:51 至 2026-12-29 23:59:59。正式版沿用平台上架时间配置，实际审核、开放与通知送达状态以 AGC 为准。
- 更新说明、正式签名 APP 与提交回执保存在本版本归档目录。代码与更新日志已通过 SSH 443 端口推送到 `main`。
- 本次读取在线 `hmos-connect-api-cli-skill` 的 APP 上传与提交流程，使用项目 `build_project` 工具完成构建；临时 CLI 为正式提交接口补齐 `appId` 查询参数。
- 技能来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md`。
- 流程来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md`。

---


# 1.1.27 发布记录（2026-11-28）

- 沿用 1.1.26 的 11 项更新说明；版本代码 1037001，构建号 1。
- 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 210.497 秒，保留现有编译警告。
- 按用户确认撤回正式版 1.1.26 审核，替换 1.1.27 软件包后重新提交，接口返回 `ret.code=0`。正式版本 ID 为 `2092847865977155328`，软件包 ID 为 `2093798654421801280`，提交后回读状态码为 12。
- 新建邀测版本 `2093794942135591488`，软件包 ID 为 `2093796198765847104`，提交接口返回 `ret.code=0`，提交后回读状态码为 4。既有邀测记录保持原状。
- 全部现有测试组均已绑定，简听外部体验 290 人、内测组 1 人；发布通知为 `needNotify=1`，通知由 AGC 发布流程发送。
- 创建与更新邀测均设置 `onshelfSelfDetect=0`，更新同时设置 `onshelfSelfDetectNotice=0`；自检报告查询返回该版本自检任务为空。
- 邀测时间为北京时间 2026-11-28 21:19:56 至 2026-12-28 23:59:59；正式版沿用平台现有上架时间配置。审核及实际开放状态以控制台为准。
- 两渠道软件包解析均完成，`successStatus=0`。发布包、更新说明和提交回执位于 `artifacts/releases/1.1.27-1037001/`。
- 本轮采用在线 `hmos-connect-api-cli-skill` 的 APP 上传与提交流程，以及 `deveco-studio-hvigor` 的构建指引；通过现有 `build_project` 工具完成构建。
- 技能来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md`。
- 流程来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md`。
- 构建来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md`。

---

# 1.1.26 更新日志（2026-11-28）

本次保留 1.1.25 的合并说明，并叠加今天后续完成的陪伴动画、页面主题、AI 配置、声桥朗读和会员入口更新。

1. 新增主题制作与导入导出，支持在 App、网页和 Windows 制作浅深配色、页面背景、导航图标、顶部按钮及播放器外观。
2. 支持从系统文件管理器直接打开主题包，完善主题预览、背景衔接、图标显示和保存应用体验。
3. 新增漫画智能去水印，修复漫画着色与 AI 字幕模型导入问题，完善模型管理及处理反馈。
4. AI 配置支持保存多套服务并选择当前使用项，优化账号列表、独立编辑页和模型选择，以及多角色对白识别与章节预处理。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善单本记忆、音频共存、暂停续听和跨章播放；最高倍速依设备系统能力提供。
6. 优化首页榜单加载与滑动、书架和阅听记录展示，改善阅读工具栏、迷你播放器及书籍封面的转场。
7. 完善书源解析、请求调度、简繁搜索、段评展示与下载，优化 EPUB、MOBI 等电子书导入、正文处理和全文搜索。
8. 更新简简猫咪陪伴动画与聊天头像，优化拖动互动、陪伴气泡和页面衔接。
9. 统一设置等二级页面的主题背景、卡片与标题栏，完善深浅色展示、滚动底部衔接及声桥管理布局。
10. 修复声桥微软音色试听与连续朗读，优化音频解码、连接稳定性和跨章音频衔接。
11. 正式版与邀测版统一开放会员购买，按当前权益显示订阅、购买、升级及管理入口。

## 发布配置

- 版本代码：1036001，构建号：1，使用现有发布签名与 Release SDK 26.0.0.105。
- 正式与邀测渠道采用相同购买配置及同一发布签名 APP。
- 邀测覆盖全部现有测试组并开启通知，关闭上架自检及自检报告通知，选择即刻生效，测试期沿用 30 天。
- 正式版采用全量发布，审核通过后立即上架。
- 发布归档目录：`artifacts/releases/1.1.26-1036001/`。

## 构建与发布记录

- 2026-11-28 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建，`product=release`、`buildMode=release`，耗时 48.225 秒，保留现有编译警告。
- 正式版与邀测版的软件包解析均完成（`successStatus=0`），两渠道提交均返回 `ret.code=0`，共同使用本节 11 项更新说明。
- 正式版本 ID：`2092847865977155328`，软件包 ID：`2093679758838620736`，提交后平台状态码为 12；采用全量发布，审核通过后立即上架。
- 邀测版本 ID：`2093678782429815360`，软件包 ID：`2093679281652670784`，提交后平台状态码为 7。测试期为北京时间 2026-11-28 17:27:38 至 2026-12-28 23:59:59，实际开放时间由平台处理结果决定。
- 全部现有测试组均已绑定并开启发布通知（`needNotify=1`）：最终回读为简听外部体验 290 人、内测组 1 人。通知由 AGC 发布流程发送。
- 创建版本及更新配置均设置 `onshelfSelfDetect=0`，更新配置同时设置 `onshelfSelfDetectNotice=0`；提交后自检报告接口返回该版本自检任务为空。
- 发布包、合并更新说明与回执保存在本版本归档目录，回执为 `release-receipt.json`。
- 本轮读取并使用在线技能 `hmos-connect-api-cli-skill` 及其发布流程；临时 CLI 为正式提交接口补齐 `appId` 查询参数后完成提交。
- 技能来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md`。
- 流程来源：`https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md`。

---

# 1.1.25 更新日志（2026-11-28）

本次合并自 1.1.19 正式版以来的功能更新与体验优化，正式版与邀测版共用以下更新说明。

1. 新增主题制作与导入导出，支持在 App、网页和 Windows 制作浅深配色、页面背景、导航图标、顶部按钮及播放器外观。
2. 支持从系统文件管理器直接打开主题包，完善主题预览、背景衔接、图标显示和保存应用体验。
3. 新增漫画智能去水印，修复漫画着色与 AI 字幕模型导入问题，完善模型管理及处理反馈。
4. AI 配置支持保存多套服务并选择当前使用项，优化多角色对白识别、章节预处理和连续朗读衔接。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善单本记忆、音频共存、暂停续听和跨章播放；最高倍速依设备系统能力提供。
6. 优化首页榜单加载与滑动、书架和阅听记录展示，改善阅读工具栏、迷你播放器及书籍封面的转场。
7. 完善书源解析、请求调度、简繁搜索、段评展示与下载，优化 EPUB、MOBI 等电子书导入、正文处理和全文搜索。

## 发布配置

- 版本代码：1035001，构建号：1；正式与邀测渠道分别构建，沿用现有发布签名与渠道配置。
- 邀测覆盖全部现有测试组并开启通知，关闭上架自检与自检报告通知，选择即刻生效，测试期沿用 30 天。
- 正式版采用全量发布，审核通过后立即上架。
- 发布归档目录：`artifacts/releases/1.1.25-1035001/`。

## 当前工作区修正（2026-11-28，待发布）

- 邀测与正式版统一开放会员购买；`scripts/set-release-channel.py` 为 invite、release 渠道设置 `membershipPurchaseEnabled=true`，device 渠道沿用关闭购买的配置。
- 移除会员按钮的旧日期提示及对应资源，按当前权益状态显示订阅、一次购买、升级或管理订阅文案，沿用权益核验、商品价格和协议同意要求。
- 按 invite 渠道设置 1.1.25 / 1035001 后，会员页面与渠道配置的 ArkTS 静态检查通过；Release SDK 26.0.0.105 的 release APP 构建成功，耗时 53.236 秒，保留现有编译警告。本次修正包待分发，真实购买流程待华为 IAP 环境验证。

## 构建与发布记录

- 2026-11-28 使用 Release SDK 26.0.0.105 完成正式与邀测渠道的发布签名 APP 构建，两个包均为 1.1.25 / 1035001 / 构建 1，release 模式、debug=false，最低 API 20、目标 API 26。
- 发布混淆规则补齐 7 个流式朗读原生接口与 `waitRuleHostInterval` 名称保留，两个渠道的混淆映射均保留这 8 个固定接口名称。
- 23 个业务 ETS 文件与渠道配置文件静态检查为零错误，保留现有建议项；主题制作器网页构建通过。连续朗读及主题显示的设备效果待后续体验反馈。
- 正式版提交返回 `ret.code=0`，版本 ID：`2092847865977155328`，软件包 ID：`2093152652165652224`，解析状态为 0，提交后平台状态码为 12。采用全量发布，审核通过后立即上架。
- 邀测提交返回 `ret.code=0`，版本 ID：`2093140826057134272`，软件包 ID：`2093156038269251328`，解析状态为 0，提交后平台状态码为 7。
- 全部现有测试组“简听外部体验”和“内测组”均已绑定，发布通知开启（`needNotify=1`），通知由 AGC 发布流程发送。上架自检与自检报告通知关闭；查询确认该版本没有自检任务。
- 邀测采用即刻生效配置（`sendMode=0`），测试期为 2026-11-28 00:15:20 至 2026-12-28 23:59:59（北京时间）。实际开放时间由平台处理结果决定。
- 两渠道使用同一份合并更新说明。发布包、混淆映射、包元数据、更新说明与提交回执保存于本版本归档目录，邀测回执为 `release-progress.json`，正式回执为 `formal-release-receipt.json`。
- 发布操作参考在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)。本次临时 CLI 按平台响应为正式提交接口补齐 `appId` 查询参数后，提交成功。

---

# 1.1.24 更新日志（2026-11-27）

1. 修复发布版漫画着色模型与 AI 字幕模型导入失败，补齐模型读取和字幕处理的原生接口名称保留规则。
2. AI 配置支持保存多套服务、选择当前使用项，调用失败时自动依次切换至下一套配置。
3. 优化全网榜单首页上下滑动和书卡左右滑动，将榜单解析移至 Rust 后台处理，减少滚动期间的页面刷新。
4. 新增主题制作与导入导出，支持编辑浅深配色、页面背景、底部导航、功能图标和播放器外观。
5. 优化本地电子书导入、正文处理、书源解析与字幕断句，完善下载和主题展示体验。

## 发布配置

- 版本代码：1034001，构建号：1，使用现有发布签名与邀测渠道配置。
- 覆盖全部现有测试组，开启发布通知，关闭上架自检与自检报告通知，选择即刻生效，测试期沿用 30 天。
- 发布归档目录：`artifacts/releases/1.1.24-1034001/`。

## 构建与邀测记录

- 使用 Release SDK 26.0.0.105 完成发布签名 APP 构建，`product=release`、`buildMode=release`，构建耗时 3 分 5.986 秒。
- 发布编译结果保留 `readEpubEntries`、字幕词典与时间轴、榜单解析等原生导出名称，修复模型导入时的接口改名问题。
- 独立静态检查返回部分跨文件声明诊断，完整发布编译通过。模型重新导入与实际着色、字幕识别的设备效果待邀测反馈。
- 邀测提交返回 `ret.code=0`，版本 ID：`2092991309848541696`，软件包 ID：`2092994334780579264`，软件包解析状态为 0，提交后平台状态码为 7。
- 全部现有测试组已绑定并开启发布通知：简听外部体验 284 人、内测组 1 人；通知由 AGC 发布流程发送。
- 上架自检与自检报告通知已关闭，自检任务查询为空。测试开始时间采用提交当日当前时间，结束时间为 2026-12-27 23:59:59（北京时间），实际开放由平台处理进度决定。
- 发布签名 APP、混淆映射、更新说明和提交回执保存在本版本归档目录，回执为 `release-progress.json`。
- 发布操作参考在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)。

---

# 1.1.23 更新日志（2026-11-27）

本次合并 2026-11-24 至 2026-11-27 的功能更新与体验优化，按当前版本实际功能整理。

【朗读体验】
1. 完善 AI 多角色朗读，结合上下文识别人物资料，支持手动编辑。
2. 保存章节对白识别结果，翻页续听、回听及重新打开时复用。
3. 完善文字朗读设置与管理操作，优化连续收听体验。
4. 调整模型管理布局，集中展示当前可用的 AI 功能。
5. 有声书与文字朗读支持最高 5 倍速及 0.05 倍步进，完善全局默认倍速、单本记忆与音频共存设置；最高倍速依设备系统能力提供。

【阅读与内容】
6. 新增漫画智能去水印及杏笺书斋主题，完善模型导入反馈与主题切换体验。
7. 优化阅读工具栏、朗读控件、迷你播放器与书籍封面的转场，改善页面切换和浏览位置保持。
8. 优化书源解析、请求调度、简繁搜索、首页榜单与段评展示，完善封面同步及云端备份。
9. 优化 EPUB、MOBI 等本地电子书的解析、正文处理与全文搜索，修复部分导入异常。
10. 完善诊断日志的保存与导出，提升问题定位效率。

## 发布配置

- 版本代码：1033001，构建号：1；沿用现有发布签名。邀测与正式渠道分别构建，会员购买入口沿用各渠道配置。
- 邀请测试覆盖全部现有测试组，开启发布通知，关闭上架自检及自检报告通知，选择即刻生效，测试期沿用 30 天。
- 正式版本选择全量发布，审核通过后立即上架。
- 发布归档目录：`artifacts/releases/1.1.23-1033001/`。
- 发布操作依据本轮读取的 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)。

## 构建与发布记录

- 2026-11-27 使用 Release SDK 26.0.0.105，分别完成邀测与正式渠道的发布签名 APP 构建。两包版本均为 1.1.23 / 1033001 / 构建 1，release 模式、debug=false，最低 API 20、目标 API 26；平台软件包解析均已完成（`successStatus=0`）。
- 邀测提交接口返回 `ret.code=0`，版本 ID：`2092844428812147776`，软件包 ID：`2092847541841353792`；提交后回读状态码为 7。测试期即刻开始，结束时间为 2026-12-27 23:59:59（北京时间）。
- 当前全部测试组均已绑定（`bind=1`）：简听外部体验 281 人、内测组 1 人。发布通知开启（`needNotify=1`），通知由 AGC 发布流程发送。
- 创建邀测版本时关闭上架自检（`onshelfSelfDetect=0`），查询返回自检任务为空。版本采用即刻开始的测试时间，发布请求沿用即时分发配置。
- 正式版提交接口返回 `ret.code=0`，版本 ID：`2092847865977155328`，软件包 ID：`2092848089298677504`；提交后回读状态码为 12。提交采用全量发布（`releaseType=1`、`releasePhase=0`），审核通过后立即上架。
- 两渠道使用同一份合并更新说明。发布包、混淆映射、包元数据与更新说明保存于本版本归档目录；邀测回执为 `release-progress.json`，正式版回执为 `formal-release-receipt.json`。实际开放及上架时间以 AGC 处理结果为准。

---

# 1.1.22 更新日志（2026-11-26）

1. 有声书与文字朗读新增最高 5 倍速，支持以 0.05 倍步进精细调节。
2. 完善全局默认倍速与单本倍速记忆，切换章节、重新打开应用及设备接续时延续收听设置。
3. 优化系统语音、本地音色与自定义语音的倍速处理，改善朗读调速体验。
4. 最高 5 倍速需设备系统支持，较早系统最高支持 4 倍速。

## 发布配置

- 版本代码：1032001，构建号：1；沿用现有发布签名与会员权益配置。
- 邀请测试覆盖全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效，测试期沿用 30 天。
- 发布归档目录：`artifacts/releases/1.1.22-1032001/`。

## 构建与邀测记录

- 2026-11-26 使用 Release SDK 26.0.0.105 完成发布签名 APP 构建；包内版本为 1.1.22 / 1032001 / 构建 1，release 模式、debug=false，最低 API 20、目标 API 26。
- AGC 邀测提交接口返回 `ret.code=0`；版本 ID：`2092311635703142720`，软件包 ID：`2092314019175133760`，软件包解析状态为 0。提交后平台状态码为 7，实际开放时间由 AGC 处理结果决定。
- 当前全部测试组均已绑定：简听外部体验（274 人）、内测组（1 人）；两组均开启发布通知（`needNotify=1`），通知由 AGC 发布流程发送。
- 创建版本时关闭上架自检（`onshelfSelfDetect=0`）；自检报告查询返回任务为空。测试起始时间为 2026-11-26 20:11:50，结束时间为 2026-12-26 23:59:59（北京时间），采用即刻生效安排。
- 发布包、混淆映射、包元数据、正式日志和平台回执归档于本版本目录；回执文件为 `release-progress.json`。更新日志聚焦播放与朗读倍速。
- 本轮使用在线 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)与[命令说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/commands.md)，使用在线目录内的 CLI 完成提交。

---

# 1.1.21 更新日志（2026-11-26）

1. 优化首页、搜索与书架的页面切换，改善书籍封面衔接及返回后的浏览位置保持。
2. 统一加载动画与操作反馈，提升阅读、播放及设置页面的视觉连贯性。
3. 优化阅读工具栏与朗读控件的显隐动画，改善连续操作体验。
4. 完善书籍封面的备份与恢复，优化云端备份和书库同步。
5. 更新书源解析与请求调度，改善搜索、目录加载和段评展示。
6. 优化首页榜单内容解析，完善作品信息展示。

## 发布配置

- 版本代码：1031001，构建号：1；沿用现有发布签名与会员权益配置。
- 邀请测试覆盖全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效，测试期沿用 30 天。
- 发布归档目录：`artifacts/releases/1.1.21-1031001/`。

## 构建与邀测记录

- 2026-11-26 使用 Release SDK 26.0.0.105 完成发布签名 APP 构建，包内版本为 1.1.21 / 1031001 / 构建 1，release 模式、debug=false，最低 API 20、目标 API 26。
- AGC 控制台提交接口返回 `ret.code=0`；版本 ID：`2092251637316899008`，软件包 ID：`2092253194007656832`，软件包解析状态为 0。页面显示平台自动预审正在进行，预审通过后自动进入审核流程。
- 简听外部体验（274 人）与内测组（1 人）均已绑定，全部测试组开启发布通知（`needNotify=1`），通知由 AGC 发布流程发送。
- 上架自检及自检报告通知均关闭（`onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`），分发采用即刻生效模式（`sendMode=0`）；自检任务列表为空。外部测试组开放时间由平台审核结果决定。
- 测试期为 2026-11-26 18:15:26 至 2026-12-26 23:59:59（北京时间）。发布包、混淆映射、包元数据、正式日志与平台回执保存于本版本归档目录，回执文件为 `release-progress.json`。
- 本轮发布使用 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)，字段依据[测试版本更新接口](https://developer.huawei.com/consumer/cn/doc/doccenter-connect-api/agc-help-test-api-modify-test-version-0000002271160657)和[测试通知说明](https://developer.huawei.com/consumer/cn/doc/doccenter-connect-api/agc-help-test-api-data-testtaskinfo-0000002272455649)。

---

# 1.1.20 构建 2 更新日志（2026-11-25）

1. 修复漫画去水印模型导入失败：原生桥使用与内置 ONNX Runtime 1.16.3 对应的 C API 16。
2. 模型操作失败时展示原始错误详情，方便定位文件读取与加载问题。
3. 发布混淆保留漫画去水印的原生导出名称，确保发布包正确调用模型加载与图像处理接口。

## 发布配置

- 版本代码：1030002，构建号：2；沿用现有发布签名与会员权益配置。
- 邀请测试覆盖全部测试组，开启测试通知，关闭上架自检；测试期沿用 30 天。
- 发布归档目录：`artifacts/releases/1.1.20-1030002/`。

## 构建与邀测记录

- Release SDK 26.0.0.105 的发布签名 APP 构建成功；包内元数据为 1.1.20 / 1030002 / 构建 2、release 模式、debug=false、最低 API 20、目标 API 26。发布混淆保留 `load`、`process` 原生接口名称。
- 2026-11-25 邀测提交返回 `ret.code=0`，版本 ID：`2091584030234431680`，最终软件包 ID：`2091590878199029504`；软件包解析状态为 0。提交后平台状态码为 7，开放时间以平台处理结果为准。
- 简听外部体验（274 人）与内测组（1 人）均已绑定（`bind=1`），全部测试组开启发布通知（`needNotify=1`），由 AGC 按发布流程发送。
- 创建邀测版本时关闭上架自检（`onshelfSelfDetect=0`），提交前查询确认自检任务为空。测试期为 2026-11-25 20:07:23 至 2026-12-25 23:59:59（北京时间）。
- 发布包、混淆映射、包元数据、更新说明和平台回执已归档；回执位于 `artifacts/releases/1.1.20-1030002/release-progress.json`。

---

# 1.1.20 更新日志（2026-11-25）

1. 新增漫画智能去水印，支持导入本地图像模型，在设备内处理页面水印。
2. 多角色朗读接入已有 AI 配置，结合对白上下文识别人物，并根据人物特征匹配音色。
3. 新增逐个人物“AI 重新配音”，支持试听与确认保存；角色声音保持稳定，手动选择优先。
4. 新增“杏笺书斋”主题，提供深浅色背景、书封与个人卡片，切换主题时保留用户材质选择。

## 发布配置

- 版本代码：1030001，沿用现有发布签名与会员权益配置。
- 邀请测试覆盖当前全部测试组：简听外部体验（275 人）、内测组（1 人）；开启测试通知，关闭上架自检，测试期截至 2026-12-25 23:59:59（北京时间）。
- 发布归档目录：`artifacts/releases/1.1.20-1030001/`。

## 构建与邀测记录

- Release SDK 26.0.0.105 的发布签名 APP 构建成功；包内元数据为 1.1.20 / 1030001、release 模式、debug=false、最低 API 20、目标 API 26。发布包、混淆映射、更新说明与回执已归档。
- 2026-11-25 邀测提交返回 `ret.code=0`，版本 ID：`2091535054395148288`，软件包 ID：`2091536767290224384`。提交后回读状态码为 7，后续开放时间由平台处理结果决定。
- 两组均已绑定（`bind=1`），测试通知开启（`needNotify=1`）；测试期为 2026-11-25 18:31:21 至 2026-12-25 23:59:59（北京时间）。通知送达由 AGC 执行。
- 创建时明确关闭上架自检（`onshelfSelfDetect=0`），提交前查询确认无自检任务。
- 具体回执见 `artifacts/releases/1.1.20-1030001/release-progress.json`。本轮沿用 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)，字段依据[测试版本更新接口](https://developer.huawei.com/consumer/cn/doc/doccenter-connect-api/agc-help-test-api-modify-test-version-0000002271160657)和[测试通知说明](https://developer.huawei.com/consumer/cn/doc/doccenter-connect-api/agc-help-test-api-data-testtaskinfo-0000002272455649)。

---

# 1.1.19 更新日志（2026-11-24）

1. 优化本地多角色朗读识别与音色衔接，按设备能力优先使用 NNRT 加速，并支持 CPU 执行。
2. 新增音频共存设置，可按需让有声书与文字朗读和其他应用音频同时播放。
3. 优化搜索选项与文字匹配，支持简繁同搜，并改善精确搜索和作者搜索操作。
4. 优化作品切换后的结果展示与复用，缩短重复检索等待。
5. 优化迷你播放器展开、拖动、封面衔接及章节开头朗读体验。

## 发布配置

- 版本代码：1029001；邀测与正式版沿用现有发布签名和会员权益配置。
- 邀请测试覆盖当前全部测试组：简听外部体验（270 人）、内测组（1 人）；开启测试通知，关闭上架自检与自检报告通知，即刻生效，测试期 30 天。
- 正式版本选择全网发布，审核通过后立即上架。

## 构建与发布记录

- 使用 Release SDK 26.0.0.105 与发布签名完成 APP 构建；包内元数据确认版本 1.1.19 / 1029001、Release 模式、debug=false、最低 API 20、目标 API 26。签名包与元数据归档于 `artifacts/releases/1.1.19-1029001/`。
- 2026-11-24 邀请测试提交成功，版本 ID：`2090552872465860608`，软件包 ID：`2090558844030737472`；AGC 查询状态码为 4。简听外部体验（270 人）与内测组（1 人）均已绑定，测试通知开启（`needNotify=1`），测试期为 2026-11-24 09:57:47 至 2026-12-24 23:59:59（北京时间）。
- 上架自检与自检报告通知均关闭（`onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`）；自检任务查询结果为空。
- 2026-11-24 正式版提交接口返回 `ret.code=0`。正式版本 ID：`2090552313675570240`，软件包 ID：`2090560580707462912`；AGC 回查状态码为 12。版本选择全网发布（`releaseType=1`），审核通过后立即上架。
- 邀测与正式版回执归档于 `artifacts/releases/1.1.19-1029001/release-progress.json` 和 `formal-release-receipt.json`。正式版更新说明归档为 `formal-whatsnew.txt`。
- 本轮完成 Release 构建、邀测与正式版 AGC 提交及代码交付；实机安装安排在独立设备操作中。
- 发布流程参照 [AGC 提交应用审核接口](https://developer.huawei.com/consumer/cn/doc/App/agc-help-publish-api-app-submit-0000002271160585)、[AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及[发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)。

---

# 1.1.18 更新日志（2026-11-21）

1. 优化本地 AI 字幕的识别分段、时间对齐与跨窗口拼接，改善字幕刷新及当前句定位。
2. 优化迷你播放器展开、收起与拖动转场，完善沉浸材质及横竖布局下的播放控制衔接。
3. 优化书籍详情页的阅读与收听入口，目录加载期间可进入目标页面，并按历史位置或选中章节继续。
4. 优化主页面页签切换与书房滑动操作，提升连续浏览体验。

## 发布配置

- 版本代码：1028001；邀请测试沿用现有会员权益配置。
- 覆盖 AGC 当前全部测试组：简听外部体验（258 人）、内测组（1 人）；开启测试通知，关闭上架自检及自检报告通知。
- 测试期沿用 30 天，分发方式设为即刻生效。平台自动预审照常执行，外部组开放时间以审核结果为准。

## 构建与验包

- 使用 Release SDK 26.0.0.105 与现有发布签名完成 APP 构建；包内元数据确认版本 1.1.18 / 1028001、Release 模式、debug=false、最低 API 20、目标 API 26。
- 签名 APP 归档于 `artifacts/releases/1.1.18-1028001/Jianting-1.1.18-1028001-release.app`，包体约 56.1 MB。
- 变更 ETS 的静态检查提示 API 可用性及现有规则告警；Release ArkTS 编译、打包与签名完成。
- MCP 构建遇到 OHPM 批处理递归错误；使用 `.env` 指定的 Release IDE Hvigor CLI 与 `--no-daemon` 完成构建。构建日志另有组件 ID 与依赖资源声明提示。
- 本轮完成 Release 构建与包内元数据核对，未新增设备实机操作验证。
- 发布参考本轮读取的 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)、[AGC 命令说明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/commands.md)与 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。

## AGC 邀测提交记录

- 2026-11-21 邀请测试提交接口返回成功；版本 ID：`2088782561915481856`，软件包 ID：`2088784240677264768`。
- 已绑定当前全部测试组：简听外部体验（258 人）、内测组（1 人）；测试通知开启（`needNotify=1`），测试期为 2026-11-21 23:22:54 至 2026-12-21 23:59:59（北京时间）。
- 分发方式为即刻生效（`sendMode=0`）；上架自检与自检报告通知关闭（`onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`）。自检报告查询返回“self detect task is not exist”。
- AGC 版本列表当前返回状态码 4；平台审核与外部组开放时间以 AGC 后续状态为准。通知已配置开启，实际送达由平台执行。
- 邀测提交回执归档于 `artifacts/releases/1.1.18-1028001/release-progress.json`。

---

# 1.1.17 更新日志（2026-11-21）

1. 优化阅读排版与翻页效果，改善横屏双栏、连续翻页及阅读位置恢复体验。
2. 优化电子书导入与内容解析，完善书名、作者、封面和正文展示。
3. 优化音频播放与文字朗读，改善播放中断、进度保存、定时停止及前后台切换衔接。
4. 优化首页榜单、搜索结果与页面切换，减少重复加载，保留返回页面时的浏览位置。
5. 优化书架、书房及阅听记录布局，完善分类统计、筛选和不同窗口尺寸下的显示。
6. 优化设置页面、长文本展示及操作反馈，提升日常使用的流畅性与稳定性。

## 发布配置

- 版本代码：1027001；邀请测试与正式版共用已验证的 Release 签名 APP，沿用现有会员功能配置。
- 覆盖全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。
- 正式版本：全量发布，审核通过后立即上架。正式版更新说明按用户要求仅描述体验优化，不涉及书源相关内容。

## 构建与发布记录

- 发布包、混淆映射、验包结果与邀测回执归档于 `artifacts/releases/1.1.17-1027001/`。
- 使用 Release SDK 26.0.0.105 和现有发布签名完成 APP 构建；验包确认 1.1.17 / 1027001、release 模式、debug=false、最低 API 20、目标 API 26，资源及混淆契约检查通过。
- 已执行变更 ETS 的独立静态检查；构建 MCP 遇到既有 OHPM 批处理递归错误，改用同一 Release IDE 的 Node/Hvigor CLI 完成编译与签名。
- 本次发版未新增设备功能验收；既有实机观察与待验证项见 `docs/APP_UI.md`、`docs/LIGHT_SOURCE_SYNC.md`，原生源真实登录及登录后阅读仍待验证。
- 发布参考本轮读取的 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[邀测流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)与 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。目录 API 返回 HTTP 429，未完成目录树刷新，使用当前索引提供的技能路径。

## AGC 提交记录

- 代码提交：`3dc7ccf`，已通过 SSH 推送至 GitHub。
- 2026-11-21 邀请测试提交接口返回成功，版本 ID：`2088145811723549504`，软件包 ID：`2088147865858760512`。页面显示正在执行平台自动预审，通过后自动转交审核；外部测试组待审核通过后开放。
- 全部测试组已绑定：简听外部体验（254 人）、内测组（1 人）；测试通知开启（`needNotify=1`），实际送达由平台执行。
- 上架自检及自检报告通知均关闭（`onshelfSelfDetect=0`、`onshelfSelfDetectNotice=0`）；平台自动预审由提交审核触发，与可选上架自检分开执行。
- 分发使用即刻生效模式（`sendMode=0`），未设置延后开始。测试窗口为 2026-11-21 02:15:30 至 2026-12-21 23:59:59（北京时间）。
- [邀请测试链接](https://appgallery.huawei.com/apptest/join/76b3950e34e16d575fa92a209fc631dd)。提交回执已归档于本版本目录的 `release-progress.json`。

## 正式版提交记录

- 2026-11-21 已将原正式版草稿更新为 1.1.17（1027001），复用本版本已验证的 Release 签名 APP；正式版软件包 ID：`2088404263746173760`，版本 ID：`2087223444285455168`。
- 提交接口返回 `ret.code=0`，后台确认状态为“预审中”。选择全网发布（`releaseType=1`），审核通过立即上架（`releaseTime=0`）；实际开放时间由平台审核决定。
- 正式版更新说明已同步本页、`CHANGELOG.md` 和上架素材。六项均为体验优化表述，覆盖自线上 1.1.13 以来的阅读、导入、播放、首页、搜索和界面改进。
- 正式版说明与提交回执归档为 `formal-whatsnew.txt`、`formal-release-receipt.json`；邀测提交时的原始记录保持独立留存。
- 本轮沿用已读取的 AGC 发布技能，并读取其 [正式发布流程](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/references/workflows.md)；已刷新在线根目录及发布技能目录。

---

## 1.1.16 更新日志（2026-11-20）

1. 优化首页、书架、阅听记录及个人中心的页面切换，改善连续操作和返回页面时的内容衔接。
2. 优化全网榜单加载与刷新，优先展示当前浏览内容，保留返回时的轮播位置，减少重复加载。
3. 新增榜单滑动音效与触感，横向切换书籍时提供轻响和轻微振动，可在设置中统一开启或关闭。
4. 优化多书源搜索与结果列表更新，改善搜索期间的滑动、类型筛选和网格、列表切换体验。
5. 优化书源封面加载与缓存复用，减少重复读取，改善大量书籍封面同时展示时的响应。

## 发布配置

- 版本代码：1026001；本次发布渠道为邀请测试，沿用现有会员功能配置。
- 覆盖全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。

## 构建与发布记录

- Release SDK 26.0.0.105 与发布签名 APP 构建通过；验包确认 1.1.16 / 1026001、release 模式、debug=false、最低 API 20、目标 API 26，资源及混淆契约校验通过。
- 独立 ArkTS 检查受 LSP 未初始化影响；构建 MCP 遇到既有 OHPM 批处理递归错误，使用同一 Release IDE 的 Node/Hvigor CLI 完成编译与签名。
- 发布包、混淆映射、验包结果和邀测回执归档于 `artifacts/releases/1.1.16-1026001/`。
- 已有实机验证记录见 `docs/APP_UI.md` 与 `docs/LIGHT_SOURCE_SYNC.md`；本次发版完成 Release 构建及验包。榜单音效强弱、振感与开关实景仍待测试组确认。
- 发布参考本轮读取的 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)与 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。

---

## 1.1.15 更新日志（2026-11-19）

1. 优化 EPUB 与基础排版的仿真翻页，改善连续点击、反向滑动和跨章节切换时的画面衔接。
2. 修复部分 EPUB 横屏双栏正文裁切、多行标题重叠的问题，完善窗口变化后的重新排版与阅读位置恢复。
3. 扩展未加密 MOBI、AZW3 电子书兼容范围，新增 HUFF/CDIC 压缩内容解析，完善书名、作者、封面和正文导入。
4. 统一有声书与文字朗读的系统音频处理，优化提示音、播放中断和恢复衔接，简化相关设置。
5. 优化智控键翻页的设备能力识别，仅在支持的设备上显示入口，完善小说与漫画阅读设置。

## 正式版补充说明

正式版相对线上 1.1.13，另包含：

6. 更新阅听记录概览，以近七日柱状图展示漫画、阅读和有声书时长，完善分类统计与筛选。
7. 优化书架、书房及最近阅听布局，完善后台播放状态同步、缓冲恢复与漫画连续滚动体验。

## 发布配置

- 版本代码：1025001；邀请测试与正式版共用发布签名 APP，沿用现有会员功能配置。
- 邀请测试：绑定全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。
- 正式版本：提交审核，选择审核通过后立即上架，实际开放时间以 AGC 审核为准。

## 构建与发布记录

- 发布包与混淆映射归档目录：`artifacts/releases/1.1.15-1025001/`。构建和提交结果完成后按实际回执记录。
- 本次发布使用发版开始时已有的阅读、导入与音频改动；构建期间另一任务新增的首页性能优化保留在原工作区，不纳入此版本。
- 发布操作参考本轮读取的 [AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)及 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。
- 本轮未新增设备功能验收；已有阅读实机观察与待复核项见 `docs/APP_UI.md`，不将构建成功作为动态效果验证。

---

## 1.1.14 更新日志（2026-11-19）

1. 音频播放方式新增“暂时压低音量”，在系统允许的短暂音频提示期间降低音量并继续播放，提示结束后恢复音量。
2. 修复部分场景下文字朗读被打断后无法自动续读的问题，完善后台任务状态识别和朗读位置恢复。
3. 优化有声书后台播放与系统播控的状态同步，完善长时间缓冲后的恢复和失败提示，保留当前章节与播放进度。
4. 更新阅听记录概览，以近七日柱状图展示漫画、阅读和有声书时长，优化分类统计、筛选及深浅色显示。
5. 优化书架与书房的立体封面、分组展示和最近阅听布局，改善不同窗口尺寸下的浏览体验。
6. 完善 EPUB 原版排版、横屏双栏及含插图页面的仿真翻页，优化漫画连续滚动与阅读位置保存。
7. 新增未加密 AZW3/KF8 文件导入支持，完善正文、插图和封面解析，统一文件选择、压缩包及外部打开入口。

## 发布配置

- 版本代码：1024001；本次发布渠道为邀请测试。
- 全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。
- 沿用现有会员功能配置。

## 验证记录

- 设置页面已在实机确认三种音频播放方式显示正常，TTS 已起播并连续播放下一段。
- 后台任务恢复逻辑的定向模拟验证通过；同类耳机打断后的自动续读仍待实机复测。
- 独立 ArkTS 检查受 LSP 初始化问题阻塞，构建工具受 OHPM 批处理递归问题阻塞；发布构建使用已验证可用的 Release IDE Node/Hvigor CLI。

## 构建与发布记录

- Release SDK 26.0.0.105、商店发布签名构建 APP 成功；验包确认 1.1.14 / 1024001、release 模式、debug=false、最低 API 20、目标 API 26，资源和混淆契约检查通过。
- 签名 APP、混淆映射和正式更新说明归档于 `artifacts/releases/1.1.14-1024001/`。
- AGC 邀测草稿已创建，提交完成后补充实际回执。

---

## 1.1.13 更新日志（2026-11-18）

1. 完善在线小说插图展示，支持在分页、双栏和连续滚动中按正文顺序显示书源提供的图片，保留图片比例及段评、朗读的位置对应关系。
2. 优化纯文字覆盖翻页，提前准备当前页画面，减少起拖时的截图等待；完善后台返回、快速连续翻页和取消手势时的状态衔接。
3. 播放进度新增长按轨道调节，按住后可左右拖动预览目标位置，松手完成跳转；保留滑块拖动，减少轻触误跳。
4. 统一单本书籍的分组设置与分组管理入口，支持选择归属及维护分组；书房分组弹层记住全屏或半屏显示偏好，重新打开后恢复。

## 发布配置

- 版本代码：1023001。
- 邀请测试：全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。
- 正式版本：提交审核，选择审核通过后立即上架；实际开放时间由 AGC 审核决定。

## 构建记录

- 使用 Release SDK 26.0.0.105 与现有发布签名构建 APP；验包确认版本 1.1.13 / 1023001、release 模式、debug=false、最低 API 20、目标 API 26，资源及混淆导出检查通过。
- 阅读翻页、在线插图与段评、正文分页、书房及分组管理五组定向主机回归通过。
- 构建 MCP 的 OHPM 批处理递归失败，改用同一 Release IDE 的 Node/Hvigor CLI 完成构建。本次未新增设备验收；已有覆盖翻页实机记录见 `docs/APP_UI.md`。
- 修改的 ETS 独立检查完成，未阻断 Release 编译；保留现有兼容性、异常处理和样式类警告。

## AGC 提交记录

- 代码提交：`f6b9e21`，已通过 SSH 推送至 GitHub。
- 2026-11-18 邀请测试提交成功，版本 ID：`2086391563394513728`，软件包 ID：`2086393541889647872`。
- 全部测试组已绑定：简听外部体验（239 人）、内测组（2 人）；开启发送测试通知，关闭上架自检。测试开始时间为提交当日 16:16:22，结束时间为 2026-12-18 23:59:59（北京时间），未设置延后开始；外部组开放以 AGC 审核为准。
- [邀请测试链接](https://appgallery.huawei.com/apptest/join/772f49c237fd3ac5751ddd9696af3e75)。
- 正式版本提交成功，版本 ID：`2086393427217376512`，软件包 ID：`2086394443086199616`。提交后回读状态码为 12；全网发布、未设置定时发布时间，审核通过后立即发布。
- 两个版本查询均返回“self detect task is not exist”，未生成自检任务。测试通知已配置开启，实际送达由 AGC 执行。
- 签名 APP、混淆映射及提交回执归档于 `artifacts/releases/1.1.13-1023001/`。
- 发布操作依据本轮读取的 [在线 AGC 发布技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/05-launch-and-distribute/hmos-connect-api-cli-skill/SKILL.md)、[测试版本更新接口](https://developer.huawei.com/consumer/cn/doc/doccenter-connect-api/agc-help-test-api-modify-test-version-0000002271160657)及[正式提交接口](https://developer.huawei.com/consumer/cn/doc/App/agc-help-publish-api-app-submit-0000002271160585)。官方 CLI 的正式提交缺少 `appId` Query 参数，已在任务临时副本按接口规范补齐后提交，未修改项目配置。

## 正式版更新说明

正式版沿用以上四项说明，并补充自线上 1.1.10 以来的更新：

5. 完善书架分组的新增、重命名、排序与启停，以及隐藏书架的确认和后台锁定。
6. 新增“仅 Wi-Fi 缓存”设置，优化音频预加载、下载与网络切换后的任务恢复。
7. 优化 EPUB、HTML 文件排版的横屏双栏和深色显示，完善漫画逐书翻页设置、阅听记录及页面布局。

## 1.1.12 更新日志（2026-11-18）

1. 更新书架分组管理，支持在同一面板新增、重命名、排序及启停分组。停用分组不影响书籍收藏、原有归属和阅听进度。
2. 统一书房与分组管理的文件夹顺序。支持调整“未分组”和自定义分组的位置，并为文件夹提供区分清晰的浅色与深色配色。
3. 完善隐藏书架操作。单本或批量移入前新增确认；从书籍返回时保留列表，应用切至后台后需长按标题重新显示隐藏书籍。

## 构建与邀测记录

- 版本代码：1022001；代码提交：`eb55fe9`。
- 使用 Release SDK 26.0.0.105 和发布签名构建 APP，验包通过：Release 模式、最低 API 20、目标 API 26，资源和混淆检查通过。
- 书房、分组管理、隐藏书架三组定向回归通过。独立 ArkTS 检查接口超时，Release 构建已完成 ArkTS 编译；本次发布未新增实机验收。
- 2026-11-18 通过 AGC 提交邀请测试，版本 ID：`2086332985082141696`，软件包 ID：`2086334485284019200`。AGC 返回提交成功，外部组开放时间以平台审核为准。
- 全部测试组：简听外部体验（239 人）、内测组（2 人）。开启测试通知，关闭上架自检及自检报告通知，分发方式为“即刻生效”。AGC 查询确认未生成自检任务。
- 配置的测试窗口：2026-11-18 14:21:46 至 2026-12-18 23:59:59（北京时间）。签名包、混淆映射和提交回执归档于 `artifacts/releases/1.1.12-1022001/`。

## 1.1.11 更新日志（2026-11-18）

1. 新增隐藏书架，支持单本及批量移入、移回，保留收藏、分组和阅读进度；隐藏书籍同步从普通书架、搜索及阅听记录中隐藏。
2. 完善书架网格、列表和书房三种视图切换，新增书架本地导入入口，支持调整分组入口显示及书房文件夹顺序，优化宽窗口最近阅听布局。
3. 新增“仅 Wi-Fi 缓存”设置，统一管理音频预加载、章节下载及 AI 字幕的额外音频下载；网络变化时等待并恢复任务，保留手动暂停状态。
4. 完善 EPUB、HTML 文件排版的横屏双栏与深色模式，优化窗口变化后的阅读位置恢复，以及插图、SVG 和视频的尺寸与方向显示。
5. 优化漫画长按临时放大与双指缩放，翻页方式按书独立保存，改善连续阅读和页面切换体验。
6. 优化阅听记录、历史列表及统计展示，完善滚动交互、隐藏书籍筛选和删除确认，保留底层阅读时长与进度。
7. 优化分组管理、批量操作和作品匹配空状态布局，改善深浅色外观、按钮对齐与底部内容衔接。

### 构建与邀测记录

- 版本代码：1021001；代码提交：`9631c3e`。
- 使用 Release SDK 26.0.0.105 和发布签名构建 APP，验包确认 release 模式、debug=false、最低 API 20、目标 API 26，混淆导出及资源校验通过。
- 变更 ETS 静态检查无错误；隐藏书架、隐藏记录、音频缓存网络策略及漫画翻页四组定向回归通过。本次发布任务未新增设备验收。
- 2026-11-18 已通过 AGC 提交 1.1.11 邀请测试，版本 ID：2086229387618820352；平台进入自动预审，外部组需审核通过后开放。
- 全部测试组：简听外部体验（237 人）、内测组（2 人）；发送测试通知开启，上架自检与自检报告通知关闭，分发方式为即刻生效。
- 测试时间：2026-11-18 10:46:43 至 2026-12-18 23:59:59（北京时间）。
- [邀测链接](https://appgallery.huawei.com/apptest/join/cc3835a50af97943a2a7c0c868c94ad0)。
- 正式包、混淆映射、SHA-256 与提交回执归档于 `artifacts/releases/1.1.11-1021001/`。
