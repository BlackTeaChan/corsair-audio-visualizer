import Foundation
import Accelerate

struct Signal {
    var bands = [Double](repeating: 0, count: 20)
    var volume = 0.0
    var bass = 0.0
    var db = -100.0
    var isSilent: Bool { db <= -84 }
}
func unit(_ x: Double) -> Double { min(1,max(0,x)) }

final class Spectrum {
    private let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: 2048, isHalfWindow: false)
    private let fft = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2))!
    private var real = [Float](repeating:0,count:2048)
    private var imag = [Float](repeating:0,count:2048)
    private var peak = -40.0
    deinit { vDSP_destroy_fftsetup(fft) }

    func analyze(_ input: [Float], rate: Int, sensitivity: Double) -> Signal {
        var rms: Float = 0
        vDSP_rmsqv(input,1,&rms,2048)
        let db = 20*log10(max(0.000001,Double(rms)))
        var signal = Signal(db: db)
        peak = max(-60,db,peak-0.28)
        // 静音时直接返回全零频段，不保留上一次鼓点或能量。
        guard !signal.isSilent else { return signal }
        let level = unit((db-peak+31+sensitivity)/36) * unit((db+85+sensitivity*0.5)/16)
        signal.volume = level
        vDSP_vmul(input,1,window,1,&real,1,2048)
        vDSP_vclr(&imag,1,2048)
        real.withUnsafeMutableBufferPointer { r in
            imag.withUnsafeMutableBufferPointer { i in
                var z = DSPSplitComplex(realp:r.baseAddress!,imagp:i.baseAddress!)
                vDSP_fft_zip(fft,&z,1,11,FFTDirection(FFT_FORWARD))
            }
        }
        // 每个频段只用当前窗口的能量，补偿高频衰减。
        var raw = [Double](repeating:0,count:20)
        var top = 0.000001
        for i in 1..<1024 {
            let hz = Double(i*rate)/2048
            if hz > 17000 { break }
            let index = Int(min(19,max(0,log(hz/43)/log(1.35))))
            let mag = hypot(Double(real[i]),Double(imag[i])) * pow(hz/400,0.32)
            raw[index] = max(raw[index],mag)
            top = max(top,mag)
        }
        for i in 0..<20 {
            let amp = unit((20*log10(max(raw[i]/top,1e-6))+40)/40)
            signal.bands[i] = amp * level * 1.12
        }
        let kick = signal.bands.prefix(5).max() ?? 0
        signal.bass = pow(kick,2.4)
        return signal
    }
}

struct Style {
    var mode = 0
    var palette = 0
    var brightness = 0.78
    var sensitivity = 0.0
    var delay = 0.0
    static let names = ["极光","落日","海潮","霓虹"]
    static let colors: [[Int]] = [
        [0x24f4ba,0x12bbff,0x665bff,0xf64bbb],
        [0xffcc4b,0xff7733,0xff345c,0xb849ff],
        [0x2352ff,0x008dff,0x18efee,0xbbfff4],
        [0xad44ff,0xff2ea1,0xff564a,0xffdf49]
    ]
    func color(_ t: Double, _ intensity: Double) -> RGB {
        let f = unit(t)*3
        let i = min(2,Int(f))
        let gradient = Self.colors[palette]
        func channel(_ shift: Int) -> UInt8 {
            let a = Double((gradient[i] >> shift) & 255)
            let b = Double((gradient[i+1] >> shift) & 255)
            return UInt8(min(255,(a+(b-a)*(f-Double(i)))*unit(intensity)*unit(brightness)))
        }
        return RGB(r:channel(16),g:channel(8),b:channel(0))
    }
    func render(_ lamps: [Lamp], _ signal: Signal) -> [RGB] {
        // 保持 iCUE 的不透明控制层，逐灯写入纯黑，避免露出下方的灯效。
        if signal.isSilent { return Array(repeating: RGB(), count: lamps.count) }
        return lamps.map { lamp in
            let x = unit((lamp.x-13)/409)
            let y = unit((135-lamp.y)/98)
            let f = x*19
            let i = min(18,Int(f))
            let a = signal.bands[i]
            let b = signal.bands[i+1]
            let h = a + (b-a)*(f-Double(i))
            if lamp.y < 26 {
                return color(x,signal.bass)
            }
            switch mode {
            case 1:
                return color(0.15+0.80*signal.bass, 0.82*signal.bass+0.16*h)
            case 2:
                let d = abs(x-0.5)*2
                let bar = unit((signal.volume-d)*12)
                return color(d,bar*(0.32+0.48*h+0.2*signal.bass))
            default:
                let bar = unit((h-0.89*y)*6)
                return color(x*0.73+y*0.27,bar*(0.35+0.68*h))
            }
        }
    }
}
