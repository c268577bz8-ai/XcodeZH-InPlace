"""Build the offline patch plan. Only maintainers need Python and the source Xcode."""
import hashlib
import json
import plistlib
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
XCODE = Path("/Applications/Xcode.app")
TR = ROOT / "Translations"
OUT = ROOT / "Build"
OUT.mkdir(exist_ok=True)

def load(name):
    return json.loads((TR / (name + ".json")).read_text(encoding="utf8"))

def plist(path):
    return plistlib.loads(path.read_bytes())

version = plist(XCODE / "Contents/version.plist")
if (XCODE/"Contents/Resources/zh-Hans.lproj").exists(): raise SystemExit("构建前请恢复 Apple 原版")
if (version["CFBundleVersion"], version["ProductBuildVersion"]) != ("25500.43.5","27C47"):
    raise SystemExit("需要 Xcode 27.3 (27C47) 原版")
words = {}
for name in ("base","editor","workflow","panels","inspector","controls"):
    words.update(load(name))
templates = load("templates")
for i in range(1,11):
    words[f"Argument {i}"] = f"参数 {i}"
for group, names in [
    ("导航器", "Test 测试|Bookmark 书签|Issue 问题|Search 搜索|Report 报告|Project 项目|Find 查找|Debug 调试|Breakpoints 断点|Repositories 仓库|Changes 更改|Source Control 源代码管理"),
    ("检查器", "Attributes 属性|File 文件|Object 对象|Size 尺寸|Identity 标识|View Effects 视图效果|Bindings 绑定|Connections 连接|Memory 内存|Mapping Model 映射模型|Data Model 数据模型|Components 组件|Material 材质|Scene 场景|Physics 物理|Node 节点|History 历史记录|Source Control 源代码管理|Custom Class 自定义类|Statistics 统计|Entity 实体")]:
    for pair in names.split("|"):
        eng, zh = pair.rsplit(" ",1)
        suffix = "inspector" if group=="检查器" else ("Navigator" if eng in ("Debug","Breakpoints") else "navigator")
        words[f"Show the {eng} {suffix}"] = "显示" + zh + group
tokens = re.compile(r"%(?:\d+\$)?[-+ #0-9.*]*(?:ll|l|h|z|t|j)?[A-Za-z%@]|___\w+___|\$\([^)]+\)")
for source, target in list(words.items()) + list(templates.items()):
    if tokens.findall(source) != tokens.findall(target) or not target:
        raise ValueError(source)

title_points = set("""Xcode.IDEKit.CmdDefinition Xcode.IDEKit.MenuDefinition Xcode.IDEKit.Navigator
Xcode.IDEKit.NavigatorGroup Xcode.IDEKit.InspectorCategory Xcode.IDEKit.GeniusCategory
Xcode.IDEKit.GeniusCategoryGroup Xcode.IDEKit.EditorDocument Xcode.IDEKit.Assistant
IDEKit.IDESettingsPane IDEKit.IDESettingsPaneSection Xcode.AlertEventGroup
Xcode.AlertWithConfigurationViewController Xcode.Products.Inspector Xcode.RemoteNotificationAction""".split())
points = {k:["title"] for k in title_points}
points["Xcode.IDEKit.Assistant"].append("assistantTitle")
for kind in ["Inspector","FileInspector"]:
    points["Xcode.IDEKit."+kind] = ["inspectorTitle"]
points["Xcode.IDEKit.InspectorCategory"].append("menuTitle")
for kind in ("Xcode.IDEKit.InspectorCategory","Xcode.IDEKit.Navigator","Xcode.IDEKit.NavigatorGroup","Xcode.Products.Inspector"):
    points[kind].append("toolTip")
for kind in ("Xcode.IDEKit.FileInspectorTypeGroup","Xcode.DebuggerFoundation.DebugOverride"):
    points[kind]=["displayName"]

files = []
counts = Counter()
gaps = Counter()
def record(path, edits, kind):
    if not edits: return
    if not path.resolve().is_relative_to(XCODE): raise ValueError(path)
    files.append([str(path.relative_to(XCODE)),hashlib.sha256(path.read_bytes()).hexdigest(),edits])
    counts[kind]+=len(edits)

def translated(value):
    if isinstance(value,str) and value in words and value!=words[value]:
        return words[value]

