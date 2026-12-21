import CoreGraphics

struct PetLayout {
    static let fullSide: CGFloat = 148
    let pet: CGPoint
    let bubble: CGPoint

    static func side(at percent: Int) -> CGFloat {
        (fullSide * CGFloat(percent) / 100).rounded()
    }

    // Scale around the feet, keeping the original anchor even if a larger panel has to move.
    static func anchor(of frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.minY)
    }

    init(anchor: CGPoint?, side: CGFloat, card: CGSize, visible: CGRect) {
        let point = anchor ?? CGPoint(x: visible.maxX - Self.fullSide/2 - 18, y: visible.minY + 10)
        let x = min(max(visible.minX, point.x - side/2), visible.maxX - side)
        let y = min(max(visible.minY, point.y), visible.maxY - side)
        pet = CGPoint(x: x, y: y)
        let bx = min(max(visible.minX, x + (side - card.width)/2), visible.maxX - card.width)
        let by = y + side + card.height <= visible.maxY ? y + side : y - card.height
        bubble = CGPoint(x: bx, y: by)
    }
}
