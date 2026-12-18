// Generates ClickTrans's app icon assets and menu bar template icon.
//
// Design: "click on selected text to translate" —
//   App icon: warm sunset gradient (orange → coral → rose) squircle with
//   two translucent selected-text lines, a white pointer cursor clicking them,
//   and a deep-plum circular badge holding the character "译".
//   Menu bar icon: template glyph of two text lines with a pointer cursor
//   clicking the second one.
//
// Usage (from the project root):
//   swift scripts/generate_icons.swift
//
// Outputs:
//   Resources/AppIcon.iconset/   (then converted to AppIcon.icns with iconutil)
//   Resources/AppIcon-1024.png
//   Resources/MenuBarIconTemplate.png      (18x18 pt, @1x)
//   Resources/MenuBarIconTemplate@2x.png   (18x18 pt, @2x = 36x36 px)
//   /tmp/clicktrans_icon_preview/          (preview PNGs for inspection)

import AppKit
import CoreGraphics
import CoreText

let scriptURL = URL(fileURLWithPath: #filePath)
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let resourcesDir = root.appendingPathComponent("Resources", isDirectory: true)
let iconsetDir = resourcesDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
let previewDir = URL(fileURLWithPath: "/tmp/clicktrans_icon_preview", isDirectory: true)

let fm = FileManager.default
try? fm.createDirectory(at: resourcesDir, withIntermediateDirectories: true)
try? fm.removeItem(at: iconsetDir)
try? fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try? fm.createDirectory(at: previewDir, withIntermediateDirectories: true)

let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

func makeContext(pixelSize: Int) -> CGContext {
    let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: srgb,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.interpolationQuality = .high
    return ctx
}

func savePNG(_ image: CGImage, to url: URL) {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        print("ERROR: failed to encode \(url.path)")
        return
    }
    try? data.write(to: url)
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

/// Returns the glyph outline path for `string`, shifted so its ink bounding box
/// is centered exactly on `center`.
func centeredTextPath(_ string: String, font: NSFont, center: CGPoint) -> CGPath {
    let attributes: [NSAttributedString.Key: Any] = [.font: font]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
    let combined = CGMutablePath()
    let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
    for run in runs {
        let count = CTRunGetGlyphCount(run)
        guard count > 0 else { continue }
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
        let runAttributes = CTRunGetAttributes(run) as NSDictionary
        guard let runFont = runAttributes[kCTFontAttributeName as String] as! CTFont? else { continue }
        for index in 0..<count {
            guard let glyphPath = CTFontCreatePathForGlyph(runFont, glyphs[index], nil) else { continue }
            var transform = CGAffineTransform(translationX: positions[index].x, y: positions[index].y)
            if let shifted = glyphPath.copy(using: &transform) {
                combined.addPath(shifted)
            }
        }
    }
    let bounds = combined.boundingBoxOfPath
    guard !bounds.isNull, !bounds.isEmpty else { return combined }
    var centering = CGAffineTransform(translationX: center.x - bounds.midX, y: center.y - bounds.midY)
    return combined.copy(using: &centering) ?? combined
}

/// Classic macOS-style pointer arrow outline in a y-down box of 52 x 86 units,
/// anchored at its tip. `scale` converts units to the target coordinate space
/// (y-up), so the arrow points up-left from `tip`.
let pointerUnitPoints: [(CGFloat, CGFloat)] = [
    (0, 0), (0, 72), (17, 58), (29, 86), (42, 80), (30, 53), (52, 53)
]

func pointerPath(tip: CGPoint, scale: CGFloat) -> CGPath {
    let path = CGMutablePath()
    for (index, point) in pointerUnitPoints.enumerated() {
        let p = CGPoint(x: tip.x + point.0 * scale, y: tip.y - point.1 * scale)
        if index == 0 {
            path.move(to: p)
        } else {
            path.addLine(to: p)
        }
    }
    path.closeSubpath()
    return path
}

// MARK: - App icon

func drawAppIcon(pixelSize: Int) -> CGImage {
    let ctx = makeContext(pixelSize: pixelSize)
    let scale = CGFloat(pixelSize) / 1024
    ctx.scaleBy(x: scale, y: scale)

    let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: iconRect, cornerWidth: 188, cornerHeight: 188, transform: nil)

    // Drop shadow under the icon body (macOS style).
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14 * scale), blur: 28 * scale, color: color(0, 0, 0, 0.22))
    ctx.addPath(squircle)
    ctx.setFillColor(color(230, 90, 90))
    ctx.fillPath()
    ctx.restoreGState()

    // Warm sunset gradient body: orange → coral → rose.
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    let bodyColors = [color(255, 184, 92), color(255, 112, 110), color(224, 64, 124)]
    let bodyGradient = CGGradient(colorsSpace: srgb, colors: bodyColors as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(
        bodyGradient,
        start: CGPoint(x: 150, y: 910),
        end: CGPoint(x: 890, y: 110),
        options: []
    )

    // Soft top-left glow.
    let glowColors = [color(255, 255, 255, 0.28), color(255, 255, 255, 0.0)]
    let glow = CGGradient(colorsSpace: srgb, colors: glowColors as CFArray, locations: [0, 1])!
    let glowCenter = CGPoint(x: 280, y: 880)
    ctx.drawRadialGradient(glow, startCenter: glowCenter, startRadius: 0, endCenter: glowCenter, endRadius: 520, options: [])
    ctx.restoreGState()

    // Subtle inner border highlight.
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: iconRect.insetBy(dx: 3, dy: 3), cornerWidth: 185, cornerHeight: 185, transform: nil))
    ctx.setStrokeColor(color(255, 255, 255, 0.22))
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()

    // Two translucent "selected text" lines.
    ctx.saveGState()
    ctx.setFillColor(color(255, 255, 255, 0.30))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 228, y: 622, width: 572, height: 112), cornerWidth: 56, cornerHeight: 56, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(color(255, 255, 255, 0.20))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 228, y: 474, width: 402, height: 112), cornerWidth: 56, cornerHeight: 56, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // Pointer cursor clicking the first line.
    let arrow = pointerPath(tip: CGPoint(x: 312, y: 728), scale: 5.2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: color(90, 16, 48, 0.32))
    ctx.setFillColor(color(255, 255, 255))
    ctx.setStrokeColor(color(255, 255, 255))
    ctx.setLineWidth(18)
    ctx.setLineJoin(.round)
    ctx.addPath(arrow)
    ctx.fillPath()
    ctx.addPath(arrow)
    ctx.strokePath()
    ctx.restoreGState()

    // Deep-plum circular badge with "译".
    let badgeCenter = CGPoint(x: 712, y: 312)
    let badgeRadius: CGFloat = 158
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 32, color: color(60, 12, 40, 0.35))
    ctx.setFillColor(color(38, 28, 78))
    ctx.addPath(CGPath(ellipseIn: CGRect(x: badgeCenter.x - badgeRadius, y: badgeCenter.y - badgeRadius, width: badgeRadius * 2, height: badgeRadius * 2), transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // Thin inner ring for definition.
    ctx.saveGState()
    let ringRadius = badgeRadius - 10
    ctx.addPath(CGPath(ellipseIn: CGRect(x: badgeCenter.x - ringRadius, y: badgeCenter.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2), transform: nil))
    ctx.setStrokeColor(color(255, 255, 255, 0.20))
    ctx.setLineWidth(5)
    ctx.strokePath()
    ctx.restoreGState()

    let yiPath = centeredTextPath("译", font: pingFang(176, weight: .semibold), center: badgeCenter)
    ctx.saveGState()
    ctx.setFillColor(color(255, 255, 255))
    ctx.addPath(yiPath)
    ctx.fillPath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

// MARK: - Menu bar template icon

/// Black-on-transparent template glyph: two text lines with a pointer cursor
/// clicking the lower one (a knocked-out gap keeps the arrow legible).
func drawMenuBarIcon(pixelSize: Int) -> CGImage {
    let ctx = makeContext(pixelSize: pixelSize)
    let scale = CGFloat(pixelSize) / 18
    ctx.scaleBy(x: scale, y: scale)

    let black = color(0, 0, 0, 1)
    ctx.setFillColor(black)
    // Text lines.
    ctx.addPath(CGPath(roundedRect: CGRect(x: 1.6, y: 12.3, width: 14.8, height: 3.3), cornerWidth: 1.65, cornerHeight: 1.65, transform: nil))
    ctx.fillPath()
    ctx.addPath(CGPath(roundedRect: CGRect(x: 1.6, y: 8.1, width: 8.4, height: 3.3), cornerWidth: 1.65, cornerHeight: 1.65, transform: nil))
    ctx.fillPath()

    let arrow = pointerPath(tip: CGPoint(x: 5.3, y: 10.9), scale: 0.112)

    // Knock-out gap around the pointer.
    ctx.saveGState()
    ctx.setBlendMode(.clear)
    ctx.setStrokeColor(color(0, 0, 0))
    ctx.setLineWidth(1.3)
    ctx.setLineJoin(.round)
    ctx.addPath(arrow)
    ctx.fillPath()
    ctx.addPath(arrow)
    ctx.strokePath()
    ctx.restoreGState()

    // Pointer itself.
    ctx.saveGState()
    ctx.setFillColor(black)
    ctx.setStrokeColor(black)
    ctx.setLineWidth(0.5)
    ctx.setLineJoin(.round)
    ctx.addPath(arrow)
    ctx.fillPath()
    ctx.addPath(arrow)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

// MARK: - Render outputs

let iconSizes: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16),
    ("icon_16x16@2x", 32),
    ("icon_32x32", 32),
    ("icon_32x32@2x", 64),
    ("icon_128x128", 128),
    ("icon_128x128@2x", 256),
    ("icon_256x256", 256),
    ("icon_256x256@2x", 512),
    ("icon_512x512", 512),
    ("icon_512x512@2x", 1024),
]

var master1024: CGImage?
for (name, pixels) in iconSizes {
    let image = drawAppIcon(pixelSize: pixels)
    savePNG(image, to: iconsetDir.appendingPathComponent("\(name).png"))
    if pixels == 1024 {
        master1024 = image
        savePNG(image, to: previewDir.appendingPathComponent("appicon-1024.png"))
        savePNG(image, to: resourcesDir.appendingPathComponent("AppIcon-1024.png"))
    }
}

func composite(_ glyph: CGImage, background: CGColor, scaleTo outSize: Int) -> CGImage {
    let ctx = makeContext(pixelSize: outSize)
    ctx.setFillColor(background)
    ctx.fill(CGRect(x: 0, y: 0, width: outSize, height: outSize))
    ctx.interpolationQuality = .high
    ctx.draw(glyph, in: CGRect(x: 0, y: 0, width: outSize, height: outSize))
    return ctx.makeImage()!
}

let menu1x = drawMenuBarIcon(pixelSize: 18)
let menu2x = drawMenuBarIcon(pixelSize: 36)
savePNG(menu1x, to: resourcesDir.appendingPathComponent("MenuBarIconTemplate.png"))
savePNG(menu2x, to: resourcesDir.appendingPathComponent("MenuBarIconTemplate@2x.png"))

let menuPreviewLarge = drawMenuBarIcon(pixelSize: 180)
savePNG(composite(menuPreviewLarge, background: color(236, 236, 236), scaleTo: 180), to: previewDir.appendingPathComponent("menubar-light-180.png"))
savePNG(composite(menuPreviewLarge, background: color(46, 46, 48), scaleTo: 180), to: previewDir.appendingPathComponent("menubar-dark-180.png"))
savePNG(composite(menu2x, background: color(236, 236, 236), scaleTo: 36), to: previewDir.appendingPathComponent("menubar-36.png"))
savePNG(composite(menu1x, background: color(236, 236, 236), scaleTo: 18), to: previewDir.appendingPathComponent("menubar-18.png"))

// Small icon mockups for legibility checks (scaled up nearest for viewing).
if let master1024 {
    for px in [64, 32, 16] {
        let ctx = makeContext(pixelSize: px * 4)
        ctx.setFillColor(color(236, 236, 236))
        ctx.fill(CGRect(x: 0, y: 0, width: px * 4, height: px * 4))
        ctx.interpolationQuality = .none
        ctx.draw(master1024, in: CGRect(x: 0, y: 0, width: px * 4, height: px * 4))
        savePNG(ctx.makeImage()!, to: previewDir.appendingPathComponent("appicon-\(px)px-4x.png"))
    }
}

print("Generated icons in \(resourcesDir.path)")
print("Preview images in \(previewDir.path)")
