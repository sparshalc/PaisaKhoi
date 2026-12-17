// Draws the app icon. Usage: swift Scripts/make-icon.swift <output.iconset>
import AppKit

let output = URL(filePath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func draw(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    defer { NSGraphicsContext.restoreGraphicsState() }

    // macOS icons sit on an 824-point tile inside a 1024-point canvas.
    let scale = CGFloat(pixels) / 1024
    let tile = NSRect(x: 100 * scale, y: 100 * scale, width: 824 * scale, height: 824 * scale)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185 * scale, yRadius: 185 * scale)
    NSGradient(
        starting: NSColor(srgbRed: 0.13, green: 0.40, blue: 0.80, alpha: 1),
        ending: NSColor(srgbRed: 0.24, green: 0.60, blue: 0.97, alpha: 1)
    )!.draw(in: shape, angle: 90)

    let configuration = NSImage.SymbolConfiguration(pointSize: 400 * scale, weight: .medium)
        .applying(.init(paletteColors: [.white]))
    let symbol = (NSImage(systemSymbolName: "wallet.bifold.fill", accessibilityDescription: nil)
        ?? NSImage(systemSymbolName: "creditcard.fill", accessibilityDescription: nil))!
        .withSymbolConfiguration(configuration)!
    symbol.draw(in: NSRect(
        x: tile.midX - symbol.size.width / 2, y: tile.midY - symbol.size.height / 2,
        width: symbol.size.width, height: symbol.size.height
    ))
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(pixels: size).write(to: output.appending(path: "icon_\(size)x\(size).png"))
    try draw(pixels: size * 2).write(to: output.appending(path: "icon_\(size)x\(size)@2x.png"))
}
