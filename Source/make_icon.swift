// Renders the 1024px app icon PNG: red arrow pointing at a box on a dark tile.
// Usage: swift make_icon.swift out.png

import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Rounded tile with the standard macOS icon inset.
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let gradient = NSGradient(starting: NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.24, alpha: 1),
                          ending: NSColor(calibratedRed: 0.07, green: 0.08, blue: 0.11, alpha: 1))!
gradient.draw(in: NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185), angle: -90)

// Box (top right).
NSColor.white.setStroke()
let box = NSBezierPath(roundedRect: NSRect(x: 480, y: 470, width: 320, height: 300), xRadius: 26, yRadius: 26)
box.lineWidth = 44
box.stroke()

// Arrow from bottom left into the box.
let red = NSColor(calibratedRed: 1.0, green: 0.27, blue: 0.23, alpha: 1)
red.set()
let start = NSPoint(x: 230, y: 240)
let tip = NSPoint(x: 560, y: 560)
let angle = atan2(tip.y - start.y, tip.x - start.x)
let head: CGFloat = 190
let spread = CGFloat.pi / 7
let base = NSPoint(x: tip.x - head * 0.75 * cos(angle), y: tip.y - head * 0.75 * sin(angle))

let shaft = NSBezierPath()
shaft.move(to: start)
shaft.line(to: base)
shaft.lineWidth = 60
shaft.lineCapStyle = .round
shaft.stroke()

let arrowHead = NSBezierPath()
arrowHead.move(to: tip)
arrowHead.line(to: NSPoint(x: tip.x - head * cos(angle - spread), y: tip.y - head * sin(angle - spread)))
arrowHead.line(to: NSPoint(x: tip.x - head * cos(angle + spread), y: tip.y - head * sin(angle + spread)))
arrowHead.close()
arrowHead.fill()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
