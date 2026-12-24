import Foundation

struct Frame {
    var lamps = [Lamp]()
    var colors = [RGB]()
    var keyboard = "正在连接 iCUE"
    var audio = "正在连接系统音频"
    var db = -100.0
    var active = false
    var connected = false
    var hint = false
}

final class Engine {
    let queue = DispatchQueue(label:"K70.Pulse",qos:.userInitiated)
    private var timer: DispatchSourceTimer?
    private var settings = Style()
    private var running = false
    private var frame = Frame()
    private var spectrum = Spectrum()
    private var history = [Signal]()
    private var input = [Float](repeating:0,count:2048)
    private var samples = 0
    private var missing = 0
    private var quiet = 0
    private var tick = 0
    private var apiError: Int32 = 0
    private var scanAt = 0
    private var captureError: Int32 = 0
    private var sent = 0
    private var matched = 0
    private var differences = 0
    private var last = [RGB]()
    private var detected = Set<Int>()
    private var activity: NSObjectProtocol?
    private let report: URL? = {
        let args = CommandLine.arguments
        guard let i=args.firstIndex(of:"--verify"),i+1<args.count else {return nil}
        let dir=URL(fileURLWithPath:args[i+1],isDirectory:true)
        return dir.appendingPathComponent("pulse-\(ProcessInfo.processInfo.processIdentifier).log")
    }()
    var publish: ((Frame) -> Void)?
    func configure(_ style: Style) {
        queue.async { self.settings=style }
    }
    func start() {
        queue.async { [self] in
            guard !running else {return}
            running=true
            activity=ProcessInfo.processInfo.beginActivity(options:[.userInitiatedAllowingIdleSystemSleep], reason:"驱动 K70 音乐灯效")
            tick=0
            scanAt=0
            frame=Frame()
            apiError=keyboardOpen()
            openAudio()
            let source=DispatchSource.makeTimerSource(queue:queue)
            source.schedule(deadline:.now(),repeating:.milliseconds(33),leeway:.milliseconds(3))
            source.setEventHandler { [weak self] in
                autoreleasepool { self?.step() }
            }
            timer=source
            source.resume()
        }
    }
    func stop(final: Bool = false) {
        let close = { [self] in
            timer?.cancel()
            timer=nil
            running=false
            keyboardClose()
            audioClose()
            if let activity {ProcessInfo.processInfo.endActivity(activity)}
            activity=nil
            frame.colors=[]
            frame.active=false
            frame.hint=false
            frame.connected=false
            frame.audio="已暂停采集"
            frame.keyboard="灯光已交还 iCUE"
            frame.db = -100
            log("stopped")
            publish?(frame)
        }
        if final {queue.sync(execute:close)} else {queue.async(execute:DispatchWorkItem(block:close))}
    }
    private func openAudio() {
        history.removeAll()
        quiet=0
        missing=0
        spectrum=Spectrum()
        captureError=audioOpen()
    }
    private func scan() {
        scanAt=tick+45
        if apiError != 0 {apiError=keyboardOpen()}
        var lamps=[Lamp](repeating:Lamp(),count:512)
        let n=keyboardScan(&lamps)
        if n>0 {
            frame.lamps=Array(lamps.prefix(Int(n)))
            frame.keyboard="K70 RGB MK.2  ·  \(n) 个灯位"
            frame.connected=true
        } else {
            frame.connected=false
            frame.lamps=[]
            if n == 0 {frame.keyboard="请连接 K70 键盘"}
            else if n == -104 {frame.keyboard="请在 iCUE 中允许本应用"}
            else {frame.keyboard="请打开 iCUE 并启用软件 SDK"}
        }
    }
    private func step(){
        guard running else {return}
        tick += 1
        if !frame.connected && tick>=scanAt {scan()}
        if tick%60==0 && (audioChanged() != 0 || captureError != 0 || missing>90) {openAudio()}
        let rate=Int(audioRead(&input))
        if rate==0 {
            missing+=1
            input = [Float](repeating:0,count:2048)
        } else {
            samples+=1
            missing=0
        }
        let s=spectrum.analyze(input,rate:rate>0 ? rate : 48000,sensitivity:settings.sensitivity)
        quiet = s.isSilent ? quiet+1 : 0
        history.append(s)
        if history.count>17 {history.removeFirst()}
        let offset=min(history.count-1,Int((settings.delay/33).rounded()))
        let shown=history[history.count-1-offset]
        frame.db=shown.db
        frame.active = !shown.isSilent
        frame.hint=quiet>150 || captureError != 0
        if captureError != 0 {frame.audio="采集失败 (\(captureError))"}
        else if missing>60 {frame.audio="等待系统音频授权"}
        else if quiet>12 {frame.audio="等待播放音乐"}
        else {frame.audio="系统播放  ·  \(Int(max(-96,s.db))) dB"}
        if frame.connected {
            // 静音后立即发送第一帧黑色，重连时也必须主动熄灯。
            let needsBlack = frame.colors.isEmpty || frame.colors.contains { $0.r != 0 || $0.g != 0 || $0.b != 0 }
            if frame.active || needsBlack || tick%30==0 {
                frame.colors=settings.render(frame.lamps,shown)
                let result=keyboardDraw(frame.colors)
                if result != 0 {
                    keyboardClear()
                    frame.connected=false
                    frame.colors=[]
                    frame.keyboard=result==2 ? "其他应用正独占灯光" : "正在重新连接 K70"
                    scanAt=tick+45
                } else {
                    sent+=1
                    if tick<18000 && report != nil && frame.active { verify(shown) }
                }
            }
        }
        if tick<18000 && tick%15==0 {log("running")}
        if tick%2==0 {publish?(frame)}
    }
    // 验证模式仅写入汇总计数和电平，不记录音频和设备标识。
    private func verify(_ signal:Signal) {
        var read=[RGB](repeating:RGB(),count:frame.colors.count)
        if keyboardRead(&read)==0 && zip(read,frame.colors).allSatisfy({$0.r==$1.r && $0.g==$1.g && $0.b==$1.b}) {
            matched+=1
            if last.count==read.count && zip(read,last).contains(where:{abs(Int($0.g)-Int($1.g))>8 || abs(Int($0.b)-Int($1.b))>8 || abs(Int($0.r)-Int($1.r))>8}) {
                differences+=1
            }
            last=read
            if let top=signal.bands.max(),let i=signal.bands.firstIndex(of:top){detected.insert(i)}
        }
    }
    private func log(_ state:String) {
        guard let report else {return}
        let line="\(state) tick=\(tick) lamps=\(frame.lamps.count) capture=\(captureError) buffers=\(samples) db=\(Int(frame.db)) writes=\(sent) liveReadbacks=\(matched) changes=\(differences) bands=\(detected.sorted())"
        try? line.write(to:report,atomically:true,encoding:.utf8)
    }
}
