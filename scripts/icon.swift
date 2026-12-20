import AppKit

let folder = URL(fileURLWithPath: ".build/AuraSync.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let side = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let factor = CGFloat(side) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let path = NSBezierPath(roundedRect: NSRect(x: 72, y: 72, width: 880, height: 880), xRadius: 206, yRadius: 206)
        NSGradient(colors: [.systemIndigo, NSColor(red: 0.08, green: 0.05, blue: 0.23, alpha: 1)])!.draw(in: path, angle: -65)
        for (i, height) in [138, 310, 500, 220, 390, 265, 122].enumerated() {
            let bar = NSRect(x: 213 + i * 90, y: 512 - height/2, width: 58, height: height)
            NSGradient(colors: [.systemPink, .white, .systemMint])!.draw(in: NSBezierPath(roundedRect: bar, xRadius: 29, yRadius: 29), angle: 90)
        }
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
