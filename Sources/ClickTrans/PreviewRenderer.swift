import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Development helper: `ClickTrans --render-preview <dir>` renders the popup
/// card in every state to PNG files offscreen (no screen-recording permission
/// required), so layout can be inspected without a screenshot of the desktop.
enum PreviewRenderer {
    static func run(outputDir: String) -> Never {
        let dir = URL(fileURLWithPath: outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let sampleResult = "你好，世界！这是 ClickTrans 的一次测试。选中任意应用中的文字，即可在弹出的卡片中一键翻译、解释或搜索。"
        let longResult = String(
            repeating: "这是一段用于测试长文本滚动效果的内容。ClickTrans 会在固定高度的卡片中显示可滚动的结果区域。",
            count: 8
        )

        let states: [(String, (PopupContentView) -> Void)] = [
            ("ask", { view in
                view.showAsk(snippet: "Hello world, this is ClickTrans. Select any text in any app and translate it with one click.")
            }),
            ("loading", { view in
                view.showLoading(action: .translate)
            }),
            ("result", { view in
                view.showResult(sampleResult, isError: false)
            }),
            ("result-long", { view in
                view.showResult(longResult, isError: false)
            }),
            ("error", { view in
                view.showResult("请求失败：401 Unauthorized。请检查设置中的 API Key。", isError: true)
            }),
        ]

        let appearances: [(String, NSAppearance.Name)] = [
            ("light", .aqua),
            ("dark", .darkAqua),
        ]

        for (appearanceName, appearanceID) in appearances {
            NSApp.appearance = NSAppearance(named: appearanceID)
            for (name, configure) in states {
                let view = PopupContentView(frame: NSRect(x: 0, y: 0, width: PopupContentView.panelWidth, height: 120))
                view.appearance = NSAppearance(named: appearanceID)
                configure(view)
                let size = view.preferredContentSize()
                view.frame = NSRect(origin: .zero, size: size)
                view.layoutSubtreeIfNeeded()
                // A second pass lets the text view settle after its frame changed.
                view.layoutSubtreeIfNeeded()

                guard let rep = capture(view, dark: appearanceName == "dark") else {
                    print("failed to render \(name)-\(appearanceName)")
                    continue
                }
                let url = dir.appendingPathComponent("\(name)-\(appearanceName).png")
                if let data = rep.representation(using: .png, properties: [:]) {
                    try? data.write(to: url)
                    print("wrote \(url.path) (\(Int(size.width))x\(Int(size.height)))")
                }
            }

            // Settings window (framed like a real window on an opaque backdrop).
            let controller = SettingsWindowController()
            controller.loadValues()
            if let window = controller.window, let content = window.contentView {
                window.appearance = NSAppearance(named: appearanceID)
                content.layoutSubtreeIfNeeded()
                content.displayIfNeeded()
                if let contentRep = cachedContentRep(content),
                   let image = composeSettingsWindow(
                    content: contentRep,
                    contentSize: content.bounds.size,
                    dark: appearanceName == "dark"
                   ),
                   let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
                    let url = dir.appendingPathComponent("settings-\(appearanceName).png")
                    try? data.write(to: url)
                    print("wrote \(url.path) (\(image.width)x\(image.height))")
                }
            }
            controller.window?.close()
        }
        exit(0)
    }

