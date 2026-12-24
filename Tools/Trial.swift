import Foundation
@main enum Trial {
    static func main() {
        do {
            let patch=try Patch()
            for action in CommandLine.arguments.dropFirst() where action != "--interrupt" {
                print(action,try patch.run(action))
                fflush(stdout)
            }
        } catch {print(error.localizedDescription);exit(1)}
    }
}
