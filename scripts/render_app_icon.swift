import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("usage: render_app_icon.swift <output.png>\n", stderr)
    exit(2)
}

let canvasSize = NSSize(width: 1024, height: 1024)
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvasSize.width),
    pixelsHigh: Int(canvasSize.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("unable to create bitmap\n", stderr)
    exit(1)
}
bitmap.size = canvasSize

guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("unable to create graphics context\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context

context.imageInterpolation = .high
NSColor.clear.setFill()
NSRect(origin: .zero, size: canvasSize).fill()

let tileRect = NSRect(x: 42, y: 42, width: 940, height: 940)
let tilePath = NSBezierPath(roundedRect: tileRect, xRadius: 215, yRadius: 215)
let gradient = NSGradient(colorsAndLocations:
    (NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.96, alpha: 1), 0.0),
    (NSColor(calibratedRed: 0.43, green: 0.36, blue: 1.00, alpha: 1), 0.52),
    (NSColor(calibratedRed: 0.20, green: 0.46, blue: 0.94, alpha: 1), 1.0)
)!

let tileShadow = NSShadow()
tileShadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
tileShadow.shadowBlurRadius = 34
tileShadow.shadowOffset = NSSize(width: 0, height: -18)
NSGraphicsContext.saveGraphicsState()
tileShadow.set()
gradient.draw(in: tilePath, angle: -38)
NSGraphicsContext.restoreGraphicsState()

let highlightPath = NSBezierPath(roundedRect: tileRect.insetBy(dx: 14, dy: 14), xRadius: 202, yRadius: 202)
NSColor.white.withAlphaComponent(0.12).setStroke()
highlightPath.lineWidth = 10
highlightPath.stroke()

let pointConfiguration = NSImage.SymbolConfiguration(pointSize: 570, weight: .semibold)
let colorConfiguration = NSImage.SymbolConfiguration(hierarchicalColor: .white)
guard let baseSymbol = NSImage(systemSymbolName: "moon.zzz.fill", accessibilityDescription: "NoSleep"),
      let symbol = baseSymbol.withSymbolConfiguration(pointConfiguration.applying(colorConfiguration)) else {
    fputs("moon.zzz.fill SF Symbol is unavailable\n", stderr)
    exit(1)
}

let symbolRect = NSRect(x: 210, y: 205, width: 604, height: 604)
let symbolShadow = NSShadow()
symbolShadow.shadowColor = NSColor(calibratedRed: 0.07, green: 0.03, blue: 0.28, alpha: 0.38)
symbolShadow.shadowBlurRadius = 24
symbolShadow.shadowOffset = NSSize(width: 0, height: -13)
NSGraphicsContext.saveGraphicsState()
symbolShadow.set()
symbol.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1)
NSGraphicsContext.restoreGraphicsState()

context.flushGraphics()
NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("unable to encode PNG\n", stderr)
    exit(1)
}

try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)
