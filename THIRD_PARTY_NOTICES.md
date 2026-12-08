# 第三方软件声明

## 简简 Rive 陪伴角色

- 深棕色小猫取自 metamom_mama 的 Sleepy Cat - Falling Asleep Loop，来源：https://rive.app/marketplace/25457-47508-sleepy-cat-falling-asleep-loop/ ，采用 CC BY 4.0。
- 保留原作深棕毛色、黄绿眼睛、粉色鼻尖与浅色胡须，深浅主题共用此配色。
- `cat.riv` 保留猫咪骨骼、动画与 `cat_controller`，将白色背景填充透明度调整为零，保留画板几何与交互区域；页面触摸与拖动连接 `is_hovering`，轻点和拖动开始连接 `tap_wake`。Canvas 为猫咪、尾巴和睡眠符号保留完整显示范围，聊天头像由同一猫咪导出、裁切和缩放。
- 动画运行时采用 Rive 的 `@rive-app/canvas` 2.55.1（MIT），`rive.js` 与 `rive.wasm` 随应用离线打包。
- 署名、来源、素材许可和运行时许可随 HAP 保存在 `rawfile/jianjian/NOTICE.txt`、`LICENSE.cat.txt` 与 `LICENSE.rive.txt`。

## Rust 标准库与 HTML 实体数据

- 原生计算库静态链接 Rust 1.100.0 标准库。Rust 采用 MIT / Apache-2.0 双重许可；标准库与编译器运行库的第三方声明及对应许可随 HAP 保存在 `rawfile/third_party/rust/`。
- HTML 命名字符引用来自 WHATWG HTML 的 `https://html.spec.whatwg.org/entities.json`，已转换为 Rust UTF-16 表。WHATWG 署名、CC BY 4.0 协议入口和转换说明位于 `rawfile/third_party/whatwg/NOTICE.txt`。

## Loading UI Infinity

- 全局加载指示器参考 Loading UI 的 Infinity 组件，来源为 https://www.loading-ui.com/docs/components/infinity ，源码入口为 https://loading-ui.com/r/infinity.json ，上游仓库为 https://github.com/turbostarter/loading-ui 。
- Copyright (c) 2026 Bartosz Zagrodzki，MIT License。原版路径、线段比例和两秒循环节奏由 ArkUI V2 原生组件呈现，颜色绑定应用主题色。
- 完整许可随应用保存在 `entry/src/main/resources/rawfile/third_party/loading_ui/LICENSE.txt`。

## 漫画图片插件

- 图片插件 ABI 参考 Koma： https://github.com/honjow/Koma/blob/master/docs/image-processing-plugin-abi.md 。本地宿主与后台 Worker 在本项目实现。
- 漫画水印清理与包子漫画横幅去除的外部算法来自 https://github.com/honjow/koma-sources/tree/master/image-rules/plugins ，由用户以独立 `.jtplugin` 文件导入。应用包仅包含宿主。上游资源授权以原作者声明为准，公开分发算法包前取得作者明确授权。

## sherpa-onnx 运行时附带许可

- 音频字幕继续使用 sherpa-onnx 官方 HarmonyOS HAR 1.13.3，Apache-2.0；其 ONNX Runtime 许可及第三方声明保存在 `rawfile/audio_subtitles/`。
- HAR 附带的 piper-phonemize、uni-algo、eSpeak NG 和 ucd-tools 许可继续保留在 `rawfile/third_party/offline_tts/`，该目录仅用于运行时许可。Piper 超文、小雅及 Kokoro 的本地模型功能与专属 bzip2 解包库已移除。

## Petrel 删除消散效果

- 上游：https://github.com/miramira8295/Petrel ，固定提交 `ed218f4559cf083b51b08c5bf0bb27ea6215cbb9`，作者 miramira8295 与 Petrel contributors，Apache-2.0。
- `RecordDissolveEffect.ets` 与 `entry/src/main/cpp/record_dissolve/` 改编上游 `ShatterCanvasFallback.ets`、`shatter_renderer.cpp/.h`、`shatter_geometry.h`、`shatter_shaders.h`。保留随机切块、波前、运动和淡出算法，使用 ArkUI V2 单行截图、后台像素准备、NativeVSync 与 OpenGL ES 3 实例化绘制。修改包括独立 NAPI 模块、颗粒预算、截图/渲染超时、轻量淡出回退、自动高度书卡、屏内批量删除、窗口变化/离页清理及每次完成时的绘制耗时汇总。
- 完整许可证随 HAP 保存在 `rawfile/third_party/petrel/LICENSE.txt`，来源与修改说明见同目录 `NOTICE.txt`。

