import SwiftUI
import AppKit
import Combine
import AVFoundation

let mint = Color(red:0.31,green:0.93,blue:0.81)
let surface = Color(white:0.115)
extension Color {
    init(hex:Int) {
        self.init(red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
    }
}
final class Model: ObservableObject {
    let engine=Engine()
    @Published var frame=Frame()
    @Published var running=true
    @Published var style=Style() {
        didSet {
            engine.configure(style)
            UserDefaults.standard.set([Double(style.mode),Double(style.palette),style.brightness,style.sensitivity,style.delay],forKey:"settings1")
        }
    }
    private var player:AVAudioPlayer?
    @Published var testing=false
    init(){
        if let saved=UserDefaults.standard.array(forKey:"settings1") as? [Double],saved.count==5 {
            style=Style(mode:Int(max(0,min(2,saved[0]))),palette:Int(max(0,min(3,saved[1]))),brightness:unit(saved[2]),sensitivity:max(-15,min(15,saved[3])),delay:max(0,min(500,saved[4])))
        }
        engine.configure(style)
        engine.publish={ [weak self] frame in
            DispatchQueue.main.async {self?.frame=frame}
        }
    }
    func toggle() {
        running.toggle()
        if running {engine.start()} else {player?.stop();testing=false;engine.stop()}
    }
    func play() {
        if !running {toggle()}
        guard let file=Bundle.main.url(forResource:"beat",withExtension:"wav") else {return}
        player=try? AVAudioPlayer(contentsOf:file)
        testing=player?.play() ?? false
        DispatchQueue.main.asyncAfter(deadline:.now()+4.1){[weak self] in self?.testing=false}
    }
}
struct Board:View {
    let frame:Frame
    var body:some View {
        Canvas { ctx, size in
            let k=min(size.width/442,size.height/153)
            ctx.translateBy(x:(size.width-442*k)/2,y:(size.height-153*k)/2)
            ctx.scaleBy(x:k,y:k)
            for (i,p) in frame.lamps.enumerated() {
                let rgb=i<frame.colors.count ? frame.colors[i] : RGB()
                let col=Color(red:Double(rgb.r)/255,green:Double(rgb.g)/255,blue:Double(rgb.b)/255)
                let w:CGFloat
                switch p.id {
                case 71:w=107
                case 27:w=33
                case 28,53:w=24
                case 41:w=29
                case 54:w=38
                case 55:w=36
                case 67:w=48
                case 121:w=33
                case 196609,196610:w=32
                default:w=15
                }
                let h:CGFloat = p.id==112 || p.id==120 ? 34 : (p.y<25 ? 7 : 15)
                let rect=CGRect(x:p.x-w/2,y:p.y-h/2,width:w,height:h)
                let shape=Path(roundedRect:rect,cornerRadius:3)
                ctx.fill(shape,with:.color(Color(white:0.15)))
                ctx.blendMode = .plusLighter
                ctx.fill(shape,with:.color(col))
                ctx.blendMode = .normal
            }
        }.overlay {
            if frame.lamps.isEmpty {
                Label(frame.keyboard,systemImage:"keyboard").foregroundStyle(.secondary)
            }
        }
    }
}

struct Panel:View {
    @ObservedObject var model:Model
    var body:some View {
        VStack(spacing:18) {
            HStack(spacing:12) {
                Image(systemName:"waveform").font(.system(size:24,weight:.bold)).foregroundStyle(mint)
                Text("K70 Pulse").font(.system(size:24,weight:.bold,design:.rounded))
                Spacer()
                Button {model.play()} label:{
                    Label(model.testing ? "试听中" : "试听节拍",systemImage:"music.note")
                }.disabled(model.testing).controlSize(.large)
                Button {model.toggle()} label:{
                    Label(model.running ? "暂停" : "启动",systemImage:model.running ? "pause.fill" : "play.fill")
                        .foregroundStyle(.black).frame(width:72)
                }.buttonStyle(.borderedProminent).tint(mint).controlSize(.large).keyboardShortcut(.space,modifiers:[])
            }
            VStack(spacing:12) {
                HStack(spacing:7) {
                    Circle().fill(model.frame.connected ? mint : .gray).frame(width:7,height:7)
                    Text(model.frame.keyboard)
                    Spacer()
                    Image(systemName:"speaker.wave.2")
                    Text(model.frame.audio).monospacedDigit()
                }.font(.system(size:12,weight:.medium)).foregroundStyle(Color(white:0.81))
                Board(frame:model.frame).frame(height:186)
                HStack(spacing:4){
                    ForEach(0..<54,id:\.self){n in
                        Capsule().fill(Double(n)<unit((model.frame.db+66)/63)*54 ? mint : Color(white:0.19))
                    }
                }.frame(height:4)
            }.padding(16).background(Color(white:0.052),in:RoundedRectangle(cornerRadius:16))
            HStack(spacing:14) {
                Text("灯效").fontWeight(.medium)
                Picker("",selection:$model.style.mode){
                    Text("音乐频谱").tag(0)
                    Text("低音脉冲").tag(1)
                    Text("音量扩散").tag(2)
                }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
            }
            HStack(spacing:14) {
                Text("配色").fontWeight(.medium)
                ForEach(0..<4,id:\.self) { i in
                    Button {model.style.palette=i} label:{
                        HStack(spacing:8){
                            Capsule().fill(LinearGradient(colors:Style.colors[i].map {Color(hex:$0)},startPoint:.leading,endPoint:.trailing)).frame(width:34,height:10)
                            Text(Style.names[i])
                        }.frame(maxWidth:.infinity).frame(height:34)
                        .background(surface,in:RoundedRectangle(cornerRadius:8))
                        .overlay(RoundedRectangle(cornerRadius:8).stroke(i==model.style.palette ? mint : Color(white:0.2),lineWidth:1))
                    }.buttonStyle(.plain)
                }
            }
            HStack(spacing:26) {
                control("亮度", $model.style.brightness,0...1,0.01,"\(Int((model.style.brightness*100).rounded()))%")
                control("灵敏度",$model.style.sensitivity,-15...15,1,"\(Int(model.style.sensitivity)) dB")
                control("蓝牙延迟",$model.style.delay,0...500,10,"\(Int(model.style.delay)) ms")
            }
            HStack(spacing:8){
                if model.frame.hint && model.running {
                    Text("有声音但灯不动？请允许本应用录制系统音频，再重新启动。")
                    Spacer()
                    Button("打开权限设置"){
                        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                    }
                } else {
                    Text(model.running ? "关闭窗口后继续律动  ·  从菜单栏打开配置" : "已停止音频采集，按空格键继续")
                    Spacer()
                    Text("仅本机分析  ·  不保存音频")
                }
            }.font(.system(size:12)).foregroundStyle(.secondary).frame(height:24)
        }.padding(.horizontal,24).padding(.top,8).padding(.bottom,16).frame(width:648)
         .background(Color(red:0.097,green:0.101,blue:0.12)).tint(mint).preferredColorScheme(.dark)
    }
    func control(_ title:String,_ value:Binding<Double>,_ limits:ClosedRange<Double>,_ step:Double,_ display:String)->some View {
        VStack(spacing:6) {
            HStack{Text(title);Spacer();Text(display).monospacedDigit().foregroundStyle(mint)}
            Slider(value:value,in:limits,step:step).controlSize(.small)
        }
    }
}

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = Model()
    private var window: NSWindow?
    private lazy var status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let info = NSMenuItem(title: "K70 Pulse", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "暂停律动", action: #selector(toggle), keyEquivalent: "")
    private var playbackObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if K70_EXTERNAL_SDK
        Task { @MainActor in
            guard await SDKInstaller.prepare() else {
                NSApp.terminate(nil)
                return
            }
            startMenu()
        }
        #else
        startMenu()
        #endif
    }

