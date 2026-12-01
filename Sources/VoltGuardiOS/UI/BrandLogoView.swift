import SwiftUI

public struct BrandLogoView: View {
    public let size: CGFloat
    public let accentColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tiltX: Double = 0
    @State private var tiltY: Double = 0

    public init(size: CGFloat = 28, accentColor: Color = Color(hex: ThemeHexConstants.obsidianSlate.accent)) {
        self.size = size
        self.accentColor = accentColor
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.969, green: 0.992, blue: 0.980), Color(red: 0.843, green: 0.953, blue: 0.914)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(Color(red: 0.68, green: 0.88, blue: 0.80).opacity(0.9), lineWidth: max(1, size * 0.035))
                )

            Circle()
                .stroke(Color(red: 0.063, green: 0.725, blue: 0.506).opacity(0.20), lineWidth: max(1.2, size * 0.055))
                .frame(width: size * 0.72, height: size * 0.72)

            Circle()
                .trim(from: 0.0, to: 0.80)
                .stroke(
                    Color(red: 0.055, green: 0.647, blue: 0.459),
                    style: StrokeStyle(lineWidth: max(1.2, size * 0.055), lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size * 0.72, height: size * 0.72)

            VStack(spacing: max(0.5, size * 0.02)) {
                RoundedRectangle(cornerRadius: size * 0.03)
                    .fill(Color(red: 0.055, green: 0.647, blue: 0.459))
                    .frame(width: size * 0.14, height: max(1.5, size * 0.045))

                RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.063, green: 0.725, blue: 0.506), Color(red: 0.024, green: 0.714, blue: 0.831)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        BoltCutShape()
                            .fill(Color.white.opacity(0.96))
                            .frame(width: size * 0.17, height: size * 0.24)
                    )
                    .frame(width: size * 0.34, height: size * 0.44)
            }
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
