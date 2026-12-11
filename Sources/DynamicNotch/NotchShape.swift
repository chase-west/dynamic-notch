import SwiftUI

/// Pill-style notch shape. The top edge sits flush with the hardware notch
/// (top of screen), but both top and bottom corners can have distinct radii
/// so the shape reads as a pill — rounded all the way around — rather than
/// a flat-topped tab. On a notched Mac the top curls are hidden by the camera
/// housing, which still looks right: the visible portion is a pill bottom.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set {
            topRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let tr = max(0, min(topRadius, min(rect.width / 2, rect.height / 2)))
        let br = max(0, min(bottomRadius, min(rect.width / 2, rect.height / 2)))

        // Clockwise starting at top-left corner.
        p.move(to: CGPoint(x: rect.minX + tr, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        // Top-right curl
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + tr),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
        // Bottom-right curl
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - br, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.minX + br, y: rect.maxY))
        // Bottom-left curl
        p.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - br),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tr))
        // Top-left curl
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + tr, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        p.closeSubpath()
        return p
    }
}
