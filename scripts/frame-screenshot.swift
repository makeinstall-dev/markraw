#!/usr/bin/env swift
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Gives a window screenshot with transparent rounded corners (as
// round-corners.swift leaves it) a hairline edge and a small soft shadow,
// on a transparent margin, so a light window doesn't melt into a light page.
// For the README's screenshot only: the website draws its own shadow around
// docs/screenshots (CSS), so those files stay unframed.
//
// Usage: swift scripts/frame-screenshot.swift <scale> <screenshot.png> <output.png>
//   scale: pixels per point (2 for the Retina screenshots). The files say
//   72 DPI whatever their scale, so it can't be read from them.
//
// Run it on an unframed screenshot, never on one it has already framed.

import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 4,
      let scale = Double(arguments[1]), scale > 0,
      let source = NSImage(contentsOfFile: arguments[2]),
      let image = source.cgImage(forProposedRect: nil, context: nil, hints: nil)
else {
    FileHandle.standardError.write(Data("usage: frame-screenshot.swift <scale> <screenshot.png> <output.png>\n".utf8))
    exit(1)
}

// Sizes are in points, times the screenshot's scale.
let s = CGFloat(scale)
let margin = Int(28 * s)
let width = image.width + margin * 2, height = image.height + margin * 2

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
// Drawn in pixels: a point size set before drawing would scale the context.
let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
let frame = CGRect(x: margin, y: margin, width: image.width, height: image.height)

// The shadows follow the window's own shape, rounded corners included,
// because they're cast by the image's transparency: a soft one below, then a
// tight one all round that reads as a hairline edge.
ctx.setShadow(offset: CGSize(width: 0, height: -5 * s), blur: 18 * s, color: CGColor(gray: 0, alpha: 0.22))
ctx.draw(image, in: frame)
ctx.setShadow(offset: .zero, blur: 1.2 * s, color: CGColor(gray: 0, alpha: 0.45))
ctx.draw(image, in: frame)
ctx.setShadow(offset: .zero, blur: 0, color: nil)
ctx.draw(image, in: frame)

rep.size = NSSize(width: CGFloat(width) / s, height: CGFloat(height) / s)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[3]))
print("Wrote \(arguments[3]) (\(width)x\(height))")
