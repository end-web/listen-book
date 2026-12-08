# 轻页书源引擎同步

## 网页验证识别修复（2026-12-08）

风之动漫详情页含 `Cloudflare Web Analytics` 统计脚本，原 `VerificationSupport.isChallengeResponse` 因 `Cloudflare` 单词命中而将正常响应识别为验证页，详情请求中断后目录请求随之停止。`scripts/light-verification-page.cjs` 移除该单词条件，保留 `cf-challenge`、`challenge-platform`、`Just a moment` 等既有明确验证标记；规则主动声明网页验证能力的识别沿用现有逻辑。

修复已接入完整同步入口，已有上游副本通过 `node scripts/sync-light-source.cjs --verification-page` 应用，宿主补丁标记为 `host-verification-page-v1`。书源定义、详情与目录的调用顺序继续沿用现有实现。

本轮通过 MCP `build_project` 完成 `entry@default` release HAP 构建，使用 Release SDK 26.0.0.105，耗时 2 分 12.953 秒；随后通过 `start_app` 覆盖安装并启动至 HUAWEI Mate 80。实际目录和图片加载的交互结果待确认。

构建参考已读取的 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。本任务在线目录 README 获取成功，根目录 API 返回 HTTP 429，技能发现范围以已定位路径为限。

## 公共内核与漫画图片链路升级（2026-11-29）

本轮通过 `scripts/sync-light-source.cjs` 同步两个上游仓库的 `main` 分支，生成 99 个源码与适配文件。书源内核最近更新于 2026-11-27 16:45:08，轻页辅助代码对应 2026-11-28 02:41:47 的 4.6.049 版本，时间均为北京时间。当前接入以本节和现有源码为准，后续日期小节保留历史背景。

- 公共内核保留书内链接原文，供去标记、朗读、复制和字数统计使用；HTTP 增加 `followRedirects` 可选参数，API 22+ 可逐跳交回 3xx，旧系统继续自动跳转。原生详情的 `authorUrl` 元数据随内核同步，作者主页界面入口按独立功能范围安排。
- `light-reader-cache-boundary.cjs` 与 `light-image-protection.cjs` 将项目图片写入改为异步打开、分块写入、关闭和既有失败清理。继续使用现有缓存目录、每块 1 MiB、取消检查及 20 MiB 图片额度；满足整块条件时直接交付原缓冲区。
- 新增上游 `ReaderImageDimensions`，写入后按本地路径登记 PNG、GIF、BMP、WebP、JPEG 的头部尺寸。`ComicReaderService.prepareImage` 优先复用登记结果，其余格式和旋转照片沿用平台图片信息读取，尺寸继续写入既有章节图片清单。
- 宿主 `ComicImageLoader` 在每项已分配任务启动前让出一次事件循环；上游 `ReaderImageScheduler` 同步采用相应调度。现有前台优先级、并发额度、图片缓存服务、有界 QuickJS、Cookie 隔离、纯字段批处理和 Rust 标签索引继续生效。

在线实现依据：[ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkTS 异步语法](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/02-Basic-Syntax/concurrency.md)、[ArkUI 开发指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)。异步文件 API 签名依据本机 Release SDK 的 `@ohos.file.fs.d.ts`，本轮使用的接口覆盖最低 API 20。

验证：MCP 静态工具提示 LSP 尚未初始化，随后通过 MCP `build_project` 完成 `entry@default` Debug HAP 构建，使用 Release IDE 与 Release SDK 26.0.0.105，耗时 2 分 44.026 秒。构建保留平台能力、异常处理及 AI 包 sourceMapsPath 告警。当前结论覆盖源码审查与编译；真实书源与漫画加载的实机效果待验证。

## 纯字段批处理与 Rust 标签索引（2026-11-27）

2026-12-08 扩展：`scripts/light-selector-document-index.cjs` 将索引扩展至开标签、标签名、属性文本边界及同名结束位置，批次内多个字段复用文档扫描结果。该适配接入 `light-native-selector-batch.cjs`，已有上游副本通过 `node scripts/sync-light-source.cjs --selector-index` 应用；规则解释、字段上下文和错误消费位置沿用现有流程。

`scripts/light-native-selector-batch.cjs` 已接入既有同步入口，宿主补丁标记为 `host-native-selector-batch-v1`。搜索、发现、详情及目录将纯 HTML 字段按最多 16 项一批提交给当前后台解析队列；JSON 对象、表达式和脚本字段保留原处理路径。

后台按条目共享 HTML 元素跨度索引，各字段继续创建独立的规则上下文。`sourceTagPairs` 由 Rust 按原引擎同名标签规则完成扫描与栈配对；其他选择器语法和提取过程仍由公共引擎解释。字段结果及错误在原字段消费位置处理，目录的标题筛选、章节索引、数量额度与取消入口保持现有语义。

本轮复用现有上游源码目录，通过 `scripts/sync-light-source.cjs` 生成 `NativeSourceRunner.ts`、`AnalyzeRule.ts` 及来源清单。实现参考已读取的 [ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkUI 开发技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)、[高频工作指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-performance-analysis/references/component/frequent-work.md)及[编译修复技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)。当前索引读取成功，根目录 API 返回 429，相关文档从已定位的官方路径读取。

本轮 `entry@default` Debug HAP 完整构建通过，使用 Release SDK 26.0.0.105，耗时 1 分 46.695 秒。真实书源兼容性与实机耗时待验证。

## 公共包修复同步（2026-11-26）

该轮采用两个上游仓库的 `main` 分支源码：书源内核最近更新于 2026-11-25 17:56:17（北京时间），轻页辅助代码对应 2026-11-25 18:10:28 的 4.6.043 发布。本节保留该轮同步的历史背景。

- `AnalyzeRule` 对重复 HTML 标签统一配对，改善省略结束标签及同名嵌套的大目录解析耗时。
- `BookSourceStageWebRuntime` 的 `java.put/java.get` 按搜索结果、当前书籍和书源全局分层存取，保留单本书的目录变量。
- `NativeSourceRunner` 在重启后点击段评时按正文流程重建上下文；重建与评论页取数各用其现有请求预算，真实错误继续交给宿主显示。`LightSourceCore` 直接调用此入口，精简旧的二次正文恢复流程。
- `WebBookService` 吸收评论图卡、多条评论拆分和长昵称识别修复，现有原生段评面板继续负责展示。
- `light-application-scope.cjs` 将搜索画像存储和混合视频播放卡留在轻页应用侧，简听沿用现有搜索选择、阅读与播放服务。新增热评数据字段保留在公共核心；作者事件、自定义按钮、表情图片和 TTS 倍速声明的宿主接入各自独立规划。

同步入口生成 98 个源码与适配文件，继续保留函数库缓存、后台表达式执行、有界 QuickJS、加密 Cookie、图片预算和阅读缓存适配。来源清单采用 schemaVersion 3，记录仓库、分支、文件归属及宿主补丁；同步命令负责读取源码并生成结果。

在线实现依据：

- [ArkTS 语法技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)及其 `references/arkts-rules.md`。
- [ArkUI 知识检索](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)及 V2 `@ObservedV2/@Trace` 指导。
- [ArkTS 编译修复](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)及其 `references/error-fixing-examples.md`。

验证：MCP 静态工具仅接收 `.ets`，本轮 `.ts` 更新由完整编译检查。使用 MCP `build_project` 和 Release SDK 26.0.0.105 完成 `entry@default` 增量 Debug HAP 构建，耗时 53.931 秒；构建保留平台能力、异常处理及 AI 包 sourceMapsPath 等告警。实机搜索、阅读与段评链路待设备确认。本轮验证范围为源码审查和编译。

简听通过 `LocalRuleDispatcher → light/LightSourceBridge → LightSourceCore` 调用轻页的书源核心。页面仍由简听维护。轻页兼容源和轻页 `sourceFormat: native` 源走此链路；原简听规则核心、`jianting.source` 引擎及按域名分流的专用内容适配器已删除；历史定义保留为数据，停用格式不执行。

## 原生书源设置与条件变量（2026-11-20）

通过 `scripts/prepare-light-source.py --engine-revision 19cfd7bf88a0f8d30d777a2191919d4375b314aa` 调用既有同步脚本，生成 97 个文件。书源核心固定为 `19cfd7bf88a0f8d30d777a2191919d4375b314aa`，应用辅助保持 `5ee1cde39cfa124ef65b39b88a729f254d5afd9a`；下方旧提交为历史记录。保留有界 QuickJS、Cookie 隔离及函数库缓存/表达式后台执行宿主补丁。变量 `when` 通过公共包 `visibleVars` 过滤，保存隐藏项时保留其已存值。

设置 UI 参考轻页应用 `7278cdea649d829a2945cb60e194ce9cf63ddc9c` 的 `entry/src/main/ets/pages/NativeSourceSettings.ets`，在简听通用面板中用 V2 实现设置、账号及操作分组，不复制上游 V1 页面。原生源入口按引擎识别；仅有 login.form/login.script 而无 login.url 的来源也能进入。表单登录、登录检查、注销和操作继续调用公共包接口，通过现有加密运行态持久化。

本轮设置页通过 ArkTS 检查及 Release SDK 26.0.0.105 增量 Debug HAP 构建，已安装 Mate 80。已观察设置入口、模式保存与重启保留、账号/操作分组及紧凑版长文本显示；账号未登录，真实登录与登录后阅读未验证。后续紧凑版改为保留列表实例刷新，网页返回与操作后的滚动位置仍待交互验证，避免覆盖设备上正在编辑的设置。

布局实现参考已读取的 [ArkUI 指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)及 [Builder 刷新约束](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/18-arkts-rules/arkts-ui-extension.md)。

## 搜索函数库缓存与后台执行（2026-11-20）

同步入口接入两项宿主补丁：`host-native-library-cache-v1`（`scripts/light-native-library-cache.cjs`）缓存解析语法，`host-native-expression-isolation-v1`（`scripts/light-native-expression-isolation.cjs`）将含循环的原生表达式交给现有有界后台宿主。生成目标为 `NativeExpr.ts` 与 `NativeSourceRunner.ts`；当时内核固定提交为 `8a3a8291a5f81a602ba845692764cc059f1531ce`，应用辅助仍为 `5ee1cde39cfa124ef65b39b88a729f254d5afd9a`。通过同步脚本生成，不手改上游文件。

冷进程首次搜索曾出现 7 次 518–565ms 主线程长任务，调用链包含函数库解析与表达式循环。进一步计时发现单次函数库分词、解析最大约 35ms；仅增加解析缓存后仍有 491–518ms 停顿，不能把整段停顿归因于解析。剩余热点是请求模板调用原生函数库中的循环，过去因规则没有 JS 而留在主线程。

语法缓存按函数库完整原文区分，仅缓存通过语法及重名检查的语法树；最多 64 项、累计 2 Mi 字符和 100000 token，按最近使用顺序淘汰，超限函数库正常解析但不缓存。只读语法可共享，函数 Map、host、作用域、脚本依赖、步数和调用深度仍由实例独立持有。运算符按首字符筛选候选，保留原最长匹配顺序。

`requiresScript()` 沿函数调用依赖识别 `for/while`，包含间接调用；遇到循环时，即使没有 JS 函数库也使用现有 `LightNativeScripts → LocalRuleQuickJsRuntime` 的 taskpool、有界 QuickJS 执行链。字段处理复用原有每批 16 项的后台批处理，避免每字段重复传递整页。普通短表达式仍直接求值；不提供后台宿主的既有调用方保留直接执行路径。独立 VM 内的 `NativeExprProgram.ts` 保持原生成流程。

