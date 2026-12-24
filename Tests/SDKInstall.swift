import Foundation

// 在临时目录验证安装与缓存。测试不申请录音权限，也不写入键盘。
@main
struct InstallTests {
    static func main() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        let framework = dir.appendingPathComponent("iCUESDK.framework")
        let bad = dir.appendingPathComponent("invalid.dmg")
        try Data("invalid".utf8).write(to: bad)
        precondition(!SDKInstaller.load(framework))
        do {
            try SDKInstaller.install(image: bad, to: framework)
            fatalError("Unexpected acceptance of invalid image")
        } catch is SDKInstaller.Failure {}
        let image = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0) }
        try await SDKInstaller.fetch(to: framework, local: image)
        precondition(SDKInstaller.load(framework))
        let binary = framework.appendingPathComponent("Versions/A/iCUESDK")
        try Data("invalid".utf8).write(to: binary, options: .atomic)
        precondition(!SDKInstaller.load(framework))
        if let image {
            try await SDKInstaller.fetch(to: framework, local: image)
        }
        print("PASS: verified SDK install, cached load, corruption checks")
    }
}
