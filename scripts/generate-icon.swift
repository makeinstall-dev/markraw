#!/usr/bin/env swift

import AppKit

func createIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()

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

    // Subtle inner shadow / border
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
    ctx.setLineWidth(s * 0.01)
    ctx.strokePath()
    ctx.restoreGState()

    // === Document icon shape (white, slightly transparent) ===
    let docWidth = s * 0.46
    let docHeight = s * 0.54
    let docX = (s - docWidth) / 2
    let docY = (s - docHeight) / 2 - s * 0.02
    let docRadius = s * 0.04
    let foldSize = s * 0.10

    let docPath = CGMutablePath()
    // Start bottom-left, go clockwise
    docPath.move(to: CGPoint(x: docX + docRadius, y: docY))
    docPath.addLine(to: CGPoint(x: docX + docWidth - docRadius, y: docY))
    docPath.addArc(tangent1End: CGPoint(x: docX + docWidth, y: docY),
                   tangent2End: CGPoint(x: docX + docWidth, y: docY + docRadius),
                   radius: docRadius)
    // Right side up to fold
    docPath.addLine(to: CGPoint(x: docX + docWidth, y: docY + docHeight - foldSize))
    // Fold
    docPath.addLine(to: CGPoint(x: docX + docWidth - foldSize, y: docY + docHeight))
    // Top side
    docPath.addLine(to: CGPoint(x: docX + docRadius, y: docY + docHeight))
    docPath.addArc(tangent1End: CGPoint(x: docX, y: docY + docHeight),
                   tangent2End: CGPoint(x: docX, y: docY + docHeight - docRadius),
                   radius: docRadius)
    // Left side
    docPath.addLine(to: CGPoint(x: docX, y: docY + docRadius))
    docPath.addArc(tangent1End: CGPoint(x: docX, y: docY),
                   tangent2End: CGPoint(x: docX + docRadius, y: docY),
                   radius: docRadius)
    docPath.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.03,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.3))
    ctx.addPath(docPath)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
    ctx.fillPath()
    ctx.restoreGState()

    // Fold triangle
    let foldPath = CGMutablePath()
    foldPath.move(to: CGPoint(x: docX + docWidth - foldSize, y: docY + docHeight))
    foldPath.addLine(to: CGPoint(x: docX + docWidth - foldSize, y: docY + docHeight - foldSize))
    foldPath.addLine(to: CGPoint(x: docX + docWidth, y: docY + docHeight - foldSize))
    foldPath.closeSubpath()

    ctx.addPath(foldPath)
    ctx.setFillColor(CGColor(red: 0.85, green: 0.85, blue: 0.90, alpha: 1.0))
    ctx.fillPath()

    // === ".MD" text on the document ===
    let fontSize = s * 0.15
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let textAttrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(red: 0.20, green: 0.30, blue: 0.75, alpha: 1.0)
    ]
    let text = ".MD" as NSString
    let textSize = text.size(withAttributes: textAttrs)
    let textX = (s - textSize.width) / 2
    let textY = docY + (docHeight - textSize.height) / 2 - s * 0.02
    text.draw(at: NSPoint(x: textX, y: textY), withAttributes: textAttrs)

    // === Small lines to simulate text (decorative) ===
    let lineColor = NSColor(red: 0.75, green: 0.78, blue: 0.82, alpha: 0.6)
    lineColor.setFill()
    let lineHeight = s * 0.015
    let lineY1 = docY + docHeight * 0.65
    let lineY2 = docY + docHeight * 0.72
    let lineX = docX + docWidth * 0.18
    let lineW1 = docWidth * 0.64
    let lineW2 = docWidth * 0.45

    NSBezierPath(roundedRect: NSRect(x: lineX, y: lineY1, width: lineW1, height: lineHeight),
                 xRadius: lineHeight / 2, yRadius: lineHeight / 2).fill()
    NSBezierPath(roundedRect: NSRect(x: lineX, y: lineY2, width: lineW2, height: lineHeight),
                 xRadius: lineHeight / 2, yRadius: lineHeight / 2).fill()

    image.unlockFocus()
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
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("Failed to generate \(spec.name)")
        continue
    }
    let path = "\(iconsetPath)/\(spec.name).png"
    try png.write(to: URL(fileURLWithPath: path))
}

print("Iconset generated at \(iconsetPath)")