主机定向验证通过：解析缓存命中与淘汰、非法语法、运算符及实例变量隔离，直接/间接循环识别、无 JS 源循环结果、模板、批量字段 item/index 语义、原 JS 调用和短表达式分流。Release SDK 26.0.0.105 的增量 Debug HAP 构建通过，最低 API 20 / 目标 API 26，已覆盖安装 Mate 80。

真机使用相同关键词“凡人修仙传”、51 个源、重启应用后的首次搜索与 12 次滑动采样：35 秒内未再出现此前约半秒的主线程长任务；QuerySql 完成续体最大 17.253ms，整个采样的主线程任务最大 82.030ms（后台任务完成回调），仍有进一步压缩余地。任务耗时不是屏幕帧率。搜索结束显示 2082 条结果（745 有声、1314 电子书、23 漫画）；类型切换、网格/列表切换、同名来源菜单、详情往返和“凡人仙族传”的 692 章目录、首章正文均已在真机验证。

性能定位参考本任务已读取的 [ArkUI 性能分析](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-performance-analysis/SKILL.md)及其[高频重复工作指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-performance-analysis/references/component/frequent-work.md)，收益以设备采样为准。

## 公共包更新（2026-11-11）

本轮固定版本如下；下方早期记录中的提交及文件数仅代表当时状态。

| 依赖 | 固定提交 |
| --- | --- |
| 书源内核 `wip3l/harmony-book-source-engine` | `1f0cfeae7267f6bf0a28104212a1e3c087f3d46e` |
| 应用辅助及 EPUB `wip3l/qingye-reader` | `c3dbe650bb078f94e93b9944d2429fa5258f9dda` |
| AI HAR `wip3l/harmony-book-ai-engine` | `e9040be8bf567ea67c0fef874c21f2dd72ef8586` |

书源通过既有同步入口生成并核对 95 个文件。吸收 Rhino 脚本完成值、函数外 `return`、动态请求头与 `java.ajax` 互等修复、`<js>` 请求头及对称加密兼容，移除上游旧迁移诊断框架；继续使用简听有界 QuickJS、源隔离 Cookie、原有网络与 Web 租约。新增 Acorn 8.15.0 解析器的上游第三方声明及完整许可证，源码目录和 HAP 资源均保留。应用辅助新增简繁搜索可选接口及评论卡片识别；接口同步不表示页面已新增对应开关。

`LightSourceCore.toc` 在章节上下文记录下一条非分卷章节地址，正文调用传入上游 `nextChapterUrl`，防止“下一页”指向下一章时把后续章节拼进本章。旧目录没有该字段时继续原有行为，不强制清缓存。新增回归验证同章分页正常合并、遇下一章不发请求，以及 Rhino 分支完成值和函数外返回。

EPUB 核心按同一应用提交更新；新增同版 `ReaderNightImage.ts`、`EpubOriginalFont.ts` 和仅含两个布局常量的 `EpubDuokanExtensions.ts`，原始与生成散列均记录在 `epub-upstream.json`。同步脚本保留现有翻页、字符定位及最多 5 文档连续窗口；`host-gallery-and-media-ownership-v1` 明确由简听处理画廊原生滚动和媒体控件，避免上游新增处理器重复接管。`host-in-place-layout-v1` 为原版分页暴露边距、双栏与深色配置更新入口，宿主复用上游 resize 字符恢复，在现有 DOM 重排；上游提交保持不变。导入、存储、原生页面与安全边界继续沿用项目实现。AI HAR 新增等长繁转简、简转台湾繁体接口，本轮未更换漫画模型。

已通过：95 文件同步检查、EPUB 同步检查、书源核心、图片脚本、文件导入、网页等待、EPUB 原生翻页/媒体/连续窗口回归，以及 AI 上游完整检查、宿主包回归和 Release HAR 构建。EPUB 媒体与连续窗口回归使用真实桌面 Chromium，不能替代设备验证。

1.1.3 发布复核已使用现有 `signing/model-pack.key` 完成最终 Release APP 构建，书源核心与 EPUB 连续阅读回归通过。包内确认 Release SDK 26.0.0.105、最低 API 20 / 目标 API 26，双架构模型解密桥、混淆动态接口与第三方许可均通过发布检查；未生成替代密钥。本轮未新增设备安装验证，主机回归不作为实机验证，发布结果见 `docs/RELEASE_NOTES.md`。

MCP 静态检查因 LSP 未初始化未完成，MCP 构建遇本机 OHPM 批处理递归故障；改用 Release IDE Node/Hvigor 直接入口及 `--no-daemon`。在线依据已刷新目录并读取 [ArkTS 语法](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkUI 指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md) 和 [Hvigor 构建指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)，具体编译与运行结论以本机结果为准。

编译诊断另按在线 [ArkTS 编译检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md) 及其 [错误修复参考](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/references/error-fixing-examples.md) 核对；未按泛用示例改动项目配置或扩大功能范围。

## 通用规则边界（2026-11-09）

同步脚本增加 `host-generic-source-rules-v3` 补丁，删除按特定格式构造 data URL 的快捷路径及退役发现分支，并将发现字段修复中的具名书源举例改为通用说明。导入规则继续通过通用脚本解析生成请求；补丁同时校验预期方法、调用数量和待替换注释，遇到上游结构变化直接报错。更新仍使用当前固定提交，不手改生成文件。

验证：96 个文件同步及 `--check` 通过；19 个改动的 ArkTS 文件检查无错误；书源核心回归（含通用 data URL 脚本保留自定义字段）、本地书籍导入、备份、网页登录会话及远程导入回归通过。Release SDK 26.0.0.105 增量 Debug HAP 构建通过，包内最低 API 20 / 目标 API 26 / Release 渠道，已在连接的手机覆盖安装并启动。自动 UI 验证工具缺少运行配置，本轮未完成完整业务链路实机验证。

固定应用归档下载超时后，只获取同步需要的源码文件，逐个验证 Git blob，并通过完整 tree 元数据重建并核对固定提交的 Git tree；所有临时输入在验证后清理。构建工具遇到 OHPM 批处理递归错误，改用已确认 Release IDE 的 Node/Hvigor 直接入口和进程级 SDK 配置。

复查补充：删除退役数据 URL 服务的空方法及搜索、发现、详情、目录、正文快捷调用；通用 data URL、封面归一化和导入规则执行仍保留。旧内置源注册、分发与无任务调用方的音频 Web 提取宿主已连同挂载、取消入口和失效测试移除，具体来源示例与具名维护记录也已清理。全网榜单及用户配置的 NAS 功能仍为当前产品功能。

本次验证：96 文件同步一致性、6 个改动 ETS 文件检查、书源核心回归、67 项播放控制回归及 TTS 导入回归通过；Release IDE 26.0.0.105 增量 Debug HAP 构建通过，包内确认 Release / API 20–26，代码及资源未检出本次清理的标识。启动工具未找到原连接手机，本次未执行安装和完整业务链路实机验证。10 份历史发布归档的混淆映射和 IDE 自动维护的删除文件清单仍含旧标识；它们不属于当前源代码或新构建包，按项目归档保留规则未删除。

## 阅读页段评接入（2026-11-07）

宿主阅读器现已消费固定核心的 ReaderActionMarker：正文元数据通过 ReaderCommentContent 转换成规范化字符坐标，与正文分开缓存，渲染替换规则后再映射到显示坐标。点击通过现有导入书源 dispatcher 调用 LightSourceCore.readerAction，支持 URL、书源脚本和 NativeCommentPage。展示层统一为原生对话气泡；原生 page.data 优先归一为评论记录，HTML 型数据通过上游离线 sandbox 文档或持有独占租约的无痕 Web 采集可见字段；关闭、换章、后台和离页取消展示，Cookie 保存后清理会话。本轮不修改 upstream 生成文件或提升其固定版本。下方历史记录中的“不接入段评”仅描述当时范围。

2026-11-08：`LightSourceCore` 为磁盘缓存段评增加一次上下文恢复。只有轻页明确报告“评论上下文不可用”时才通过当前书源的正常正文链重建对应章节，并验证原始动作地址仍存在后重试评论；恢复阶段限制 20 秒、响应用户取消，不改正文缓存或阅读位置。入口指纹失效、段落变化、网络或鉴权错误不放宽校验。`test-light-source-engine.cjs` 覆盖上下文清空后的恢复、重建首次未提供评论时的回退、正文变化拒绝和失败不循环。回归及 Release SDK 构建通过，已覆盖安装 Mate 80；用户确认原来打不开的旧章节已能显示评论。

