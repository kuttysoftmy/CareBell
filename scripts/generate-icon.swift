#!/usr/bin/env swift
import AppKit
import Foundation

func renderIcon(size: Int, outputURL: URL) throws {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.06
    let bgRect = rect.insetBy(dx: inset, dy: inset)
    let corner = s * 0.22

    // Warm ivory to soft sage subtle background
    let path = NSBezierPath(roundedRect: bgRect, xRadius: corner, yRadius: corner)
    let grad = NSGradient(colors: [
        NSColor(red: 0.980, green: 0.969, blue: 0.937, alpha: 1.0),
        NSColor(red: 0.922, green: 0.937, blue: 0.902, alpha: 1.0)
    ])!
    grad.draw(in: path, angle: -90)

    NSColor(red: 0.345, green: 0.525, blue: 0.396, alpha: 0.25).setStroke()
    path.lineWidth = max(1.0, s * 0.016)
    path.stroke()

    // Soft sage circle badge
    let badgeInset = s * 0.18
    let circleRect = rect.insetBy(dx: badgeInset, dy: badgeInset)
    let circle = NSBezierPath(ovalIn: circleRect)
    let sageGrad = NSGradient(colors: [
        NSColor(red: 0.420, green: 0.612, blue: 0.471, alpha: 1.0),
        NSColor(red: 0.310, green: 0.482, blue: 0.361, alpha: 1.0)
    ])!
    sageGrad.draw(in: circle, angle: -90)

    // Draw crisp SF Symbol bell inside circle
    if let bell = NSImage(systemSymbolName: "bell.fill", accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: s * 0.36, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor(red: 0.985, green: 0.976, blue: 0.953, alpha: 1.0)]))
        if let styled = bell.withSymbolConfiguration(cfg) {
            let imgSize = styled.size
            let drawRect = NSRect(
                x: (s - imgSize.width) / 2,
                y: (s - imgSize.height) / 2,
                width: imgSize.width,
                height: imgSize.height
            )
            styled.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "CareBellIcon", code: 1)
    }
    try png.write(to: outputURL)
}

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-icon.swift <iconset_dir>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for (px, filename) in specs {
    try renderIcon(size: px, outputURL: iconsetURL.appendingPathComponent(filename))
}

print("Generated CareBell iconset at \(iconsetURL.path)")
