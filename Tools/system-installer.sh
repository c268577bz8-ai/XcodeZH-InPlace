#!/bin/sh
# Produce one macOS Installer document with explicit install/restore choices.
set -eu
cd "$(dirname "$0")/.."
version=2.0.2
app="$PWD/Dist/Xcode 原位汉化助手 $version.app"
title="Xcode 27.3 原位汉化、恢复与备份管理"
codesign --verify --strict "$app"
mkdir -p Build Dist/Installer
work=$(mktemp -d "$PWD/Build/Installer.XXXXXX")
trap 'rm -rf "$work"' EXIT

# Keep the operation components unchanged: each verifies the
# embedded assistant and invokes the same worker entry point as before.
for action in install restore deleteBackup
do
    root="$work/$action"
    id="local.XcodeZHInPlace.$action"
    mkdir -p "$root/scripts"
    ditto --norsrc "$app" "$root/scripts/Assistant.app"
    cat > "$root/scripts/postinstall" <<'POSTINSTALL'
#!/bin/sh
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
if [ "$3" != "/" ]; then echo "只支持当前系统卷。" >&2; exit 1; fi
here=$(cd "$(dirname "$0")" && pwd -P)
/usr/bin/codesign --verify --strict "$here/Assistant.app"
POSTINSTALL
    printf 'exec "$here/Assistant.app/Contents/MacOS/XcodeZHInPlace" --worker %s\n' "$action" >> "$root/scripts/postinstall"
    chmod 755 "$root/scripts/postinstall"
    pkgbuild --identifier "$id" --version "$version" --nopayload \
        --scripts "$root/scripts" "$work/$action.pkg"
done

mkdir -p "$work/resources"
cat > "$work/resources/Welcome.html" <<HTML
<html lang="zh-Hans"><head><meta charset="utf-8"><style>body{font:14px -apple-system;line-height:1.45}h2{font-size:18px}li{margin:.6em 0}</style></head>
<body><h2>$title · $version</h2>
<p>第三方本机测试包，仅支持 /Applications/Xcode.app，版本 27.3（27C47）。请先保存项目，退出 Xcode，并停止构建。</p>
<p>继续后请在“自定安装”中选择且只选择一个操作：</p>
<ul><li><strong>原位汉化</strong>：备份约 293 MB 的原文件，更新中文资源，并将 Xcode 和相关组件的 Apple 签名替换为本机临时签名。</li>
<li><strong>恢复原版</strong>：使用本机备份还原受影响文件，核对原文件及 Apple 签名，成功后清理备份。</li><li><strong>删除备份（不可撤销）</strong>：清除原版备份和安装记录，保留当前 Xcode。此后需重新安装官方 Xcode 才能还原。</li></ul>
<p>未选择或同时选择多个操作都不会修改 Xcode。操作需要至少 1 GB 空闲空间；期间请保持 Xcode 关闭。结果可在安装器的“窗口 → 安装器日志”中查看。</p>
<p>修改签名可能影响启动、调试、签名、归档、发布和更新。需要保留 Apple 签名的电脑请勿安装。</p></body></html>
HTML

cat > "$work/Distribution.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
 <title>Xcode 27.3 原位汉化、恢复与备份管理</title>
 <welcome file="Welcome.html" mime-type="text/html"/>
 <script><![CDATA[
 function validateOperation() {
     // Choice metadata is unavailable during early package inspection.
     if (typeof choices === "undefined" || !choices.install || !choices.restore || !choices.deleteBackup) {
         return true;
     }
     var install = choices.install.selected;
     var restore = choices.restore.selected;
     if (Number(install) + Number(restore) + Number(choices.deleteBackup.selected) != 1) {
         my.result.message = "请在自定安装中只选择一个操作。";
         my.result.type = "Fatal";
         return false;
     }
     return true;
 }
 ]]></script>
 <installation-check script="validateOperation()"/>
 <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
 <options customize="always" require-scripts="false" hostArchitectures="arm64,x86_64"/>
 <choices-outline>
  <line choice="install"/>
  <line choice="restore"/>
  <line choice="deleteBackup"/>
 </choices-outline>
 <choice id="install" title="原位汉化" start_selected="false"
         enabled="!choices.restore.selected &amp;&amp; !choices.deleteBackup.selected"
         description="备份并修改 /Applications/Xcode.app，安装简体中文资源。不可与恢复原版同时选择。">
  <pkg-ref id="local.XcodeZHInPlace.install"/>
 </choice>
 <choice id="restore" title="恢复原版" start_selected="false"
         enabled="!choices.install.selected &amp;&amp; !choices.deleteBackup.selected"
         description="使用本机原始备份还原 Xcode，并验证文件及 Apple 签名。不可与原位汉化同时选择。">
  <pkg-ref id="local.XcodeZHInPlace.restore"/>
 </choice>
 <choice id="deleteBackup" title="删除备份（不可撤销）" start_selected="false"
         enabled="!choices.install.selected &amp;&amp; !choices.restore.selected"
         description="永久删除原版备份和安装记录，保留当前汉化。删除后助手无法恢复原版，需重新安装官方 Xcode。">
  <pkg-ref id="local.XcodeZHInPlace.deleteBackup"/>
 </choice>
 <pkg-ref id="local.XcodeZHInPlace.deleteBackup" version="2.0.2" auth="Root">deleteBackup.pkg</pkg-ref>
 <pkg-ref id="local.XcodeZHInPlace.install" version="2.0.2" auth="Root">install.pkg</pkg-ref>
 <pkg-ref id="local.XcodeZHInPlace.restore" version="2.0.2" auth="Root">restore.pkg</pkg-ref>
</installer-gui-script>
XML

set -- --distribution "$work/Distribution.xml" --resources "$work/resources" --package-path "$work"
if [ -n "${INSTALLER_SIGN_IDENTITY:-}" ]; then
    set -- "$@" --sign "$INSTALLER_SIGN_IDENTITY" --timestamp
fi
productbuild "$@" "$work/result.pkg"

# Verify the final product without executing any operation.
pkgutil --expand-full "$work/result.pkg" "$work/check"
for action in install restore deleteBackup
do
    cmp "$work/check/$action.pkg/Scripts/postinstall" "$work/$action/scripts/postinstall"
    codesign --verify --strict "$work/check/$action.pkg/Scripts/Assistant.app"
    cmp "$work/check/$action.pkg/Scripts/Assistant.app/Contents/MacOS/XcodeZHInPlace" \
        "$app/Contents/MacOS/XcodeZHInPlace"
    cmp "$work/check/$action.pkg/Scripts/Assistant.app/Contents/Resources/plan.json" \
        "$app/Contents/Resources/plan.json"
done
mv "$work/result.pkg" "Dist/Installer/$title-$version.pkg"
rm -f "Dist/Installer/Xcode 27.3 原位汉化-$version.pkg" \
      "Dist/Installer/Xcode 27.3 恢复原版-$version.pkg"
(cd Dist/Installer && shasum -a 256 ./*.pkg > SHA256SUMS.txt)
