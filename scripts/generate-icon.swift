#!/usr/bin/env swift

import AppKit

func createIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s) // 1x scale
    let image = NSImage(size: NSSize(width: s, height: s))
    image.addRepresentation(rep)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    // === Background rounded rectangle (macOS squircle-like) ===
    let inset = s * 0.05
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = s * 0.22
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Gradient: deep blue to purple
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.18, green: 0.35, blue: 0.85, alpha: 1.0),
        CGColor(red: 0.45, green: 0.20, blue: 0.80, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()
        ctx.drawLinearGradient(gradient,
            start: CGPoint(x: 0, y: s),
            end: CGPoint(x: s, y: 0),
            options: [])
        ctx.restoreGState()
    }

    // Subtle inner border
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
    ctx.setLineWidth(s * 0.01)
    ctx.strokePath()
    ctx.restoreGState()

    // === ".MD" text centered ===
    let fontSize = s * 0.32
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let textAttrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(red: 1, green: 1, blue: 1, alpha: 0.95)
    ]
    let text = ".MD" as NSString
    let textSize = text.size(withAttributes: textAttrs)
    let textX = (s - textSize.width) / 2
    let textY = (s - textSize.height) / 2
    text.draw(at: NSPoint(x: textX, y: textY), withAttributes: textAttrs)

    NSGraphicsContext.restoreGraphicsState()
    return image
}

// --- Generate iconset ---
let iconsetPath = "AppIcon.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

let specs: [(name: String, size: Int)] = [
    ("icon_16x16",      16),
    ("icon_16x16@2x",   32),
    ("icon_32x32",      32),
    ("icon_32x32@2x",   64),
    ("icon_128x128",    128),
    ("icon_128x128@2x", 256),
    ("icon_256x256",    256),
    ("icon_256x256@2x", 512),
    ("icon_512x512",    512),
    ("icon_512x512@2x", 1024),
]

for spec in specs {
    let image = createIcon(size: spec.size)
    guard let rep = image.representations.first as? NSBitmapImageRep,
          let png = rep.representation(using: .png, properties: [:]) else {
        print("Failed to generate \(spec.name)")
        continue
    }
    let path = "\(iconsetPath)/\(spec.name).png"
    try png.write(to: URL(fileURLWithPath: path))
}

print("Iconset generated at \(iconsetPath)")
