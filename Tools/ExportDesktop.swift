import SwiftUI

// Both desktop ports read the same 6 × 4 sheets and timing table as the Mac renderer.
@main struct ExportDesktop {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath: "HarmonyOS/entry/src/main/resources/rawfile")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let side = 160
        func sheet(_ id: String, _ pose: PetPose, period: Double, intro: Double = 0) throws {
            let ctx = CGContext(data: nil, width: side*6, height: side*4, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            for i in 0..<24 {
                autoreleasepool {
                    let time = intro == 0 ? period * Double(i)/24 :
                        (i < 6 ? intro * Double(i)/6 : intro + period * Double(i-6)/18)
                    let view = Dragon(pose: pose, time: time).frame(width: CGFloat(side), height: CGFloat(side))
                    let frame = ImageRenderer(content: view).cgImage!
                    ctx.draw(frame, in: CGRect(x: i%6*side, y: (3-i/6)*side, width: side, height: side))
                }
            }
            let data = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
            try data.write(to: root.appendingPathComponent(id + ".png"))
        }
        try sheet("idle", .idle, period: 4.8)
        try sheet("yawn", .yawn, period: 3)
        try sheet("done", .celebration, period: 3)
        var items = [[String: Any]]()
        for m in Move.allCases {
            let id = String(describing: m)
            let intro: Double = m == .stand ? 1.5 : m == .wall ? 1.8 : 0
            items.append(["id": id, "name": m.rawValue, "tip": m.tip, "seated": m.seated,
                          "duration": m.duration, "steps": m.steps, "period": m.period, "intro": intro])
            if m != .pelvic { try sheet(id, .activity(m), period: m.period, intro: intro) }
        }
        var stages = [[String: Any]]()
        for (i,p) in PelvicPhase.phases.enumerated() {
            let id = "pelvic" + String(i)
            try sheet(id, .activity(.pelvic, cycle: p.period), period: p.period)
            stages.append(["id": id, "name": p.name, "first": p.first, "count": p.count,
                           "period": p.period, "hold": p.hold, "cue": p.cue, "hint": p.hint,
                           "color": String(format: "#%06x", p.color)])
        }
        let data = try JSONSerialization.data(withJSONObject: ["items": items, "stages": stages],
                                               options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: root.appendingPathComponent("catalog.json"))
        print("Exported", items.count, "activities and", stages.count, "timed stages")
    }
}
