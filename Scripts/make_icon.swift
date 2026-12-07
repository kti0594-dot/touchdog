import AppKit

// 1024x1024 앱 아이콘 PNG 생성
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let size = 1024

guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
rep.size = NSSize(width: size, height: size)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let canvas = NSRect(x: 0, y: 0, width: size, height: size)
let body = canvas.insetBy(dx: 100, dy: 100)
let path = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
NSGradient(colors: [NSColor(calibratedRed: 0.20, green: 0.22, blue: 0.30, alpha: 1),
                    NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.10, alpha: 1)])?
    .draw(in: path, angle: -90)

// 터치바 모양 띠
let strip = NSRect(x: body.minX + 90, y: body.midY - 70, width: body.width - 180, height: 140)
NSGradient(colors: [NSColor(calibratedRed: 0.35, green: 0.55, blue: 1.0, alpha: 1),
                    NSColor(calibratedRed: 0.65, green: 0.40, blue: 1.0, alpha: 1)])?
    .draw(in: NSBezierPath(roundedRect: strip, xRadius: 40, yRadius: 40), angle: 0)

// 앱 아이콘 자리 점
NSColor.white.withAlphaComponent(0.95).setFill()
let count = 5
let slot = strip.width / CGFloat(count)
for i in 0..<count {
    let r = NSRect(x: strip.minX + slot * CGFloat(i) + slot / 2 - 32, y: strip.midY - 32, width: 64, height: 64)
    NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16).fill()
}

NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
try data.write(to: URL(fileURLWithPath: output))
