import SwiftUI
import VoltGuardDomain

private struct FluidProgressBarView: View {
    let progress: Double
    let tint: Color
    let active: Bool
    let palette: ThemePalette

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let animateActive = active && !reduceMotion && scenePhase == .active
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.border.opacity(0.4))
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.85), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(clamped > 0 ? 8 : 0, geo.size.width * clamped))
                    .overlay(
                        Group {
                            if animateActive {
                                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animateActive)) { timeline in
                                    let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.1) / 1.1
                                    LinearGradient(
                                        colors: [.clear, .white.opacity(0.45), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    .frame(width: 36)
                                    .offset(x: (geo.size.width * clamped) * phase - 18)
                                }
                            }
                        }
                    )
                    .clipShape(Capsule())
                    .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.85), value: clamped)
            }
        }
        .frame(height: 7)
    }
}

@ViewBuilder
func fluidProgressBar(progress: Double, tint: Color, active: Bool, palette: ThemePalette) -> some View {
    FluidProgressBarView(progress: progress, tint: tint, active: active, palette: palette)
}

@ViewBuilder
func cardContainer<Content: View>(palette: ThemePalette, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 12) {
        content()
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(palette.surface)
    .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
    .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
}

@ViewBuilder
func statCard(title: String, value: String, tint: Color, palette: ThemePalette) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        Text(title)
            .font(.caption2.weight(.medium))
            .foregroundStyle(palette.secondaryText)
            .lineLimit(1)
        Text(value)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(10)
    .background(palette.surface)
    .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
    .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
}

@ViewBuilder
func toggleRow(icon: String, title: String, subtitle: String, infoText: String? = nil, isOn: Bool, disabled: Bool, palette: ThemePalette, action: @escaping () -> Void) -> some View {
    HStack(spacing: 10) {
        Image(systemName: icon)
            .foregroundStyle(isOn && !disabled ? palette.accent : palette.secondaryText)
            .frame(width: 24)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primaryText)
                if let infoText {
                    FeatureInfoButton(text: infoText, palette: palette)
                }
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(disabled ? palette.warning : palette.secondaryText)
        }
        Spacer()
        Toggle("", isOn: Binding(get: { isOn && !disabled }, set: { _ in if !disabled { action() } }))
            .labelsHidden()
            .tint(palette.accent)
            .disabled(disabled)
    }
    .padding(10)
    .background(palette.background.opacity(0.5))
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .opacity(disabled ? 0.52 : 1.0)
}

struct FeatureInfoButton: View {
    let text: String
    let palette: ThemePalette
    @State private var showInfo = false

    var body: some View {
        Button {
            showInfo.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(palette.secondaryText)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showInfo) {
            Text(text)
                .font(.caption)
                .foregroundStyle(palette.primaryText)
                .padding(12)
                .frame(maxWidth: 260, alignment: .leading)
        }
    }
}
