import AppKit
import Foundation

// Renders Zalvik Voice's original abstract Z + precision audio waveform symbol.
// Usage: swift make_icon.swift <out.png> [dark|light|mono] [size]
guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift make_icon.swift <out.png> [dark|light|mono] [size]\n", stderr)
    exit(1)
}
let outPath = CommandLine.arguments[1]
let variant = CommandLine.arguments.count >= 3 ? CommandLine.arguments[2] : "dark"
let size: CGFloat = CommandLine.arguments.count >= 4 ? CGFloat(Double(CommandLine.arguments[3]) ?? 1024) : 1024

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Flip top-down so geometry matches SVG (0,0 top-left)
ctx.translateBy(x: 0, y: size)
ctx.scaleBy(x: 1, y: -1)

let scale = size / 512.0
ctx.scaleBy(x: scale, y: scale)

func cgColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: alpha
    )
}

let isLight = (variant == "light")
let isMono = (variant == "mono")

let bgColor: CGColor
let tileColor: CGColor
let borderColor: CGColor
let zColor: CGColor
let waveColor: CGColor

if isMono {
    bgColor = cgColor(0x0B1120)
    tileColor = cgColor(0x0B1120)
    borderColor = cgColor(0xFFFFFF, alpha: 0.35)
    zColor = cgColor(0xFFFFFF)
    waveColor = cgColor(0xCBD5E1)
} else if isLight {
    bgColor = cgColor(0xF8FAFC)
    tileColor = cgColor(0xFFFFFF)
    borderColor = cgColor(0xCBD5E1)
    zColor = cgColor(0x0F766E)
    waveColor = cgColor(0x2563EB)
} else {
    bgColor = cgColor(0x0B1120)
    tileColor = cgColor(0x162033)
    borderColor = cgColor(0x334155)
    zColor = cgColor(0x2DD4BF)
    waveColor = cgColor(0x60A5FA)
}

// Outer rounded badge (matches macOS squircle proportion ~32px pad on 512 canvas)
let pad: CGFloat = 32
let cardRect = CGRect(x: pad, y: pad, width: 512 - pad * 2, height: 512 - pad * 2)
let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 102, cornerHeight: 102, transform: nil)
ctx.addPath(cardPath)
ctx.setFillColor(bgColor)
ctx.fillPath()

// Subtle inner surface tile for workstation depth without glow clutter
let innerRect = CGRect(x: pad + 18, y: pad + 18, width: 512 - (pad + 18) * 2, height: 512 - (pad + 18) * 2)
let innerPath = CGPath(roundedRect: innerRect, cornerWidth: 84, cornerHeight: 84, transform: nil)
ctx.addPath(innerPath)
ctx.setFillColor(tileColor)
ctx.fillPath()

ctx.addPath(cardPath)
ctx.setStrokeColor(borderColor)
ctx.setLineWidth(6)
ctx.strokePath()

// Abstract Z stroke
let zPath = CGMutablePath()
zPath.move(to: CGPoint(x: 136, y: 146))
zPath.addLine(to: CGPoint(x: 376, y: 146))
zPath.addLine(to: CGPoint(x: 144, y: 366))
zPath.addLine(to: CGPoint(x: 376, y: 366))
ctx.addPath(zPath)
ctx.setStrokeColor(zColor)
ctx.setLineWidth(40)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

// Horizontal audio waveform pulse slicing through the Z waist
let wavePath = CGMutablePath()
wavePath.move(to: CGPoint(x: 92, y: 256))
wavePath.addLine(to: CGPoint(x: 158, y: 256))
wavePath.addLine(to: CGPoint(x: 194, y: 194))
wavePath.addLine(to: CGPoint(x: 236, y: 322))
wavePath.addLine(to: CGPoint(x: 280, y: 176))
wavePath.addLine(to: CGPoint(x: 322, y: 298))
wavePath.addLine(to: CGPoint(x: 356, y: 236))
wavePath.addLine(to: CGPoint(x: 382, y: 256))
wavePath.addLine(to: CGPoint(x: 420, y: 256))

// Crisp dark/light cutout stroke under pulse so intersection stays unmistakable at 16px
ctx.addPath(wavePath)
ctx.setStrokeColor(tileColor)
ctx.setLineWidth(38)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

ctx.addPath(wavePath)
ctx.setStrokeColor(waveColor)
ctx.setLineWidth(20)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

NSGraphicsContext.restoreGraphicsState()
let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outPath))
