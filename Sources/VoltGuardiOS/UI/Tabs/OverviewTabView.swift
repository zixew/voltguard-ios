import SwiftUI
import VoltGuardDomain

struct OverviewTabContent: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette
    let locale: AppLocale
    let isOverviewActive: Bool

    var body: some View {
        let t = store.telemetry
        let policy = store.settings.policy
        let target = policy.effectiveTargetPercent
        let visualMode: BatteryVisualMode = {
            if t.thermalLevel == .serious || t.thermalLevel == .critical { return .thermalWarning }
            if t.isPluggedIn && t.percentage >= target { return .limitReached }
            if t.isCharging { return .charging }
            return .onBattery
        }()

        ScrollView {
            VStack(spacing: 16) {
                cardContainer(palette: palette) {
                    HStack(spacing: 8) {
                        Label("\(store.effectiveCompatibility.hardwareProfile.displayModelName) · iOS \(store.effectiveCompatibility.hardwareProfile.iOSVersionString)", systemImage: "iphone")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)
                        Spacer()
                        Text(t.percentageLabel)
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.accent.opacity(0.16))
                            .foregroundStyle(palette.accent)
                            .clipShape(Capsule())
                    }
                }

                cardContainer(palette: palette) {
                    HStack(spacing: 16) {
                        LiquidBatteryCellView(
                            percentage: t.percentage,
                            limitPercent: target,
                            sailingDeltaPercent: policy.sailingReminderEnabled ? policy.sailingDeltaPercent : nil,
                            thermalLevel: t.thermalLevel,
                            colorStyle: store.settings.theme.batteryColorStyle,
                            mode: visualMode,
                            palette: palette,
                            percentageLabel: t.percentageLabel,
                            isActive: isOverviewActive
                        ) { newLimit in
                            store.setTargetLimit(newLimit)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text(statusTitle(t: t, target: target, locale: locale))
                                .font(.headline)
                                .foregroundStyle(palette.primaryText)

                            Text(BatteryETAFormatter.text(for: store.batteryETA, locale: locale))
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                                .foregroundStyle(palette.accent)
                                .compatNumericTransition()

                            Text("\(L10n.text(.targetLimitLabel, locale: locale)): \(target)%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.secondaryText)

                            Text(t.isBatterySensorLive
                                 ? (locale == .id ? "iOS membulatkan angka baterai untuk aplikasi; status bar bisa beda beberapa persen." : "iOS rounds the battery level shown to apps; the status bar can differ by a few percent.")
                                 : (locale == .id ? "Sensor baterai tidak tersedia di perangkat ini." : "Battery sensor is unavailable on this device."))
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryText)

                            Slider(
                                value: Binding(
                                    get: { Double(policy.limitPercent) },
                                    set: { store.setTargetLimit(Int($0.rounded())) }
                                ),
                                in: Double(VoltGuardiOSLimits.minLimitPercent)...Double(VoltGuardiOSLimits.maxLimitPercent)
                            )
                            .tint(palette.accent)
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(VoltGuardiOSLimits.quickPresets, id: \.self) { preset in
                            let isSelected = policy.limitPercent == preset && !policy.topUpActive
                            Button {
                                store.setTargetLimit(preset)
                            } label: {
                                Text("\(preset)%")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(isSelected ? palette.accent : palette.background.opacity(0.65))
                                    .foregroundStyle(isSelected ? (palette.isDark ? Color.black : Color.white) : palette.primaryText)
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? Color.clear : palette.border, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }

                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "info.circle.fill")
                            .font(.caption)
                            .foregroundStyle(palette.warning)
                            .padding(.top, 1)
                        Text("\(store.effectiveCompatibility.hardwareProfile.displayModelName) · iOS \(store.effectiveCompatibility.hardwareProfile.iOSVersionString) — \(L10n.text(.iosAlertOnlyNotice, locale: locale))")
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(8)
                    .background(palette.warning.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                HStack(spacing: 12) {
                    statCard(
                        title: L10n.text(.batteryStateLabel, locale: locale),
                        value: t.isPluggedIn ? L10n.text(t.isCharging ? .statePluggedCharging : .statePluggedFull, locale: locale) : L10n.text(.stateOnBattery, locale: locale),
                        tint: t.isPluggedIn ? palette.accent : palette.warning,
                        palette: palette
                    )
                    statCard(
                        title: L10n.text(.lowPowerModeLabel, locale: locale),
                        value: L10n.text(t.isLowPowerModeEnabled ? .lowPowerOn : .lowPowerOff, locale: locale),
                        tint: t.isLowPowerModeEnabled ? palette.warning : palette.secondaryText,
                        palette: palette
                    )
                }

                healthCoachCard(t: t, target: target, palette: palette, locale: locale)

                AnimatediOSPowerFlowCard(telemetry: t, locale: locale, palette: palette, isActive: isOverviewActive)

                InteractiveiOSThermalCard(
                    telemetry: t,
                    thermalAlertEnabled: policy.thermalAlertEnabled,
                    locale: locale,
                    palette: palette,
                    isActive: isOverviewActive,
                    onToggleThermalAlert: { store.toggleThermalAlert() }
                )

                batteryInsightsCard(t: t, target: target, palette: palette, locale: locale)

                quickGlanceWidgetCard(t: t, target: target, palette: palette, locale: locale)

                cardContainer(palette: palette) {
                    Text(locale == .id ? "Cara Pakai Singkat (3 Langkah)" : "Quick Guide (3 Easy Steps)")
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(locale == .id ? "1. Pilih preset Balanced (80%) di bawah untuk harian." : "1. Pick Balanced (80%) below for everyday battery care.")
                        Text(locale == .id ? "2. Cas seperti biasa; VoltGuard memberi alert saat target tercapai." : "2. Charge normally; VoltGuard alerts you when your target is reached.")
                        Text(locale == .id ? "3. Opsional: pakai Apple Shortcuts untuk otomasi lokal saat baterai penuh." : "3. Optional: use Apple Shortcuts for local automation when battery reaches your target.")
                    }
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
                }

                cardContainer(palette: palette) {
                    Text(L10n.text(.recommendedProfilesTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    profileRow(
                        tier: .balanced,
                        title: L10n.text(.profileBalancedTitle, locale: locale),
                        desc: L10n.text(.profileBalancedDesc, locale: locale),
                        isActive: policy.limitPercent == 80 && !policy.topUpActive,
                        palette: palette,
                        locale: locale
                    )
                    profileRow(
                        tier: .mobility,
                        title: L10n.text(.profileMobilityTitle, locale: locale),
                        desc: L10n.text(.profileMobilityDesc, locale: locale),
                        isActive: policy.limitPercent == 100 && !policy.topUpActive,
                        palette: palette,
                        locale: locale
                    )
                    profileRow(
                        tier: .longevity,
                        title: L10n.text(.profileLongevityTitle, locale: locale),
                        desc: L10n.text(.profileLongevityDesc, locale: locale),
                        isActive: policy.limitPercent <= 75 && !policy.topUpActive,
                        palette: palette,
                        locale: locale
                    )
                }
            }
            .padding()
        }
    }

    private func statusTitle(t: iOSBatteryTelemetry, target: Int, locale: AppLocale) -> String {
        if t.thermalLevel == .serious || t.thermalLevel == .critical {
            return L10n.text(.statusThermalWarning, locale: locale)
        }
        if t.isPluggedIn && t.percentage >= target {
            return L10n.text(.statusLimitReached, locale: locale)
        }
        if store.settings.policy.topUpActive && t.isCharging {
            return L10n.text(.statusTopUp, locale: locale)
        }
        return L10n.text(t.isCharging ? .statusCharging : .statusOnBattery, locale: locale)
    }

    @ViewBuilder
    private func profileRow(tier: ProfileTier, title: String, desc: String, isActive: Bool, palette: ThemePalette, locale: AppLocale) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primaryText)
                Text(desc)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
            }
            Spacer()
            Button(L10n.text(isActive ? .appliedProfile : .applyProfile, locale: locale)) {
                store.applyProfile(tier)
            }
            .buttonStyle(.borderedProminent)
            .tint(isActive ? palette.accent : palette.border)
            .controlSize(.small)
        }
        .padding(10)
        .background(palette.background.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func healthCoachCard(t: iOSBatteryTelemetry, target: Int, palette: ThemePalette, locale: AppLocale) -> some View {
        let isHot = t.thermalLevel == .serious || t.thermalLevel == .critical
        let isHighLimit = target > 85
        let advice = isHot
            ? L10n.text(.coachHot, locale: locale)
            : (isHighLimit ? L10n.text(.coachHighLimit, locale: locale) : L10n.text(.coachHealthy, locale: locale))

        cardContainer(palette: palette) {
            HStack(spacing: 12) {
                Image(systemName: isHot ? "thermometer.high" : "lightbulb.fill")
                    .foregroundStyle(isHot ? palette.warning : palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.text(.coachTitle, locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.primaryText)
                    Text(advice)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                }
                Spacer()
                if isHighLimit && !isHot {
                    Button(L10n.text(.coachApplyBalanced, locale: locale)) {
                        store.setTargetLimit(80)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(palette.accent)
                }
            }
        }
    }

    @ViewBuilder
    private func batteryInsightsCard(t: iOSBatteryTelemetry, target: Int, palette: ThemePalette, locale: AppLocale) -> some View {
        let thermalText: String = {
            switch t.thermalLevel {
            case .nominal: return locale == .id ? "Normal" : "Nominal"
            case .fair: return locale == .id ? "Hangat" : "Warm"
            case .serious: return locale == .id ? "Panas" : "Hot"
            case .critical: return locale == .id ? "Kritis" : "Critical"
            }
        }()
        let thermalColor: Color = (t.thermalLevel == .serious || t.thermalLevel == .critical) ? palette.warning : palette.accent

        cardContainer(palette: palette) {
            Text(L10n.text(.batteryInsightsTitle, locale: locale))
                .font(.headline)
                .foregroundStyle(palette.primaryText)

            HStack(spacing: 12) {
                statCard(title: L10n.text(.insightsThermalLabel, locale: locale), value: thermalText, tint: thermalColor, palette: palette)
                statCard(title: L10n.text(.insightsTargetLabel, locale: locale), value: "\(t.percentage)% / \(target)%", tint: palette.accent, palette: palette)
            }

            Text(L10n.text(.insightsReadOnlyNote, locale: locale))
                .font(.caption2)
                .foregroundStyle(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func quickGlanceWidgetCard(t: iOSBatteryTelemetry, target: Int, palette: ThemePalette, locale: AppLocale) -> some View {
        cardContainer(palette: palette) {
            HStack {
                Label(L10n.text(.glanceWidgetTitle, locale: locale), systemImage: "square.grid.2x2.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text(L10n.text(.glanceShortcutsReady, locale: locale))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(palette.accent)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.percentageLabel)
                        .font(.title2.bold().monospacedDigit())
                        .foregroundStyle(palette.primaryText)
                    Text("\(L10n.text(.targetLimitLabel, locale: locale)): \(target)%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(palette.secondaryText)
                }
                Spacer()
                Text(t.isPluggedIn ? L10n.text(t.isCharging ? .statePluggedCharging : .statePluggedFull, locale: locale) : L10n.text(.stateOnBattery, locale: locale))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.accent.opacity(0.15))
                    .foregroundStyle(palette.accent)
                    .clipShape(Capsule())
            }
        }
    }
}


struct InteractiveiOSThermalCard: View {
    let telemetry: iOSBatteryTelemetry
    let thermalAlertEnabled: Bool
    let locale: AppLocale
    let palette: ThemePalette
    let isActive: Bool
    let onToggleThermalAlert: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded: Bool = false

    private var levelColor: Color {
        switch telemetry.thermalLevel {
        case .nominal: return palette.accent
        case .fair: return palette.warning
        case .serious, .critical: return palette.danger
        }
    }

    private var normalizedHeat: Double {
        switch telemetry.thermalLevel {
        case .nominal: return 0.28
        case .fair: return 0.56
        case .serious: return 0.80
        case .critical: return 0.96
        }
    }

    private var statusTitle: String {
        switch telemetry.thermalLevel {
        case .nominal: return L10n.text(.thermalNominal, locale: locale)
        case .fair: return L10n.text(.thermalFair, locale: locale)
        case .serious: return L10n.text(.thermalSerious, locale: locale)
        case .critical: return L10n.text(.thermalCritical, locale: locale)
        }
    }

    private var adviceText: String {
        switch telemetry.thermalLevel {
        case .nominal: return L10n.text(.thermalSafeAdvice, locale: locale)
        case .fair: return L10n.text(.thermalWarnAdvice, locale: locale)
        case .serious, .critical: return L10n.text(.thermalCoolAdvice, locale: locale)
        }
    }

    var body: some View {
        let animate = !reduceMotion && isActive
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
                    isExpanded.toggle()
                }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(levelColor)
                            .frame(width: 8, height: 8)
                            .shadow(color: levelColor.opacity(0.6), radius: animate ? 4 : 0)
                        Text(L10n.text(.thermalStateLabel, locale: locale))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                        Spacer()
                        Text(String(format: "~%.0f C", telemetry.thermalLevel.approximateCelsiusBadge))
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(levelColor.opacity(0.16))
                            .foregroundStyle(levelColor)
                            .clipShape(Capsule())
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.secondaryText)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }

                    HStack {
                        Text(statusTitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(levelColor)
                        Spacer()
                        Text(L10n.text(.thermalTapHint, locale: locale))
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryText)
                    }

                    TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animate)) { timeline in
                        let phase = animate
                            ? (timeline.date.timeIntervalSinceReferenceDate * (telemetry.thermalLevel == .nominal ? 0.6 : 1.3)).truncatingRemainder(dividingBy: 1.0)
                            : 0.5
                        GeometryReader { geo in
                            let fillWidth = max(geo.size.width * CGFloat(normalizedHeat), 10)
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(palette.background)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [palette.accent, palette.warning, palette.danger],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: fillWidth)
                                    .overlay(
                                        Group {
                                            if animate {
                                                Capsule()
                                                    .fill(
                                                        LinearGradient(
                                                            colors: [.clear, Color.white.opacity(0.35), .clear],
                                                            startPoint: .leading,
                                                            endPoint: .trailing
                                                        )
                                                    )
                                                    .frame(width: max(fillWidth * 0.32, 18))
                                                    .offset(x: CGFloat(phase) * max(fillWidth - 18, 1) - (fillWidth * 0.16))
                                            }
                                        }
                                    )
                                    .clipShape(Capsule())
                            }
                        }
                        .frame(height: 8)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                Text(adviceText)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Text(L10n.text(.thermalAlert, locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { thermalAlertEnabled },
                        set: { _ in onToggleThermalAlert() }
                    ))
                    .labelsHidden()
                    .tint(palette.accent)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(isExpanded ? levelColor.opacity(0.6) : palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
    }
}

