# 简听阅读 SMB 接入

上游为 `https://github.com/sahlberg/libsmb2`，采用发布标签 `libsmb2-7.0.0`。
保留构建所需的 `include`、`lib`、`cmake`、CMake 配置、README 及许可证。
原始源文件保留上游内容，HarmonyOS 构建配置位于 `entry/src/main/cpp/CMakeLists.txt`。

动态库 `libsmb2.so` 负责 SMB2/3 连接及协议认证。`libcloud_smb.so` 提供后台目录查询和只读文件通道，读取通道绑定本机回环地址，支持播放器和下载器使用的 HTTP Range。
应用只调用目录、只读打开、属性和读取 API；每位用户填写服务器、共享名、共享内目录、账号密码及可选域。

目录查询通过 N-API 异步工作线程执行，文件读取由原生后台线程处理。SMB 凭据由现有加密网盘数据库保存，云函数承担华为 OAuth 授权。

许可为 LGPL-2.1，原文见 `LICENCE-LGPL-2.1.txt`。相同许可随 App 位于 `rawfile/third_party/libsmb2/LICENSE.txt`。

2026-12-07：API 26 Release SDK 26.0.0.105 的 entry debug HAP 构建成功，包含 arm64-v8a / x86_64 构建。真实 SMB 账号的目录、播放定位、续播、下载及电子书阅读等待设备联调。

本轮使用在线 ArkTS 语法检索与 ArkUI 开发指南，页面沿用 ArkUI V2：

- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md
- https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md

SMB 扩展阶段已刷新在线索引与 development 目录；后续目录 API 返回 429，子目录发现范围受限。N-API 调用签名以本机 Release SDK 的 `napi/native_api.h` 为依据。
