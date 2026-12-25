# Xcode 原位汉化与恢复 2.0.2

XcodeZH-InPlace 为已安装的 Xcode 27.3（27C47）提供简体中文界面资源，并支持恢复原版。它直接更新原有 Xcode.app，不另建一套 Xcode，也无需常驻程序。本项目供自愿测试，不包含 Xcode 安装包。

## 功能

一个 macOS 安装包提供「原位汉化」「恢复原版」和「删除备份（保留汉化）」三种操作，在「自定安装」中手动选择一项。汉化前会校验 Xcode 和原文件并保留备份；恢复使用同一台 Mac 的原始备份，逐一校验文件及 Apple 签名。删除备份后将无法通过本工具恢复原版，需要重新安装官方 Xcode。

汉化覆盖菜单、导航器、检查器及部分模板等界面资源；未翻译或未验证的部分可能仍显示英文。

## 下载

前往 [v2.0.2 发行版](https://github.com/c268577bz8-ai/XcodeZH-InPlace/releases/tag/v2.0.2)，在附件中下载 `XcodeZH-InPlace-2.0.2.pkg`。同页提供助手应用和源码包；安装说明见 [INSTALLER.md](INSTALLER.md)。

## 使用前请注意

**本工具会修改这台 Mac 上所有用户共用的 Xcode，并将 Xcode 和相关组件的 Apple 签名替换为本机临时签名。** 这可能影响启动、调试、签名、归档、发布和更新。需要保留 Apple 签名的电脑请勿安装，建议先在非生产环境验证。

测试包未使用 Developer ID Installer 签名或 Apple 公证，macOS 可能阻止运行；请勿关闭 Gatekeeper 或 SIP。需要至少 1 GB 工作空间。详见 [安装器说明](INSTALLER.md)。

## 安装与恢复

保存项目，退出 Xcode 并停止构建；操作期间保持 Xcode 关闭。打开下载的 PKG，阅读说明并进入「自定安装」，只选择「原位汉化」「恢复原版」或「删除备份」中的一项。未选择或同时选择多项都会阻止操作。

按系统提示授权并等待完成。汉化成功后可从原来的 Xcode 图标启动。更新 Xcode、签名、归档或发布前，在同一台 Mac 上重新打开 PKG，选择「恢复原版」。请保留本机备份；失败处理及完整步骤见 [安装器说明](INSTALLER.md)。

## 兼容性与空间

- 目标路径固定为 `/Applications/Xcode.app`。仅匹配 27.3、27C47、内部版本 25500.43.5。要求 Apple 签名有效，原文件由系统管理，且待修改文件的 SHA-256 与构建基线一致。同版本的不同发行渠道或架构也可能被拒绝。
- 助手含 arm64 和 x86_64 架构。仅在 Apple 芯片、macOS 26.6 上对这份 Xcode 做过隔离测试。未验证 Intel Mac。运行 Xcode 需满足其系统要求。
- 需预留至少 1 GB 工作空间。本次基线备份 471 个文件，原始内容合计约 293 MB。备份包含被修改的资源、重新签名涉及的可执行文件与签名记录。实际磁盘增量还包括安装时的临时文件和签名变化。
- 备份目录为 `/Library/Application Support/XcodeZH-InPlace/Original`。请勿手动修改或分享备份；仅在确认不再需要通过本工具恢复原版后，选择「删除备份」。请勿同时运行其他修改 Xcode 的工具或进行自动更新。

## 恢复与失败处理

退出 Xcode，重新打开同一 PKG，在「自定安装」中只选择「恢复原版」。恢复使用这台 Mac 的原始备份，校验文件和 Apple 签名；成功后移除备份。更新、签名、归档或发布前请先恢复原版。

请保留 `/Library/Application Support/XcodeZH-InPlace` 中的备份。可处理的安装错误会尝试回滚；若恢复尚未完成，请保持 Xcode 关闭，不要重复安装中文版，也不要同时运行其他修改 Xcode 的工具。结果和错误详情可在安装器的「窗口 → 安装器日志」中查看。详见 [安装器说明](INSTALLER.md)。

## 汉化范围和测试

| 资源 | 数量 |
| --- | ---: |
| 插件的命令、菜单、导航器、检查器等显示字段 | 2,113 |
| 字符串表中的替换项 | 501 |
| 项目与文件模板字段 | 473 |
| 主应用简体中文词条 | 2,481 |

前三类涉及 342 个文件。主应用中文表单独添加。统计有重复，不能换算为全界面覆盖率。「查看未匹配短语」只列出扫描范围内含空格的插件候选短语。模板只调整显示字段，保留实际选项值。构建依赖的核心框架保留原样。

隔离测试已验证安装、重新启动、中文主菜单、Swift 示例构建运行、恢复原始签名、模拟资源写入后失败并回滚。未在真实系统安装路径执行管理员写入测试。动态 SwiftUI、编译后的界面文件、部分设置及错误信息仍可能显示英文。调试、真机签名、Simulator、归档、发布及 Copilot 未做端到端验证。

2.0.2 已通过编译和临时备份删除测试；未修改当前 Xcode 或现有备份。安装包未经 Apple 公证。


## 从源码构建

需要 Apple 原版 Xcode 27.3、已配置的开发工具和 Python 3.9 或更高版本。进入源码根目录后运行

```sh
/bin/sh Tools/build.sh
python3 -B Tools/package.py
```

构建脚本只读取原版 Xcode，在 Build 中生成词库、变更清单和校验值，在 Dist 中生成助手和发布文件。默认采用本机临时签名。可通过环境变量 `SIGN_IDENTITY` 指定自己的 Developer ID Application 身份。公开分发前应另行完成 [Apple 公证](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) 和实际下载测试。

翻译按英文原文映射到中文，存放在 Translations 中。Tools/catalog.py 将它们匹配到指定构建的资源文件和字段，校验占位符，并记录原文件 SHA-256。Sources/Patch.swift 实现备份、安装、检查和恢复。Sources/Manager.swift 提供中文管理界面。安装清单的摘要编入程序，修改词库后需要重新构建。

可在构建后运行 `/bin/sh Tools/path-check.sh`。它会在临时目录解压助手、模拟启动后移动、在原位置放入另一份文件，再检查能否正确定位和运行只读检查。

维护者若已有专用的可丢弃测试目录 `Build/TestXcode.app`，可使用 `/bin/sh Tools/trial.sh install verify restore verify`。测试程序只操作该测试目录和 Build/TestStorage，拒绝以管理员身份运行。使用 `/bin/sh Tools/trial.sh install --interrupt` 可在写入后模拟错误，预期以非零状态退出并报告已恢复原版。请勿将测试目录设为原版的链接。发布包不会包含测试用 Xcode。

部分基础译文参考 [Xcode-zh](https://github.com/brucewong666/Xcode-zh)，原许可见 [MIT 许可文件](Licenses/Xcode-zh-MIT-LICENSE.txt)。本项目由第三方独立制作，与 Apple 无隶属关系。
