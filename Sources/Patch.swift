import Foundation
import CryptoKit
import AppKit

struct Problem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
typealias Map = [String:Any]
let fm = FileManager.default
func digest(_ bytes: Data) -> String {
    SHA256.hash(data:bytes).map {String(format:"%02x",$0)}.joined()
}
private func plist(_ url: URL) throws -> Map {
    guard let result = try PropertyListSerialization.propertyList(from:Data(contentsOf:url),format:nil) as? Map else {
        throw Problem("无法解析 \(url.lastPathComponent)")
    }
    return result
}
private func save(_ object: Map, _ target: URL, format: PropertyListSerialization.PropertyListFormat = .binary) throws {
    try PropertyListSerialization.data(fromPropertyList:object,format:format,options:0).write(to:target,options:.atomic)
    guard NSDictionary(dictionary:try plist(target)).isEqual(to:object) else {throw Problem("写入校验失败 \(target.lastPathComponent)")}
}
private func checked(_ base: URL, _ relative: String) throws -> URL {
    let file = base.appendingPathComponent(relative)
    guard relative.hasPrefix("Contents/"), !relative.split(separator:"/").contains(".."),
          file.resolvingSymlinksInPath().path == file.path else {throw Problem("资源路径异常 \(relative)")}
    return file
}
func signTool(_ args:[String], probe:Bool = false) throws -> Bool {
    let p=Process(), pipe=Pipe()
    p.executableURL=URL(fileURLWithPath:"/usr/bin/codesign")
    p.arguments=args
    p.environment=["PATH":"/usr/bin:/bin:/usr/sbin:/sbin","LC_ALL":"C"]
    p.standardError=pipe
    p.standardOutput=pipe
    try p.run()
    let output=pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    if !probe && p.terminationStatus != 0 {
        throw Problem("签名或校验失败\n" + String(decoding:output,as:UTF8.self))
    }
    return p.terminationStatus == 0
}
private func patchTemplate(_ obj:inout Map,_ path:[Any],_ target:Any) throws {
    if path.count == 1, let key=path.first as? String, ["Name","Summary","Description"].contains(key),target is String {
        obj[key]=target
        return
    }
    guard path.count==3,path.first as? String=="Options",let i=path[1] as? Int,
          let key=path[2] as? String, var options=obj["Options"] as? [Map],options.indices.contains(i) else {
        throw Problem("模板字段路径有误")
    }
    if key=="ValueTitles",let titles=target as? [String],let values=options[i]["Values"] as? [String],titles.count==values.count {
        options[i][key]=titles
    } else if ["Name","Description"].contains(key), target is String {
        options[i][key]=target
    } else {throw Problem("不支持的模板字段")}
    obj["Options"]=options
}
struct Patch {

    #if LOCAL_CHECK
    static let original=URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("Build/TestXcode.app")
    static let store=URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("Build/TestStorage")
    #else
    static let original=URL(fileURLWithPath:"/Applications/Xcode.app")
    static let store=URL(fileURLWithPath:"/Library/Application Support/XcodeZH-InPlace")
    #endif
    static let zh="Contents/Resources/zh-Hans.lproj"
    static let journal=store.appendingPathComponent("Original")
    static let receipt=store.appendingPathComponent("Installed.json")
    var hasBackup:Bool { present(Self.journal) }
    var installed:Bool { present(Self.receipt) && hasBackup }
    let files:[[Any]]
    let strings:[String:String]
    let counts:[String:Int]
    let gaps:[String]
    let baseline:[String:String]
    let bundles:[String]
    var summary:String {
        "插件显示字段 \(counts["plugin"] ?? 0) 项  ·  字符串 \(counts["strings"] ?? 0) 项  ·  模板 \(counts["templates"] ?? 0) 项\n主应用中文表 \(strings.count) 项。数量按资源统计，部分界面仍显示英文。"
    }
    init() throws {
        guard let url=Bundle.main.url(forResource:"plan",withExtension:"json") else {throw Problem("缺少内置词库")}
        let bytes=try Data(contentsOf:url)
        guard digest(bytes)==planHash,let d=try JSONSerialization.jsonObject(with:bytes) as? Map, d["build"] as? String=="27C47",
              let f=d["files"] as? [[Any]],let t=d["main"] as? [String:String],
              let b=d["baseline"] as? [String:String],let names=d["bundles"] as? [String],let c=d["counts"] as? [String:Int],let g=d["gaps"] as? [String] else {throw Problem("资源目录损坏")}
        files=f; strings=t; counts=c; gaps=g; baseline=b; bundles=names
    }
    func present(_ url:URL)->Bool { (try? fm.attributesOfItem(atPath:url.path)) != nil }
    func checkSource() throws {
        let src=Self.original
        guard src.path==src.resolvingSymlinksInPath().path, present(src) else {throw Problem("请先将原版 Xcode 安装到 /Applications/Xcode.app")}
        let info=try plist(checked(src,"Contents/Info.plist"))
        let version=try plist(checked(src,"Contents/version.plist"))
        guard info["CFBundleIdentifier"] as? String=="com.apple.dt.Xcode",
              info["CFBundleShortVersionString"] as? String=="27.3",
              info["CFBundleVersion"] as? String=="25500.43.5",
              version["ProductBuildVersion"] as? String=="27C47" else {
            throw Problem("仅支持原版 Xcode 27.3（27C47），检测到 \(version["ProductBuildVersion"] ?? "未知构建版本")")
        }
    }
    private func transformed(_ saved:URL, _ edits:[[Any]], original source:URL) throws -> Map {
        var obj=try plist(saved)
        var plugin=obj["plug-in"] as? Map ?? [:]
        var ext=plugin["extensions"] as? Map ?? [:]
        for change in edits {
            guard change.count==2,let path=change[0] as? [Any] else {throw Problem("词条格式有误")}
            let target=change[1]
            if source.pathExtension=="strings",path.count==1,let key=path[0] as? String, obj[key] is String,target is String {
                obj[key]=target
            } else if source.pathExtension=="xcplugindata",path.count==4,
                      path[0] as? String=="plug-in",path[1] as? String=="extensions",
                      let key=path[2] as? String,let field=path[3] as? String,
                      ["title","assistantTitle","menuTitle","inspectorTitle","toolTip","displayName"].contains(field),
                      var row=ext[key] as? Map,row[field] is String,target is String {
                row[field]=target
                ext[key]=row
            } else if source.lastPathComponent=="TemplateInfo.plist" {
                try patchTemplate(&obj,path,target)
            } else {throw Problem("资源字段与词库不一致 \(source.lastPathComponent)")}
        }
        if source.pathExtension=="xcplugindata" {
            plugin["extensions"]=ext
            obj["plug-in"]=plugin
        }
        return obj
    }

