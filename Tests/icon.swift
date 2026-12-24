import AppKit

// 通过系统解码器回读，确认每个倍率都保留透明圆角、深色底和中间的波形。
let iconset = URL(fileURLWithPath: CommandLine.arguments[1])
var failures = 0
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let n = points * scale
        guard let data = try? Data(contentsOf: iconset.appendingPathComponent(name)),
              let bitmap = NSBitmapImageRep(data: data),
              bitmap.pixelsWide == n, bitmap.pixelsHigh == n,
              let corner = bitmap.colorAt(x: 0, y: 0),
              let bg = bitmap.colorAt(x: n/2, y: n/6)?.usingColorSpace(.sRGB),
              let wave = bitmap.colorAt(x: n/2, y: n/2)?.usingColorSpace(.sRGB),
              corner.alphaComponent < 0.05,
              bg.alphaComponent > 0.95, bg.blueComponent < 0.23,
              wave.blueComponent > 0.5, wave.alphaComponent > 0.95 else {
            print("FAIL", name)
            failures += 1
            continue
        }
        print("PASS", name)
    }
}
exit(failures == 0 ? 0 : 1)
