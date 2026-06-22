#!/usr/bin/env swift
// SPDX-License-Identifier: GPL-3.0-or-later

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
    rep.size = NSSize(width: s, height: s)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.addRepresentation(rep)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return image
    }

    // === Background rounded rectangle (macOS squircle-like) ===
    let inset = s * 0.05
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = s * 0.22
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Gradient: dark charcoal to near-black
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 1.0),
        CGColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
        ctx.restoreGState()
    }

    // === "M" with thick brush strokes ===
    let cx = s * 0.5
    let cy = s * 0.48

    let mW = s * 0.42
    let mH = s * 0.36
    let mLeft = cx - mW * 0.5
    let mRight = cx + mW * 0.5
    let mBottom = cy - mH * 0.5
    let mTop = cy + mH * 0.5
    let strokeW = s * 0.08

    // Left leg — clean white
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: mLeft, y: mBottom))
    ctx.addLine(to: CGPoint(x: mLeft, y: mTop))
    ctx.strokePath()
    ctx.restoreGState()

    // Left diagonal — clean white
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.9))
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: mLeft, y: mTop))
    ctx.addLine(to: CGPoint(x: cx, y: cy))
    ctx.strokePath()
    ctx.restoreGState()

    // Right diagonal — orange, raw
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 0.95, green: 0.45, blue: 0.25, alpha: 0.9))
    ctx.setLineWidth(strokeW * 1.1)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: cx, y: cy))
    ctx.addLine(to: CGPoint(x: mRight, y: mTop))
    ctx.strokePath()
    ctx.restoreGState()

    // Right leg — raw/rough orange
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 0.90, green: 0.35, blue: 0.15, alpha: 0.85))
    ctx.setLineWidth(strokeW * 1.2)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: mRight, y: mTop))
    ctx.addLine(to: CGPoint(x: mRight, y: mBottom))
    ctx.strokePath()
    ctx.restoreGState()

    // Splatter dots — sized for Dock visibility
    let splatters: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (mRight + s * 0.08, mBottom - s * 0.02, s * 0.032, 0.7),
        (mRight + s * 0.12, mBottom + mH * 0.25, s * 0.025, 0.6),
        (mRight - s * 0.06, mBottom - s * 0.06, s * 0.028, 0.7),
        (mRight + s * 0.06, mTop + s * 0.02, s * 0.022, 0.5),
        (mRight + s * 0.14, mBottom + mH * 0.55, s * 0.020, 0.55),
        (mRight - s * 0.03, mBottom - s * 0.10, s * 0.030, 0.65),
    ]
    for sp in splatters {
        ctx.saveGState()
        ctx.setFillColor(CGColor(red: 0.90, green: 0.35, blue: 0.15, alpha: sp.3))
        ctx.addEllipse(in: CGRect(x: sp.0 - sp.2, y: sp.1 - sp.2, width: sp.2 * 2, height: sp.2 * 2))
        ctx.fillPath()
        ctx.restoreGState()
    }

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
