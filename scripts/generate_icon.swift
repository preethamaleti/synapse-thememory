import AppKit

func renderAppIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.1
    let squircleRect = rect.insetBy(dx: inset, dy: inset)
    let cornerRadius = size * 0.22

    // 1. Drop shadow for icon squircle
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.04),
        blur: size * 0.08,
        color: NSColor.black.withAlphaComponent(0.45).cgColor
    )

    let squirclePath = NSBezierPath(roundedRect: squircleRect, xRadius: cornerRadius, yRadius: cornerRadius)
    squirclePath.addClip()

    // 2. Base Background: Deep Space Navy / Indigo gradient
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let topColor = NSColor(red: 0.08, green: 0.14, blue: 0.28, alpha: 1.0).cgColor
    let botColor = NSColor(red: 0.02, green: 0.04, blue: 0.10, alpha: 1.0).cgColor
    let bgGradient = CGGradient(colorsSpace: colorSpace, colors: [topColor, botColor] as CFArray, locations: [0.0, 1.0])!

    ctx.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: squircleRect.midX, y: squircleRect.maxY),
        end: CGPoint(x: squircleRect.midX, y: squircleRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Re-clip for internal contents
    ctx.saveGState()
    let innerClip = NSBezierPath(roundedRect: squircleRect, xRadius: cornerRadius, yRadius: cornerRadius)
    innerClip.addClip()

    // 3. Subtle background circuit board grid lines
    ctx.setStrokeColor(NSColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 0.15).cgColor)
    ctx.setLineWidth(max(1.0, size * 0.005))
    let gridSpacing = size * 0.08
    var x = squircleRect.minX
    while x <= squircleRect.maxX {
        ctx.move(to: CGPoint(x: x, y: squircleRect.minY))
        ctx.addLine(to: CGPoint(x: x, y: squircleRect.maxY))
        x += gridSpacing
    }
    var y = squircleRect.minY
    while y <= squircleRect.maxY {
        ctx.move(to: CGPoint(x: squircleRect.minX, y: y))
        ctx.addLine(to: CGPoint(x: squircleRect.maxX, y: y))
        y += gridSpacing
    }
    ctx.strokePath()

    // 4. Center memory clipboard glyph
    let iconRect = squircleRect.insetBy(dx: size * 0.18, dy: size * 0.18)

    // Inner glowing clipboard base
    let boardWidth = iconRect.width * 0.72
    let boardHeight = iconRect.height * 0.88
    let boardX = iconRect.midX - boardWidth / 2
    let boardY = iconRect.midY - boardHeight / 2 - size * 0.02
    let boardRect = CGRect(x: boardX, y: boardY, width: boardWidth, height: boardHeight)
    let boardCorner = size * 0.05

    let boardPath = NSBezierPath(roundedRect: boardRect, xRadius: boardCorner, yRadius: boardCorner)

    // Board gradient (frosted slate glass)
    let boardTop = NSColor(red: 0.14, green: 0.22, blue: 0.38, alpha: 0.95).cgColor
    let boardBot = NSColor(red: 0.09, green: 0.13, blue: 0.22, alpha: 0.95).cgColor
    let boardGrad = CGGradient(colorsSpace: colorSpace, colors: [boardTop, boardBot] as CFArray, locations: [0.0, 1.0])!

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.02),
        blur: size * 0.04,
        color: NSColor(red: 0.0, green: 0.4, blue: 1.0, alpha: 0.3).cgColor
    )
    boardPath.addClip()
    ctx.drawLinearGradient(
        boardGrad,
        start: CGPoint(x: boardRect.midX, y: boardRect.maxY),
        end: CGPoint(x: boardRect.midX, y: boardRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Board stroke
    ctx.saveGState()
    ctx.setStrokeColor(NSColor(red: 0.3, green: 0.6, blue: 1.0, alpha: 0.6).cgColor)
    ctx.setLineWidth(max(1.5, size * 0.012))
    boardPath.stroke()
    ctx.restoreGState()

    // 5. Metallic Clip top
    let clipWidth = boardWidth * 0.44
    let clipHeight = size * 0.075
    let clipRect = CGRect(x: boardRect.midX - clipWidth / 2, y: boardRect.maxY - clipHeight * 0.65, width: clipWidth, height: clipHeight)
    let clipPath = NSBezierPath(roundedRect: clipRect, xRadius: size * 0.02, yRadius: size * 0.02)

    let clipTop = NSColor(red: 0.0, green: 0.8, blue: 0.9, alpha: 1.0).cgColor
    let clipBot = NSColor(red: 0.1, green: 0.4, blue: 0.95, alpha: 1.0).cgColor
    let clipGrad = CGGradient(colorsSpace: colorSpace, colors: [clipTop, clipBot] as CFArray, locations: [0.0, 1.0])!

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.01),
        blur: size * 0.03,
        color: NSColor(red: 0.0, green: 0.8, blue: 1.0, alpha: 0.6).cgColor
    )
    clipPath.addClip()
    ctx.drawLinearGradient(
        clipGrad,
        start: CGPoint(x: clipRect.midX, y: clipRect.maxY),
        end: CGPoint(x: clipRect.midX, y: clipRect.minY),
        options: []
    )
    ctx.restoreGState()

    // 6. Memory Chip Traces / Horizontal bars on clipboard
    let barWidth = boardWidth * 0.65
    let barHeight = max(2.0, size * 0.018)
    let barX = boardRect.midX - barWidth / 2
    let barSpacing = size * 0.045
    var startY = boardRect.midY + size * 0.05

    for i in 0..<3 {
        let currentWidth = i == 2 ? barWidth * 0.6 : barWidth
        let currentBarRect = CGRect(x: barX, y: startY - CGFloat(i) * barSpacing, width: currentWidth, height: barHeight)
        let barPath = NSBezierPath(roundedRect: currentBarRect, xRadius: barHeight / 2, yRadius: barHeight / 2)

        let barColor = i == 0 ? NSColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.9) : NSColor.white.withAlphaComponent(0.7)
        barColor.setFill()
        barPath.fill()
    }

    // 7. Glowing Micro-Chip emblem at bottom right of board
    let chipSize = size * 0.08
    let chipRect = CGRect(
        x: boardRect.maxX - chipSize * 1.3,
        y: boardRect.minY + chipSize * 0.4,
        width: chipSize,
        height: chipSize
    )
    let chipPath = NSBezierPath(roundedRect: chipRect, xRadius: chipSize * 0.2, yRadius: chipSize * 0.2)

    NSColor(red: 0.1, green: 0.5, blue: 1.0, alpha: 0.8).setFill()
    chipPath.fill()

    NSColor(red: 0.4, green: 0.85, blue: 1.0, alpha: 1.0).setStroke()
    chipPath.lineWidth = max(1.0, size * 0.008)
    chipPath.stroke()

    // 8. Outer squircle rim highlight (Apple Big Sur / Sonoma style border)
    ctx.restoreGState() // restores to non-clipped
    ctx.saveGState()
    let rimPath = NSBezierPath(roundedRect: squircleRect, xRadius: cornerRadius, yRadius: cornerRadius)
    rimPath.lineWidth = max(1.5, size * 0.01)
    NSColor.white.withAlphaComponent(0.22).setStroke()
    rimPath.stroke()
    ctx.restoreGState()

    image.unlockFocus()
    return image
}

func exportPNG(image: NSImage, path: String) {
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Failed to render PNG at \(path)")
    }
    try! pngData.write(to: URL(fileURLWithPath: path))
}

let iconsetDir = "Resources/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

print("Rendering modern Apple Silicon iconset into \(iconsetDir)...")
for (name, ptSize) in sizes {
    let image = renderAppIcon(size: ptSize)
    exportPNG(image: image, path: "\(iconsetDir)/\(name)")
}

print("Iconset generated successfully.")
