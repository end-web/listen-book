# 可选 AI 模型包

“我的 → 模型管理”统一展示漫画图片插件、漫画着色、AI 字幕、情感音色和声桥插件。标题行沿用名称、说明、文件夹导入和卸载入口。情感音色支持八合一总包或原始 ZIP，分组提供统一启停和全部删除，每个模型也可独立安装、启停、替换与卸载；音色管理统一提供排序、试听和人物配音。着色使用 `.jtmodel`，字幕使用配套 ZIP，声桥使用 `.jtplugin`。漫画图片插件详见 [漫画图片插件](COMIC_IMAGE_PLUGINS.md)。

| 资源包 | 文件 | 权重原始大小 |
| --- | --- | --- |
| 漫画着色 | `artifacts/model-packs/v1/Jianting-comic-color-v1.jtmodel` | 176.25 MiB |
| AI 字幕 | `artifacts/model-packs/v1/Jianting-audio-subtitle-v1.zip` | 422.10 MiB |

漫画包含通用 CPU 与横竖屏 NNRT 模型，字幕包含语音、词表和标点模型；这些权重均不随主包安装。漫画翻译语言包仍沿用原有首次使用时按需下载，运行资源暂保留在主包。普通超分、书源、阅读和播放不依赖可选模型。

## 情感音色

支持 `matcha-zh-vivian-emo.zip`、`matcha-zh-unclefu-emo.zip`、`matcha-zh-m04-emo.zip`、`matcha-zh-m03-emo.zip`、`matcha-zh-m01-emo.zip`、`matcha-zh-f03-emo.zip`、`matcha-zh-f02-emo.zip`、`matcha-zh-f01-emo.zip`。每包约 119 MiB，全部展开约 1111 MiB。界面名称依次为薇薇安情感、福叔情感、温润公子情感、醇厚大叔情感、深夜讲者情感、冷艳御姐情感、软萌少女情感、温柔邻姐情感。包内 `tts.json` 按 UTF-8 / GB18030 读取，显示名称使用中文资源。

在“我的 → 模型管理 → 情感音色”点击文件夹，选择 `情感音色-八合一.zip` 即可一次导入全部 8 个音色，也可多选原始单音色 ZIP。总包交付位置为 `D:\QQ\情感音色-八合一.zip`，包内根目录直接包含八个 `matcha-zh-*-emo` 模型目录。系统解压后逐个写入 `filesDir/matcha_models/<modelId>`。情感音色分组默认收起，点击标题展开查看；导入完成后沿用自动展开流程。

分组总开关统一启用或禁用全部已安装音色；存在启用音色时总开关点亮。分组垃圾桶确认后删除全部情感音色及模型文件。每项继续支持独立启停、替换与卸载，其他模型继续保留。关闭模型后，该音色在音色管理及人物配音候选中隐藏；开启后恢复展示。导入完成后进入音色管理，选择音色试听，并用于阅读器朗读及多角色配音。

每个包包含单音色 Matcha 声学模型、Vocos 声码器、词典、词表和文本规整规则。合成复用项目的 sherpa-onnx 1.13.3，输出 22.05 kHz PCM，由现有播放器处理倍速和进度。后台 Worker 依次处理朗读与预读片段，按最近使用顺序保留三个音色模型；旁白与人物切换时优先复用，加载第四个音色时释放最早使用的 Worker。停止朗读或变更模型时，既有释放入口统一关闭已缓存的 Worker。“情感”沿用包内音色名称，模型公开输入为文本、长度、噪声尺度和语速尺度，音色效果以实际试听为准。

本地音色预读以约 15 秒实际播放时长为目标，2.6 倍速对应约 39 秒原速音频。预读仅累计已生成 PCM 的真实时长，在途任务数沿用合成配置，后台合成继续顺序执行。多角色模式起播先识别当前播放位置前方约半章，每批对白确认后立即推进音频合成；起播范围识别与首批约 15 秒音频准备完成后播放。后台优先补齐当前章剩余对白，随后按合成配置逐章串行预识别后续章节，默认提前 3 章，可设置 1–10 章；关闭后只识别当前章。已有角色复用有效音色，新人物提前选声，更远章节只准备正文和角色结果，换章后继续补齐范围。当前章余下片段已按序入队后，下一章音频接在队尾，章尾与章首共享播放时长目标。进度跳转沿用按正文位置和音色复用音频的流程，保留范围跟随已生成音频时长确定。

实现依据：在线 [ArkTS 检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)、[类声明指南](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/docs/ArkTS-Language-Guide/02-Basic-Syntax/classes.md)、[ArkUI 开发技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)、[编译修复技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-syntax-checker/SKILL.md)，以及项目已安装的 `sherpa_onnx` Matcha 接口。

## 漫画加密包

`.jtmodel` 内部是有界 ZIP 容器，只有清单和许可证为明文；模型以 4 MiB 明文块分别使用 AES-256-GCM 加密，条目为 `12 字节随机 nonce + 密文 + 16 字节认证标签`。清单格式 2 包含 `id`、`chunkBytes`、`cipher` 和发行 `keyId`；AAD 为 `JiantingModelPack/v2/{id}/{asset.name}/{index}`，绑定模型与块序号，拒绝篡改和跨文件替换。字幕继续使用格式 1 的普通 ZIP。

用户无需密码，只在简听中导入即可使用。此方案防止直接解压获得可运行模型，不是不可破解的 DRM：离线应用需要解密，逆向、注入或读取已安装模型仍可能提取权重。不增加账号、在线授权或模型下载服务。