for folder in ("Frameworks","PlugIns","SharedFrameworks"):
    for p in sorted((XCODE/"Contents"/folder).rglob("*")):
        if p.suffix not in (".xcplugindata",".strings") or p.is_symlink(): continue
        # Build services and Apple command line tools need their original signed dependencies.
        container = p.relative_to(XCODE).parts[2]
        if folder=="SharedFrameworks" and container not in {
            "DVTKit.framework","DVTUserInterfaceKit.framework","IDEMLModelEditorKit.framework",
            "IDENotificationsKit.framework","IDEPlaygroundEditor.framework","SourceEditor.framework"
        }: continue
        if container in {"IDEFoundation.framework","DevToolsCore.framework","DebuggerFoundation.framework",
                         "IDEiPhoneSupport.framework","IDEModelFoundation.framework"}: continue
        if any(x.endswith((".app",".xpc",".appex")) for x in p.relative_to(XCODE).parts): continue
        if p.suffix==".strings" and p.name in ("InfoPlist.strings","Localizable.stringsdict"): continue
        try: data = plist(p)
        except (ValueError,plistlib.InvalidFileException): continue
        if not isinstance(data,dict):continue
        edits=[]
        if p.suffix==".strings":
            for k,v in data.items():
                if translated(v): edits.append([[k],words[v]])
            record(p,edits,"strings")
        else:
            for key,defn in data.get("plug-in",{}).get("extensions",{}).items():
                if not isinstance(defn,dict):continue
                for field in points.get(defn.get("point"),[]):
                    v=defn.get(field)
                    if not isinstance(v,str):continue
                    if translated(v):
                        edits.append([["plug-in","extensions",key,field],words[v]])
                        counts["plugin."+field]+=1
                    elif " " in v and not v.startswith(("Xcode.","com.apple.")):
                        gaps[v]+=1
            record(p,edits,"plugin")

for p in sorted((XCODE/"Contents/Developer").rglob("TemplateInfo.plist")):
    if p.is_symlink() or p.parent.suffix!=".xctemplate":continue
    if not {"Project Templates","File Templates"}.intersection(p.parts):continue
    try:d=plist(p)
    except (ValueError,plistlib.InvalidFileException):continue
    edits=[]
    if "Project Templates" in p.parts:
        rel=p.parts[p.parts.index("Project Templates")+1:-1]
        if len(rel) in (2,3) and not {"Base","Language Choice"}.intersection(rel):
            name=p.parent.stem
            if "Name" not in d and name in templates: edits.append([["Name"],templates[name]])
            for k in ("Name","Summary","Description"):
                if translated(d.get(k)): edits.append([[k],words[d[k]]])
    for i,opt in enumerate(d.get("Options",[])):
        if not isinstance(opt,dict):continue
        for k in ("Name","Description"):
            if translated(opt.get(k)):edits.append([["Options",i,k],words[opt[k]]])
        vs=opt.get("Values")
        if not isinstance(vs,list) or not all(isinstance(v,str) for v in vs):continue
        titles=opt.get("ValueTitles")
        if titles is None and opt.get("Type")=="popup":
            titles=vs
        if isinstance(titles,list) and len(titles)==len(vs) and all(isinstance(v,str) for v in titles):
            zh=[words.get(v,v) for v in titles]
            if zh!=titles:edits.append([["Options",i,"ValueTitles"],zh])
    record(p,edits,"templates")

counts["files"]=len(files)
counts["main"]=len(words)

# Record exact baselines for executables and resource seals changed by codesign.
paths = {Path(row[0]) for row in files}
bundles = {p for f in paths for p in f.parents if p.suffix in (".framework",".ideplugin",".plugin",".bundle")}
for p in sorted(bundles | {Path(".")}):
    framework=p.suffix == ".framework"
    root=p/("Versions/A" if framework else "Contents")
    info=plist(XCODE/root/("Resources/Info.plist" if framework else "Info.plist"))
    exe=root/("" if framework else "MacOS")/info["CFBundleExecutable"]
    if (XCODE/exe).is_file():
        paths.add(exe)
    elif not (XCODE/root/"_CodeSignature/CodeDirectory").is_file():
        raise ValueError(exe)
    assert (XCODE/root/"_CodeSignature/CodeResources").is_file()
    for seal in (XCODE/root/"_CodeSignature").iterdir():
        if seal.name.startswith("Code"): paths.add(seal.relative_to(XCODE))
assert all((XCODE/f).is_file() and (XCODE/f).resolve()==XCODE/f for f in paths)
baseline={str(f):hashlib.sha256((XCODE/f).read_bytes()).hexdigest() for f in sorted(paths)}
plan=dict(build="27C47",files=files,main=words,counts=counts,gaps=sorted(gaps),
          baseline=baseline,bundles=sorted(map(str,bundles)))
out=OUT/"plan.json"
out.write_text(json.dumps(plan,ensure_ascii=False,separators=(",",":")),encoding="utf8")
(OUT/"PlanHash.swift").write_text('let planHash = "'+hashlib.sha256(out.read_bytes()).hexdigest()+'"\n')
print(dict(counts),"未匹配的插件短语",len(gaps),"备份文件",len(paths),"字节",sum((XCODE/f).stat().st_size for f in paths))
