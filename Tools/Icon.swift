import SwiftUI

@main struct Icon {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let icon = ZStack {
            RoundedRectangle(cornerRadius: 56, style: .continuous)
                .fill(LinearGradient(colors: [Color(rgb: 0xe4fff4), Color(rgb: 0x5fc8bc)], startPoint: .top, endPoint: .bottom))
                .overlay {
                    Dragon.artwork.resizable().frame(width: 296, height: 296).offset(x: -18, y: 56)
                }
                .clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 4)
                .frame(width: 216, height: 216)
        }.frame(width: 256, height: 256)
        let output = URL(fileURLWithPath: ".build/Buddy.iconset")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let renderer = ImageRenderer(content: icon)
                renderer.scale = CGFloat(size*scale)/256
                let file = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
                guard let cg = renderer.cgImage else { fatalError("Can't render " + file) }
                let rep = NSBitmapImageRep(cgImage: cg)
                rep.size = NSSize(width: size, height: size)
                guard let data = rep.representation(using: .png, properties: [:]) else { fatalError(file) }
                try data.write(to: output.appendingPathComponent(file))
            }
        }
    }
}
