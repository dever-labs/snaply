// Draws the app icon and writes Resources/AppIcon.icns.
//   swift scripts/make-icon.swift
import AppKit

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(pixels)
    let inset = s * 0.1
    let tile = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let background = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
    NSGradient(
        starting: NSColor(calibratedRed: 0.36, green: 0.45, blue: 1.0, alpha: 1),
        ending: NSColor(calibratedRed: 0.18, green: 0.2, blue: 0.62, alpha: 1))!.draw(in: background, angle: -90)

    // Three zones: one tall on the left, two stacked on the right; the top right one is "active".
    let pad = tile.width * 0.17, gap = tile.width * 0.055
    let area = tile.insetBy(dx: pad, dy: pad)
    let leftW = (area.width - gap) * 0.56
    let halfH = (area.height - gap) / 2
    let radius = tile.width * 0.055
    let zones: [(CGRect, CGFloat)] = [
        (CGRect(x: area.minX, y: area.minY, width: leftW, height: area.height), 0.38),
        (CGRect(x: area.minX + leftW + gap, y: area.minY + halfH + gap, width: area.width - leftW - gap, height: halfH), 1.0),
        (CGRect(x: area.minX + leftW + gap, y: area.minY, width: area.width - leftW - gap, height: halfH), 0.38),
    ]
    for (rect, alpha) in zones {
        NSColor.white.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Snaply-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try render(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try render(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try process.run()
process.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(process.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