参考已读取的在线 [ArkTS 语法](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkUI 指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md) 和轻页固定版本 [NativeCommentPageView](https://raw.githubusercontent.com/wip3l/qingye-reader/48ec5bf45a0fa5993e455b2fe889c789d16fba1f/entry/src/main/ets/components/NativeCommentPageView.ets)。界面采用项目 ArkUI V2，而非照搬上游 V1 页面。

## 固定版本与维护边界

### EPUB 原版精排核心（2026-11-07）

从同一轻页应用仓库 `wip3l/qingye-reader` 的当日 main 提交 `0e4334d1690c7aa9d44eab8dd1a26e667e173fba` 同步 `core/book/EpubOriginalScript.ts`，生成到 `service/text/light/EpubOriginalScript.ets`。EPUB 独立清单为 `third_party/light-source/epub-upstream.json`；不改变下文书源核心及其 96 个生成文件的版本。

```sh
node scripts/sync-light-source.cjs --epub <完整的轻页提交 SHA>
node scripts/sync-light-source.cjs --epub --check
```

生成文件禁止手改；同步脚本校验原始源码与生成结果 SHA256，宿主补丁集中在 `scripts/light-epub-sync.cjs`。沿用上游 CSS 多栏、视口滚动、字体就绪和文字定位，仅适配宿主导入、翻页手势独占、页码查询与重排位置。原生覆盖/仿真动画通过 `epub_original.js` 的预览/提交/取消接口衔接；取消后恢复原页，预览不保存阅读进度。章节文档使用上游固定缩放 viewport，防止移动端把横向多栏扩成数倍布局视口而少算页数、跳页。原书背景不再随 body transform 移位，完整 Web 视口保留固定背景，页眉页脚透明叠放。宿主字符映射同步上下标数字归一化。

2026-11-08 增加 `host-continuous-scroll-v2` 与 `visible-text-index-v1` 宿主补丁，固定提交不变。精排滚动由 `epub_continuous.js` 维护最多 5 个同源隔离章节视口，沿用原有无痕 Web 租约、导入片段与字符坐标。上游的章首/章末二次拉动手势在连续窗口中停用，滚动定位交给宿主，文字定位按实际阅读线处理章末被裁剪的视口；隐藏脚注不进入可见文字索引，连续模式停用上游重复的位置报告。同步仍由上述入口生成并校验，不手改生成文件。实现参考本节已列出的在线 ArkTS/ArkUI 技能及 [ArkUI 交互规则](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/18-arkts-rules/arkts-interaction-rules.md)。

后续卡顿修复只改宿主：连续模式取消 `touch-action:none` 和非被动触摸/滚轮拦截，由浏览器原生滚动链处理拖动、惯性及页内溢出区域。普通正文按内容高度展开并随外层滚动，不再逐帧调用内层 `scrollTo`；`prepareFlow()` 检查实际布局，含绝对/固定/粘性定位、固定背景、视口相关媒体条件、无法读取样式或超出检查上限的章节保留一屏高视口。普通正文将 `vh` 等视口单位转换为真实阅读区域的逻辑尺寸，保留 SVG 百分比高度，屏蔽 iframe 扩高引起的伪 resize；页码和阅读线以父阅读区域为准。宿主缓存章节几何，字符定位在停滚 160ms 后或持续滚动每 1 秒回报，跨章和显式位置捕获立即报告，进度写盘再合并。单图/SVG 封面居中、多看画廊横向布局、离线脚注段评及关闭弹层均在宿主适配；原书明确的 `object-fit:cover` 保留。性能取舍参考已读取的 [高频回调精简](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/arkui-performance-analysis/references/scroll/high-freq-callback.md)。本次未再次从 GitHub 拉取核心，在线下载超时，不把宿主回归称为新的上游同步验证。

导入解析、资源隔离、章节 ID 和持久化仍使用现有实现，本次替换精排核心，不迁入轻页整套阅读页面。在线参考：

- https://github.com/wip3l/qingye-reader/blob/0e4334d1690c7aa9d44eab8dd1a26e667e173fba/entry/src/main/ets/core/book/EpubOriginalScript.ts
- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md
- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md

### 公共包更新（2026-11-07）

已从两个上游 `main` 拉取并固定独立书源内核 `acf847091342d578b9a4bf9ccd857b9196e37a30`、轻页应用辅助代码 `48ec5bf45a0fa5993e455b2fe889c789d16fba1f`。分支整理后同步路径恢复为 `entry/src/main/ets/service/rulesource/light/upstream/`，清单共 96 个生成文件，本轮实际更新 14 个公共源码文件；保留既有宿主隔离、缓存、Cookie 和许可证适配；书源模块拆分另存于 `feature/booksource-module` 工作区。

上游变化包括搜索分批结果接口、按类型限制搜索结果、原生源缺省类型继承、封面脚本解码及视频请求头修复。公共接口同步不表示简听页面已接入全部新增交互。本地同步脚本补齐 `NativeImageScriptRunner.run` 新增的 `label` 可选参数，封面脚本仍通过已有有界图片宿主执行；不引入上游默认 QuickJS 会话。

分支分离前的验证（当时为 97 文件的可选模块布局）：97 文件 `--check`、`test-light-source-engine.cjs`、`test-image-scripts.cjs`、`test-comic-web-wait.cjs` 通过。图片回归新增真实公共封面加载器的下载隔离、上下文/参数、普通图片跳过脚本、非法输出及错误标签验证。使用 Release SDK 26.0.0.105 完成 `booksource@default` debug HSP 增量构建；MCP 构建遇到本机 ohpm 批处理递归错误后，改用同一 Release IDE 的 Node/Hvigor 直接入口与 `--no-daemon`。本轮未执行完整 APP 构建、设备安装及真实书源导入→搜索→阅读/播放验证。

在线依据：已刷新当前目录并读取 [Hvigor 构建技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)、[ArkTS 编译修复技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md) 和[错误修复参考](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/references/error-fixing-examples.md)。实际验证以本机回归与编译结果为准。

### 公共包更新（2026-11-04）

按本轮查询的轻页应用 `b312651f7e07ed4c5fdb04e6955777663f9e87f2` 成套同步：书源内核为 `6ca2b6e3f649c3d2dfc8451bc23e9868140e5a33`，AI 子模块为 `010dde13eefbef46ebb2982163021923ccf635b0`。两个子模块均与各自上游 HEAD 一致。应用归档下载超时后，使用本机 Git 对象复用与 GitHub blob 增量取数，在项目外临时目录还原并验证两个完整 Git tree，再由 `sync-light-source.cjs` 生成和 `--check` 校验 96 个文件；临时源码已清理。

吸收正文 CRLF 归一化、评论上下文指纹修复、独立章节更新确认字段，以及搜索媒体类型过滤、换源取消和完整目录校验的公共接口。新增可选换源参数与时间字段的页面/持久化接入仍属于宿主功能，不把公共接口同步等同于简听新增功能。现有有界脚本、图片保护、缓存预算及无痕会话补丁保留，不新增段评页面。AI HAR 新增透明像素检测，含透明像素的图片保留原图，超分缓存升级为 v10。

验证：96 文件同步检查、`test-light-source-engine.cjs`、`test-image-scripts.cjs`、`test-source-file-import.cjs`、`test-comic-super-resolution.cjs` 均通过；AI 上游完整检查及宿主包回归通过。AI 准备脚本改用 GitHub CLI 下载并继续逐 blob 校验，完整检查限时从 180 秒调整为 600 秒，避免新分块回归在本机超时。

Release SDK 26.0.0.105 构建 AI release HAR 与主应用 debug HAP 成功，产物核验 Release 渠道、最低 API 20 / 目标 API 26，HAP 双架构 AI 原生库与新 HAR 散列一致。MCP 构建受本机 ohpm 批处理递归故障影响，使用 Release IDE Node/Hvigor 直接入口和进程级 `HVIGOR_USER_HOME` 完成。安装工具及直接 HDC 均返回 `Bind tartget session is dead`，本轮未成功覆盖安装，未完成真实书源搜索→详情→阅读/播放、下载/导出和 AI 画质实机回归。

随后按用户要求安装实机：重启本机 HDC 服务后，手机 `62T0225B13006276` 恢复连接，`install -r` 返回 `install bundle successfully`，启动 `EntryAbility` 返回 `start ability successfully`。覆盖安装保留应用数据；上述完整功能与画质回归仍未执行。

本轮已读取在线 [ArkTS 语法及规则](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkUI 指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)、[编译检查](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md) 和 [Hvigor 构建](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。当前 README 获取成功，目录 API 返回 HTTP 429，因此不宣称完成目录树发现。

### 公共包更新（2026-11-01）

公共书源内核更新到 `06f6491426c84fd0bab318d7822abfbf855889a7`，应用辅助代码更新到 `351a535226f2123bc5311722306adf5dea0bd3ab`，与本次查询的轻页最新应用及其书源子模块一致。AI 子模块仍为 `8fa0a428ee1643b0e89948a0713b54c78cbde062`，本地 HAR 的版本与哈希校验通过，无需重建。

通过 `prepare-light-source.py` 校验上游 Git tree 后调用 `sync-light-source.cjs` 生成 96 个文件。本轮吸收网页等待、失败快照和脚本诊断优化、HTTP 总期限耗尽后停止重试、原生 `chars()` 按 Unicode 码点拆分，以及无 JS 定义的未声明函数导入检查。含 JS 的静态函数检查仍受现有宿主 `NativeJsLibrary.check` 适配限制，不宣称与上游同步 QuickJS 检查完全等价；执行仍通过宿主有界隔离环境。

主机验证：`test-light-source-engine.cjs`（含 native JS host 回归）、`test-comic-web-wait.cjs`、`test-source-file-import.cjs` 通过。

同步脚本同步调整 `NativeJsLibrary.check` 的第 4 个可选参数，兼容新版导入调用；保持既有隔离执行策略。

Release SDK 增量 debug HAP 构建通过，产物元数据确认 `apiReleaseType=Release`、最低 API 20、目标 API 26。MCP 构建遇到本机 ohpm 批处理递归错误，改用 Release IDE Node/Ohpm/Hvigor 直接入口，并仅为构建进程指定 `HVIGOR_USER_HOME=D:\DevCaches\hsda-hvigor`，绕过默认用户缓存目录写入失败。已通过 `start_app` 安装并启动到模拟器 `127.0.0.1:5555`；未完成本轮真实书源导入→搜索→详情→阅读/播放及下载/导出实机回归，不将模拟器启动等同于功能验收。

构建参考：[deveco-studio-hvigor](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)、[hmos-arkts-syntax-checker](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)。

### 公共包与应用辅助子包更新（2026-10-29）

公共书源内核固定到 `536a6fd156712da29a8f5fd4ba2465a70475dfaf`，应用辅助代码固定到 `327beffe57bf32840c5c05634444b13e76bff256`，AI HAR 固定到 `8fa0a428ee1643b0e89948a0713b54c78cbde062`；与该轻页应用提交记录的两个子模块一致。轻页应用仓库已更名为 `wip3l/qingye-reader`，准备和同步工具同步使用新地址。清单包含 96 个生成文件。

吸收网页验证上下文、请求 Cookie 合并、原生脚本、音频网页宿主和图片缓存标识更新。上游音频解析已提取成 `AudioUrlResolver.ts`，`LightAudioSupport` 直接导出该实现，不再从 `AudioBook.ets` 页面抽取方法。网页请求在 API 26+、当前书源持有 Web 会话时读取无痕分区 Cookie；API 20 使用普通无痕 Cookie 接口，分区结果不降格写入普通 Cookie 存储，验证 Cookie 不复制到另一地址。

上游应用新建的离线图片数据库与目录迁移由 `scripts/light-reader-cache-boundary.cjs` 显式隔离：简听继续使用 `ComicReaderService` 的源绑定原始标记与缺图重取、现有 `comic_images` 目录和 `ReaderCacheService`。同步补丁保留图片 20 MiB 限制、取消、分块短写和失败清理；上游请求的文件持有期与 AI 的 `retainComicFile` 均接入同一宿主缓存引用计数，重复释放不会提前清理其他任务的原图。不直接编辑生成文件。

验证：96 个生成文件的同步 `--check` 通过；书源引擎、图片脚本、漫画预取、缓存预算、着色、翻译、网页等待和 Web 会话共 8 项定向回归通过，AI 上游完整检查及宿主包回归通过。Release SDK 26.0.0.105 构建新版 release HAR 和主应用 debug HAP 成功；核验产物为 Release 渠道、最低 API 20 / 目标 API 26，HAP 内两个 ABI 的 AI 原生库与新 HAR 散列一致，编译模块包含 `retainComicFile`。MCP 构建工具遇到本机 ohpm 批处理递归故障后，使用正式 IDE 的 Node/ohpm/Hvigor CLI（`--no-daemon`）完成构建。

已覆盖安装并启动手机 `62T0225B13006276`；安装后取得真实书源详情和漫画图片节点，当前进程日志记录着色结果 `status=ready` 及 `image-complete`。实机页面同时受到其他操作切换，本轮未完成独立的搜索→详情→阅读/播放、下载导出，以及 AI 画质/性能完整流程验证；现场日志只证明对应着色请求完成。

本轮实际读取 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md) 及规则参考、[ArkUI 检索指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md) 和 [Hvigor 构建指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。V2 观察参考正文返回 HTTP 403；本轮没有修改 UI 装饰器。Cookie 新重载的 API 26 标注已用安装的 Release SDK `@ohos.web.webview.d.ts` 核对。

### 公共包与应用辅助子包更新（2026-10-28）

按轻页应用 `345fef5cf80ed5b26238da83aec3fe21e8ea1907` 记录的子模块版本成套同步：公共书源引擎为 `6ac9bb67decfc3e92d94df4f5279e90a025a1d63`，AI HAR 为 `174cd66b40851a62126c418578a2dc5c96a0771d`。这些提交领先于引擎仓库的 `main`，不能仅比较 `main` 判断是否已更新。迁入源码仍由 `prepare-light-source.py` / `sync-light-source.cjs` 生成，AI HAR 仍通过 `prepare-comic-ai.py` 构建。

本轮吸收上游 HTTP 请求头与重试处理、原生源脚本及媒体解析更新，以及应用辅助层的漫画自定义请求头处理。保留宿主图片大小限制、取消检查、分块写入和缓存登记适配；上游新增的视频辅助代码仅作为依赖迁入，不增加应用视频页面。AI 子包包含上游原生超分实现与着色会话修订，宿主现有权限与离线模型策略保持原有契约。

同步清单为 94 个文件。书源引擎、图片脚本、漫画预加载、着色宿主和翻译回归通过；AI 上游完整检查（含 C++ 像素核心、原生与 ArkTS 超分回退）及宿主包回归通过。使用 Release SDK 26.0.0.105 构建 AI HAR 和主应用 debug HAP，核验 API 20/26、Release 渠道与两种 ABI 的 AI 原生库散列一致，已覆盖安装手机 `62T0225B13006276` 并启动。真实书源阅读/播放、超分画质与性能尚未完成本轮实机验证。

### 图片保护补齐（2026-10-26）

`scripts/light-image-protection.cjs` 通过同步脚本生成 `ComicImagePipeline` 的宿主保护，清单标记为 `host-image-protection-v1`。输入和解码结果均限制 20 MiB；配置解码规则但得到空值或无效图片时拒绝落盘。写入按最多 1 MiB 分块，正确处理短写；零写入、写入异常或取消先关闭文件，再清理不完整缓存，仅成功结果登记缓存预算。取消检查同时覆盖调用方和书源宿主。补丁锚点变化会停止同步，避免后续公共包升级静默丢失保护。

`test-image-scripts.cjs` 覆盖解码超限、空/无效结果、截取字节数组、短写、零写入、磁盘异常、取消清理和失败重试。用户明确不需要段评，本次不接入内联段评或本章说页面。语言约束参考已读取的 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)。

### 公共包同步与独立目录恢复（2026-10-26）

当前内核固定为 `3ee70880efc5fb9ea3823937aa843a4dfcac74f4`，轻页应用辅助代码固定为 `74d39be9b55f6adcafada5cf401fbd45b6cf2dba`，清单包含 91 个生成文件。上游新增请求总时限、内联评论等能力；仅同步引擎依赖，不新增简听页面入口。

新版纯表达式在当前执行上下文求值，避免为每个字段复制整页作用域；纯 HTML 选择器仍可走宿主 taskpool。简听漫画继续先返回清单，由现有可见页队列加载图片；`sync-light-source.cjs` 保留这一宿主策略，并把上游图片缓存通知接到 `ReaderCacheService`，不引入轻页缓存数据库。

Git 传输不可用时可执行 `python scripts/prepare-light-source.py`，默认读取清单中的固定提交。脚本经 GitHub CLI 下载到项目外临时目录，校验完整 Git tree（含可执行位和子模块引用）与上游提交完全一致，再运行原同步脚本；结束删除临时目录。`--check` 只验证，升级可显式传 `--engine-revision` / `--application-revision` 的完整 SHA。

有声书详情失败不再阻断独立目录规则：继续使用搜索/缓存书籍上下文，目录失败仍正常报错。用户导入的原生音频源目录表达式、分卷、19 位章节 ID 已在真实目录响应上验证；《北派盗墓笔记》截图仅含书籍信息，没有请求地址/错误，不能据此宣称该版本已在设备播放成功。定向回归覆盖详情失败但目录成功、两者均失败、原生规则、图片按需调度和缓存宿主边界。

本轮编译修复参考 [ArkTS 编译检查技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，使用本机 Release SDK 构建；没有已连接设备。

### 漫画原生规则解析工作线程（2026-10-24）

设备旧日志在两次正文 HTTP 返回后记录主线程 Vsync 超时约 1.74 秒和 2.48 秒，与章节规则解析结束重合。图片显示计时不能作为滑动帧率依据。漫画阅读的 `readerImagesDeferred` 请求现通过可选 `SourceEngineHost.nativeParsing` 宿主，将纯表达式和 HTML 选择器交给 taskpool；Cookie 表达式保留源上下文，脚本继续使用原有有界 QuickJS。下载/导出默认路径不启用此策略。

`LightNativeParserService` 串行执行解析，运行及等待最多 16 项，输入和输出各限制为 8 × 1024 × 1024 个字符串代码单元；执行前后检查取消，失败不回退到 UI 线程。工作线程只安装纯解析宿主，不初始化应用存储、网络或 Web 会话。`LightNativeParser` 记录工作线程耗时，`native-worker` 记录含排队与传输的往返耗时。公共内核改动在本地维护提交 `107a116fa5c8391e043e36578e6649e82979e73e`，通过同步脚本迁入，尚未发布到远端。

已通过 178 张图片顺序/元素选择、真实原生漫画清单的宿主边界回归，以及现有书源引擎与图片预加载回归。Release SDK 构建、HAP 渠道核对和覆盖安装成功；工作线程实机命中与首次滑动效果另以设备日志验证。技术参考本轮已读的 [ArkUI 性能分析](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/arkui-performance-analysis/SKILL.md) 与 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)。

### 公共文档校正（2026-10-24）

公共规范已按 `NativeImageScriptRunner.run` 修正执行器说明：优先使用宿主安装的 `SourceEngineHost.imageScripts`，未安装时回退内核自带的 `JSScriptSession`。公共文档说明内核默认执行器的队列与超时，不再列出简听专属的下载和预加载参数；简听的总并发 6、后台最多 2 及图片脚本队列限制继续在 `docs/BOOK_SOURCE_RULES.md` 维护。两个来源仅修改文档，重新固定版本后，83 个迁入源码文件内容一致。

### 漫画清单与图片按需加载（2026-10-23）

快速滑动时的图片总并发由 4 调整为 6，后台预加载仍最多占 2 个名额，可见页优先；本地图片脚本运行与等待的总容量同步调整为 6，仍一次执行 1 项，避免六张同时下载完成时因旧的四项队列容量而失败。`test-comic-preload.cjs` 覆盖六张立即开始、第七张等待空位，以及六张进入真实沙箱队列并逐张处理。

本次两个 `.ets` 文件静态检查无诊断，上述回归通过；Release SDK 26.0.0.105 增量构建通过，产物元数据为 `apiReleaseType=Release`、最低 API 20、目标 API 26，已覆盖安装手机 `62T0225B13006276` 并通过 `start_app` 启动。本次验证确认容量、串行排正和安装启动，尚未测量快速滑动的实机加载耗时。语法参考本次实际读取的 [lang-syntax](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md) 及其规则参考。

公共内核固定到 `845b7f332ceefae9a00ca4fcd8c40d91f2109d5c`，应用辅助代码固定到 `b46ddd65d55d14d89093e965df9e8c82c03ae2d9`，通过既有脚本同步并核对 83 个文件。v0.1.67 发布时分别推送至 `wip3l/harmony-book-source-engine` 和 `hos-book/legado-harmony` 的 `main`，包含图片按需加载、宿主限制和原始页序号的公共规范修订。`SourceEngineHost.setReaderImagesDeferred(source, true)` 是可信宿主的单次请求策略，复制源对象时传递，不进入定义或脚本；默认关闭。漫画阅读通过 `getSourceChapterContent → LocalRuleDispatcher → LightSourceBridge → LightSourceCore.content` 的显式 `deferReaderImages` 参数开启此策略，保留原始 ReaderImageMarker 中的 headers、decode、params、imageIndex 和尺寸，下载/导出及其他默认调用仍完整物化。

手机旧日志显示正文接口为 109～4106ms，而整章 content-total 为 15927～89721ms；旧 WebBookService 每批四张处理全部图片后才返回。新阅读器先接收清单，再按页调用既有图片管线，最多六并发、后台最多二并发，可见页优先、同源同图合并、独立消费者取消。每页完成即展示并保存清单，失败只显示该页重试，不回退原图；整章文件齐全且非空才标记离线完成。同一进程的部分清单复用，缓存文件被清理后对应页回到原请求地址。

`ComicPageImage` 仅在进入可见区时请求远程图片；LazyForEach 预建的离屏节点保留占位，本地缓存图片可以直接显示。新增 `reader-image-policy` 和 `resolved ... local=...` 日志用于区分图片清单与整章本地物化。真实原生引擎回归验证显式开启时零图片下载并保留解码配置、默认调用仍完整物化；图片队列回归额外阻塞一张图片，验证另一张已完成图片可独立返回。

已通过公共宿主回归、应用辅助的实际 materializeReaderImageMarkers 边界回归、简听真实图片管线/队列回归、图片脚本回归和同步检查。用例覆盖默认完整物化、开启后零图片请求、请求选项保留、取消、两个阻塞后台任务时可见页启动、去重、独立消费者取消、源隔离、失败重试和文件失效。后续的原生清单与逐图完成回归通过，Release SDK 26.0.0.105 的签名 debug HAP 再次构建通过，产物 apiReleaseType=Release、最低 API 20、目标 API 26，已核对包含 `reader-image-policy`、`imageRequested` 并覆盖安装手机启动。MCP 静态检查仍缓存旧依赖签名，实际 SDK 编译通过。

早期设备刷新为 22:58:18.421～22:58:30.243，36 张清单 content-total=11762ms。后续日志还存在一次 46 张整章等待 29311ms，不能仅凭代码声明按需加载已在所有已装包中生效。导入源的更新需在 App 中重新导入后生效。

最后一轮安装后的 PID 32534 实测：23:33:20.072 开始，23:33:21.323 返回 36 张，`content-total=1244ms`、`deferred=true`、`local=0`，23:33:21.367 显示恢复位置的第 4/5 页，随后第 6/7 页在 23:33:29.678、23:33:31.154 各自完成。当前页命中已有图片缓存，不能将其 27ms 当成冷下载首图耗时；日志已确认清单和逐页显示不再等待整章。另有 214/636 张清单分别为 580/1458ms 的现场日志，可用于核对逐页路径，不能与不同章节的旧记录计算加速倍数。未重新执行完整下载导出设备回归。

`test-light-source-engine.cjs` 也已通过，涵盖导入、搜索/详情/目录/正文、原生脚本、音频、登录、Cookie、并发隔离、取消，以及漫画的部分清单复用、强制刷新、重复图片稳定键和缓存文件失效。

实现参考本轮已读取的 [ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkUI 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)和 [ArkTS 编译修复技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)。

可见区加载与单独就绪显示另参考在线 [ArkUI 性能分析技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/arkui-performance-analysis/SKILL.md)、其[图片加载指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/arkui-performance-analysis/references/startup/image-loading.md)和[分阶段展示指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/arkui-performance-analysis/references/startup/staged-display.md)。技能用于核对机制，设备结论来自上述日志。

### 图片本地条带重排（2026-10-23）

在动态请求头版本基础上，公共内核固定到本地提交 `a542ea1c8a7f3c3e2b227496dad7cff34816bdd4`，应用辅助代码仍为 `ddc22f9`，已通过同步脚本迁入并核对 83 个文件。公共包新增通用 `image.reorderStrips(bytes, options)`，默认倒序、支持自定义排列和输入余数位置；网站的 ID 阈值、段数计算及中转选择仍由用户导入的图片脚本声明。公共提交尚未推送发布。

简听在现有有界 QuickJS 二进制宿主内使用 ImageKit NDK 解码、按行重排并编码，像素不进入 JS，不增加独立运行时。保留输入/输出各 20 MiB、32 次宿主调用、累计 128 MiB、总时长 10 秒及共享取消信号；重排另限 4 Mi 像素、宽高各 16384、1～256 条，拒绝动图。系统操作前后检查取消和总时长，资源通过 RAII 释放。双 ABI QuickJS HAR 的 SHA256 为 `79583146FF57165D2D6C125C31ECC8451AA6560ED01B33E8F0AEA122E2E6A19A`。

公共包像素定向测试、图片选项测试、简听图片脚本回归和新版源的导入/表达式/直连分支检查通过。Release SDK 26.0.0.105 编译公共 HAR、双 ABI QuickJS HAR 和 debug HAP 成功；HAP 内两种 ABI 的原生库摘要均与新版 HAR 一致，元数据为 Release、最低 API 20、目标 API 26。手机 `62T0225B13006276` 的 `ImageStripTransform` 专项测试通过，核对高度 11/分片 3 的两种余数位置、自定义排列、全部像素通道及原始尺寸。专项构建临时仅注册此套件，完成后恢复测试入口；完整设备测试集仍有已删除旧引擎的失效引用，不宣称全量测试通过。正常 App 已覆盖安装并启动。

真实导入源探测曾成功得到 22 张图片清单，后续搜索和重复探测超时；本轮未完成新版源在手机上的整章阅读及下载导出验证。在线技术依据为已读取的 [ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkUI 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)、[设备测试技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/03-test/hmos-instrument-test/SKILL.md)及官方 [ImageSource](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/image-source-c)、[PixelMap](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/pixelmap-c)、[ImagePacker](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/image-packer-c) 指南；可用版本以本机头文件和实际构建为准。

### 动态请求头与动态选项更新（2026-10-23）

解析内核合并公共 main `5bf8af7`，保留本地异步宿主适配后固定为 `2855b85375ec7cf0b50ecc12e907280939efb47f`；应用辅助代码仍为 `ddc22f9`。通过同步脚本生成并核对 83 个文件。顶层 headers 按请求作用域求值，阶段/脚本同名请求头不区分大小写覆盖，device.ua 读取求值后的 UA；导入记录仅保存字面请求头，原生请求不重复叠加旧记录。动态 optionsScript 保存值保留，发现筛选可显示当前动态选项。

合并时将新增请求头求值、脚本 HTTP/批量请求及 UA 获取适配为异步调用，继续使用现有有界脚本宿主。原生源 250 项、原生脚本 77 项及导入导出回归通过；简听引擎回归通过，包含新增 JS 动态请求头、device.ua、批量请求覆盖与请求不重复检查。MCP 构建遇到本机 ohpm 批处理递归错误，改用 Release IDE CLI 增量 debug 构建成功；HAP 元数据为 Release、最低 API 20、目标 API 26。手机在覆盖安装时断开连接，未完成本轮实机导入→测试→搜索→详情→阅读/播放及下载导出验证。本地适配提交未推送。

在线依据：已刷新目录并读取 [ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)及其 [linter 约束摘要](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/linter/ArkTS_Syntax_Knowledge_From_Linter.md)，编译结果以本机 Release SDK 26.0.0.105 为准。

### 公共包更新（2026-10-23）

解析内核合并公共 main `5a3af77`，保留有界异步宿主后固定为 `a9fcf16`；应用辅助代码合并公共 main `8eec528`，固定为 `ddc22f9`。通过同步脚本迁入 83 个文件。新增动态分类脚本返回数组或“名称::地址”文本、图片脚本队列等待、内嵌图片缓存及图片解码配置一致性校验；保留简听取消、图片序号、20 MiB 限制与短写处理。适配提交仅保留在本地来源仓库，迁入源码随简听仓库提交。

同步一致性检查、原生源 244 项断言、原生脚本 74 项断言、宿主端口、图片选项、简听引擎、图片脚本、漫画预取及网页等待回归通过。图片测试补齐有效书源定义与 JPEG 文件头，沿用真实图片解码器。Release SDK 26.0.0.105 增量 debug HAP 构建通过，产物为 Release、最低 API 20、目标 API 26；本次同步未重新执行实源导入、搜索、阅读和下载导出全链路实机验证。

### 公共包更新（2026-10-22）

公共包 `main` 更新至 `2f60664`，保留已有异步宿主适配并增加图片二进制宿主端口，固定为本地 `5b3acba`；应用辅助代码更新至本地 `c8263a5`。通过既有脚本同步 83 个文件，分类独立列表/字段、封面请求头、图片密钥编码与前置 IV、图片脚本和地址字段诊断均已接入。本地适配提交未推送。

`NativeImageScriptRunner.program()` 复用公共包包装逻辑，执行通过 `SourceEngineHost.imageScripts → LightSourceSandbox → LocalRuleQuickJsRuntime.execute()` 进入 taskpool。现有 QuickJS HAR 增加二进制参数、字节返回及共享取消信号，不使用另一套持久脚本会话。每次独立 context，finally 释放；输入/输出各 20 MiB，heap 96 MiB、stack 1 MiB，计算 2 秒、总时长 10 秒、最多 32 个 pending jobs；仅开放加密、解密、摘要和 HMAC，最多 32 次宿主调用、累计 128 MiB。全局图片队列含运行项最多 4 项、串行执行、排队最多 30 秒。系统加密在 worker 同步执行，受调用数及字节预算限制；系统调用结束后检查取消及总时长。

漫画缓存保留图片序号，支持 `params`、`processPlainImages`、前置 IV 和异步解密；缓存身份包含请求头、解码参数及函数库版本。按实际字节视图写文件并处理短写，取消或解码失败不生成成功缓存。原生源 244 项断言、图片选项/封面、图片脚本链路、简听引擎、漫画预取/网页等待和导入导出回归通过。Node 使用模拟平台 API 和 VM，不能替代设备 taskpool/NAPI 验证。Release SDK 26.0.0.105 双 ABI HAR 与增量 debug HAP 编译通过，元数据为 Release、最低 API 20、目标 API 26。手机 `62T0225B13006276` 恢复连接后已覆盖安装并成功启动，现场截图确认漫画页面正常显示；不能据此认定当前书源触发了新增图片脚本。独立 C++ 探针编译成功，但设备执行返回 Permission denied，未取得原生探针结果，图片脚本实源完整链路仍待验证。MCP 静态检查已修复新增 throw 类型错误，但仍用旧 TS 类型信息误报 `imageOperationSync` 不存在；实际源码、编译后模块和 SDK 构建均包含该方法。

本轮读取在线 [Hvigor 指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)、[ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)及 [ArkUI 检索指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)。后续目录请求遇到 429，部分 V2 参考文档返回 403；组件兼容性以本机静态检查和 SDK 编译为准。

图片宿主实现另参考已读取的 [ArkTS 检索指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)及其 linter 约束摘要、[ArkTS 编译修复技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)和错误示例；执行结果以本机回归和 SDK 产物为准。

### 原生脚本纯计算与目录分页（2026-10-22）

`LightNativeScripts` 在沙箱内复用同步生成的 `NativeExprProgram` 执行白名单内的整数、字符串及字节转换。此前每次 `native.int()` 都产生一次宿主调用并从头回放整个阶段，长目录会耗尽 2 秒累计计算预算；HTTP、加密、状态、选择器及依赖作用域的函数仍通过原有宿主日志回放，256 次宿主调用、时间和数据量边界不变。没有修改公共包生成文件或添加站点适配。

手机日志中《诸天从聊斋志异开始》两次目录加载在约 3.8 秒报 `tocFull: InternalError: interrupted`。修复版使用 Release SDK 26.0.0.105 构建并安装后，同书目录返回 100 条，详情耗时 1707ms。另行用真实网站与原始源定义核对，第二页因源中固定 AES 参数过期返回 HTTP 403，源脚本静默结束而留下前 100 条；这不是解析器缺少 AES。独立修正版源从页面引用的加密脚本提取当前参数，分页失败直接报错，避免缓存不完整目录。通过应用解析链路的 Node 实网检查得到 354 条、4 页目录；该检查的加密由 Node 实现，尚不等同于修正版源已导入手机并完成全目录/正文验证。没有核实轻页安装版本、源定义和目录缓存，不推断其当前成功原因。

引擎回归通过，新增 3000 章/3 页用例仅执行 5 次沙箱任务，覆盖转换语义、受控加密及宿主动作不重复。实机发现页仍有独立的计算预算中断记录，本轮不宣称所有脚本阶段都已消除预算问题。在线参考：[ArkTS 检索指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)及其 linter 语法约束摘要；实际验证以回归、Release 产物元数据和手机日志为准。

同步输入分别固定版本：

| 来源 | 仓库 | 固定提交 | 本地工作区 |
| --- | --- | --- | --- |
| 解析内核 | `wip3l/harmony-book-source-engine` 的本地分支 `codex/jianting-native-js-host` | `d9ed121a33caec54905540a553fe5e5127007c73` | `D:\harmony-book-source-engine` |
| 应用辅助代码 | `wip3l/legado-harmony` 的共同维护分支 `codex/sourceengine-host` | `7cd12b8632e49aedfc353d52d769bde8e61a74a8` | `D:\legado-harmony-sourceengine-host` |

应用辅助代码包含本地网页等待修复和图片管线接入，不假定上游公开仓库已有这些提交。精确版本、逐文件来源、原始路径和 SHA256 见 `third_party/light-source/upstream.json`（schemaVersion 2）。摘要统一按 LF 换行计算；生成文件的 upstreamSha256 对应抽取的方法或原始模板，generated 标记与 upstreamPath 共同记录出处。

- `light/upstream/`：递归迁入的规则、解析、网络、媒体和交互核心；导入方法从上游原方法抽取。勿直接修改生成文件；通用能力修改公共包，简听策略通过宿主端口注入。
- `light/LightSource*.ts`、`LightSource*.ets`：简听 JSON 模型边界、平台接口和有界 QuickJS 桥接。
- `upstream/model/data/AppDatabase.ts`：本地数据库桥接，明确排除同步覆盖。
- `scripts/sync-light-source.cjs`：检查本地改动、执行适配、更新版本清单，不修改页面。

独立仓库提供 `sourceengine` HAR，但简听继续按固定提交迁入源码：内核优先读取独立仓库的 `sourceengine/src/main/ets`，应用辅助代码只读取轻页仓库的 `entry/src/main/ets`，绝不回退到轻页旧 `sourceengine` 副本。从独立仓库 `sourceengine/Index.ts` 解析公开符号并转换包导入。搜索/发现/阅读调度、兼容源导入及音频后处理仍来自应用辅助代码。沿用既有有界 QuickJS、加密 Cookie、独占隐私 Web 和调度端口，不引入第二套运行时或修改模块签名配置。

当前独立内核已包含网页等待修复，已移除本地 `bounded-web-wait` 补丁，清单中的 `patches` 为空。等待最多 120 次并保留请求总超时；等待条件未满足时仍返回失败，但保留已加载页面与非零状态码，以便上层判断登录/验证页，不能把该结果当成成功正文。

## 更新流程

准备所选日期的独立内核源码与轻页应用辅助源码，在任务专属临时目录中保留同步所需文件。先阅读相关更新及宿主接口，再通过同步脚本应用现有适配：

```powershell
node scripts/sync-light-source.cjs <独立内核源码目录> <轻页应用源码目录>
```

`DEVECO_HOME` 指向 Release DevEco Studio，脚本使用该安装中的 TypeScript 编译器生成表达式程序。源码目录提供 `sourceengine/Index.ts`、相关依赖、导入页和许可文件即可。生成范围由既有种子入口及依赖决定，数据库、页面交互和应用配置由简听维护。公共核心修改通过同步入口生成，宿主策略由适配脚本或宿主端口提供。

`.ets` 修改使用 MCP 静态检查；`.ts` 与 ArkTS 的跨模块调用由 Release SDK 增量构建检查。具体设备验证按用户本轮安排执行，记录实际完成范围。任务结束清理临时源码目录，保留项目正式源码与许可证。

正式包继续保留原生定义和脚本桥接字段名，顶层、文件名和导出符号沿用现有混淆配置。发布工作使用项目独立的发布流程。

## 能力与验证边界

### 原生 JS 宿主接入（2026-10-20）

公共包 main 已从 `e02c5b2` 更新到 `c32c2dc`。在此基础上，本地分支增加异步表达式/阶段宿主端口、动态选项保存修复、公开端口导出、按 AST 选择 JS 执行路径和书籍字段批量求值，尚未推送；不能假定其他机器从上游 main 就能取得这些改动。应用辅助代码仍固定为 `67e5f2d`，本次同步 82 个文件。

`LightNativeScripts.ts` 接管原生 `js`、阶段 `script`、表达式函数、`optionsScript` 和交互动作。每次求值通过 `LightSourceSandbox → LocalRuleQuickJsRuntime.execute()` 在独立 taskpool 上下文执行；异步宿主调用通过有界日志回放衔接，已完成的请求、变量写入及交互动作不重复执行。时间和随机数在同次回放内固定。Cookie、网络、HTTPS 隐私浏览器仍复用既有宿主；浏览器完成后执行源声明的 `login.check`。

同步脚本将默认 `NativeJsLibrary`、`NativeScriptSessions` 平台实现替换为明确不支持的后备实现，由注入的宿主端口接管，不引入第二套 QuickJS HAR。`NativeExprProgram.ts` 由固定上游 `NativeExpr.ts` 和无平台依赖的 `JsonPathEvaluator.ts` 经 Release IDE 自带 TypeScript 编译生成，需设置 `DEVECO_HOME`（本轮为 DevEco Studio 26.0.0 Release）。JSONPath 在同一沙箱内求值，避免每个 `$.field` 都回放整个任务。生成文件仍禁止手改。

兼容边界：JS 全局变量不跨阶段、任务或批次保留，持久状态应通过 `vars` / `cache`；这与上游持久 JS 会话不完全等价。书籍列表每最多 16 项的 JS 字段合并为一次求值，详情的 JS 字段合并为一次求值，同批次可复用函数库状态，字段函数应保持纯计算。阶段计算累计预算 2 秒、总时长 60 秒；表达式（含整批字段）计算 2 秒、总时长 10 秒，回放计算也计入预算，人工浏览器等待扣除。最多 256 次宿主调用；交换日志、单请求和输出字符串分别按 16×1024²、4×1024²、8×1024² 字符限制，源 JS 上限 512 Ki 字符；底层 QuickJS 的输入、堆、栈和 pending-job 限制继续生效。导入检查定义结构，JS 语法和函数执行错误在运行测试时报告。

发现面板不预先运行变量 `optionsScript`；点击动态选项时才加载对应脚本，保存时只验证实际修改的变量。静态标题和仅使用内置函数的表达式不启动 QuickJS，由 AST 检查函数及 lib 依赖后选择路径，不先执行再回退。此修复处理原生源数百个菜单/字段重复启动任务，以及服务器选项探测阻塞发现页的问题。

验证：同步 `--check`、简听引擎回归、书源导入导出、漫画网页等待均通过；上游原生源 243 项、JS 库 34 项、脚本阶段 58 项通过。新增主机回归覆盖异步阶段、表达式/模板/crypto、动作只执行一次、隔离、取消/超时、搜索→详情→目录→正文、动态选项和浏览器受控桥；763 个静态/普通动态菜单不启动 QuickJS，30 本书的 JS/JSONPath 字段仅运行 2 个任务并保持跨批次序号与字段正确，详情 JS 字段运行 1 个任务。主机测试以 VM 模拟 QuickJS，不替代真机。

Release SDK 26.0.0.105 增量 debug HAP 构建并安装 Mate 80 成功（本轮构建 52.288 秒），产物元数据为 Release、最低 API 20、目标 API 26。MCP 静态检查因 LSP 未初始化不可用，MCP 构建因本机 ohpm 批处理递归失败，实际构建使用 Release IDE CLI。

真机用户操作与日志核验（2026-10-20 17:45—17:46，进程 56893）：第一个用户导入源的 363 个静态菜单解析 2 毫秒，分类 30 本书端到端加载 742 毫秒；分类规则实际只产生 3 次 QuickJS 任务（失败检测 1 次、字段批次 2 次），修复前同类书单触发数百次任务。「乡村神医」详情含 3603 章目录加载成功，耗时 5449 毫秒；进入阅读后 3 次正文加载为 955、782、1397 毫秒，其中 HTTP 为 897、716、1309 毫秒。另一个含远程分类的用户导入源184 个含远程分类的菜单加载 3046 毫秒，30 本书加载 2043 毫秒，详情含 1395 章目录加载 5035 毫秒；用户确认书单正常显示。菜单计时不含 ArkUI 绘制，分类计时包含网络和规则解析；目录数字是详情整体耗时，不能全部归因于服务器。第一源此前搜索接口返回的服务端 Java/Xposed 异常是独立问题，不宣称被此次 App 修复解决。未完成真实账号登录、音频播放、下载导出或手表验证。

在线依据沿用本任务已读取的 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkTS 检索指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkUI 检索指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md) 和 [HiLog 指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hilog/SKILL.md)。