struct AnimatediOSPowerFlowCard: View {
    let telemetry: iOSBatteryTelemetry
    let locale: AppLocale
    let palette: ThemePalette
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isCharging = telemetry.isPluggedIn && telemetry.isCharging
        let isPluggedFull = telemetry.isPluggedIn && !telemetry.isCharging
        let systemWatts = telemetry.isLowPowerModeEnabled ? 2.5 : 4.0
        let adapterWatts = isCharging ? (telemetry.percentage >= 80 ? 10.0 : 18.0) : (isPluggedFull ? systemWatts : 0.0)
        let batteryWatts = isCharging ? (adapterWatts - systemWatts) : (isPluggedFull ? 0.0 : -systemWatts)
        let flowColor: Color = isCharging ? palette.accent : (isPluggedFull ? palette.warning : Color.orange)
        let animate = !reduceMotion && isActive

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle()
                    .fill(flowColor)
                    .frame(width: 8, height: 8)
                Text(locale == .id ? "Aliran Daya (Est.)" : "Live Power Flow (Est.)")
                    .font(.headline)
                    .foregroundStyle(palette.primaryText)
                FeatureInfoButton(
                    text: locale == .id
                        ? "Estimasi daya masuk & terpakai berdasarkan status cas dan Low Power Mode (iOS menyembunyikan angka Watt asli)."
                        : "Estimated power entering and used based on iOS charging and Low Power state (Apple iOS hides raw watt readings).",
                    palette: palette
                )
                Spacer()
                Text(isCharging ? (locale == .id ? "Mengisi" : "Charging") : (isPluggedFull ? "Hold" : (locale == .id ? "Baterai" : "On Battery")))
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(flowColor.opacity(0.16))
                    .foregroundStyle(flowColor)
                    .clipShape(Capsule())
            }

            HStack(spacing: 8) {
                flowBox(title: locale == .id ? "Charger Masuk" : "Charger In", value: String(format: "~%.1f W", adapterWatts), tint: telemetry.isPluggedIn ? palette.accent : palette.secondaryText)
                flowBox(title: locale == .id ? "Pakai iPhone" : "iPhone Use", value: String(format: "~%.1f W", systemWatts), tint: palette.primaryText)
                flowBox(title: locale == .id ? "Arus Baterai" : "Battery Net", value: String(format: "%+.1f W", batteryWatts), tint: flowColor)
            }

            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animate)) { timeline in
                let phase = animate
                    ? (timeline.date.timeIntervalSinceReferenceDate * (isCharging ? 0.85 : 0.45)).truncatingRemainder(dividingBy: 1.0)
                    : 0.5
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(palette.background)
                            .frame(height: 6)
                        if telemetry.isPluggedIn || batteryWatts < 0 {
                            ForEach(0..<5, id: \.self) { idx in
                                let offset = ((CGFloat(idx) / 5.0) + CGFloat(phase)).truncatingRemainder(dividingBy: 1.0)
                                Circle()
                                    .fill(flowColor)
                                    .frame(width: 7, height: 7)
                                    .offset(x: offset * max(geo.size.width - 8, 1))
                            }
                        }
                    }
                }
                .frame(height: 8)
            }

            HStack {
                Text(telemetry.isPluggedIn ? (locale == .id ? "Adaptor" : "Adapter") : (locale == .id ? "Terlepas" : "Unplugged"))
                Spacer()
                Text("iPhone")
                Spacer()
                Text(isCharging ? (locale == .id ? "Baterai +" : "Battery +") : (isPluggedFull ? "Bypass / Hold" : (locale == .id ? "Baterai -" : "Battery -")))
            }
            .font(.caption2)
            .foregroundStyle(palette.secondaryText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface.opacity(palette.surfaceOpacity))
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private func flowBox(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
