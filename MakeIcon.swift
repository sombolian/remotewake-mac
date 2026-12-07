// Draws the RemoteWake icon (1024×1024 PNG): a night-to-morning tile with a white
// laptop and signal waves arriving from above. Usage: swift MakeIcon.swift out.png
import AppKit

let size = 1024.0
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Tile (Apple's icon grid: 824pt body with ~100pt margin)
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let path = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
NSGradient(colors: [
    NSColor(srgbRed: 0.06, green: 0.10, blue: 0.24, alpha: 1), // night
    NSColor(srgbRed: 0.10, green: 0.33, blue: 0.55, alpha: 1),
    NSColor(srgbRed: 0.20, green: 0.78, blue: 0.72, alpha: 1), // morning
])!.draw(in: path, angle: 90 + 180)

func symbol(_ name: String, _ pt: Double, _ weight: NSFont.Weight, _ color: NSColor) -> NSImage {
    let cfg = NSImage.SymbolConfiguration(pointSize: pt, weight: weight)
        .applying(.init(hierarchicalColor: color))
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
}

// Soft glow where the signal lands
let glowCenter = NSPoint(x: 512, y: 640)
NSGradient(colors: [NSColor(srgbRed: 0.55, green: 1, blue: 0.9, alpha: 0.45), .clear])!
    .draw(fromCenter: glowCenter, radius: 0, toCenter: glowCenter, radius: 260, options: [])

let waves = symbol("wifi", 190, .bold, NSColor(srgbRed: 0.62, green: 1, blue: 0.88, alpha: 1))
waves.draw(at: NSPoint(x: 512 - waves.size.width / 2, y: 610), from: .zero, operation: .sourceOver, fraction: 1)

let laptop = symbol("laptopcomputer", 400, .medium, .white)
laptop.draw(at: NSPoint(x: 512 - laptop.size.width / 2, y: 250), from: .zero, operation: .sourceOver, fraction: 1)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
