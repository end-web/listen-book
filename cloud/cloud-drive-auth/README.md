# 网盘授权云函数

`index.cjs` 用于华为 AGC Node.js 20 运行时，入口为 `index.handler`。它接收华为网盘授权码或刷新令牌，调用固定的华为 OAuth 端点，并返回阅听所需的用户令牌。

App 通过 `CloudDriveAuthClient` 调用 `cloud-drive-auth` 的已发布版本 `1`，由 CloudFoundationKit 完成应用鉴权。用户令牌继续由现有网盘加密存储保存。授权浏览器在官网回调地址处提取授权码并交给云函数。

## 应用配置

- 项目：听书app，`101653523864988082`
- HarmonyOS 应用：简听阅读，`6917615941058168740`
- Web 应用：简听阅读网盘授权，`101653523127439339`
- OAuth 客户端：`120163577`
- 回调：`https://hos-book.github.io/HarmonyOS-book/`
- 权限：`openid profile https://www.huawei.com/auth/drive.readonly`

云函数环境变量为 `HUAWEI_CLIENT_ID`、`HUAWEI_CLIENT_SECRET`、`HUAWEI_REDIRECT_URI`。其中密钥从 Web 应用的 OAuth 凭据读取，直接填入云函数配置。部署时将源文件 `index.cjs` 作为 ZIP 根目录的 `index.js` 打包，密钥由云端环境提供。

## 请求

授权交换：`{"grantType":"authorization_code","code":"用户授权码"}`。

刷新令牌：`{"grantType":"refresh_token","refreshToken":"用户刷新令牌"}`。

成功返回 `access_token`、`refresh_token`、`expires_in`、`token_type`。请求走 POST HTTP 触发器，启用 `apigw-client` / `HDA-SYSTEM` 应用鉴权与 decode，发布版本后按固定版本配置触发器。函数超时 10 秒。

## 部署方式

在 AGC 现有项目创建 `cloud-drive-auth`，选择 Node.js 20，将本目录的 `index.cjs` 以 `index.js` 文件名放入 ZIP 根目录并上传，设置入口及三个环境变量，发布版本 `1`，再添加 HTTP POST 触发器。保留既有 `membership-offer` 的会员用途。

2026-12-07 已部署到上述项目的中国区：

- 函数 `cloud-drive-auth`，版本 `1`，入口 `index.handler`，Node.js 20.x。
- 版本触发器 `/functions/59jlwe1l/cloud-drive-auth-1`，POST，`apigw-client` / `HDA-SYSTEM`，decode 已启用。
- 函数超时 10 秒、实例并发 10，三个环境变量已在云端配置。
- Web 应用的 Drive Kit 已开通，官网回调已保存。

源文件通过 Node 语法检查；本轮修改的 ArkTS 文件检查零错误，既有 `url.URL` 弃用提示继续保留。API 26 Release SDK 26.0.0.105 的 entry debug HAP 已构建成功。真实账号授权、刷新及文件听读等待设备联调。

## 资料依据

- [华为 App 调用云函数](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/cloudfoundation-call-function)
- [云函数 Node.js 运行协议](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/cloudfoundation-develop-function-nodejs)
- [Drive Kit 服务配置](https://developer.huawei.com/consumer/cn/doc/HMSCore-Guides/server-config-agc-0000001063664041)
- [在线 ArkTS 语法检索技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkts/hmos-arkts-knowledge-retriever/SKILL.md)
- [在线 ArkUI 开发技能](https://raw.gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills/raw/main/02-development/arkui/hmos-arkui-develop-skill/SKILL.md)
