import AppKit
import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "ReAnimeX/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
let source = URL(fileURLWithPath: "ReAnimeX/Assets.xcassets/AppIcon.appiconset/ReAnimeX-Logo.png")
guard let logo = NSImage(contentsOf: source) else {
    fatalError("Missing official Re:Anime logo at \(source.path)")
}
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
let size = NSSize(width: 1024, height: 1024)
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB,
                              bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let context = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.current = context
context.imageInterpolation = .high
NSColor.black.setFill()
NSRect(origin: .zero, size: size).fill()
logo.draw(in: NSRect(origin: .zero, size: size), from: .zero, operation: .copy, fraction: 1.0)
NSGraphicsContext.restoreGraphicsState()
guard let data = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode app icon PNG")
}
try data.write(to: output)
print("Generated official Re:Anime app icon: \(output.path)")
