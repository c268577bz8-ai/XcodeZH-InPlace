import Foundation

@main enum PathCheck {
    static func main() throws {
        let test=URL(fileURLWithPath:CommandLine.arguments[1]).standardizedFileURL
        let from=test.appendingPathComponent("Xcode 原位汉化助手 2.0.1.app")
        let to=test.appendingPathComponent("模拟桌面 ' 测试/助手 2.app")
        let rel="Contents/MacOS/XcodeZHInPlace"
        let worker=try WorkerLocation(from.appendingPathComponent(rel))
        precondition(test.lastPathComponent.hasPrefix("PathCheck."))
        try fm.createDirectory(at:to.deletingLastPathComponent(),withIntermediateDirectories:false)
        try fm.moveItem(at:from,to:to)
        try fm.copyItem(at:to,to:from)
        let resolved=try worker.resolve()
        guard resolved.path==to.appendingPathComponent(rel).path else {throw Problem("错误地选用了原位置的新文件")}
        print(try worker.execute("preflight"))
        try fm.removeItem(at:to)
        do {
            _=try worker.resolve()
            throw Problem("文件消失后未停止")
        } catch let e as Problem where e.message==WorkerLocation.moved {
            print("移动跟踪、原路径重用、文件丢失检查通过。")
        }
    }
}
