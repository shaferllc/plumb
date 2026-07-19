#!/usr/bin/env swift
// Generates AppIcon.icns: a brass plumb bob hanging true on its line,
// over a deep indigo-to-teal gradient squircle.
// Usage: swift make-icon.swift  (run from the plumb dir)

import AppKit
import Foundation

let here    = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = here.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

func makePNG(size px: Int) -> Data? {
    let pf = CGFloat(px)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)
    else { return nil }
    rep.size = NSSize(width: pf, height: pf)

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx

    // Squircle background: deep indigo falling into teal — sounding depths.
    let radius = pf * 0.225
    let squircle = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: pf, height: pf),
                                xRadius: radius, yRadius: radius)
    squircle.addClip()
    let bg = NSGradient(colors: [
        NSColor(red: 0.16, green: 0.20, blue: 0.42, alpha: 1),
        NSColor(red: 0.07, green: 0.30, blue: 0.38, alpha: 1),
    ])!
    bg.draw(in: NSRect(x: 0, y: 0, width: pf, height: pf), angle: -90)

    let cx = pf / 2

    // Faint vertical reference ticks either side — reading the line true.
    let tick = NSBezierPath()
    for frac: CGFloat in [0.28, 0.42, 0.56] {
        tick.move(to: NSPoint(x: pf * 0.16, y: pf * frac))
        tick.line(to: NSPoint(x: pf * 0.23, y: pf * frac))
        tick.move(to: NSPoint(x: pf * 0.77, y: pf * frac))
        tick.line(to: NSPoint(x: pf * 0.84, y: pf * frac))
    }
    tick.lineWidth = max(1, pf * 0.014)
    tick.lineCapStyle = .round
    NSColor(white: 1, alpha: 0.16).setStroke()
    tick.stroke()

    // The line: from the top hanger down to the bob.
    let lineTop = pf * 0.94
    let bobTop  = pf * 0.615
    let string = NSBezierPath()
    string.move(to: NSPoint(x: cx, y: lineTop))
    string.line(to: NSPoint(x: cx, y: bobTop))
    string.lineWidth = max(1, pf * 0.022)
    string.lineCapStyle = .round
    NSColor(red: 0.93, green: 0.90, blue: 0.82, alpha: 0.95).setStroke()
    string.stroke()

    // Brass gradient shared by knob and body.
    let brass = NSGradient(colors: [
        NSColor(red: 0.95, green: 0.80, blue: 0.42, alpha: 1),
        NSColor(red: 0.72, green: 0.52, blue: 0.18, alpha: 1),
    ])!

    // The knob where the line ties on.
    let knobR = pf * 0.045
    let knob = NSBezierPath(ovalIn: NSRect(x: cx - knobR, y: bobTop - knobR,
                                           width: knobR * 2, height: knobR * 2))
    brass.draw(in: knob, angle: -90)

    // The bob: narrow neck, wide shoulders, straight barrel, cone to the point.
    let neckHalf     = pf * 0.055
    let shoulderHalf = pf * 0.185
    let neckY     = bobTop - knobR * 0.6
    let shoulderY = pf * 0.475
    let barrelY   = pf * 0.385
    let pointY    = pf * 0.135

    let bob = NSBezierPath()
    bob.move(to: NSPoint(x: cx - neckHalf, y: neckY))
    bob.curve(to: NSPoint(x: cx - shoulderHalf, y: shoulderY),
              controlPoint1: NSPoint(x: cx - neckHalf, y: neckY - pf * 0.05),
              controlPoint2: NSPoint(x: cx - shoulderHalf, y: shoulderY + pf * 0.055))
    bob.line(to: NSPoint(x: cx - shoulderHalf, y: barrelY))
    bob.line(to: NSPoint(x: cx, y: pointY))
    bob.line(to: NSPoint(x: cx + shoulderHalf, y: barrelY))
    bob.line(to: NSPoint(x: cx + shoulderHalf, y: shoulderY))
    bob.curve(to: NSPoint(x: cx + neckHalf, y: neckY),
              controlPoint1: NSPoint(x: cx + shoulderHalf, y: shoulderY + pf * 0.055),
              controlPoint2: NSPoint(x: cx + neckHalf, y: neckY - pf * 0.05))
    bob.close()
    brass.draw(in: bob, angle: 0)

    // Soft highlight down the left face of the bob.
    let highlight = NSBezierPath()
    highlight.move(to: NSPoint(x: cx - shoulderHalf * 0.55, y: shoulderY))
    highlight.line(to: NSPoint(x: cx - shoulderHalf * 0.55, y: barrelY))
    highlight.line(to: NSPoint(x: cx - shoulderHalf * 0.12, y: pointY + pf * 0.045))
    highlight.line(to: NSPoint(x: cx - shoulderHalf * 0.12, y: shoulderY))
    highlight.close()
    NSColor(white: 1, alpha: 0.22).setFill()
    highlight.fill()

    // Girdle line where barrel meets cone.
    let girdle = NSBezierPath()
    girdle.move(to: NSPoint(x: cx - shoulderHalf, y: barrelY))
    girdle.line(to: NSPoint(x: cx + shoulderHalf, y: barrelY))
    girdle.lineWidth = max(1, pf * 0.012)
    NSColor(red: 0.45, green: 0.31, blue: 0.10, alpha: 0.65).setStroke()
    girdle.stroke()

    return rep.representation(using: .png, properties: [:])
}

for (name, px) in sizes {
    guard let data = makePNG(size: px) else { continue }
    try data.write(to: iconset.appendingPathComponent("\(name).png"))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path,
                  "-o", here.appendingPathComponent("AppIcon.icns").path]
try proc.run()
proc.waitUntilExit()
print("Wrote AppIcon.icns")
