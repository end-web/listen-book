# 简听上架素材

应用名称统一为 **简听**。本目录是当前中文介绍、截图和隐私政策的维护入口，旧调试截图不再作为上架素材使用。

## 介绍与图片

- [filing.txt](filing.txt)：备案名称与备注，供备案后台填写；备注同时维护在 `zh-CN.json` 的 `filingRemark` 字段。
- [zh-CN.json](zh-CN.json)：应用名称、一句话简介、完整介绍、新版本说明及截图顺序。
- [introduction.txt](introduction.txt)：可直接复制到上架后台的纯文本介绍。
- [index.html](index.html)：公开展示页，汇总应用介绍、截图和隐私政策入口。
- [icon.png](icon.png)：1024×1024 应用图标，与安装包图标同源。
- [screenshots/](screenshots/)：简听 v0.1.13 的手机实机截图，按文件名顺序展示关于、书架、本地导入和使用说明。图片未拼接或替换界面内容。
- [privacy.html](privacy.html)：可部署的简听隐私政策网页，正文与应用内资源一致。

## 安装包

当前邀测版本 `1.1.42` / `1052001`，包名 `com.huan.listenbook`，最低 HarmonyOS 6.0 / API 20，目标 API 26，沿用现有会员权益配置。

- 邀测发布包：`artifacts/releases/1.1.42-1052001/Jianting-1.1.42-1052001-release.app`；正式渠道沿用现有提交版本。
- 同目录保存混淆映射、累计更新说明及邀测提交回执。
- 邀测覆盖全部现有测试组，开启测试通知，关闭上架自检及自检报告通知，选择即刻生效。实际提交回执见 [版本记录](../RELEASE_NOTES.md)。

## 平台同步

备案 APP 名称统一填写“简听”，备注采用 [filing.txt](filing.txt) 的完整文案。备案后台、AppGallery Connect 与公开网页分别按各平台流程同步。

2026 年 12 月 8 日同步结果：

- 华为云备案订单 `1220261207000877` 已更新名称与备注并重新提交，当前为“等待初审”。
- AppGallery Connect 中文名称为“简听”，一句话简介为“随心收听，自在随行”，介绍已同步为音频播放、文件管理、文本查看与离线朗读等实际功能说明。
- 新隐私政策协议 `2100867141795322624` 已提交并关联当前商业版本，政策名称为“简听隐私政策”。公开政策网页同步使用 2026 年 12 月 8 日的应用内文案。
- 公开展示页与隐私政策网页已发布至 GitHub Pages；宣传图沿用现有素材。

在 AppGallery Connect 的同一个应用条目中，将名称、一句话简介、介绍、新版本说明和截图替换为本目录内容，并上传新版 APP。保留应用原有标识。

公开展示页由 GitHub Pages 发布到 https://hos-book.github.io/HarmonyOS-book/ ，隐私政策地址为 https://hos-book.github.io/HarmonyOS-book/privacy.html ，主题制作器地址为 https://hos-book.github.io/HarmonyOS-book/theme-editor/ 。部署成功并确认可访问后，将隐私政策地址填写到 AppGallery Connect。

软件资质中的法定软件名称也需与“简听”相对应。资质变更由发证机构或平台办理，本目录中的文案和代码改名不能代替资质变更。

## 后续维护

更新应用内隐私文案后，运行 `python scripts/export-app-gallery.py`，同步生成隐私政策网页和图标。应用内文案位于 `entry/src/main/resources/base/element/string.json`，章节顺序来自 `PrivacyPage.ets`。截图在安装当前版本后重新采集。