发行密钥在本机 `signing/model-pack.key`，不进入 Git、清单、公开源码或日志。首次生成漫画包时创建，后续打包与构建复用；请安全备份并在换机后恢复，不能随意重新生成。密钥遗失时，已有包无法继续用同一密钥构建。CMake 通过 `scripts/model_pack_key.py` 将掩码数据生成到本机原生构建目录，编译成双架构 `libmodel_pack_crypto.so`；ArkTS 用系统 CryptoFramework 解密，结束/失败清除系统密钥和临时密钥缓冲区。GCM 与密钥清理接口在安装 SDK 中为 API 9，满足最低 API 20。

## 安装与兼容

沿用 `filesDir/comic_colorizer` 和 `filesDir/subtitle_models/824c678e9b80f301110e3ea8cee9819a7994c049`。旧版完整模型可直接复用，缺失文件显示未完整安装。漫画不再从内置资源展开，也不提供远程下载回退；删除后需重新导入。旧版 `.disabled` 不再决定外置模型可用性。

导入只接受 `AiModelPack.ets` 固定版本、尺寸与 SHA256 白名单。复用 `EpubArchive` 有界目录/CRC 读取，逐块认证解密、处理短写并累计 SHA256，不整体展开至内存，不用条目名作为输出路径。导入前预留完整新模型加 64 MiB。选中文件后阻止新推理，取消并等待对应功能释放在途任务。

新文件写入 `.importing`，全部通过校验并同步落盘后才交换目录；原目录先改名 `.previous`。失败、取消或校验错误保留旧模型；重启恢复未完成交换并清理残留。删除只处理对应模型和交换目录，保留用户书籍、原图、音频、进度与字幕缓存。

## 准备和构建

```cmd
python scripts\prepare-comic-ai.py --externalize
python scripts\prepare-comic-ai.py
python scripts\prepare-subtitle-assets.py
```

第一次从旧 HAR 切换时，`--externalize` 先生成并完整验证漫画加密包，再原子移除 HAR 模型权重、保留其他文件并更新散列记录；旧明文漫画 ZIP 在加密包验证后移除。后续引擎重建同样导出加密包再移除权重，不会重新内置。`assetDelivery` 为 `encrypted-comic-model-pack-v2`。已有匹配 HAR 直接复用，无需重复拉取引擎。

也可运行 `python scripts\ai_model_packs.py --comic` 单独准备/校验加密包。Python 需要 `cryptography`。许可证随包 `LICENSE.txt` 与应用保留，校验清单在同目录 `SHA256SUMS.txt`，对外分发加密包即可，不能分发发行密钥。发布检查拒绝主包中的 `.ms`、`.onnx`、`.gguf` 权重，并要求双架构解密桥、Release SDK、最低 API 20 / 目标 API 26。

## 验证

```cmd
node scripts\test-ai-model-packs.cjs
node scripts\test-ai-model-packs.cjs --release-pack
node scripts\test-comic-colorization.cjs
```

主机回归使用实际 ArkTS 导入服务、解密辅助类与 ZIP 解析器，模拟系统文件与 CryptoFramework，覆盖普通 ZIP、加密导入、短写、篡改、错误密钥、跨模型替换、明文漫画包拒绝、取消、空间不足、回滚、中断恢复和删除隔离。`--release-pack` 额外用本机发行密钥验证 Python 生成的真实三份模型包，临时明文结束后删除。2026-11-11 共 13 项通过，漫画宿主回归通过。主机验证不等于系统 CryptoFramework、系统选择器及真机推理验证。

此前 VYG-AL00 已完成的字幕 ZIP 导入/取消、覆盖更新和 GGUF 保留仍为独立既有验证，本轮漫画加密包尚未做真机导入和推理。未验证平板、折叠屏、PC 或手表。

2026-11-11 本轮版本已以相同调试签名、`product=default` / `buildMode=debug` 覆盖安装并启动至 VYG-AL00。实机模型管理页可正常显示三张卡片，漫画显示已安装 176 MiB、重新导入和删除入口，字幕显示已安装 422 MiB，原有 GGUF 保留。未执行漫画加密包重新导入和推理。UI 自动验证工具缺少服务环境配置，改用 HDC UI 树确认页面状态，未更改设备持久化测试参数。

本轮 Release SDK 26.0.0.105 构建与发布检查通过：1.1.2 / 1012001，最低 API 20、目标 API 26，双架构解密桥、零模型权重、45 张桌面图标图层及混淆协议检查通过。主包由 226,142,132 字节（215.67 MiB）降至 55,280,803 字节（52.72 MiB），减少 162.95 MiB / 75.55%；漫画包为 184,828,478 字节（176.27 MiB）。字幕 48 项回归通过。ETS 检查工具返回 LSP 未初始化，未记为独立静态检查通过；MCP 构建已有批处理递归失败记录，本轮使用相同 Release IDE 的 Node/ohpm/Hvigor CLI（`--no-daemon`），未更改本机签名配置。

发布检查还核对双架构库的发行密钥标识，并拒绝编译器把密钥掩码 XOR 折叠成原始密钥常量；原生生成头使用 volatile 读取避免该优化。此检查不改变离线应用仍可能被逆向提取的保护边界。

实现参考在线 [ArkTS 语法约束](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-native-flow/references/lang-syntax/SKILL.md)、[ArkUI 检索指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-knowledge-retriever/SKILL.md)和[构建指导](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/04-tools/deveco/deveco-studio-hvigor/SKILL.md)。接口版本以安装 Release SDK 声明复核。