    private func startMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(info)
        menu.addItem(.separator())
        let settings = menu.addItem(withTitle: "打开配置…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        settings.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "退出 K70 Pulse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        status.menu = menu
        status.button?.setAccessibilityLabel("K70 Pulse")
        playbackObserver = model.$running.sink { [weak self] running in
            guard let self else { return }
            let symbol = running ? "waveform" : "pause.circle"
            let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: "K70 Pulse")
            icon?.isTemplate = true
            self.status.button?.image = icon
            self.status.button?.toolTip = running ? "K70 Pulse" : "K70 Pulse · 已暂停"
            self.toggleItem.title = running ? "暂停律动" : "继续律动"
            self.toggleItem.image = NSImage(systemSymbolName: running ? "pause" : "play", accessibilityDescription: nil)
        }

        // 只有配置窗口处于前台时，主菜单的快捷键才会生效。
        let main = NSMenu()
        let appMenu = NSMenu()
        main.addItem(withTitle: "K70 Pulse", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "关闭配置", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        appMenu.addItem(withTitle: "退出 K70 Pulse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSApp.mainMenu = main

        model.engine.start()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            if let model = self?.model, model.running {
                model.engine.stop()
                model.engine.start()
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let frame = model.frame
        let state = frame.connected ? frame.audio : frame.keyboard
        info.title = "K70 Pulse  ·  " + (model.running ? state : "已暂停")
    }

    @objc private func toggle() {
        model.toggle()
    }

    @objc private func showSettings() {
        if window == nil {
            let view = NSHostingController(rootView: Panel(model: model))
            let panel = NSWindow(contentViewController: view)
            panel.styleMask = [.titled, .closable, .miniaturizable]
            panel.title = "K70 Pulse"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.backgroundColor = NSColor(red: 0.097, green: 0.101, blue: 0.12, alpha: 1)
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.setFrameAutosaveName("K70PulseSettings")
            if !panel.setFrameUsingName("K70PulseSettings") { panel.center() }
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // 释放配置界面，菜单栏和采集引擎共用的模型继续保留。
        window = nil
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard status.menu != nil else { return false }
        showSettings()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { model.engine.stop(final: true) }
}
@main
struct Pulse {
    static func main(){
        let app=NSApplication.shared
        let delegate=Delegate()
        app.setActivationPolicy(.accessory)
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
