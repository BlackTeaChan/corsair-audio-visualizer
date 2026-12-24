import AppKit
import CryptoKit

enum SDKInstaller {
    static let download = URL(string: "https://github.com/CorsairOfficial/cue-sdk/releases/download/v4.0.84/iCUESDK_4.0.84.dmg")!
    static let terms = URL(string: "https://corsairofficial.github.io/cue-sdk/#end-user-license-agreement")!
    static let imageHash = "2b818c879036fdd5e654a89cc2296d315fca07b55772609219aba4540ee1812f"
    static let binaryHash = "ce3c78de080548100b2951489b994962941260316695c2d485662399c41e762f"
    static let fm = FileManager.default

    struct Failure: LocalizedError {
        let reason: String
        var errorDescription: String? { reason }
        init(_ reason: String) { self.reason = reason }
    }

    static func matches(_ url: URL, _ expected: String) -> Bool {
        guard let data = try? Data(contentsOf: url) else { return false }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == expected
    }

    static func load(_ framework: URL) -> Bool {
        let binary = framework.appendingPathComponent("Versions/A/iCUESDK")
        guard matches(binary, binaryHash) else { return false }
        return binary.path.withCString { keyboardLoad($0) == 1 }
    }

    static func run(_ path: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw Failure("组件挂载或签名验证失败，请重新下载官方镜像。")
        }
    }

    static func install(image: URL, to framework: URL) throws {
        guard matches(image, imageHash) else {
            throw Failure("镜像校验失败，请使用海盗船官方 iCUESDK_4.0.84.dmg。")
        }
        let mount = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: mount, withIntermediateDirectories: false)
        // 只读挂载。即使卸载失败，也不能递归删除挂载点。
        defer { _ = rmdir(mount.path) }
        try run("/usr/bin/hdiutil", ["attach", "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", mount.path, image.path])
        defer { try? run("/usr/bin/hdiutil", ["detach", mount.path]) }
        let source = mount.appendingPathComponent("iCUESDK.framework")
        try run("/usr/bin/codesign", ["--verify", "--strict", "--deep", "-R=anchor apple generic and certificate leaf[subject.OU] = \"Y93VXCB8Q5\"", source.path])
        let parent = framework.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        let staged = parent.appendingPathComponent(UUID().uuidString + ".framework")
        defer { try? fm.removeItem(at: staged) }
        try fm.copyItem(at: source, to: staged)
        guard matches(staged.appendingPathComponent("Versions/A/iCUESDK"), binaryHash) else {
            throw Failure("运行库校验失败。")
        }
        if fm.fileExists(atPath: framework.path) {
            _ = try fm.replaceItemAt(framework, withItemAt: staged)
        } else {
            try fm.moveItem(at: staged, to: framework)
        }
    }

    static func fetch(to framework: URL, local: URL? = nil) async throws {
        if let local {
            try install(image: local, to: framework)
        } else {
            let request = URLRequest(url: download, timeoutInterval: 45)
            let (file, response) = try await URLSession.shared.download(for: request)
            defer { try? fm.removeItem(at: file) }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw Failure("无法从 GitHub 下载官方组件。")
            }
            try install(image: file, to: framework)
        }
        guard load(framework) else { throw Failure("无法加载 iCUE 运行库。") }
    }

    @MainActor static func prepare() async -> Bool {
        let framework = URL.applicationSupportDirectory.appendingPathComponent("K70 Pulse/4.0.84/iCUESDK.framework")
        if load(framework) { return true }
        var message = "K70 Pulse 需要 CORSAIR iCUE SDK 4.0.84 才能控制键盘。请先阅读海盗船的许可协议。选择下载或本地镜像即表示同意该协议。组件只需安装一次。"
        while true {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "安装 iCUE 运行库"
            alert.informativeText = message
            alert.addButton(withTitle: "同意并从官方下载")
            alert.addButton(withTitle: "查看许可协议")
            alert.addButton(withTitle: "同意并选择本地镜像…")
            alert.addButton(withTitle: "退出").keyEquivalent = "\u{1b}"
            var local: URL?
            switch alert.runModal() {
            case .alertFirstButtonReturn: break
            case .alertSecondButtonReturn:
                NSWorkspace.shared.open(terms)
                continue
            case .alertThirdButtonReturn:
                let panel = NSOpenPanel()
                panel.message = "选择海盗船官方 iCUESDK_4.0.84.dmg"
                guard panel.runModal() == .OK, let file = panel.url else { continue }
                local = file
            default: return false
            }
            let progress = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 64),
                                   styleMask: [.titled], backing: .buffered, defer: false)
            progress.title = "K70 Pulse · 正在安装并验证 iCUE 运行库…"
            let bar = NSProgressIndicator(frame: NSRect(x: 20, y: 22, width: 320, height: 20))
            bar.isIndeterminate = true
            progress.contentView?.addSubview(bar)
            progress.center()
            progress.makeKeyAndOrderFront(nil)
            bar.startAnimation(nil)
            defer { progress.orderOut(nil) }
            do {
                try await fetch(to: framework, local: local)
                return true
            } catch {
                message = error.localizedDescription + "\n请重试或选择官方 iCUESDK_4.0.84.dmg。安装前请阅读并同意海盗船许可协议。"
            }
        }
    }
}
