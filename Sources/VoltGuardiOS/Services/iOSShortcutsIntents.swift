import Foundation
#if canImport(AppIntents)
import AppIntents
#endif
#if canImport(UIKit)
import UIKit
#endif
import VoltGuardDomain

#if canImport(AppIntents)
@available(iOS 16.0, macOS 13.0, *)
public struct GetiOSBatteryStatusIntent: AppIntent {
    public static var title: LocalizedStringResource = "Get VoltGuard Battery Status"
    public static var description = IntentDescription("Reads current approximate battery percentage, charging state, and thermal status.")

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let t = await MainActor.run {
            #if canImport(UIKit)
            UIDevice.current.isBatteryMonitoringEnabled = true
            #endif
            return VoltGuardiOSStore.readTelemetrySnapshot()
        }
        let thermal = t.thermalLevel.rawValue.capitalized
        let state = t.isCharging ? "Charging" : (t.isPluggedIn ? "Plugged" : "Battery")
        return .result(value: "Battery \(t.percentageLabel) | \(state) | Thermal: \(thermal)")
    }
}

@available(iOS 16.0, macOS 13.0, *)
public struct SetiOSChargeTargetIntent: AppIntent {
    public static var title: LocalizedStringResource = "Set VoltGuard Alert Target"
    public static var description = IntentDescription("Sets the battery alert target percentage (50 to 100).")

    @Parameter(title: "Target Percent", default: 80)
    public var targetPercent: Int

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let url = VoltGuardiOSStore.defaultSettingsURL()
        var settings: iOSSettings
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(iOSSettings.self, from: data) {
            settings = decoded
        } else {
            settings = iOSSettings()
        }
        let clamped = min(max(targetPercent, VoltGuardiOSLimits.minLimitPercent), VoltGuardiOSLimits.maxLimitPercent)
        settings.policy.limitPercent = clamped
        settings.policy.topUpActive = false
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let encoded = try? JSONEncoder().encode(settings) {
            var options: Data.WritingOptions = [.atomic]
            #if os(iOS)
            options.insert(.completeFileProtectionUntilFirstUserAuthentication)
            #endif
            try? encoded.write(to: url, options: options)
        }
        await MainActor.run {
            NotificationCenter.default.post(name: VoltGuardiOSStore.externalSettingsDidChangeNotification, object: nil)
        }
        return .result(value: "VoltGuard alert target set to \(clamped)%")
    }
}
#endif