### 公共包 main 更新（2026-10-19）

从独立仓库 `main` 拉取至 `e02c5b2`，替代此前封面扩展分支的 `2f8c4bf`，用既有同步脚本迁入 76 个文件；应用辅助代码仍固定在 `67e5f2d`。新增兼容规则选择器/属性规则缓存、原生目录字段处理让出主线程、详情附加请求、目录复用详情响应、目录与正文分页批量配置、分类请求方法与请求体，以及更严格的封面密钥和图片识别校验。公共规则文档已并入 main，规则入口改为 main。

同步 `--check` 通过；简听引擎、漫画网页等待与书源导入导出回归通过；上游原生源 235 项、兼容规则 462 项和封面解密回归通过。Release SDK 26.0.0.105 增量 debug HAP 构建成功。设备列表为空，本轮未安装或完成真实书源导入、搜索、登录、阅读/播放及下载导出验证。

本轮在线目录已刷新并读取 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md) 和 [ArkUI 检索指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)，执行结果以本机回归与 Release SDK 编译为准。

### 独立内核双来源同步（2026-10-16）

迁入 73 个文件；运行时继续由简听的 `SourceEngineHost` 适配器接管。上游新增网络错误分类，原生请求超时/域名解析失败不再冒充需要登录。声明式缓存取消 Cookie 分区后，简听在原生网页登录完成检查入口显式清缓存（包括只校验 Cookie 的登录），表单登录及退出清理沿用已有路径。普通 HTTP Cookie 刷新不清声明式缓存。

