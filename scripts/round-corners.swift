// Makes the corners of window screenshots transparent, in place.
//
//   swift scripts/round-corners.swift <radius px> <inset px> <file.png>...
//
// XCUIElement.screenshot() of a window captures its rectangle of the
// screen, so the area outside the window's rounded corners shows whatever
// was behind it (the desktop). This keeps only the inside of a rounded
// rectangle with that radius, inset from the image's edges: the window's
// outermost pixels are its antialiased edge drawn over the desktop, so
// they're partly the desktop's color (a dark line along a light window's
// corners). scripts/screenshots.sh runs it on each shot, once (a second
// run would cut the inset again).

import AppKit
import QuartzCore
import UniformTypeIdentifiers

let args = CommandLine.arguments.dropFirst()
guard args.count > 2, let radius = Double(args[args.startIndex]), radius > 0,
      let inset = Double(args[args.startIndex + 1]), inset >= 0 else {
    FileHandle.standardError.write(Data("usage: round-corners.swift <radius px> <inset px> <file.png>...\n".utf8))
    exit(2)
}

// macOS draws window corners with a continuous curve (it starts bending
// before a circular arc of the same radius would), so the mask is a layer
// with cornerCurve .continuous, rendered to grayscale.
func mask(width: Int, height: Int) -> CGImage {
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: Double(width) - 2 * inset, height: Double(height) - 2 * inset)
    layer.backgroundColor = CGColor(gray: 1, alpha: 1)
    layer.cornerRadius = radius
    layer.cornerCurve = .continuous
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    // render(in:) draws in the layer's own coordinates, ignoring its frame's
    // origin, so the inset is a translation of the context.
    context.translateBy(x: inset, y: inset)
    layer.render(in: context)
    return context.makeImage()!
}

for path in args.dropFirst(2) {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        FileHandle.standardError.write(Data("round-corners: can't read \(path)\n".utf8))
        exit(1)
    }
    let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
    guard let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: image.width, height: image.height,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        FileHandle.standardError.write(Data("round-corners: can't draw \(path)\n".utf8))
        exit(1)
    }
    context.clip(to: rect, mask: mask(width: image.width, height: image.height))
    context.draw(image, in: rect)
    guard let rounded = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        FileHandle.standardError.write(Data("round-corners: can't write \(path)\n".utf8))
        exit(1)
    }
    CGImageDestinationAddImage(destination, rounded, nil)
    guard CGImageDestinationFinalize(destination) else {
        FileHandle.standardError.write(Data("round-corners: can't write \(path)\n".utf8))
        exit(1)
    }
}
