import Foundation
import CryptoKit
import Darwin

// Keep a reference to the exact executable that was present at launch.
// A Finder move can leave Bundle.main.executableURL pointing to its old location.
final class WorkerLocation: @unchecked Sendable {
    static let moved = "助手的位置已变化或文件不完整。请退出助手，在访达中从当前位置重新打开，操作期间请勿移动它。"
    private let descriptor:Int32
    private let initialHash:SHA256.Digest

    init(_ url:URL?) throws {
        guard let url=url else {throw Problem(Self.moved)}
        let fd=open(url.path,O_RDONLY|O_CLOEXEC|O_NOFOLLOW)
        guard fd >= 0 else {throw Problem(Self.moved)}
        do {
            initialHash=SHA256.hash(data:try Data(contentsOf:url))
            descriptor=fd
        } catch {close(fd);throw Problem(Self.moved)}
    }
    deinit {close(descriptor)}

    func resolve() throws -> URL {
        var bytes=[CChar](repeating:0,count:Int(MAXPATHLEN))
        var source=stat(),candidate=stat()
        guard bytes.withUnsafeMutableBufferPointer({fcntl(descriptor,F_GETPATH,$0.baseAddress!)})==0,
              fstat(descriptor,&source)==0, source.st_nlink==1,
              let path=String(validatingUTF8:bytes),path.hasPrefix("/"),
              lstat(path,&candidate)==0,source.st_dev==candidate.st_dev,
              source.st_ino==candidate.st_ino,(candidate.st_mode & S_IFMT)==S_IFREG,
              fm.isExecutableFile(atPath:path) else {throw Problem(Self.moved)}
        let file=URL(fileURLWithPath:path)
        let app=file.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard app.pathExtension=="app", !app.pathComponents.contains(".Trash"),
              !app.pathComponents.contains(".Trashes"),
              file.path==app.appendingPathComponent("Contents/MacOS/XcodeZHInPlace").path,
              file.resolvingSymlinksInPath().path==file.path,
              let data=try? Data(contentsOf:file), SHA256.hash(data:data)==initialHash,
              let plan=try? Data(contentsOf:app.appendingPathComponent("Contents/Resources/plan.json")),
              digest(plan)==planHash else {throw Problem(Self.moved)}
        _=try signTool(["--verify","--strict",app.path])
        return file
    }

    func execute(_ action:String) throws -> String {
        guard ["install","restore","verify","deleteBackup","preflight"].contains(action) else {throw Problem("未知操作")}
        let executable=try resolve()
        let script = """
        on run argv
            set worker to quoted form of (item 1 of argv)
            if item 2 of argv is "preflight" then
                return do shell script (worker & " --preflight")
            end if
            set op to quoted form of (item 2 of argv)
            return do shell script (worker & " --worker " & op) with administrator privileges
        end run
        """
        let process=Process(),pipe=Pipe()
        process.executableURL=URL(fileURLWithPath:"/usr/bin/osascript")
        process.arguments=["-e",script,executable.path,action]
        process.standardOutput=pipe
        process.standardError=pipe
        try process.run()
        let output=String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
            .trimmingCharacters(in:.whitespacesAndNewlines)
        process.waitUntilExit()
        guard process.terminationStatus==0 else {
            if output.contains("(-128)") {throw Problem("已取消系统授权。")}
            if output.contains("(127)") || output.contains("(126)") || !fm.isExecutableFile(atPath:executable.path) {
                throw Problem(Self.moved)
            }
            throw Problem(output.isEmpty ? "系统未完成操作，请重新检查安装状态。" : output)
        }
        return output
    }
}