## CBA / ACE 漫画解码

- 算法来源：https://github.com/droe/acefile ，固定提交 `11ed076ae19e8228148731cfbc05f019a395b3b9`。
- Copyright (c) 2017-2026, Daniel Roethlisberger and contributors，BSD-2-Clause。
- `entry/src/main/cpp/ace/` 为 BitStream、Huffman、LZ77、DELTA、EXE、SOUND、PIC 算法的有界 C++ 移植，增加应用容器校验、固定输出路径及容量/时限控制；应用不含 Python 运行时。
- 完整许可证保留于该目录 `LICENSE`，同时随 HAP 保存在 `rawfile/third_party/acefile/LICENSE.txt`。

## 有声书端侧字幕

- 成语边界保护词库使用 [pwxcoo/chinese-xinhua](https://github.com/pwxcoo/chinese-xinhua) 的成语词条，MIT 许可，固定提交 `fe6d6c2e8baa82187f4c96bbe042e43f96c05666`；仅提取并去重 30,345 条中文成语，不含释义。来源、转换方式、SHA256 和许可全文随应用保存在 `rawfile/audio_subtitles/IDIOMS-NOTICE.txt`、`LICENSE.idioms.txt`。

- CT-Transformer 中英文标点恢复 int8 模型（FunASR / sherpa-onnx，Apache-2.0），随包内置约 72 MiB；官方发布版本 `2024-04-12-int8`。来源、模型 SHA256 与许可全文见 `rawfile/audio_subtitles/PUNCTUATION-NOTICE.txt`、`LICENSE.punctuation.txt`。

- sherpa-onnx 官方 HarmonyOS HAR 1.13.3：Apache-2.0，来源 https://github.com/k2-fsa/sherpa-onnx/tree/v1.13.3/harmony-os 。HAR 内 ONNX Runtime 库版本字符串为 1.16.3，许可证 MIT。
- 中文 Zipformer CTC int8 模型由 csukuangfj 发布，Apache-2.0；固定版本 `824c678e9b80f301110e3ea8cee9819a7994c049`，来源 https://huggingface.co/csukuangfj/sherpa-onnx-zipformer-ctc-zh-int8-2025-07-03 。模型按需下载且校验 SHA256，不随 HAP 打包。
- 下载使用作者的[魔搭同款模型](https://modelscope.cn/models/csukuangfj/sherpa-onnx-zipformer-ctc-zh-int8-2025-07-03)，固定版本 `ec0ba42ddef79fe0bd20c3563f14368f48e69a2c`，权重及词表 SHA256 与上述版本一致。许可全文、ONNX Runtime 第三方声明、模型卡和来源随 HAP 保存在 `rawfile/audio_subtitles/`。

## 简听一语古诗词数据

- 内置 1365 条古诗词摘句，其中新增 1000 条选自 [chinese-poetry](https://github.com/chinese-poetry/chinese-poetry) 的 `宋词/宋词三百首.json`，按原文去重并保留作者、词牌，以首句补充标题；不包含现代译文或赏析。
- 数据集许可证：MIT，Copyright (c) 2016 JackeyGao。
- 来源、源文件 SHA256 与许可全文随应用保存在 `rawfile/poetry/NOTICE.txt` 和 `LICENSE.chinese-poetry.txt`。运行时纯本地展示。

## Harmony Book AI Engine

- 上游：https://github.com/wip3l/harmony-book-ai-engine ，固定提交 `e9040be8bf567ea67c0fef874c21f2dd72ef8586`，包名 `@legado/aiengine`，版本 1.0.0。
- 许可证：GPL-3.0。通过独立 HAR 子包提供漫画本地着色，主工程不复制引擎源码。包构建补充公开 Worker 入口的导出声明；当前固定版本已包含 CPU FP16 校验失败后的 FP32 复核及性能修订，不再重复应用旧版宿主补丁。集成标记与固定版本见 `scripts/comic-ai-package.json`，准备流程见 `scripts/prepare-comic-ai.py`。
- AlacGAN / Manga-Colorizer 模型沿用上游 MIT 声明；HAR 内的 OpenCC 字典使用 Apache-2.0。完整资源来源、散列及许可证随 HAR 保留。
- 引擎 LICENSE、NOTICE、THIRD_PARTY_NOTICES 随应用保存在 `rawfile/comic_ai_engine/`；准备脚本与版本清单见 `scripts/prepare-comic-ai.py` 和 `scripts/comic-ai-package.json`。

## 漫画端侧翻译

- 基础模型：Helsinki-NLP 的 `opus-mt-zh-en`、`opus-mt-en-zh`、`opus-mt-ja-en`、`opus-mt-ko-en`，作者为 University of Helsinki Language Technology Research Group。各模型许可证及来源见随包的 `comic_offline/NOTICE.txt`。
- ONNX 转换与量化来自 Xenova 对应模型，固定 ModelScope 镜像版本和 SHA256 见 `scripts/comic-offline-assets.json`；应用未再训练权重，日/韩译中文使用英文中转。
- Marian 分词及生成语义参考 Transformers.js 2.17.2（Apache-2.0），由 Rust 实现。推理复用 sherpa_onnx 1.13.3 附带的 ONNX Runtime 1.16.3（MIT）；同版 C API 头文件位于 `entry/src/main/cpp/rust_bridge/onnxruntime/`。

声明与许可证随 HAP 保存在 `entry/src/main/resources/rawfile/comic_offline/NOTICE.txt`、`LICENSE`、`onnxruntime-LICENSE`、`onnxruntime-ThirdPartyNotices.txt`；当前原生运行库许可沿用 `audio_subtitles/` 的声明。运行库由既有 sherpa_onnx 依赖提供，开发模型可通过 `scripts/prepare-comic-offline.py --models` 保存到项目外目录。

## @devzeng/quickjs / ohos_quickjs

- 上游项目：https://github.com/hhtczengjing/ohos_quickjs
- 版本：0.1.0（包含本项目使用的受限执行与 HarmonyOS API 26 双 ABI 修改）
- 许可证：MIT
- 版权所有：Copyright (c) 2026 zengjing

许可全文见 `third_party/quickjs/quickjs/LICENSE`。本项目保留原模块的版权、许可和免责声明。

## QuickJS JavaScript Engine

- 上游项目：https://bellard.org/quickjs/
- 许可证：MIT
- 版权所有：Copyright (c) 2017-2021 Fabrice Bellard；Copyright (c) 2017-2021 Charlie Gordon

许可全文见 `third_party/quickjs/LICENSE-QUICKJS`。

## OpenHarmony / Huawei N-API 封装代码

QuickJS 模块中带有 Huawei Device Co., Ltd. 版权头的 N-API 封装文件依据 Apache License 2.0 使用；修改后的文件继续保留原版权和许可头。

Apache License 2.0 全文见 `third_party/quickjs/LICENSE-APACHE-2.0`。

## 许可边界

本页所列 QuickJS、CryptoJS、仓颉运行时和 LLVM libc++ 保留各自许可证。本应用已迁入轻页 GPL-3.0 书源引擎，组合应用分发需遵循相应 GPL 条款并提供对应源码；不能将包含该引擎的应用整体声明为 MIT。页面没有从轻页迁入。

## 独立书源内核与轻页应用辅助代码

- 内核上游：https://github.com/wip3l/harmony-book-source-engine ，本轮采用 2026-11-25 更新的 main 源码。
- 应用辅助代码上游：https://github.com/wip3l/qingye-reader ，本轮采用 2026-11-25 的 4.6.043 main 源码。
- 许可证：GPL-3.0，全文见 `third_party/light-source/LICENSE`。

迁入位置：`entry/src/main/ets/service/rulesource/light/upstream/`。原版权头保留；适配由 `scripts/sync-light-source.cjs` 生成，来源、逐文件归属及宿主补丁见 `third_party/light-source/upstream.json`，维护流程见 `docs/LIGHT_SOURCE_SYNC.md`。独立仓库 NOTICE 同时保留在 `third_party/light-source/NOTICE` 和应用资源中。脚本执行继续使用简听已有有界 QuickJS HAR。

脚本完成值解析器内置 Acorn 8.15.0（MIT，Copyright (C) 2012-2022 by various contributors，https://github.com/acornjs/acorn）。上游第三方声明及完整许可同步到 `third_party/light-source/THIRD_PARTY_NOTICES.md`、`THIRD_PARTY_LICENSES.txt`，并随应用保存在 `rawfile/third_party/light-source/`。

## 轻页 EPUB 精排核心

- 上游：https://github.com/wip3l/qingye-reader
- 固定提交：`c3dbe650bb078f94e93b9944d2429fa5258f9dda`
- 原文件：`entry/src/main/ets/core/book/EpubOriginalScript.ts`
- 迁入位置：`entry/src/main/ets/service/text/light/EpubOriginalScript.ets`
- 许可证：GPL-3.0，全文见 `third_party/light-source/LICENSE`

生成文件保留上游版权信息，宿主适配由 `scripts/light-epub-sync.cjs` 维护。独立版本及 SHA256 见 `third_party/light-source/epub-upstream.json`。只复用排版、分页和定位核心，现有页面与导入存储继续由简听维护。

同版辅助文件包括 `ReaderNightImage.ts`、`EpubOriginalFont.ts`，以及从 `EpubDuokanExtensions.ts` 提取的两个布局常量；逐文件来源与散列记录在上述清单。

## 声桥 shengqiao-hap

- 上游项目：https://github.com/zyt174/shengqiao-hap
- 适配版本：1.1.92
- 采用内容：华为音频容器提取与分片算法、音色目录、华为授权及合成协议、微软音色合成协议。
- 适配位置：`entry/src/main/ets/service/text/ShengqiaoPcm.ets`、`ShengqiaoTtsService.ets`；独立插件包由 `scripts/prepare-shengqiao-plugin.py` 生成。
- 上游仓库当前未附许可证文本，代码与素材归原作者所有，使用和分发范围以作者授权为准。

## CryptoJS

- 上游项目：https://github.com/brix/crypto-js
- 版本：4.2.0，仅包含 core、cipher-core、tripledes、mode-ecb 和 pad-nopadding
- 许可证：MIT
- 版权所有：Copyright (c) 2009-2013 Jeff Mott；Copyright (c) 2013-2016 Evan Vosberg

许可全文与固定版本信息见 `third_party/crypto-js/LICENSE` 和 `third_party/crypto-js/README.md`。仅在受限 QuickJS 中兼容用户导入书源的旧 DES／3DES 协议，不用于应用数据库、账号、Cookie 或传输加密。

运行时子集位于 `entry/src/main/ets/service/rulesource/LocalRuleLegacyCrypto.ets`，提供 DES/TripleDES 的 CBC/ECB 和显式密钥处理，继续遵循 QuickJS 的时间、内存和输出预算；不暴露模块加载、基于密码的密钥派生或原生随机数提供者。

## Cangjie runtime / standard library

- 官方项目：https://cangjie-lang.cn/ ，源码：https://gitcode.com/Cangjie/cangjie_runtime
- 版本：Cangjie 1.2.0 STS，Windows OHOS SDK 官方包，2026-09-22 发布
- 许可证：Apache-2.0 with Runtime Library Exception
- 版权所有：Copyright (c) Huawei Technologies Co., Ltd. 2025. All rights reserved.

旧规则引擎的历史源码及复现材料保留在 `third_party/rulecore/`，当前应用不再依赖或打包仓颉运行时、标准库、tokenizer 及 NAPI 绑定。历史许可全文见 `third_party/rulecore/licenses/CANGJIE-LICENSE`，官方第三方声明原件见同目录 `CANGJIE-Open_Source_Software_Notice.docx`；公共头文件继续保留上游版权和许可头。

## libsmb2

- 上游项目：https://github.com/sahlberg/libsmb2
- 版本标签：`libsmb2-7.0.0`
- 许可证：LGPL-2.1，全文见 `third_party/libsmb2/LICENCE-LGPL-2.1.txt`
- 用途：用户主动添加的 SMB2/3 共享目录与文件读取，作为动态库 `libsmb2.so` 链接。

源代码及版权声明保存在 `third_party/libsmb2/`，HarmonyOS 适配说明见该目录 `HSDA.md`。许可全文随 App 位于 `rawfile/third_party/libsmb2/LICENSE.txt`。

## Rust ranking dependencies

漫画翻译分词另使用 unicode-normalization 0.1.25 与 tinyvec 1.13.3，均选择 MIT 许可；版权与完整许可见 `entry/src/main/resources/rawfile/third_party/rust-translation/LICENSES.txt`。

全网榜单的后台解析使用 regex 1.13.2、regex-automata 0.4.19、regex-syntax 0.8.12、aho-corasick 1.1.5、memchr 2.8.3 及 json 0.12.4，均选择 MIT 许可。各项目版权与完整许可位于 `entry/src/main/resources/rawfile/third_party/rust-ranking/LICENSES.txt`，随应用打包。来源为 crates.io 对应版本源码包。

## LLVM libc++ runtime

应用的 C++ 原生库使用 HarmonyOS Release SDK 26.0.0.105 提供的 `libc++_shared.so`，遵循 Apache License 2.0 with LLVM Exceptions。SDK 原始声明保留在 `third_party/rulecore/licenses/LLVM-NOTICE`，随 HAP 打包的许可位于 `entry/src/main/resources/rawfile/third_party/llvm/LLVM-NOTICE.txt`。

漫画翻译 OPUS-MT 权重采用固定版本按需下载，不随 HAP 打包；许可声明仍随应用提供。下载清单及 SHA256 见 `scripts/comic-offline-assets.json`，运行时只允许读取已校验的本地资源。
