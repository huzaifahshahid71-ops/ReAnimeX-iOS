import AppKit
import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "ReAnimeX/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
let n = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let bounds = NSRect(x: 0, y: 0, width: n, height: n)
NSGradient(colors: [NSColor(calibratedRed: 0.02, green: 0.015, blue: 0.08, alpha: 1),
                    NSColor(calibratedRed: 0.035, green: 0.02, blue: 0.22, alpha: 1),
                    NSColor(calibratedRed: 0.005, green: 0.07, blue: 0.18, alpha: 1)])!.draw(in: bounds, angle: 35)
NSColor(calibratedRed: 0.38, green: 0.12, blue: 0.95, alpha: 0.18).setFill()
NSBezierPath(ovalIn: NSRect(x: 90, y: 120, width: 840, height: 780)).fill()
for (inset, tint, width) in [(145.0, NSColor.systemPurple, 18.0), (185.0, NSColor.systemBlue, 9.0)] {
    let ring = NSBezierPath(ovalIn: NSRect(x: inset, y: inset + 20, width: 1024 - inset * 2, height: 984 - inset * 2))
    ring.lineWidth = width
    tint.withAlphaComponent(0.9).setStroke()
    ring.stroke()
}
let play = NSBezierPath()
play.move(to: NSPoint(x: 405, y: 300))
play.line(to: NSPoint(x: 405, y: 724))
play.curve(to: NSPoint(x: 755, y: 512), controlPoint1: NSPoint(x: 430, y: 740), controlPoint2: NSPoint(x: 810, y: 560))
play.curve(to: NSPoint(x: 405, y: 300), controlPoint1: NSPoint(x: 810, y: 464), controlPoint2: NSPoint(x: 430, y: 285))
play.close()
NSGradient(colors: [.white, NSColor(calibratedRed: 0.72, green: 0.82, blue: 1, alpha: 1)])!.draw(in: play, angle: 0)
for (x, y, r) in [(820.0, 810.0, 18.0), (185.0, 770.0, 10.0), (780.0, 220.0, 8.0)] {
    NSColor(calibratedRed: 0.78, green: 0.68, blue: 1, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: r, height: r)).fill()
}
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: output)
print("Generated app icon: \(output.path)")