    /// Development helper: `ClickTrans --render-gif <file>` renders an animated
    /// GIF of the popup flow (ask → loading → streaming result) offscreen, for
    /// documentation and demos.
    static func runGIF(outputPath: String) -> Never {
        NSApp.appearance = NSAppearance(named: .aqua)
        let snippet = "Hello world, this is ClickTrans. Select any text in any app and translate it with one click."
        let translation = "你好，世界！这是 ClickTrans。在任意应用中选中文字，即可一键翻译、解释或搜索，无需切换窗口。"

        enum Step {
            case ask
            case loading
            case partial(String)
            case final(String)
        }

        var timeline: [(Step, Double)] = []
        timeline.append((.ask, 1.1))
        timeline.append((.loading, 0.55))
        let chars = Array(translation)
        for fraction in [0.12, 0.24, 0.36, 0.48, 0.6, 0.72, 0.84, 0.94] {
            let count = max(1, Int(Double(chars.count) * fraction))
            timeline.append((.partial(String(chars[0..<count])), 0.085))
        }
        timeline.append((.final(translation), 2.0))

        let canvasSize = NSSize(width: 440, height: 168)
        let pixelScale: CGFloat = 2
        let view = PopupContentView(frame: NSRect(x: 0, y: 0, width: PopupContentView.panelWidth, height: 120))
        view.appearance = NSAppearance(named: .aqua)

        var frames: [(CGImage, Double)] = []
        for (step, delay) in timeline {
            switch step {
            case .ask:
                view.showAsk(snippet: snippet)
            case .loading:
                view.showLoading(action: .translate)
            case .partial(let text), .final(let text):
                view.showResult(text, isError: false)
            }
            let size = view.preferredContentSize()
            view.frame = NSRect(origin: .zero, size: size)
            view.layoutSubtreeIfNeeded()
            view.layoutSubtreeIfNeeded()
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let frame = composeFrame(card: rep, cardSize: size, canvas: canvasSize, scale: pixelScale) else { continue }
            frames.append((frame, delay))
            if frames.count == 2, let png = NSBitmapImageRep(cgImage: frame).representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "/tmp/clicktrans_preview/gif-frame-check.png"))
            }
        }

        writeGIF(frames: frames, to: URL(fileURLWithPath: outputPath))
        print("wrote \(outputPath) (\(frames.count) frames)")
        exit(0)
    }

    private static func composeFrame(card: NSBitmapImageRep, cardSize: NSSize, canvas: NSSize, scale: CGFloat) -> CGImage? {
        let widthPx = Int(canvas.width * scale)
        let heightPx = Int(canvas.height * scale)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: widthPx,
                height: heightPx,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        ctx.interpolationQuality = .high

        // Soft neutral backdrop.
        let backdropColors = [
            CGColor(srgbRed: 0.965, green: 0.972, blue: 0.988, alpha: 1),
            CGColor(srgbRed: 0.902, green: 0.916, blue: 0.953, alpha: 1),
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: backdropColors, locations: [0, 1]) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: canvas.height),
                end: CGPoint(x: 0, y: 0),
                options: []
            )
        }

        let margin: CGFloat = 20
        let cardRect = CGRect(
            x: (canvas.width - cardSize.width) / 2,
            y: canvas.height - margin - cardSize.height,
            width: cardSize.width,
            height: cardSize.height
        )
        let clip = CGPath(roundedRect: cardRect, cornerWidth: 12, cornerHeight: 12, transform: nil)

        // Card body + drop shadow (the popover material itself is drawn by the
        // window server, so use a flat light fill as stand-in).
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.20))
        ctx.setFillColor(CGColor(srgbRed: 0.975, green: 0.976, blue: 0.985, alpha: 1))
        ctx.addPath(clip)
        ctx.fillPath()
        ctx.restoreGState()

        // Cached controls/text on top, clipped to the card shape.
        ctx.saveGState()
        ctx.addPath(clip)
        ctx.clip()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        card.draw(in: cardRect)
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()

        return ctx.makeImage()
    }

    private static func writeGIF(frames: [(CGImage, Double)], to url: URL) {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else {
            print("failed to create GIF destination at \(url.path)")
            return
        }
        let fileProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ]
        CGImageDestinationSetProperties(destination, fileProperties as CFDictionary)
        for (image, delay) in frames {
            let frameProperties: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [
                    kCGImagePropertyGIFDelayTime: delay,
                    kCGImagePropertyGIFUnclampedDelayTime: delay,
                ]
            ]
            CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
        }
        CGImageDestinationFinalize(destination)
    }

    private static func cachedContentRep(_ view: NSView) -> NSBitmapImageRep? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    /// Composite the cached (transparent-backed) view onto an opaque backdrop.
    private static func capture(_ view: NSView, dark: Bool) -> NSBitmapImageRep? {
        guard let content = cachedContentRep(view) else { return nil }
        let size = view.bounds.size
        let pixelWidth = max(content.pixelsWide, Int(size.width))
        let pixelHeight = max(content.pixelsHigh, Int(size.height))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.scaleBy(x: CGFloat(pixelWidth) / size.width, y: CGFloat(pixelHeight) / size.height)
        // The popover material is drawn by the window server, so composite the
        // cached content onto an opaque stand-in background.
        let background = dark
            ? CGColor(srgbRed: 0.17, green: 0.17, blue: 0.18, alpha: 1)
            : CGColor(srgbRed: 0.98, green: 0.98, blue: 0.98, alpha: 1)
        ctx.setFillColor(background)
        ctx.fill(CGRect(origin: .zero, size: size))

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        content.draw(in: CGRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()

        guard let image = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image)
    }

    /// Frames the settings content inside a macOS-style window (title bar with
    /// traffic lights, rounded corners, drop shadow) on an opaque branded
    /// backdrop, so the README screenshot looks right on light and dark pages.
    private static func composeSettingsWindow(content: NSBitmapImageRep, contentSize: NSSize, dark: Bool) -> CGImage? {
        let margin: CGFloat = 40
        let titleBarHeight: CGFloat = 38
        let windowWidth = contentSize.width
        let windowHeight = contentSize.height + titleBarHeight
        let canvasWidth = windowWidth + margin * 2
        let canvasHeight = windowHeight + margin * 2

        let canvas = NSImage(size: NSSize(width: canvasWidth, height: canvasHeight))
        canvas.lockFocus()
        guard let graphicsContext = NSGraphicsContext.current else {
            canvas.unlockFocus()
            return nil
        }
        let ctx = graphicsContext.cgContext
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

        // Opaque backdrop: warm cream → soft rose (light) or deep plum (dark).
        let backdropColors: [CGColor] = dark
            ? [
                CGColor(srgbRed: 0.145, green: 0.105, blue: 0.22, alpha: 1),
                CGColor(srgbRed: 0.26, green: 0.13, blue: 0.27, alpha: 1),
            ]
            : [
                CGColor(srgbRed: 1.0, green: 0.945, blue: 0.902, alpha: 1),
                CGColor(srgbRed: 0.984, green: 0.882, blue: 0.925, alpha: 1),
            ]
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: backdropColors as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: canvasHeight),
                end: CGPoint(x: canvasWidth, y: 0),
                options: []
            )
        }

        let windowRect = CGRect(x: margin, y: margin, width: windowWidth, height: windowHeight)
        let radius: CGFloat = 12
        let windowPath = CGPath(roundedRect: windowRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        // Window shadow + body.
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: dark ? -12 : -10),
            blur: dark ? 40 : 34,
            color: dark
                ? CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.55)
                : CGColor(srgbRed: 0.35, green: 0.12, blue: 0.2, alpha: 0.22)
        )
        ctx.setFillColor(dark
            ? CGColor(srgbRed: 0.122, green: 0.122, blue: 0.14, alpha: 1)
            : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.addPath(windowPath)
        ctx.fillPath()
        ctx.restoreGState()

        // Title bar.
        ctx.saveGState()
        ctx.addPath(windowPath)
        ctx.clip()
        let titleBarRect = CGRect(x: windowRect.minX, y: windowRect.maxY - titleBarHeight, width: windowWidth, height: titleBarHeight)
        ctx.setFillColor(dark
            ? CGColor(srgbRed: 0.173, green: 0.173, blue: 0.196, alpha: 1)
            : CGColor(srgbRed: 0.953, green: 0.953, blue: 0.965, alpha: 1))
        ctx.fill(titleBarRect)
        ctx.setFillColor(dark
            ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.08)
            : CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.09))
        ctx.fill(CGRect(x: windowRect.minX, y: titleBarRect.minY, width: windowWidth, height: 1))

        // Traffic lights.
        let lights: [(CGFloat, CGFloat, CGFloat)] = [
            (1.0, 0.373, 0.341),
            (0.996, 0.737, 0.180),
            (0.157, 0.784, 0.251),
        ]
        for (index, light) in lights.enumerated() {
            let center = CGPoint(x: windowRect.minX + 20 + CGFloat(index) * 20, y: titleBarRect.midY)
            ctx.setFillColor(CGColor(srgbRed: light.0, green: light.1, blue: light.2, alpha: 1))
            ctx.addEllipse(in: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
            ctx.fillPath()
        }
        ctx.restoreGState()

        // Window title.
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: dark
                ? NSColor(calibratedWhite: 0.85, alpha: 1)
                : NSColor(calibratedWhite: 0.26, alpha: 1),
        ]
        let title = NSAttributedString(string: "ClickTrans 设置", attributes: titleAttributes)
        let titleSize = title.size()
        title.draw(at: CGPoint(
            x: windowRect.midX - titleSize.width / 2,
            y: titleBarRect.midY - titleSize.height / 2
        ))

        // Content area: first flatten the cached controls into a standalone
        // NSImage via lockFocus (the same path that works for the popup
        // views), then draw it inside the window frame.
        let flattenFill: NSColor = dark
            ? NSColor(srgbRed: 0.122, green: 0.122, blue: 0.14, alpha: 1)
            : NSColor(calibratedWhite: 1, alpha: 1)
        let flattened = NSImage(size: contentSize)
        flattened.lockFocus()
        flattenFill.setFill()
        NSRect(origin: .zero, size: contentSize).fill()
        content.draw(in: NSRect(origin: .zero, size: contentSize))
        flattened.unlockFocus()

        let contentRect = CGRect(x: windowRect.minX, y: windowRect.minY, width: windowWidth, height: contentSize.height)
        ctx.saveGState()
        ctx.addPath(windowPath)
        ctx.clip()
        flattened.draw(in: contentRect, from: .zero, operation: .sourceOver, fraction: 1)
        ctx.restoreGState()

        // Subtle window outline.
        ctx.addPath(windowPath)
        ctx.setStrokeColor(dark
            ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14)
            : CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.12))
        ctx.setLineWidth(1)
        ctx.strokePath()

        canvas.unlockFocus()

        guard let tiff = canvas.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let cgImage = bitmap.cgImage else { return nil }
        return cgImage
    }
}
