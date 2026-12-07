# AI 多角色朗读

“已识别书籍”按角色记录最近保存时间倒序展示，最新识别、重新识别或调整配音的书籍排在顶部。排序使用现有角色文件的修改时间，并沿用保存后的更新通知刷新列表。

入口为阅读器菜单 → 角色配音，或“我的 → 阅听设置 → 多角色朗读”。设置首页在启用开关旁提供圆形感叹号，点击查看识别方式、正文发送范围和按书保存的说明；模型名称可进入既有 AI 配置页。下方展示已识别书籍及角色数量，点击书籍进入保存的旁白、默认对白和人物音色分配，可继续编辑、试听和保存。书籍右侧常驻删除图标，点击后清除该书的角色识别记录与音色分配，书架原书继续保留；后续多角色朗读时重新识别。页面底部仅保留识别进行中与错误状态。阅读器入口直接展示本书配音面板。启用状态全局保存，角色与音色按书保存；新保存的角色文件包含书名，旧记录从现有书籍资料读取书名。

书籍列表沿用 ArkUI V2、`ListDataSource` 与书籍 ID 稳定键，说明通过当前 UIContext 弹出。实现参考已读取的在线 [ArkTS 类声明](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/02-Basic-Syntax/classes.md)、[LazyForEach 指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/09-rendering/arkts-rendering-control-lazyforeach.md)及[弹窗指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/08-dialog-menu/dialog/arkts-fixed-style-dialogs.md)。书籍条目采用紧凑布局，打开书籍与删除按钮分别处理点击。

## 识别与播放

