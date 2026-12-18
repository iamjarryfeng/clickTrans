// Generates the README / GitHub social preview banner (1280x640):
//   docs/images/banner.png
//
// Usage (from the project root):
//   swift scripts/generate_banner.swift

import AppKit
import CoreGraphics

let scriptURL = URL(fileURLWithPath: #filePath)
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let iconURL = root.appendingPathComponent("Resources/AppIcon-1024.png")
let outputDir = root.appendingPathComponent("docs/images", isDirectory: true)
let outputURL = outputDir.appendingPathComponent("banner.png")

try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let width = 1280
let height = 640
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

func roundedFont(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let desc = base.fontDescriptor.withDesign(.rounded), let font = NSFont(descriptor: desc, size: size) {
        return font
    }
    return base
}

func pingFang(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let name = weight >= .semibold ? "PingFangSC-Semibold" : "PingFangSC-Medium"
    return NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size, weight: weight)
}

guard let ctx = CGContext(
    data: nil,
    width: width,
    height: height,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: srgb,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { fatalError("cannot create context") }
ctx.interpolationQuality = .high

// Background: sunset gradient matching the app icon.
let backgroundColors = [color(255, 178, 94), color(255, 107, 107), color(222, 63, 124)]
let background = CGGradient(colorsSpace: srgb, colors: backgroundColors as CFArray, locations: [0, 0.52, 1])!
ctx.drawLinearGradient(
    background,
    start: CGPoint(x: 0, y: CGFloat(height)),
    end: CGPoint(x: CGFloat(width), y: 0),
    options: []
)

// Soft glow top-left.
let glow = CGGradient(colorsSpace: srgb, colors: [color(255, 255, 255, 0.24), color(255, 255, 255, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 180, y: 600), startRadius: 0, endCenter: CGPoint(x: 180, y: 600), endRadius: 640, options: [])

// Decorative concentric rings on the right.
ctx.saveGState()
for (index, radius) in [210.0, 330.0, 450.0].enumerated() {
    let alpha = 0.09 - Double(index) * 0.02
    ctx.setStrokeColor(color(255, 255, 255, CGFloat(alpha)))
    ctx.setLineWidth(2)
    ctx.addEllipse(in: CGRect(x: 1180 - radius, y: 110 - radius, width: radius * 2, height: radius * 2))
    ctx.strokePath()
}
ctx.restoreGState()

// App icon on the left with a soft shadow.
if let iconImage = NSImage(contentsOf: iconURL) {
    let iconSize: CGFloat = 320
    let iconRect = CGRect(x: 96, y: (CGFloat(height) - iconSize) / 2, width: iconSize, height: iconSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.shadowBlurRadius = 40
    shadow.shadowColor = NSColor(calibratedRed: 0.35, green: 0.05, blue: 0.18, alpha: 0.38)
    shadow.set()
    iconImage.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
}

// Right-side text block.
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

func draw(_ string: String, font: NSFont, color: NSColor, at point: CGPoint, kern: CGFloat = 0) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .kern: kern,
    ]
    NSAttributedString(string: string, attributes: attributes).draw(at: point)
}

let textX: CGFloat = 456

// Eyebrow label.
draw(
    "OPEN SOURCE  ·  macOS 14+",
    font: roundedFont(21, weight: .semibold),
    color: NSColor(calibratedWhite: 1, alpha: 0.82),
    at: CGPoint(x: textX, y: 486),
    kern: 3.2
)

// Title.
let titleFont = roundedFont(118, weight: .heavy)
draw(
    "ClickTrans",
    font: titleFont,
    color: .white,
    at: CGPoint(x: textX - 4, y: 352)
)

// Tagline.
draw(
    "划词即译 · 原生轻量的 macOS AI 翻译浮窗",
    font: pingFang(34, weight: .semibold),
    color: NSColor(calibratedWhite: 1, alpha: 0.96),
    at: CGPoint(x: textX, y: 286)
)

// Feature pills.
let pills = ["原生 AppKit", "流式输出", "双向翻译", "多模型端点"]
let pillFont = pingFang(21, weight: .medium)
var pillX = textX
let pillY: CGFloat = 196
let pillHeight: CGFloat = 44
for pill in pills {
    let attributes: [NSAttributedString.Key: Any] = [.font: pillFont]
    let textWidth = ceil(NSAttributedString(string: pill, attributes: attributes).size().width)
    let pillWidth = textWidth + 36
    let rect = CGRect(x: pillX, y: pillY, width: pillWidth, height: pillHeight)
    let path = CGPath(roundedRect: rect, cornerWidth: pillHeight / 2, cornerHeight: pillHeight / 2, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(color(255, 255, 255, 0.18))
    ctx.fillPath()
    ctx.addPath(path)
    ctx.setStrokeColor(color(255, 255, 255, 0.38))
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()
    // Restore text drawing context after raw CG calls.
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let textSize = NSAttributedString(string: pill, attributes: attributes).size()
    draw(
        pill,
        font: pillFont,
        color: .white,
        at: CGPoint(x: pillX + (pillWidth - textSize.width) / 2, y: pillY + (pillHeight - textSize.height) / 2 + 1)
    )
    pillX += pillWidth + 12
}

// Footer meta.
draw(
    "Select any text  →  translate, explain, or search  ·  MIT License",
    font: roundedFont(22, weight: .medium),
    color: NSColor(calibratedWhite: 1, alpha: 0.86),
    at: CGPoint(x: textX, y: 112)
)

NSGraphicsContext.restoreGraphicsState()

guard let image = ctx.makeImage() else { fatalError("cannot make image") }
let rep = NSBitmapImageRep(cgImage: image)
guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("cannot encode PNG") }
try data.write(to: outputURL)
print("wrote \(outputURL.path)")
