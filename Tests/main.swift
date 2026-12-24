import Foundation

func tone(_ hz:Double,_ amplitude:Double=0.06,rate:Int=48000) -> [Float] {
    (0..<2048).map {Float(amplitude*sin(2*Double.pi*hz*Double($0)/Double(rate)))}
}
let fft=Spectrum()
let silence=tone(0)
let silent=fft.analyze(silence,rate:48000,sensitivity:0)
precondition(silent.volume==0 && silent.bands.max()==0)
let lamps=[Lamp(x:13,y:135,id:1),Lamp(x:212,y:38,id:2),Lamp(x:422,y:135,id:3)]
for rate in [44100,48000,96000] {
    let positions=[70.0,800.0,7300.0].map{ hz in
        let a=Spectrum().analyze(tone(hz,rate:rate),rate:rate,sensitivity:0)
        return a.bands.firstIndex(of:a.bands.max()!)!
    }
    print(rate,positions)
    precondition(positions[0]<4 && positions[1]>6 && positions[1]<13 && positions[2]>14)
}
let bass=fft.analyze(tone(70),rate:48000,sensitivity:0)
let hi=Spectrum().analyze(tone(8000),rate:48000,sensitivity:0)
precondition(bass.bass>0.6 && hi.bass<0.05)
for mode in 0...2 {
    for palette in 0...3 {
        var style=Style(mode:mode,palette:palette)
        let active=style.render(lamps,bass)
        let idle=style.render(lamps,silent)
        precondition(zip(active,idle).contains { $0.g > $1.g || $0.r > $1.r || $0.b > $1.b })
        style.brightness=0
        precondition(style.render(lamps,bass).allSatisfy { $0.r==0 && $0.g==0 && $0.b==0 })
    }
}
for _ in 0..<40 { _=fft.analyze(silence,rate:48000,sensitivity:0) }
let fade=fft.analyze(silence,rate:48000,sensitivity:0)
precondition(fade.volume<0.001 && fade.bass<0.001)
print("PASS: silence, bass, treble, sample rates, modes, palettes, brightness, decay")

func dark(_ rgb: RGB) -> Bool { rgb.r == 0 && rgb.g == 0 && rgb.b == 0 }
var keyboard = [Lamp]()
for i in 0..<111 {
    let x = 13.0 + 409.0 * Double(i % 18) / 17.0
    let y = i >= 108 ? 8.0 : 135.0 - 19.0 * Double(i / 18)
    keyboard.append(Lamp(x:x,y:y,id:UInt32(i+1)))
}
for sensitivity in [-15.0, 0.0, 15.0] {
    let analyzer = Spectrum()
    let beat = analyzer.analyze(tone(70),rate:48000,sensitivity:sensitivity)
    let stopped = analyzer.analyze(silence,rate:48000,sensitivity:sensitivity)
    let noise = analyzer.analyze(tone(70,0.00001),rate:48000,sensitivity:sensitivity)
    let resumed = analyzer.analyze(tone(70),rate:48000,sensitivity:sensitivity)
    for mode in 0...2 {
        for palette in 0...3 {
            let style = Style(mode:mode,palette:palette,brightness:1,sensitivity:sensitivity)
            for muted in [silent,stopped,noise] {
                precondition(muted.isSilent && muted.volume == 0 && muted.bass == 0 && muted.bands.allSatisfy { $0 == 0 })
                let colors = style.render(keyboard,muted)
                precondition(colors.count == 111 && colors.allSatisfy(dark))
            }
            for playing in [beat,resumed] {
                precondition(style.render(keyboard,playing).contains { !dark($0) })
            }
        }
    }
}
var narrow = Signal(volume:1,bass:1,db:-14)
narrow.bands[0] = 0.5
let singleBand = Style().render([Lamp(x:13,y:135,id:1),Lamp(x:13,y:38,id:2),Lamp(x:422,y:135,id:3)],narrow)
precondition(!dark(singleBand[0]) && dark(singleBand[1]) && dark(singleBand[2]))
print("PASS: 111 LEDs, immediate blackout, noise gate, resume, no background or bass spill")
