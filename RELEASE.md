# Xcode 原位汉化与恢复 2.0.2

本次迭代增加「删除备份（保留汉化）」选项。安装包的「自定安装」中，只选择「原位汉化」「恢复原版」或「删除备份」中的一项。删除备份后无法通过本工具恢复原版，需要重新安装官方 Xcode。

在 [v2.0.2 发行版](https://github.com/c268577bz8-ai/XcodeZH-InPlace/releases/tag/v2.0.2) 下载 `XcodeZH-InPlace-2.0.2.pkg`、助手应用和源码包。使用前请阅读 [安装说明](INSTALLER.md) 和 [README](README.md)。

本版完成编译和临时备份删除测试，未修改已安装的 Xcode 或现有备份。安装包未使用 Developer ID Installer 签名或 Apple 公证。

---

以下为 2.0.1 历史说明：

# Xcode 原位汉化与恢复 2.0.1

本版将「原位汉化」与「恢复原版」合并为一个 macOS 安装包，沿用版本检查、备份、签名校验和失败回滚。仅适用于 `/Applications/Xcode.app` 中的 Xcode 27.3（27C47）。

## 下载与使用

在 [v2.0.1 发行版](https://github.com/c268577bz8-ai/XcodeZH-InPlace/releases/tag/v2.0.1) 的附件中下载 `XcodeZH-InPlace-2.0.1.pkg`。源码包、安装说明和 SHA256 校验文件也在该页面。

退出 Xcode 并停止构建，操作期间保持 Xcode 关闭。打开 PKG 后进入「自定安装」，只选择「原位汉化」或「恢复原版」中的一项。更新、签名、归档或发布前，请在同一台 Mac 上使用该安装包恢复原版。预留至少 1 GB 空间并保留本机备份。完整步骤及失败处理见 [安装器说明](INSTALLER.md)。

## 注意

**安装会修改全机共用的 Xcode，并将 Apple 签名替换为本机临时签名。** 这可能影响启动、调试、签名、归档、发布及更新。需要保留 Apple 签名的电脑请勿使用，建议先在非生产环境验证。

本地测试包未使用 Developer ID Installer 签名或 Apple 公证，macOS 可能阻止运行；请勿关闭 Gatekeeper 或 SIP。

已在 Apple 芯片 Mac 的隔离目录验证中文菜单、Swift 示例构建运行、原版恢复及模拟失败回滚；尚未在系统应用目录实测管理员写入流程。部分界面仍为英文，Intel、Simulator、真机调试、归档及发布未验证。同版本的不同发行构建可能无法安装。详情见 [README](README.md)。
