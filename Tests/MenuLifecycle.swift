// 单独的测试入口与主程序共用委托，注入内存引擎，避免占用实际键盘。
final class Engine {
    var publish: ((Frame) -> Void)?
    var starts = 0
    var stops = 0
    func configure(_ style: Style) {}
    func start() { starts += 1 }
    func stop(final: Bool = false) { stops += 1 }
}

extension Delegate {
    func checkLifecycle() {
        let notification = Notification(name: NSApplication.didFinishLaunchingNotification)
        applicationDidFinishLaunching(notification)
        precondition(window == nil && model.engine.starts == 1)
        precondition(status.button?.image != nil && status.menu != nil)
        let menu = status.menu!
        menu.update()
        precondition(menu.items.map(\.title).contains("打开配置…"))
        precondition(menu.items.last?.action == #selector(NSApplication.terminate(_:)))
        menu.performActionForItem(at: 2)
        precondition(window?.isVisible == true)
        window?.performClose(nil)
        precondition(window == nil && model.engine.stops == 0)
        precondition(!applicationShouldTerminateAfterLastWindowClosed(NSApp))
        menu.performActionForItem(at: 3)
        precondition(!model.running && toggleItem.title == "继续律动" && model.engine.stops == 1)
        _ = applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
        precondition(window?.isVisible == true && !model.running)
        window?.performClose(nil)
        menu.performActionForItem(at: 3)
        precondition(window == nil && model.running && model.engine.starts == 2 && toggleItem.title == "暂停律动")
        applicationWillTerminate(notification)
        precondition(model.engine.stops == 2)
        print("PASS: status icon, launch hidden, open, close, pause, reopen, resume, quit")
    }
}

@main
struct MenuTests {
    static func main() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let delegate = Delegate()
        withExtendedLifetime(delegate) { delegate.checkLifecycle() }
    }
}
