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

// Interlocking ZV monogram + speech beam + resonance arcs
func fillPoly(_ pts: [(CGFloat, CGFloat)], color: CGColor) {
    let p = CGMutablePath()
    guard let first = pts.first else { return }
    p.move(to: CGPoint(x: first.0, y: first.1))
    for pt in pts.dropFirst() {
        p.addLine(to: CGPoint(x: pt.0, y: pt.1))
    }
    p.closeSubpath()
    ctx.addPath(p)
    ctx.setFillColor(color)
    ctx.fillPath()
}

let markColor = isMono ? cgColor(0xFFFFFF) : (isLight ? cgColor(0x0F172A) : cgColor(0xF1F5F9))
let beamColor = isMono ? cgColor(0xCBD5E1) : (isLight ? cgColor(0x65A30D) : cgColor(0x84CC16))

fillPoly([
    (117, 129), (281, 129), (322, 195), (316, 253), (310, 228),
    (300, 209), (290, 195), (266, 174), (176, 287), (245, 288),
    (279, 342), (379, 169), (440, 169), (317, 382), (271, 382),
    (243, 338), (72, 338), (198, 180), (81, 180),
], color: markColor)
fillPoly([(241, 234), (249, 241), (254, 250), (256, 258), (255, 271), (212, 271)], color: beamColor)
fillPoly([
    (253, 218), (260, 222), (266, 229), (272, 238), (276, 251), (276, 273),
    (267, 292), (263, 286), (269, 270), (269, 254), (262, 236), (250, 223),
], color: waveColor)
fillPoly([
    (266, 203), (270, 205), (278, 213), (287, 226), (293, 240), (296, 255),
    (296, 268), (293, 283), (287, 298), (279, 310), (274, 303), (281, 294),
    (287, 280), (289, 269), (289, 255), (285, 239), (281, 229), (272, 217), (262, 208),
], color: waveColor)

NSGraphicsContext.restoreGraphicsState()
let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outPath))