    private func apple() throws {
        let req = #"identifier "com.apple.dt.Xcode" and (anchor apple or (anchor apple generic and (certificate leaf[field.1.2.840.113635.100.6.1.9] exists or certificate leaf[subject.OU] = "59GAB85EFG")))"#
        _=try signTool(["--verify","--strict","-R="+req,Self.original.path])
    }
    func preflight() throws -> String {
        try checkSource()
        guard !hasBackup, !present(Self.receipt), !present(try checked(Self.original,Self.zh)) else {
            throw Problem("检测到已有安装或备份，请刷新助手状态。")
        }
        try apple()
        for (name,hash) in baseline {
            let f=try checked(Self.original,name)
            guard digest(try Data(contentsOf:f))==hash else {
                throw Problem("资源与当前词库不匹配 \(name)")
            }
        }
        return "只读检查通过。助手可启动，Apple 签名和 \(baseline.count) 个原文件匹配。"
    }
    func requireClosed() throws {
        #if !LOCAL_CHECK
        if NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dt.Xcode").contains(where:{$0.bundleURL?.path==Self.original.path}) {
            throw Problem("请保存项目并退出原版 Xcode。")
        }
        let probe=Process()
        probe.executableURL=URL(fileURLWithPath:"/usr/bin/pgrep")
        probe.arguments=["-f","^/Applications/Xcode[.]app/Contents/(MacOS/Xcode|Developer/usr/bin/xcodebuild)( |$)"]
        probe.standardOutput=FileHandle.nullDevice
        try probe.run()
        probe.waitUntilExit()
        if probe.terminationStatus != 1 {throw Problem("请退出 Xcode 并等待构建结束后重试。")}
        #endif
    }
    private func secure(_ url:URL,dir:Bool) throws {
        var s=stat()
        guard url.resolvingSymlinksInPath().path==url.path, lstat(url.path,&s)==0,
              s.st_uid==geteuid(), (s.st_mode & 0o002)==0,
              (s.st_gid==getegid() || s.st_mode & 0o020 == 0),
              (dir ? (s.st_mode & S_IFMT)==S_IFDIR : ((s.st_mode & S_IFMT)==S_IFREG && s.st_nlink==1)) else {
            throw Problem("权限、链接或文件类型不符合预期，已停止 \(url.lastPathComponent)")
        }
    }
    private func originalFile(_ name:String) throws -> URL {
        guard baseline[name] != nil else {throw Problem("资源不在备份范围内")}
        let u=try checked(Self.original,name)
        var folder=u.deletingLastPathComponent()
        while folder.path.hasPrefix(Self.original.path+"/") {
            try secure(folder,dir:true)
            folder.deleteLastPathComponent()
        }
        if present(u) {try secure(u,dir:false)}
        return u
    }
    private func backupFile(_ name:String, in root:URL=Self.journal)->URL {
        root.appendingPathComponent(digest(Data(name.utf8)))
    }
    private func identity() throws -> String {
        let a=try fm.attributesOfItem(atPath:Self.original.path)
        guard let ino=a[.systemFileNumber] as? NSNumber else {throw Problem("无法识别应用目录")}
        return "27C47-" + ino.stringValue
    }
    private func snapshot() throws {
        let stage=Self.store.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:stage,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        defer {try? fm.removeItem(at:stage)}
        for (name,hash) in baseline {
            let src=try originalFile(name)
            let dest=backupFile(name,in:stage)
            try fm.copyItem(at:src,to:dest)
            guard digest(try Data(contentsOf:dest))==hash else {throw Problem("原版与词库不匹配，未安装 \(name)")}
        }
        try identity().write(to:stage.appendingPathComponent("identity"),atomically:true,encoding:.utf8)
        try fm.moveItem(at:stage,to:Self.journal)
    }
    private func checkBackup() throws {
        try secure(Self.journal,dir:true)
        guard try String(contentsOf:Self.journal.appendingPathComponent("identity"),encoding:.utf8)==identity()
            else {throw Problem("Xcode 已更换，不会将旧备份写入新应用。")}
        for (name,hash) in baseline {
            let u=backupFile(name)
            try secure(u,dir:false)
            guard digest(try Data(contentsOf:u))==hash else {throw Problem("备份校验失败 \(name)")}
            _=try originalFile(name)
        }
    }
    private func resources(write:Bool) throws {
        for record in files {
            guard record.count==3,let path=record[0] as? String,let hash=record[1] as? String,
                  baseline[path]==hash,let edits=record[2] as? [[Any]] else {throw Problem("词库文件损坏")}
            let target=try originalFile(path)
            let saved=backupFile(path)
            guard digest(try Data(contentsOf:saved))==hash else {throw Problem("备份不匹配")}
            let expected=try transformed(saved,edits,original:target)
            if write {
                guard digest(try Data(contentsOf:target))==hash else {throw Problem("安装期间资源已变化 \(path)")}
                try save(expected,target,format:target.pathExtension=="plist" ? .xml : .binary)
                try fm.setAttributes([.posixPermissions:0o644],ofItemAtPath:target.path)
            } else if !NSDictionary(dictionary:try plist(target)).isEqual(to:expected) {
                throw Problem("中文资源核验失败 \(path)")
            }
        }
        let root=try checked(Self.original,Self.zh)
        let main=try checked(Self.original,Self.zh+"/Localizable.strings")
        if write {
            try fm.createDirectory(at:root,withIntermediateDirectories:false,attributes:[.posixPermissions:0o755])
            try save(strings,main)
            try fm.setAttributes([.posixPermissions:0o644],ofItemAtPath:main.path)
        }
        guard (try plist(main) as? [String:String])==strings else {throw Problem("主应用中文表核验失败")}
    }
    private func sign() throws {
        for bundle in bundles.sorted(by:{$0.count > $1.count}) {
            let path=try checked(Self.original,bundle)
            try secure(path,dir:true)
            _=try signTool(["--force","--sign","-","--preserve-metadata=identifier,entitlements",path.path])
        }
        _=try signTool(["--force","--sign","-",Self.original.path])
    }
    private func fingerprint() throws -> [String:String] {
        var result=[String:String]()
        for name in baseline.keys {
            let f=try originalFile(name)
            result[name]=present(f) ? digest(try Data(contentsOf:f)) : "-"
        }
        let main=try checked(Self.original,Self.zh+"/Localizable.strings")
        if present(main) {result[Self.zh]=digest(try Data(contentsOf:main))}
        return result
    }
    private func validateInstalled() throws {
        try resources(write:false)
        _=try signTool(["--verify","--strict",Self.original.path])
    }
    private func restore() throws {
        try checkSource()
        try requireClosed()
        try checkBackup()
        let root=try checked(Self.original,Self.zh)
        let main=try checked(Self.original,Self.zh+"/Localizable.strings")
        if present(root) {
            try secure(root,dir:true)
            guard try Set(fm.contentsOfDirectory(atPath:root.path)).isSubset(of:["Localizable.strings"]) else {
                throw Problem("中文目录出现额外文件，备份已保留。")
            }
            if present(main) {try secure(main,dir:false)}
        }
        if installed {
            let saved=try JSONDecoder().decode([String:String].self,from:Data(contentsOf:Self.receipt))
            guard try fingerprint()==saved else {throw Problem("安装后 Xcode 文件已变化，已保留备份并停止覆盖。")}
            try fm.removeItem(at:Self.receipt)
        }
        if present(main) {try fm.removeItem(at:main)}
        if present(root), rmdir(root.path) != 0 {throw Problem("中文目录无法清理，备份已保留。")}
        for (name,hash) in baseline {
            let dest=try originalFile(name)
            if present(dest),try digest(Data(contentsOf:dest))==hash {continue}
            let saved=backupFile(name)
            let temp=Self.store.appendingPathComponent(UUID().uuidString)
            defer {try? fm.removeItem(at:temp)}
            try fm.copyItem(at:saved,to:temp)
            guard rename(temp.path,dest.path)==0 else {throw Problem("无法恢复 \(name)")}
        }
        guard try fingerprint()==baseline else {throw Problem("还原校验失败，备份已保留。")}
        try apple()
        let done=Self.store.appendingPathComponent(UUID().uuidString)
        try fm.moveItem(at:Self.journal,to:done)
        try fm.removeItem(at:done)
    }
    var localizedWithoutBackup:Bool { !hasBackup && present(Self.original.appendingPathComponent(Self.zh)) }

    private func deleteBackup() throws -> String {
        guard hasBackup else {throw Problem("未找到备份。")}
        try secure(Self.journal,dir:true)
        let names=try fm.contentsOfDirectory(atPath:Self.journal.path)
        let allowed=Set(baseline.keys.map { backupFile($0).lastPathComponent }).union(["identity"])
        guard Set(names).isSubset(of:allowed) else {throw Problem("备份目录中有未知文件，已停止删除。")}
        let files=names.map { Self.journal.appendingPathComponent($0) }
        for file in files {try secure(file,dir:false)}
        if present(Self.receipt) {
            try secure(Self.receipt,dir:false)
            try fm.removeItem(at:Self.receipt)
        }
        for file in files {
            guard unlink(file.path)==0 else {throw Problem("备份未完全删除，请重试。")}
        }
        guard rmdir(Self.journal.path)==0 else {throw Problem("备份目录未清空，请重试。")}
        return "已删除备份和安装记录，Xcode 保持原状。"
    }
    func run(_ action:String) throws -> String {
        #if !LOCAL_CHECK
        guard geteuid()==0 else {throw Problem("需要通过系统管理员授权。")}
        #else
        guard geteuid() != 0, Self.original.path.hasSuffix("/Build/TestXcode.app") else {throw Problem("测试路径异常")}
        #endif
        if action != "deleteBackup" {
            try checkSource()
            try secure(Self.original,dir:true)
            try requireClosed()
        }
        if !present(Self.store) {
            guard action != "deleteBackup" else {throw Problem("未找到备份。")}
            try fm.createDirectory(at:Self.store,withIntermediateDirectories:false,attributes:[.posixPermissions:0o755])
        }
        try secure(Self.store,dir:true)
        let lock=open(Self.store.path,O_RDONLY|O_DIRECTORY|O_NOFOLLOW)
        guard lock>=0 else {throw Problem("无法访问备份目录")}
        defer {close(lock)}
        guard flock(lock,LOCK_EX|LOCK_NB)==0 else {throw Problem("已有操作正在执行。")}
        switch action {
        case "deleteBackup": return try deleteBackup()
        case "verify":
            if installed {
                try checkBackup()
                try validateInstalled()
                guard try fingerprint()==JSONDecoder().decode([String:String].self,from:Data(contentsOf:Self.receipt)) else {throw Problem("安装记录不一致")}
                return "已核对中文资源、备份和本机签名。"
            }
            if hasBackup {throw Problem("上次操作未完成，请先恢复原版。")}
            try apple()
            return "Apple 原始签名校验通过。"
        case "restore":
            guard hasBackup else {throw Problem("未找到备份。")}
            try restore()
            return "已恢复原版，文件和 Apple 签名校验通过。"
        case "install":
            guard !hasBackup,!present(Self.receipt),!present(try checked(Self.original,Self.zh)) else {
                throw Problem("已有备份或中文资源，不能重复安装。")
            }
            try apple()
            guard let free=try fm.attributesOfFileSystem(forPath:Self.store.path)[.systemFreeSize] as? NSNumber,
                  free.int64Value>1_000_000_000 else {throw Problem("请先预留 1 GB 可用空间。")}
            try snapshot()
            do {
                try requireClosed()
                try resources(write:true)
                #if LOCAL_CHECK
                if CommandLine.arguments.contains("--interrupt") {throw Problem("模拟中断")}
                #endif
                try sign()
                try validateInstalled()
                try JSONEncoder().encode(fingerprint()).write(to:Self.receipt,options:.atomic)
                return "已完成原位汉化，资源和本机签名校验通过。"
            } catch {
                let cause=error.localizedDescription
                do {try restore()} catch {
                    throw Problem("安装未完成，备份已保留。请退出 Xcode 后恢复原版。\n\(cause)\n\(error.localizedDescription)")
                }
                throw Problem("安装未完成，已恢复原版。\n\(cause)")
            }
        default:throw Problem("未知操作")
        }
    }
}