DeepSeek 配置提供“关闭 / 低 / 高 / 最高”思考强度 Tab，按配置保存，默认高强度；聊天、阅读分析与角色配音共用所选强度。生成请求等待时限为 5 分钟，模型目录请求沿用 60 秒。角色识别与人物重新选声直接使用各自的 JSON 提示词。参数依据 [DeepSeek 思考模式](https://api-docs.deepseek.com/guides/thinking_mode/)中的 `reasoning_effort`：`none`、`low`、`high`、`max`。

角色编辑页通过当前页面的 `ProfileMenuDestination.onBackRequested` 处理侧滑与系统返回，先结束当前编辑并回到本书角色列表；左上角返回与取消使用同一退出编辑动作，再次返回进入书籍列表。编辑区采用紧凑间距，人物性别与听感年龄上下排列，每行左侧标签、右侧选择框，音色列表持续延伸至底部安全区。“试听”和“使用这个音色”悬浮在透明容器中，列表内部保留按钮避让；试听示例继续用于语音合成，页面直接展示音色选择。返回事件依据已读取的在线 [NavDestination 返回处理](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/07-navigation/navigation/ts-basic-components-navdestination.md)。

1. `ReaderDialogueHighlighter` 按阅读设置中的引号确定对白原文的 UTF-16 范围。
2. `RoleSpeechPlanner` 将相邻对白组成窗口，每窗最多 12 段，窗口跨度以 6000 字为界，并带入前后各 1200 字上下文。当前章按正文中点分开识别窗口，跨中点的完整对白随起点归入前半章。
3. `RoleAiService` 向已配置的 AI 服务发送上下文、各段对白原文、编号与范围、本书已有角色资料，以及已启用音色的选声资料。音色目录使用 `[id, description, gender, ages, usedCount, preferred]` 紧凑格式；`ages` 为音色适用听感年龄数组，`usedCount` 是本书其他人物已使用该音色的数量。请求仅携带选声资料，连接凭据留在本机。服务返回对白编号、人物名、结构化性别与听感年龄、人物特征和音色 ID，原文继续由应用保管。
4. AI 按原文中的性别、听感年龄、声线和语气匹配可用音色，匹配程度相当时优先使用数量较少的声音，并在本批新增人物间分配有区分的声音。`RoleVoiceMetadata` 为 45 个声桥音色提供明确性别，为上游已有明确描述的声音提供适用年龄与声线资料；其他导入音色沿用名称、分组中的已有说明，并支持手动补充结构化资料。`RoleVoiceMatcher` 为新人物先筛性别，再筛年龄，随后采用 AI 的声线建议。同档建议越出候选范围时，依据其他人物的音色使用数量与现有优先候选选声。`RoleSpeechService` 为新人物保存匹配结果，已有可用音色按书持续复用，手动选择优先；后续人物资料补全与音色绑定分别处理。人物身份或音色匹配依据待确认时使用默认对白音色。
5. 起播先识别从当前播放位置起约半章正文涉及的对白，边界沿用完整识别窗口；从章首播放时先完成前半章。每批识别完成后立即推进已确认片段的语音合成，Matcha 本地音色继续准备约 15 秒实际可播音频，首批就绪后进入播放。当前章剩余对白在后台串行补齐，段间只等待即将朗读的对白；完成当前播放位置之后的识别后，再按合成配置逐章串行预识别后续章节，默认提前 3 章，可调整为 1–10 章，关闭后只识别当前章。新人物提前选声，已有角色沿用可用绑定，结果逐批保存到本书章节记录。下一章音频按实际角色音色准备，换章复用正文、分段、已保存角色结果与已有音频任务；旁白、章节标题、字符位置和阅读进度沿用现有流程。

播放页仅在当前播放实际等待 AI 识别时显示“AI 正在识别角色，识别时间较长，请稍候…”。单角色继续展示原正文读取与语音准备提示；后台识别期间按播放或语音合成的实际状态展示。后半章能否在播放抵达前完成，取决于 AI 请求耗时及当前倍速下的播放时长。

正文片段会发送至用户已配置的 AI 服务。人物识别需要网络；发声可选系统音色、Matcha 本地音色、声桥插件或已配置的 HTTP 音色。Matcha 和声桥在模型管理中独立维护，8 个 Matcha 音色均使用中文名称，包含深夜讲者。已安装且启用的模型同时作为人物配音候选；关闭模型后隐藏对应候选，开启后恢复。

正常出声后的暂停保留当前音频、播放位置、当前章与下一章预合成队列及角色识别结果。PCM 输出调用 AudioRenderer 暂停与启动，系统 PCM 和高倍速音频沿用 AVPlayer 暂停与播放；继续朗读复用当前请求，从保留的声音位置接着播放，约半章识别和首批音频准备仅用于重新起读。当前片段播放完毕后，继续消费已有队列。换书、章节重载、手动跳转、修改音色与合成配置沿用播放会话取消机制，按目标内容和配置重新准备。

每书人物、音色及章节对白归属共同持久保存于现有 `book-*.json`，章节以原始章节地址标识。翻页续听、回听及重新打开时恢复已完成的对白结果，全新对白按窗口完成起播范围后开播，剩余范围继续后台识别；人物音色沿用当前绑定。原本的设置通过文件内的 bookId 读取，已有绑定继续复用，章节识别结果持续保存。

暂停与继续使用已安装 SDK 声明中的 `AudioRenderer.pause()/start()` 和 `AVPlayer.pause()/play()`，串行提交音频控制操作，保留现有片段完成回调。实现参考已读取的在线 [AVPlayer 播放技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/sdk/hmos-one-sdk-skill/hmos-sdk-basic-skill/media-kit/hmos-media-kit-playback/SUB_SKILL.md)及 [ArkTS 异步指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/04-Concurrency/async-concurrency-overview.md)。

2026-11-29 暂停续播修改：四个 ETS 文件静态检查零错误，Release SDK 26.0.0.105 下的 Debug HAP 构建成功。已覆盖安装并启动 HUAWEI Mate 80，保留现有应用数据；实际暂停续播听感仍待实机试听确认。

角色面板在本书标题下并排显示“重新识别”和“试听”，按钮采用主题浅色背景及 36vp 高度。启用卡片、书籍列表和角色条目收紧纵向间距。“重新识别”按本书当前朗读位置或保存的阅读位置准备章节，清除并保存本章对白识别状态，连续分析全部对白窗口。暂停时也可发起整章识别；原先正在朗读时，识别完成后从原位置续读。有效音色绑定、手动人物性别与年龄继续保留，识别错误紧随按钮展示。

删除、启停或重新导入音色后，同步清除所涉及音色的临时失败记录，刷新角色候选目录，并通过既有暂停与续读流程释放当前语音和下一章预合成任务。声桥包导入、卸载及启停同步清除声桥音色的失败记录。服务端明确报告音色失效时才记录 5 分钟停用；网络、限流及其他合成错误沿用对应错误提示与重试流程。

人物绑定的音色被删除、停用或进入播放服务现有的失效时段后，后续对白与预取会重新分析对应窗口。AI 结合原文、人物性别与特征从当前可用目录重新选声，结果保存为 AI 配音；仍可用的手动绑定继续保留。候选目录复用播放服务现有的失效记录，AI 重新配音入口也使用同一目录。原本主动选择默认对白声音的人物继续沿用默认设置。

打开本书角色配音时只加载已保存的人物、对白归属与音色绑定。书内入口与设置入口按书籍 ID 共用结果，正在朗读的书籍复用播放服务角色实例，其他书籍读取保存记录；再次进入和保存通知刷新均执行读取。点击“重新识别”才按当前进度分析整章，点击人物编辑页的“AI 重新配音”才主动匹配该人物音色。播放及预识别继续按需处理失效人物音色，旁白和默认对白沿用现有播放选声流程。页面分别显示章节准备、AI 识别、试听准备和配音保存状态。

设置入口的“重新识别”和“试听”按所选书籍工作：当前朗读书籍复用已加载正文，其他书籍按保存的阅读位置加载章节，复用正文缓存、阅读替换与角色存储。识别结果写入同一本书的角色记录；试听使用该章节片段及已有音色分配。处理进度与错误提示紧随操作按钮展示。

角色识别、自动重新选声和手动配音保存成功后，`RoleSpeechService` 发布按书籍 ID 区分的更新通知，已挂载的角色面板读取最新记录；阅读器面板再次展开时也刷新记录。人物行以稳定角色 ID 定位，直接读取 V2 状态中的姓名、音色、性别与年龄，显示和点击编辑均使用当前绑定。下一章预识别同时检查对白完成状态和人物音色可用性，失效音色重新匹配后保存。状态刷新方式参考已读取的在线 [ArkUI Builder 参数与状态规则](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/references/knowledges/18-arkts-rules/arkts-ui-extension.md)。

本地情感音色在角色识别期间同步准备实际朗读音频。最近三个音色的模型持续复用，预读按已生成的 PCM 时长累计，目标约为 15 秒实际播放量。倍速提升时相应增加原速音频准备量，在途任务数沿用合成配置。当前章剩余片段按顺序进入合成队列后，下一章章首任务可以接在队尾，章尾与章首共用同一播放时长目标。下一章正文准备与角色预识别分别执行。换章时等待正文和起播范围就绪，复用已完成的对白归属、音色及音频任务。当前章余下对白处理完成后，继续补齐设定的预识别章数。

合成配置中的“AI 多章预识别”默认开启，“提前识别章数”范围为 1–10、默认 3，点击“保存并应用”后写入现有朗读设置。章数表示当前章之后的章节数量，已完成且音色有效的识别窗口直接复用；关闭开关保留已有角色结果，后续 AI 请求随当前播放章节发起。识别按章节顺序执行，音频继续准备当前章及紧邻下一章。章数增加会提前发送更多正文至已配置的 AI 服务。

多章预识别沿用已读取的在线 [ArkTS 异步指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/04-Concurrency/async-concurrency-overview.md)与 [ArkUI V2 开发技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)，通过独立异步任务处理更远章节，设置面板继续使用 V2 本地状态。

2026-11-29 多章预识别：三个修改的 ETS 文件静态检查零错误，原有系统接口提示保留；使用 Release SDK 26.0.0.105 构建 Debug HAP 成功。本轮设备列表为空，实机安装、设置交互与真实多章连续朗读体验待设备连接后确认。

## 人物性别

2026-11-29 前期记录：当时的打开角色配音自动更新失效绑定流程完成三个 ETS 文件静态检查、Release SDK 26.0.0.105 Debug HAP 编译及 Mate 80 安装。实机《从前有座灵剑山》的 11 位人物已完成保存：10 位使用当前声桥音色，1 位因人物特征待确认而跟随默认声音；旁白与默认对白跟随当前朗读音色。人物编辑页实际显示已保存的“太子 → 阳光少年”。后续按用户确认改为进入页面只读取结果，重新识别与重新配音通过对应按钮触发。

人物性别以独立 `gender` 字段保存，取值为 `male`、`female`、`pending`。人物列表在姓名后显示性别与听感年龄，例如“楚风 · 男 · 青年”；旧资料分别显示“性别待确认”和“年龄待确认”，后续对白识别补齐。姓名和角色 ID 继续用于原有角色匹配。

人物音色编辑页提供性别选择，点击“使用这个音色”时与音色一并保存，取消编辑保留原资料。手动修正保存 `genderSource = manual`，后续识别和 AI 重新配音沿用该性别。AI 识别到明确性别后持续沿用，证据待补充的后续对白保留已有明确结果。

## 听感年龄与音色资料

人物 `age` 使用 `child`、`teen`、`young`、`middle`、`senior`、`pending`，对应儿童、少年、青年、中年、老年、待确认。识别依据当前外貌和声音描写，仙侠寿命等设定保留在人物描述。编辑页提供年龄选择，手动修正保存 `ageSource = manual`，后续识别与重新选声沿用。

新人物匹配先取同一明确性别的音色；该类目录为空时取性别待确认的声音。年龄优先取适用年龄精确命中的声音，随后为年龄待确认的声音，再按年龄档位距离选择。模型在该候选范围内的声线建议直接采用。人工音色绑定、已有可用自动绑定与主动选择的默认对白声音持续保留；后文识别补齐人物性别或年龄时保持已有声音，用户可通过“AI 重新配音”主动调整。原先依据待补充而沿用默认对白的 AI 角色，可在后续识别获得明确资料后选声。

音色管理每行提供“配音资料”编辑入口，可修改性别、多选适用年龄并填写声线说明。资料跟随音色目录保存；启停单项音色、重新导入同一 HTTP 音色和替换声桥包时沿用已保存的手动资料。音色年龄沿用明确资料，缺项显示待确认，可按实际听感修正。旁白和默认对白继续由用户直接选择。

## 重新匹配角色声音

打开具体人物的音色编辑页，点击“AI 重新配音”。AI 使用该人物所在的正文片段、已保存人物性别与特征和当前已启用音色重新选声，并参考其他人物的音色使用数量；编辑页展示性别、人物特征与建议音色，试听后点击“使用这个音色”保存。取消编辑保留原绑定。旁白与默认对白继续由用户选择。

旧版本的有效手动与自动绑定沿用，也可逐个人物重新匹配。旧角色尚无特征且当前章节缺少人物上下文时，页面提示先打开本书并朗读一段。重新配音采用独立 AI 请求，关闭面板或进入后台时取消该请求。新保存的绑定记录人物特征及 AI／手动选择来源，同一人物跨对白、跨章节沿用仍可用的已保存声音。

## 实现与验证记录

2026-12-07：现有诊断服务增加 AI 请求模型、思考强度、HTTP 状态、传输错误、结束原因与回复长度记录。人物音频已准备就绪时沿用播放按钮状态，实际流式等待继续由音频缓冲回调显示加载。两份 ETS 静态检查仅有警告，Debug HAP 构建成功并安装 Mate 80。DeepSeek 低强度思考的三批请求分别约 14 秒、9 秒、21 秒返回 HTTP 200，结束原因均为 stop；主动重新识别后面板仍显示 deepseek-v4-pro。先前自动切换原因仍待失败现场日志确认，人物切换时按钮的连续视觉效果仍待实机观察。

2026-11-29 并行准备：当前章按窗口连续识别至整章完成，每批完成后推进已确认音色的音频合成；本地首批约 15 秒音频就绪后开播。播放期间完整识别下一章，已有有效音色持续复用，章尾与章首音频按序准备，预读量采用已生成 PCM 的真实时长。五个 ETS 文件静态检查零错误，保留现有建议项；Release SDK 26.0.0.105 下的 Debug HAP 构建成功，已覆盖安装并启动 HUAWEI Mate 80。长时间连续朗读与跨章听感仍待实机试听。调度依据已读取的在线 [ArkTS 异步指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/04-Concurrency/async-concurrency-overview.md)和 [函数回调指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/02-Basic-Syntax/functions.md)。

2026-11-25：移除 CSI / MindSpore 本地角色模型服务、分词器、原生桥、模型卡片和配套词表，角色识别切换至现有 AI 对话接口。Release SDK 26.0.0.105 的 Debug HAP 构建成功；真实服务的角色识别效果和设备连续播放仍待验证。

2026-11-25 选声修正：以人物特征匹配替换顺序轮换选声，保存稳定角色绑定与选择来源，新增逐个人物“AI 重新配音”、试听与确认保存。五个相关 ArkTS 文件完成静态检查，结果为零错误及现有建议项；Release SDK 26.0.0.105 的 Debug 构建成功，已在 HUAWEI Mate 80 安装并启动。真实 AI 服务的音色匹配效果与实际章节听感仍待确认。

2026-11-27：新增人物性别字段、姓名后标签和编辑页手动修正，补充 30 个声桥音色的明确性别资料，并将本书音色使用数量加入 AI 选声请求。人物绑定音色被删除、停用或进入现有失效时段后，后续对白与预取重新识别并选声。七个相关 ETS 文件静态检查通过，保留现有建议项；Release SDK 26.0.0.105 的 Debug HAP 构建成功，已在 Mate 80 覆盖安装和启动，实机人物列表已显示姓名后的性别标签。旧人物先显示“性别待确认”，后续识别补齐。真实 AI 性别识别、手动修正保存、声音区分和失效音色自动重选的连续播放效果仍待确认。

实现参考已读取的在线 [ArkTS 语法指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[ArkUI V2 开发指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)及[编译修复指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)。

2026-11-27 听感年龄优化：人物年龄独立保存，姓名后展示年龄，编辑页支持手动修正；音色管理支持修改音色性别、多选适用年龄和填写声线说明。新增程序侧性别与年龄候选筛选，自动绑定随后文明确资料重新评估，手动人物资料与有效手动音色持续沿用。十一份相关 ETS 文件静态检查通过，保留现有建议项。修正编辑图标资源后，Release SDK 26.0.0.105 的 Debug HAP 构建成功，包内确认 Release 渠道、最低 API 20、目标 API 26，已覆盖安装并启动 Mate 80。用户正在朗读的《无敌天命》已保存七个人物的年龄字段：叶天命为男、少年，匹配阳光少年；安祈为女、少年，匹配清纯少女；赵修等证据较少的人物保留年龄待确认。手动修改后的重启保存、儿童与老年章节匹配及连续朗读听感仍待进一步实机确认。

音色资料参考已读取的声桥上游 `entry/src/main/ets/model/voices.ets`，微软 Dragon HD Flash 和 MAI 音色性别依据 [Microsoft Speech 官方音色列表](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/language-support?tabs=tts)。
