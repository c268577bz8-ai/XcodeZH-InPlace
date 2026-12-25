import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor final class Manager: ObservableObject {
    let patch: Patch?
    let worker=try? WorkerLocation(Bundle.main.executableURL)
    @Published var lastError=""
    @Published var status = ""
    @Published var detail = ""
    @Published var progress = ""
    @Published var supported = false
    @Published var installed = false
    @Published var backed = false
    @Published var failure = ""
    @Published var message = ""
    @Published var confirm = false
    @Published var confirmDelete = false
    @Published var showGaps = false
    @Published var search = ""
    var gaps:[String] { (patch?.gaps ?? []).filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) } }
    var busy: Bool { !progress.isEmpty }
    init() {
        do { patch = try Patch() }
        catch { patch=nil; failure=error.localizedDescription }
        refresh()
    }
    func refresh() {
        guard let p=patch else {status="无法读取词库";return}
        installed=p.installed
        backed=p.hasBackup
        supported=false
        do {
            try p.checkSource()
            if p.localizedWithoutBackup {
                status="检测到中文资源，缺少原版备份"
                detail="助手无法恢复原版。如需还原，请重新安装官方 Xcode。"
                return
            }
            supported=true
            status=installed ? "已安装简体中文" : (backed ? "上次操作尚未完成" : "已找到 Xcode 27.3")
            detail=installed ? "以后可直接从原来的图标打开 Xcode。请在更新之前恢复原版。" :
                (backed ? "请先恢复原版，恢复成功之前请勿启动 Xcode。" : "请先保存项目、退出 Xcode 并停止构建。安装时需要系统管理员授权。")
        } catch {
            status="请检查 Xcode 版本和安装位置"
            detail=error.localizedDescription
        }
    }
    func launch() {
        let config=NSWorkspace.OpenConfiguration()
        if installed {config.arguments=["-AppleLanguages","(zh-Hans,en)"]}
        NSWorkspace.shared.openApplication(at:Patch.original,configuration:config) { _,error in
            if let error {DispatchQueue.main.async { self.failure=error.localizedDescription }}
        }
    }
    func perform(_ action:String) {
        guard !busy,let p=patch else {return}
        message=""
        guard let worker=worker else {failure=WorkerLocation.moved;return}
        let checkOriginal=action=="verify" && !p.hasBackup
        do { if action != "deleteBackup" {try p.checkSource();if !checkOriginal {try p.requireClosed()}} }
        catch {failure=error.localizedDescription;return}
        progress=action=="deleteBackup" ? "正在删除备份…" : action=="install" ? "正在校验、备份并安装中文，请勿启动 Xcode…" :
            (action=="restore" ? "正在恢复原文件并验证 Apple 签名…" : "正在检查文件和签名…")
        DispatchQueue.global(qos:.userInitiated).async {
            do {
                let done=try worker.execute(checkOriginal ? "preflight" : action)
                DispatchQueue.main.async {
                    self.progress=""
                    self.refresh()
                    self.message=done;self.lastError=""
                }
            } catch {
                DispatchQueue.main.async {self.progress="";self.refresh();self.lastError=error.localizedDescription;self.failure=self.lastError}
            }
        }
    }
    func report() {
        refresh()
        let panel=NSSavePanel()
        panel.nameFieldStringValue="XcodeZH-InPlace-诊断.txt"
        panel.allowedContentTypes=[.plainText]
        guard panel.runModal() == .OK, let url=panel.url else {return}
        let text = """
        Xcode 原位汉化助手 2.0.2
        \(ProcessInfo.processInfo.operatingSystemVersionString)
        目标 Xcode 27.3 (27C47)
        \(status)
        \(detail)
        \(patch?.summary ?? "")
        \(message)
        \(failure.isEmpty ? lastError : failure)
        """
        do {try text.write(to:url,atomically:true,encoding:.utf8);message="诊断报告已导出。"}
        catch {failure=error.localizedDescription}
    }
}

