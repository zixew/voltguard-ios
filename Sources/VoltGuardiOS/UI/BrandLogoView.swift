import SwiftUI

public struct BrandLogoView: View {
    public let size: CGFloat
    public let accentColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tiltX: Double = 0
    @State private var tiltY: Double = 0

    public init(size: CGFloat = 28, accentColor: Color = Color(red: 0.220, green: 0.596, blue: 0.925)) {
        self.size = size
        self.accentColor = accentColor
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.941, green: 0.976, blue: 1.0), Color(red: 0.788, green: 0.914, blue: 0.996)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(Color(red: 0.490, green: 0.827, blue: 0.988).opacity(0.92), lineWidth: max(1, size * 0.035))
                )

            PrismShieldShape()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.008, green: 0.518, blue: 0.780), Color(red: 0.220, green: 0.596, blue: 0.925)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    BoltCutShape()
                        .fill(Color.white.opacity(0.98))
                        .frame(width: size * 0.24, height: size * 0.30)
                )
                .frame(width: size * 0.56, height: size * 0.62)
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .onTapGesture {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) {
                tiltY = (tiltY == 0 ? 7 : 0)
                tiltX = (tiltX == 0 ? -4 : 0)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct PrismShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: w * 0.5, y: 0))
        p.addLine(to: CGPoint(x: w, y: h * 0.20))
        p.addLine(to: CGPoint(x: w * 0.94, y: h * 0.56))
        p.addQuadCurve(to: CGPoint(x: w * 0.5, y: h), control: CGPoint(x: w * 0.86, y: h * 0.86))
        p.addQuadCurve(to: CGPoint(x: w * 0.06, y: h * 0.56), control: CGPoint(x: w * 0.14, y: h * 0.86))
        p.addLine(to: CGPoint(x: 0, y: h * 0.20))
        p.closeSubpath()
        return p
    }
}

private struct BoltCutShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.64, y: 0))
        path.addLine(to: CGPoint(x: w * 0.14, y: h * 0.54))
        path.addLine(to: CGPoint(x: w * 0.48, y: h * 0.54))
        path.addLine(to: CGPoint(x: w * 0.36, y: h))
        path.addLine(to: CGPoint(x: w * 0.86, y: h * 0.46))
        path.addLine(to: CGPoint(x: w * 0.52, y: h * 0.46))
        path.closeSubpath()
        return path
    }
}
