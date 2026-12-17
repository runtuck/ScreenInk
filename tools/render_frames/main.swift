// Renders overlay frames with ScreenInk's own Canvas drawing code, offscreen.
// Used for the README screenshots and the release video. Not part of the app.
//
//   swiftc -swift-version 5 -o build/render-frames Source/Logic.swift Source/Canvas.swift tools/render_frames/main.swift
//   build/render-frames frames.json out-dir
//
// frames.json: {"width":1440,"height":810,"scale":2,"frames":[{"i":0,"interactive":true,
//   "shapes":[{"tool":"arrow","x1":..,"y1":..,"x2":..,"y2":..,"color":0,"w":5}], "current":{...},
//   "hint":{"tool":"arrow","color":0,"w":5}}]}
// Coordinates are top-left origin, in points. x1,y1 is where the drag starts (the arrow tip).

import AppKit

struct ShapeJ: Decodable { let tool: String; let x1, y1, x2, y2: CGFloat; let color: Int; let w: CGFloat }
struct HintJ: Decodable { let tool: String; let color: Int; let w: CGFloat }
struct FrameJ: Decodable { let i: Int; let interactive: Bool?; let shapes: [ShapeJ]; let current: ShapeJ?; let hint: HintJ? }
struct Doc: Decodable { let width: CGFloat; let height: CGFloat; let scale: CGFloat; let frames: [FrameJ] }

final class Fake: CanvasController {
    var tool: Tool = .arrow
    var colorIndex = 0
    var width: CGFloat = 5
    func didAdd(on canvas: Canvas) {}
    func shapeFinished() {}
    func handleKey(_ e: NSEvent) {}
}

let args = CommandLine.arguments
let doc = try JSONDecoder().decode(Doc.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let outDir = args[2]
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let fake = Fake()
let canvas = Canvas(frame: NSRect(x: 0, y: 0, width: doc.width, height: doc.height), controller: fake)

func shape(_ s: ShapeJ) -> Shape {
    Shape(tool: s.tool == "box" ? .box : .arrow,
          start: NSPoint(x: s.x1, y: doc.height - s.y1), end: NSPoint(x: s.x2, y: doc.height - s.y2),
          color: palette[min(max(s.color, 0), palette.count - 1)], width: s.w)
}

for f in doc.frames {
    canvas.shapes = f.shapes.map(shape)
    canvas.current = f.current.map(shape)
    canvas.interactive = f.interactive ?? false
    if let h = f.hint {
        fake.tool = h.tool == "box" ? .box : .arrow
        fake.colorIndex = h.color
        fake.width = h.w
        canvas.showsHint = true
    } else {
        canvas.showsHint = false
    }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(doc.width * doc.scale),
                               pixelsHigh: Int(doc.height * doc.scale), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = canvas.bounds.size
    canvas.cacheDisplay(in: canvas.bounds, to: rep)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(outDir)/f\(f.i).png"))
}
print("rendered \(doc.frames.count) frames")