struct Panel: View {
    @ObservedObject var model: Manager
    var body: some View {
        VStack(alignment:.leading,spacing:20) {
            HStack(spacing:15) {
                Image(systemName:"character.bubble.fill").font(.system(size:32))
                    .foregroundStyle(.white).frame(width:60,height:60)
                    .background(LinearGradient(colors:[.cyan,.blue],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:15))
                VStack(alignment:.leading,spacing:5) {
                    Text("Xcode 原位汉化助手 2.0.2").font(.title.bold())
                    Text("27.3（27C47）   /   /Applications/Xcode.app").foregroundStyle(.secondary)
                }
                Spacer()
                Button {model.refresh()} label:{Image(systemName:"arrow.clockwise")}.help("重新检查")
            }
            GroupBox {
                VStack(alignment:.leading,spacing:12) {
                    Label(model.status,systemImage:model.supported ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.headline).foregroundStyle(model.supported ? Color.green : Color.orange)
                    Text(model.detail).fixedSize(horizontal:false,vertical:true)
                    if model.busy {
                        HStack {ProgressView().controlSize(.small);Text(model.progress)}
                    } else {
                        HStack {
                            Button(model.backed ? "恢复原版并卸载" : "安装简体中文") {
                                model.refresh()
                                if model.supported {model.confirm=true}
                            }.buttonStyle(.borderedProminent).disabled(!model.supported)
                            Button("打开 Xcode"){model.launch()}.disabled(!model.supported || (model.backed && !model.installed))
                        }.controlSize(.large)
                    }
                }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
            }
            VStack(alignment:.leading,spacing:8) {
                Label("会更改本机 Xcode 的签名",systemImage:"exclamationmark.triangle.fill").font(.headline).foregroundStyle(.orange)
                Text("原位修改会将 Apple 签名换成本机临时签名，可能影响启动、调试、更新和发布。更新、归档或发布前请恢复原版。")
                Text("只备份受影响的文件，约 293 MB。请保留助手和备份，恢复成功后备份会自动清除。").foregroundStyle(.secondary)
            }.fixedSize(horizontal:false,vertical:true)
            Divider()
            Text(model.patch?.summary ?? "").foregroundStyle(.secondary).font(.callout)
            HStack {
                Button(model.backed ? "检查安装" : "安装前检查"){model.perform("verify")}.disabled(!model.supported || (model.backed && !model.installed))
                Button("查看未匹配短语"){model.showGaps=true}
                Button("导出诊断…"){model.report()}
                Button("删除备份…",role:.destructive){model.confirmDelete=true}.disabled(!model.backed)
                Spacer()
            }
            if !model.message.isEmpty {Text(model.message).foregroundStyle(.secondary).textSelection(.enabled)}
        }.frame(width:540,alignment:.leading).padding(26)
        .disabled(model.busy)
        .alert(model.backed ? "恢复原版并移除中文？" : "直接修改 /Applications/Xcode.app？",isPresented:$model.confirm) {
            if model.backed {
                Button("恢复原版"){model.perform("restore")}
            } else {
                Button("备份并安装",role:.destructive){model.perform("install")}
            }
            Button("取消",role:.cancel){}
        } message: {
            Text(model.backed ? "将还原受影响文件并验证 Apple 签名。请保持 Xcode 关闭。" :
                "安装会修改这台 Mac 上所有用户共用的 Xcode 并替换 Apple 签名，可能影响启动、调试、更新和发布。需要管理员授权。安装期间请勿打开 Xcode。")
        }
        .alert("永久删除原版备份？",isPresented:$model.confirmDelete) {
            Button("永久删除",role:.destructive){model.perform("deleteBackup")}
            Button("取消",role:.cancel){}
        } message: {
            Text("将删除本机所有用户共用的备份和安装记录，保留当前 Xcode。此操作不可撤销，如需恢复原版请改选“恢复原版并卸载”。删除后如需还原，须重新安装官方 Xcode。")
        }
        .alert("操作未完成",isPresented:Binding(get:{!model.failure.isEmpty},set:{if !$0 {model.failure=""}})) {
            Button("导出诊断…"){model.report()}
            Button("好",role:.cancel){}
        } message: { Text(model.failure) }
        .sheet(isPresented:$model.showGaps) {
            VStack(alignment:.leading) {
                Text("未匹配的插件短语").font(.title2.bold())
                Text("仅列出含空格的候选短语，包含技术专名和内部命令。").foregroundStyle(.secondary)
                TextField("搜索英文原文",text:$model.search)
                List(model.gaps,id:\.self){Text($0).textSelection(.enabled)}
                HStack {Text("\(model.gaps.count) 项");Spacer();Button("完成"){model.showGaps=false}.keyboardShortcut(.defaultAction)}
            }.padding().frame(width:540,height:440)
        }
    }
}
struct Assistant: App {
    @StateObject private var model=Manager()
    var body: some Scene {
        Window("Xcode 原位汉化助手",id:"main") {
            Panel(model:model).interactiveDismissDisabled(model.busy)
        }.windowResizability(.contentSize)
    }
}
@main enum Entry {
    @MainActor static func main() {
        if CommandLine.arguments.count==2 && CommandLine.arguments[1]=="--preflight" {
            do {print(try Patch().preflight());exit(0)}
            catch {FileHandle.standardError.write(Data(error.localizedDescription.utf8));exit(1)}
        }
        if CommandLine.arguments.count==3 && CommandLine.arguments[1]=="--worker" {
            do { print(try Patch().run(CommandLine.arguments[2]));exit(0) }
            catch {FileHandle.standardError.write(Data(error.localizedDescription.utf8));exit(1)}
        }
        if geteuid()==0 {exit(1)}
        Assistant.main()
    }
}
