#if canImport(WidgetKit)
import SwiftUI
import WidgetKit
import VoltGuardDomain

private struct VoltGuardWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetBatterySnapshot
}

private struct VoltGuardTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> VoltGuardWidgetEntry {
        VoltGuardWidgetEntry(
            date: Date(),
            snapshot: WidgetBatterySnapshot(
                percentage: 78,
                targetLimitPercent: 80,
                isCharging: true,
                isPluggedIn: true,
                thermalLevel: .nominal,
                isBatterySensorLive: true
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (VoltGuardWidgetEntry) -> Void) {
        let snapshot = WidgetBatterySnapshot.load() ?? WidgetBatterySnapshot()
        completion(VoltGuardWidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VoltGuardWidgetEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetBatterySnapshot.load() ?? WidgetBatterySnapshot()
        let entry = VoltGuardWidgetEntry(date: now, snapshot: snapshot)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

private struct VoltGuardWidgetEntryView: View {
    let entry: VoltGuardWidgetEntry
    @Environment(\.widgetFamily) private var family

    private var statusText: String {
        let s = entry.snapshot
        if s.isPluggedIn && s.percentage >= s.targetLimitPercent {
            return "Target Reached"
        }
        if s.isCharging {
            return "Charging"
        }
        return s.isPluggedIn ? "Plugged In" : "On Battery"
    }

    private var statusSymbol: String {
        let s = entry.snapshot
        if s.isCharging { return "bolt.fill" }
        if s.isPluggedIn { return "powerplug.fill" }
        return "battery.75percent"
    }

    private var thermalLabel: String {
        switch entry.snapshot.thermalLevel {
        case .nominal: return "Nominal"
        case .fair: return "Fair"
        case .serious: return "Warm"
        case .critical: return "Critical"
        }
    }

    private var accentColor: Color {
        switch entry.snapshot.thermalLevel {
        case .nominal:
            return entry.snapshot.isCharging ? .green : .cyan
        case .fair:
            return .yellow
        case .serious, .critical:
            return .red
        }
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            accessoryCircularView
        case .accessoryRectangular:
            accessoryRectangularView
        case .systemMedium:
            systemMediumView
        default:
            systemSmallView
        }
    }

    private var systemSmallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                PrecisionVoltDialBadge(size: 16)
                Text("VoltGuard")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: statusSymbol)
                    .font(.caption2)
                    .foregroundStyle(accentColor)
            }
            Spacer()
            Text(entry.snapshot.percentageLabel)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.75)
            Text("Target \(entry.snapshot.targetLimitPercent)%")
                .font(.caption.weight(.semibold))
                .foregroundStyle(accentColor)
            HStack(spacing: 4) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 6, height: 6)
                Text("\(statusText) · \(thermalLabel)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackgroundCompat()
    }

    private var systemMediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    PrecisionVoltDialBadge(size: 18)
                    Text("VoltGuard")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Image(systemName: statusSymbol)
                        .font(.caption2)
                        .foregroundStyle(accentColor)
                }
                Text(entry.snapshot.percentageLabel)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(statusText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accentColor)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                metricRow(label: "Target Limit", value: "\(entry.snapshot.targetLimitPercent)%")
                metricRow(label: "Thermal", value: thermalLabel)
                metricRow(label: "Power", value: entry.snapshot.isPluggedIn ? "Plugged" : "Battery")
            }
            .frame(minWidth: 118, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackgroundCompat()
    }

    private var accessoryCircularView: some View {
        let fraction = Double(min(max(entry.snapshot.percentage, 0), 100)) / 100.0
        return Gauge(value: fraction) {
            Image(systemName: statusSymbol)
        } currentValueLabel: {
            Text("\(entry.snapshot.percentage)%")
                .font(.caption2.bold().monospacedDigit())
        }
        .gaugeStyle(.accessoryCircular)
        .widgetBackgroundCompat()
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: statusSymbol)
                Text("VoltGuard \(entry.snapshot.percentageLabel)")
                    .font(.headline.monospacedDigit())
            }
            Text("Target \(entry.snapshot.targetLimitPercent)% · \(thermalLabel)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(statusText)
                .font(.caption2.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetBackgroundCompat()
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.bold().monospacedDigit())
        }
    }
}

private struct PrecisionVoltDialBadge: View {
    let size: CGFloat

    var body: some View {
        let baseNavy = Color(red: 0.059, green: 0.090, blue: 0.161) // #0F1729
        let blueStart = Color(red: 0.114, green: 0.306, blue: 0.847) // #1D4ED8
        let blueEnd = Color(red: 0.376, green: 0.647, blue: 0.980)   // #60A5FA
        let stopWhite = Color(red: 0.973, green: 0.980, blue: 0.988) // #F8FAFC
        let strokeWidth = max(1.4, size * 0.11)
        let dialRadius = (size * 0.66) / 2
        let stopAngleRad = 351.0 * .pi / 180.0

        ZStack {
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .fill(baseNavy)
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                .rotationEffect(.degrees(135))
                .frame(width: size * 0.66, height: size * 0.66)
            Circle()
                .trim(from: 0, to: 0.60)
                .stroke(
                    LinearGradient(colors: [blueStart, blueEnd], startPoint: .bottomLeading, endPoint: .topTrailing),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(135))
                .frame(width: size * 0.66, height: size * 0.66)
            Circle()
                .fill(stopWhite)
                .frame(width: max(1.8, strokeWidth * 1.1), height: max(1.8, strokeWidth * 1.1))
                .offset(x: cos(stopAngleRad) * dialRadius, y: sin(stopAngleRad) * dialRadius)
            WidgetVShape()
                .fill(stopWhite)
                .frame(width: size * 0.34, height: size * 0.30)
                .offset(y: size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct WidgetVShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w * 0.24, y: 0))
        path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.68))
        path.addLine(to: CGPoint(x: w * 0.76, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w * 0.59, y: h))
        path.addLine(to: CGPoint(x: w * 0.41, y: h))
        path.closeSubpath()
        return path
    }
}

private extension View {
    @ViewBuilder
    func widgetBackgroundCompat() -> some View {
        if #available(iOSApplicationExtension 17.0, iOS 17.0, *) {
            self.containerBackground(.fill.tertiary, for: .widget)
        } else {
            self.padding(12)
        }
    }
}

public struct VoltGuardBatteryWidget: Widget {
    public let kind: String = "VoltGuardBatteryWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VoltGuardTimelineProvider()) { entry in
            VoltGuardWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("VoltGuard Battery")
        .description("Monitor estimated battery level, target limit, thermal state, and charging status.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

@main
struct VoltGuardWidgetBundle: WidgetBundle {
    var body: some Widget {
        VoltGuardBatteryWidget()
    }
}
#endif