主机回归已覆盖搜索/详情/目录/正文、脚本与原生源、媒体头、并发 Cookie/错误隔离、优先级取消、导入导出、Web 会话清理及漫画网页等待。新增回归确认 Cookie 刷新复用缓存、浏览器换账号和退出登录清理缓存。此处平台调用为模拟实现，不等同于真实网站账号和设备验证。

双来源 `--check` 通过。Release SDK 26.0.0.105 增量 debug 构建成功，签名 HAP 的 apiReleaseType=Release、最低 API 20、目标 API 26，NOTICE 已随包保留。已覆盖安装手机 `62T0225B13006276` 并成功启动；本轮尚未完成真实书源的导入、登录、搜索、阅读/播放、下载和导出设备全链路验证。

源码依据：[独立仓库接入说明](https://github.com/wip3l/harmony-book-source-engine/blob/1eb86df3e38189fee400ca5982f07e3dc4501d51/README.md)、[宿主端口说明](https://github.com/wip3l/harmony-book-source-engine/blob/1eb86df3e38189fee400ca5982f07e3dc4501d51/sourceengine/README.md)。在线规则参考：[ArkTS 规则](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/references/arkts-rules.md)。

### sourceengine 公共包接入（2026-10-15）

本次同步 71 个引擎/适配文件，保留简听有界 QuickJS taskpool、按源 Cookie 隔离及属性持久化、独占隐私 Web 租约、任务错误隔离、变量增量合并、播放优先调度与取消、计时诊断。新增 `BookSourceRuntimeStore.forSource(source)` 宿主适配，按执行实例绑定 `LightSourceDatabase`，不以全局可变“当前源”代替并发上下文。

上游原生搜索新增 debugContext 参数，适配器保留其位置并在后面传入简听页码。新增 WebView `waitFor` 请求经 `AnalyzeUrl.fetchPrepared` 进入既有限流、重试、重定向和取消路径，同时传递响应大小限制；不会直接绕过调度发送 HTTP。公共包新增 `NativeSourceImport`，`LightNativeImport` 仅作兼容别名；定义解析不清理缓存、不加载 HTTP、ArkWeb 或 QuickJS 宿主。原生缓存按定义、登录信息及登录站点 Cookie 隔离，实际导入仍清理源缓存。

原生源 `login.form/submit/sendCode` 接到现有面板，仅持久化返回的 token/user；密码等表单值不写入状态。`actions` 与正文请求动作由原生服务执行，网页入口维持 HTTPS-only。`content.mediaHeaders` 沿既有音频地址/请求头链路输出。原有章节变量瘦身、目录压缩、预加载接管和书籍身份逻辑保留。

验证：引擎回归、导入导出、音频预加载、音频书籍身份及目录缓存回归通过；新增覆盖原生搜索第三页、媒体头、表单登录/验证码、登录失败保持已有凭据、动作、注销及 waitFor 限流/取消。Node 使用模拟 HTTP 和 VM，不能代替设备 QuickJS 或真实账号验证。MCP 构建遇到本机 ohpm 批处理递归错误，改用已验证 Release SDK 26.0.0.105 的 IDE CLI（--no-daemon）增量 debug 构建成功；签名 HAP 元数据为 apiReleaseType=Release、min API=20、target API=26。设备列表为空，未安装或执行本轮实机播放、下载、导出验证。

源码依据：[公共包说明](https://github.com/wip3l/legado-harmony/blob/fc1f3b25861965a698f824679e7ebbc7130ae393/sourceengine/README.md)、[公开入口](https://github.com/wip3l/legado-harmony/blob/fc1f3b25861965a698f824679e7ebbc7130ae393/sourceengine/Index.ts)、[双目录加载参考](https://github.com/wip3l/legado-harmony/blob/fc1f3b25861965a698f824679e7ebbc7130ae393/scripts/lib/ets-module-staging.mjs)。在线技能已刷新目录并读取 [ArkTS 检索指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md) 与其 [linter 实现约束摘要](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/linter/ArkTS_Syntax_Knowledge_From_Linter.md)；编译结论以本机 Release SDK 为准。

### 两项目共用宿主接口（2026-10-15）

公共包新增 `SourceEngineHost.install(adapter)`：Cookie、运行时持久化、有界脚本执行器、Web 会话、优先级/取消调度、执行错误与耗时诊断均通过可选端口注入。轻页不安装适配器时保持原 CookieStore、已安装数据库和 ArkWeb 串行行为；简听在 `LightSourceRuntime.ts` 初始化时安装宿主，只有独立有界 QuickJS 执行器声明允许并发。

同步脚本已移除运行时、并发隔离、调度及计时的字符串替换补丁。仍保留包路径转换、隐私 Cookie 语义辅助类生成、兼容源导入和音频页面方法提取；搜索/发现/阅读编排仍来自 entry，尚未把整套应用搬入 HAR。简听仍采用固定源码同步，没有增加第二套 QuickJS 二进制或改动模块签名配置。

验证：公共包宿主回归覆盖默认串行、注入并发、Cookie/持久化及取消，定义转换与缓存隔离回归通过；原生源 181 项、脚本运行时 46 项及中立性检查通过。简听引擎、导入导出、预加载、书籍身份和章节缓存回归通过。Release SDK 26.0.0.105 公共 HAR、简听签名 debug HAP 构建通过；轻页应用编译和打包通过，签名因上游配置引用的本机不存在证书而失败，已生成未签名 HAP。两个应用产物元数据均为 Release、最低 API 20、目标 API 26。设备列表为空，本轮未执行设备验证。

### 通用边界

书籍变量含 `tones` 时，播放器将其逗号分隔的音色 ID 与源声明 `voices` 取交集，不把全源音色都当成当前书可用。`real` 非空时保留声明中的 `0`（真人原声），菜单始终提供“默认”。显式空 `tones` 不展示合成音色；未提供 `tones` 的源仍使用原声明列表。此筛选只依据源返回的元数据，不代表每个章节的音频请求必定成功。

播放器通过 `LightSourceBridge.voices()` 读取原生源声明的 `voices: [{id, name}]`，名称展示给用户、id 写入当前书籍的 `custom` / `__audioSourceVoice`。音色列表采用 ArkUI V2 和 LazyForEach（按音色 id 去重并生成稳定 key），参考在线 [ArkUI 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md) 与 [LazyForEach 指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/09-rendering/arkts-rendering-control-lazyforeach.md)。不按域名硬编码音色，也不要求用户输入编号；可选音色与最终回退行为仍由导入书源决定。

章节上下文通过 `ChapterRuleContext` 跨 JSON 边界保留：新目录保存规则原始标题 `chapterName` 和零基 `chapterIndex`；播放、投播、预加载及下载遇到旧目录时，用本地 `Chapter.title` 和 `Chapter.index - 1` 补齐，不改写原变量。否则依赖 `chapter.title` 匹配真人目录的原生音频源会误走合成回退。此适配留在简听，不修改公共包或书源。回归覆盖缺标题回退、新旧目录补齐、原标题保留、预加载实际参数，以及既有播放控制；Release SDK 签名构建和手机覆盖安装通过。《狩猎北大荒》首章实机重新解析播放后，地址从 `v26-fq-tts.fqnovelvod.com` 变为 `v3-novelapp.fqnovelvod.com`，显示时长 7:33；下一章预加载解析成功。此次未实测投播、显式下载和导出。

迁入核心覆盖 CSS/JSONPath/XPath、正则与替换、规则组合、脚本宿主动作回放、搜索/发现/详情/目录/正文，以及图片标记、图片请求选项/解码、音频/视频地址和段评动作标记。正文输出保留 `richContent`，同时提供 `imageUrls`、`videoUrl`、`interactions` 等结构数据；没有新增漫画、视频或段评页面。轻页原生源的 `vars` 设置、模式/频道切换、静态/动态发现分类和登录声明由 `LocalRulePanelService → LightSourceBridge` 连接到既有面板；设置保存到加密脚本状态，并使首页内容缓存失效、通知首页刷新。选项操作只更新当前变量，避免其他控件的旧值阻止模式切换。

脚本使用简听 taskpool 的独立有界 QuickJS，保留时间、堆、栈、输入和输出限制；数据库与 Cookie 仍按简听加密及按源隔离。普通 HTTP 与脚本任务各自持有执行上下文，可以并行执行；Cookie 内存按导入源隔离，错误按任务隔离，不再整项持有全局队列或 Web 租约。仅实际网页抓取、音频嗅探使用全局隐私 Web 会话，完成或失败后回收 Cookie 并释放。变量和脚本缓存按实际修改项合并，数据库只在状态或 Cookie 有变化时写回；同源短状态事务串行，网络请求不进入该队列。

搜索/发现结果的书籍元数据通过桥接快照保留，详情、目录及正文恢复同一个上游 Book 上下文；详情以点击地址为准，完成后更新快照和规范地址。上游原生详情会优先保留发现封面，但标题可替换为接口返回的原著名称。简听听书展示保留用户点击的有声版名称，缺失时才用详情补齐；规则解析仍返回原始详情名称，不修改上游规则。新听书发现结果不受旧详情封面缓存覆盖，恢复目录时保留新结果的变量。

规则源码与声明字段统一使用轻页核心。平台适配保留独立有界 QuickJS、加密存储及按源隔离 Cookie；HTTP Set-Cookie 的 Domain、Path、Secure、HttpOnly、SameSite 和绝对过期时间按源持久化，Max-Age 转绝对时间防止重启延长寿命。ArkWeb 只能读取 Cookie header，未知网页登录 Cookie 的原始属性不能完整反向枚举，采用 origin/Path=/ 恢复；不能据此宣称浏览器会话完全等价。

TextDecoder 使用系统编码器的数据桥，支持系统编码（含 GBK）与连续字节流；登录 HTML 编解码仅调用固定 DOM 表达式，书源任意脚本仍在 QuickJS 内。WebView/webJs 与媒体嗅探使用迁入核心和隐藏宿主。时间、内存、回放和输出预算仍有效；任意 DOM 和平台对象不对书源开放。网页登录保持 HTTPS-only。Node 回归不能代替原生 QuickJS、真实账号、人机验证、受保护图片和媒体嗅探实机测试。

## 许可证

迁入代码遵循 GPL-3.0，全文见 `third_party/light-source/LICENSE`，组合应用分发需遵循相应 GPL 条款并提供对应源码。原独立组件的版权和许可证继续保留；详见 `THIRD_PARTY_NOTICES.md`。

## 本次验证（2026-10-14）

- `test-light-source-engine.cjs`：通用 HTML/JSON、搜索/详情/目录/正文、媒体/段评标记、阶段脚本回放、登录状态及 Cookie 删除/替换通过。Node VM 代替设备 QuickJS。
- 用户提供的原生源：六个模式选项、单变量修改、保存后重载、分页发现、详情、目录、正文及本章说标记通过离线响应回归；公开分类接口实测解析出 179 个分类入口。
- `test-rule-source-export.cjs`：原始字段与扩展字段保留、五次往返稳定、编辑及敏感会话字段排除通过。
- `test-source-health.cjs` 与 `test-text-to-speech.cjs` 通过，后者包括 28 项既有朗读回归。
- 模式修正版 Release SDK 增量 debug HAP 构建并覆盖安装完成，用户确认模式切换已生效。`@Trace` 控件通过普通数据快照序列化，避免 `__ob_value` 导致选项值丢失；导出同样显式读取观察属性。
- 听书公开接口复现相同书籍 ID 对应不同的有声版/原著名称和封面；补齐桥接上下文后，三本公开听书的详情 ID 与发现一致，详情封面保留发现封面。`test-audio-source-identity.cjs` 验证展示名称、旧封面缓存、目录变量、逐批更新及持久化。修正版已通过 ArkTS 检查及 Release SDK 增量 debug HAP 构建，覆盖安装到手机并强制停止后冷启动，用户反馈已测试。登录与媒体嗅探仍待专项实机验证。

## 导入、解析与登录补齐（2026-10-14）

本轮已接入之前识别出的链路差距，保留简听页面和其他业务：

| 能力 | 当前实现 |
| --- | --- |
| 登录入口 | 统一解析 loginUrl/loginUi；脚本式 loginUrl 无控件时生成入口，使用轻页入口解析方法。独立主账号不变。 |
| 等待网页登录 | 等待页面完成返回 HTML 后继续同一脚本；脚本任务不占 Web 租约，实际网页登录由既有登录协调器独立持有。支持连续等待和取消，人工交互不占脚本时间预算。 |
| 登录校验/退出 | 网页完成调用规则校验；原生 login.check 执行声明接口，无 check 则判断声明 Cookie；退出清理 Cookie、登录头/信息及待续状态。 |
| Cookie 语义 | 迁入删除墓碑、空值替换和过期 JWT 过滤；隐私容器读写一致。属性记录与 header 分开落盘，已删/过期记录不回流。 |
| 订阅取数 | 应用 HTTP、系统 HTTP、原始 HTTP、ArkWeb 页面/下载、系统下载依次兜底；临时文件退出时清理。 |
| 导入容量 | 单文件/订阅 25 MiB，最多 50 文件/250 MiB；移除 1000 源数量截断及旧单源 512 KiB 限制；保留锁定保护，当前免费版本不限制书源总数。 |
| 编码与 HTML | GBK 等系统编码、streaming TextDecoder 和固定 HTML 编解码桥；仍使用有界 QuickJS。 |

专项回归覆盖连续网页等待、取消、原生校验成功/失败、Cookie 声明判断、路径/过期恢复、注销不复活、GBK/流式解码、真实定义的模式和解析、订阅兜底及 1201 源导入。真实账号、验证码与媒体嗅探仍需相同账号和源条件下的实机专项验证，不以源码迁入或模拟响应替代。

平台依据：本任务已读取 ArkTS/ArkUI 和 SDK 指引；实现及结论来自两侧代码与已安装 Release SDK：

- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md
- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md
- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/sdk/hmos-one-sdk-skill/SKILL.md

本轮落地验证：引擎/实际导入定义回归、订阅取数回归、多文件导入回归全部通过；ETS 静态检查后使用 Release IDE CLI 完整增量构建成功。HAP 元数据 apiReleaseType=Release、min API=20、target API=26，已覆盖安装到设备 62T0225B13006276 并冷启动成功，现有数据保留。此处仅记录构建、安装和启动证据，不代表真实账号专项登录或手表验证。

本轮手机 smoke：现有导入源的听书首页加载成功，点击《我丈夫的情人》后详情保持同名，作者/简介及 297 集目录信息正常展示。未使用真实账号执行验证码登录。

## 音频与旧目录迁移（2026-10-14）

《无敌剑域》的设备日志暴露两处接入差距：音频规则核心返回结果后，简听遗漏了轻页 AudioBook 页的 JSON/HTML 地址提取与书源媒体请求头；旧引擎生成的 `__genericTocFallback` 网页目录又被当作当前定义缓存复用，将 HTML 交给 JSON 音频规则。

同步脚本现在从同一固定上游提交的 `AudioBook.ets` 提取七个通用解析/请求头方法到 `upstream/LightAudioSupport.ts`，不迁入页面。`LightSourceCore` 使用原方法还原 JSON/Unicode 地址、保留源声明 Referer/User-Agent 和显式媒体请求头，同时保留跨站凭据隔离。目录签名加入轻页引擎版本，旧定义目录和带 fallback 标记的章节在播放前按当前源规则刷新；保留章节 ID，原进度及下载身份不重建。不添加域名专用适配、不修改用户定义。

主机定向验证：引擎回归覆盖 BOM/Unicode、嵌套媒体值、显式请求头与跨站凭据隔离；目录迁移回归覆盖旧网页地址更新、ID 保留及新目录复用。使用手机保存的导入源定义和公开书籍接口，解析 3977 个有效章节，前两集音频 Range 请求均为 HTTP 206 / audio/x-m4a，携带声明 Referer。这些请求结果不替代手机实际播放验证。

设备验证：修正版 debug HAP 覆盖安装并冷启动后，设备 62T0225B13006276 日志在 14:38:57 确认刷新 3977 章，14:39:01 确认《无敌剑域》第1集进入 playing，时长 951740ms；用户暂停时进度为 1561ms。此次旧目录迁移耗时约 15 秒，新签名目录后续直接复用。未将其他书的播放证据计入本书，也未声称本轮完成音频导出或手表验证。

本轮在线技术参考：已读取 [ArkTS 语法指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkUI V2 观察](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/02-state-management/v2/arkts-new-observedV2-and-trace.md) 和 [hilog 指引](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hilog/SKILL.md)。运行结果来自实际设备日志及本机 Release SDK 编译，不以指南存在代替验证。

## 解析接入与业务调度边界（2026-10-14）

本轮保留固定上游版本、原有播放器、预加载、下载与目录迁移策略，只调整解析适配层：普通 HTTP 不初始化或清空 ArkWeb Cookie，会话只在实际 Web 请求期间申请；有界 QuickJS 的阶段请求使用独立执行实例，不再由上游页面级脚本队列串行阻塞。请求显式携带书源 Cookie 作用域，网页登录返回值更新已有 Cookie 时保留已知 Domain/Path 等属性。未变更的运行状态不重复落盘；历史脚本缓存字段的首次清理仍属于实际变更。

引擎回归新增并通过：慢脚本不阻塞另一解析任务、同域名不同源 Cookie 隔离、同源并发变量修改合并、任务错误隔离、无变更状态不写入、实际 HttpClient 请求头及 Set-Cookie 路径处理、Web 会话独占及失败释放。测试中的网络/ArkWeb/QuickJS 平台接口使用模拟实现，不作为手机起播耗时证据。

修正版已通过 Release SDK 增量 debug HAP 构建，产物元数据为 apiReleaseType=Release、min API=20、target API=26。已覆盖安装到手机 62T0225B13006276，未卸载或清理应用数据；强制停止后启动 EntryAbility 成功。本轮尚未测得点击章节到开始播放的实机耗时，不能据此认定已恢复到 1.85 秒。

在线语法依据：本轮已读取 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md) 及其规则参考，保留项目 ArkUI V2 和 API 20 基线。

## 起播分段计时（2026-10-14）

仅补充解析适配层诊断，不改变播放器、缓存、预加载或书源限流策略。每次 content 解析分配数字编号；复制的源对象继承编号，HTTP、限流及脚本执行显式关联该编号，不使用全局当前任务。日志不包含地址、书名、脚本内容、响应内容或凭据。

计时覆盖 JSON 桥序列化/反序列化、源定义解析、状态读取、Cookie 恢复/回写、状态事务等待/写回、书源限流等待、HTTP 总耗时、响应 Cookie/字符解码、规则处理、媒体地址提取，以及阶段脚本构建和回放、QuickJS 往返与原生执行时间。QuickJS 往返包含调度、上下文创建/释放、执行和结果传输，不能直接当作纯队列等待。嵌套阶段不可重复求和。

普通 HTTP 记录 API 11 起提供的 performanceTiming 累计里程碑（毫秒）：DNS 完成、TCP 完成、TLS 完成、首次发送、首字节、响应完成、重定向完成及 SDK 总耗时；这些值不可相加。流式 API 不返回该对象，保持原有限流和响应大小保护，仅补响应头/首块数据/传输完成计时。技术依据为本机 Release SDK 的 @ohos.net.http.d.ts 和已读取的 [hilog 技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hilog/SKILL.md) 及其 references/hilog.md。

引擎回归通过；MCP 静态检查因 LSP 未初始化不可用，MCP 构建因本机 ohpm 批处理递归失败，改用 Release IDE CLI 增量 debug 构建成功（1 分 14 秒）。已覆盖安装手机 62T0225B13006276 并启动，用户随后手动切章，进程 32457 的 17:33:18～17:34:16 日志得到以下结果：

| 播放代次 | 解析编号 | 书源限流等待 | HTTP 总耗时 | 地址解析总耗时 | 装载到 playing |
| --- | --- | --- | --- | --- | --- |
| 1 | 1 | 611ms | 401ms | 1019ms | 2464ms |
| 2 | 3 | 834ms | 251ms | 1098ms | 3119ms |
| 3 | 5 | 0ms | 312ms | 323ms | 2077ms |
| 4 | 7 | 0ms | 205ms | 220ms | 1841ms |
| 5 | 9 | 586ms | 290ms | 894ms | 2159ms |
| 6 | 11 | 836ms | 294ms | 1143ms | 2711ms |

六次均记录 cache=network，目录准备 0～1ms。HTTP 之外的地址解析处理仅数毫秒至约 20ms；本批未出现 QuickJS 阶段调用。播放器 initialized→prepared 为 835～1877ms，prepared→playing 为 65～570ms。源定义/状态读取及 Cookie 回写均不是本批秒级耗时来源。不能据此把所有书源的脚本成本视为零。

播放后独立解析编号 6（未计入上述手动播放）总计 4271ms，其中限流等待 3857ms、HTTP 353ms、状态读取 54ms；这是后台解析任务，不是一次 4.27 秒的点击起播。按源共享的 concurrentRate 窗口同时约束详情、目录、播放与预加载请求，能够解释未缓存章节解析时间随前序请求变化。本批未复现先前约 5～6 秒的手动起播，因此不能倒推出旧样本的精确分段；已确认应优先检查限流窗口的请求竞争，而非直接认定首次初始化或规则解析慢。

## 播放优先的请求调度（2026-10-14）

在用户授权后调整请求调度：AudioService 给正在播放的地址解析传高优先级请求上下文；ChapterCacheService 给预加载传低优先级上下文。上下文通过 BookSourceService、LocalRuleDispatcher 和 LightSourceBridge 显式传入解析任务，不写入书源定义、变量或数据库。源对象复制时继承同一上下文。

适配后的限流器继续使用上游 concurrentRate 解析与时间戳窗口，仅增加按源等待队列，选择优先级最高的有效任务，同级 FIFO。入队、取消、晋升和离队会唤醒等待者，不依赖轮询先后抢额度。已发出的请求仍占用窗口，不返还或额外发放额度。切章取消其他预加载的待发请求；接手目标章节时提升原预加载上下文并复用原 Promise。超时、清理缓存、关闭预加载、旧播放代次失效时，等待者退出且不消耗额度；HTTP 发送及重试前再次检查取消，脚本回放沿用取消检查。已发送的 HTTP 不强行回滚。

回归通过：引擎新增手动播放优先、同级 FIFO、频率窗口不变、在途任务晋升、取消、限流等待上限及不同源互不阻塞；真实缓存服务回归验证上下文传递、晋升后不重复解析、切章/清理/关闭后的失效、超时、下载和缓存复用；46 项播放控制与听书元数据回归通过。MCP LSP 仍不可用，使用此前已确认可用的 Release IDE CLI 编译成功（1 分 26 秒）。产物 apiReleaseType=Release、min API=20、target API=26，已覆盖安装同一手机并启动。

手机进程 45144 的日志确认播放 priority=2、预加载 priority=0，未缓存章节代次 2 地址解析 283ms、起播 2042ms，代次 3 地址解析 350ms、起播 2607ms。此样本不构成所有请求稳定降到 1.85 秒的证据。代次 1 限流等待仅 7ms，HTTP 却耗时 4924ms，SDK 首字节时间 4909ms，总起播 6728ms，说明接口首字节等待本身也是秒级波动来源。代次 6 在先前请求已消耗窗口后仍等待 1752ms，属于保留频率限制后的剩余等待。不能再把所有慢起播都归因于限流，也不能宣称此次改动消除了接口响应或播放器缓冲耗时。

测试期间还记录一次切章中的非终止 play/idle 状态错误（5400102），同一代次随后进入 playing；本轮未调整 AVPlayer 状态机，不将该记录描述为无错误的全链路验证。未执行本轮音频导出或专项账号登录实机验证。

## 快速选章与播放器回调隔离（2026-10-14）

用户继续切章后，17:46:57～17:47:39 的六次完整网络起播为 3271、3539、3090、2617、4895、3459ms；另一次被下一次点击打断，不作为完整样本。后台解析在 17:47:23.042 消耗书源额度，前台于 17:47:23.600 进入解析后仍等待 2429ms。优先级只能调整待发任务，不能收回已经消耗的限流额度。另有一次旧 prepared 回调与新 reset 交错，发生 play/idle 5400102，随后恢复。

AudioService 现在将音源归属代次与播放请求代次分开：切章先使旧音源失效，实际装载新音源时才绑定新代次；状态回调还需与 AVPlayer 当前状态一致。旧准备、进度、缓冲和错误回调在重置/解析期间不再改写新任务；准备/播放失败回调保留原代次，异步申请媒体会话及后台资格后再次检查音源归属和合法播放状态。异步文件打开或取元数据结束时也检查任务是否仍有效。朗读抢占保留已装载音源的暂停续播能力。

正常播放的预加载改为稳定播放 8 秒后启动；切章、重新缓冲、释放和清理时取消延迟任务，缓冲结束重新计时。暂停时继续保留原有限缓存队列，预加载数量、完整文件复用、下载与书源 concurrentRate 不变。因此连续选章期间较少提前占用额度，但稳定播放后已经发出的后台请求仍可能使之后的点击等待，不能承诺消除所有限流。新增 prepare-call、avsession-ready、background-ready、player-play 计时，分别定位媒体准备与起播前置操作，不记录媒体地址或凭据。

主机验证：51 项播放控制回归通过，新增覆盖旧 prepared/进度/错误在 reset 期间到达、后台资格等待中切章、过期状态事件、正确装载新音源后的正常起播，以及 8 秒稳定窗口和定时器取消；缓存/预加载和音频来源身份回归通过。平台事件为模拟实现，实机耗时须使用新安装版本重新采样。

Release IDE 增量 debug 构建成功（53.920 秒），HAP 元数据 apiReleaseType=Release、min API=20、target API=26；已覆盖安装手机 62T0225B13006276 并通过 start_app 启动，当前进程 62919。此处只确认构建、安装与启动，尚未采集该版本的实机切章起播样本。

随后手机进程 62919 的 18:02:57～18:03:12 日志记录四次完整网络起播，分别为 1720、1417、3921、1528ms。对应书源限流等待 0、5、2024、0ms，HTTP 125、138、145、120ms，prepare() 调用 978、1124、1131、1226ms，play() 调用 565、68、586、77ms；媒体会话为 0～1ms，后台资格申请为 5～7ms。无明显限流的三次为 1.42～1.72 秒；3.92 秒样本受到前一手动章节已发请求的剩余 3 秒窗口约束。另一次准备中被切章打断，不记作完整起播；首个完整文件缓存起播 708ms，不计入网络样本。连续选章期间没有后台解析抢先发送，预加载在用户 18:03:14 暂停时按原策略启动。本批未记录 play/idle 5400102；不据此承诺所有书源均达到 1.85 秒。

本轮已读取 [ArkTS 语法规范](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md) 及其规则参考、[ArkUI V2 观察指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/02-state-management/v2/arkts-new-observedV2-and-trace.md)、[hilog 技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hilog/SKILL.md) 和 references/hilog.md；MCP 静态检查仍提示 LSP 未初始化，使用已验证的 Release IDE CLI 编译。

### 漫画网页等待修复（2026-10-15）

上游提交 `67e5f2dc99b4fb62fe714b45d7d6acc56e7afad2` 修正 WebBookFetchRuntime 将网页等待次数截断为 20 次的问题；现在尊重请求的等待次数（上限 120），同时保留请求总超时。等待条件未满足时显式失败，不再将初始 HTML 冒充成功正文。通过 sync-light-source.cjs 同步；test-comic-web-wait.cjs 覆盖延迟出现、条件不满足和硬超时。
公共封面解密扩展已合入独立仓库 `main`，精确提交见 `third_party/light-source/upstream.json`。同步种子包含 `SourceCoverLoader.ts`；宿主只负责加载调度、缓存和 ArkUI 显示。不得直接修改同步生成的解密文件，网站密钥只保存在用户导入定义中。
