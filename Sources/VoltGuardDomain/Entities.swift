import Foundation

public enum VoltGuardiOSLimits {
    public static let minLimitPercent = 50
    public static let maxLimitPercent = 100
    public static let defaultLimitPercent = 80
    public static let quickPresets = [60, 80, 90, 100]

    public static let minSailingDeltaPercent = 2
    public static let maxSailingDeltaPercent = 20
    public static let defaultSailingDeltaPercent = 5

    public static let lowBatteryAlertThresholdPercent = 20
    public static let alertCooldownSeconds: TimeInterval = 120
    public static let minCornerRadius = 8.0
    public static let maxCornerRadius = 22.0
    public static let defaultCornerRadius = 14.0
    public static let minSurfaceOpacity = 0.72
    public static let maxSurfaceOpacity = 1.0
    public static let defaultSurfaceOpacity = 0.94
}

public enum AppLocale: String, Codable, CaseIterable, Sendable {
    case en
    case id
}

public enum ThemePreset: String, Codable, CaseIterable, Sendable {
    case obsidianSlate
    case paperLight
    case nordicMist
    case midnightAmber
}

public enum BatteryColorStyle: String, Codable, CaseIterable, Sendable {
    case adaptiveSpectrum
    case thermalReactive
    case themeAccent
}

public struct ThemeConfig: Codable, Equatable, Sendable {
    public var preset: ThemePreset
    public var customAccentHex: String?
    public var cornerRadius: Double
    public var surfaceOpacity: Double
    public var useCustomBackground: Bool
    public var customBackgroundPath: String?
    public var backgroundScrimOpacity: Double
    public var backgroundBlurRadius: Double
    public var batteryColorStyle: BatteryColorStyle

    public init(
        preset: ThemePreset = .obsidianSlate,
        customAccentHex: String? = nil,
        cornerRadius: Double = VoltGuardiOSLimits.defaultCornerRadius,
        surfaceOpacity: Double = VoltGuardiOSLimits.defaultSurfaceOpacity,
        useCustomBackground: Bool = false,
        customBackgroundPath: String? = nil,
        backgroundScrimOpacity: Double = 0.68,
        backgroundBlurRadius: Double = 0.0,
        batteryColorStyle: BatteryColorStyle = .adaptiveSpectrum
    ) {
        self.preset = preset
        self.customAccentHex = customAccentHex
        self.cornerRadius = min(max(cornerRadius, VoltGuardiOSLimits.minCornerRadius), VoltGuardiOSLimits.maxCornerRadius)
        self.surfaceOpacity = min(max(surfaceOpacity, VoltGuardiOSLimits.minSurfaceOpacity), VoltGuardiOSLimits.maxSurfaceOpacity)
        self.useCustomBackground = useCustomBackground
        self.customBackgroundPath = customBackgroundPath
        self.backgroundScrimOpacity = min(max(backgroundScrimOpacity, 0.0), 0.92)
        self.backgroundBlurRadius = min(max(backgroundBlurRadius, 0.0), 24.0)
        self.batteryColorStyle = batteryColorStyle
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.preset = (try? c.decodeIfPresent(String.self, forKey: .preset)).flatMap(ThemePreset.init(rawValue:)) ?? .obsidianSlate
        self.customAccentHex = try c.decodeIfPresent(String.self, forKey: .customAccentHex)
        let rawRadius = try c.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? VoltGuardiOSLimits.defaultCornerRadius
        self.cornerRadius = rawRadius.isFinite ? min(max(rawRadius, VoltGuardiOSLimits.minCornerRadius), VoltGuardiOSLimits.maxCornerRadius) : VoltGuardiOSLimits.defaultCornerRadius
        let rawOpacity = try c.decodeIfPresent(Double.self, forKey: .surfaceOpacity) ?? VoltGuardiOSLimits.defaultSurfaceOpacity
        self.surfaceOpacity = rawOpacity.isFinite ? min(max(rawOpacity, VoltGuardiOSLimits.minSurfaceOpacity), VoltGuardiOSLimits.maxSurfaceOpacity) : VoltGuardiOSLimits.defaultSurfaceOpacity
        self.useCustomBackground = try c.decodeIfPresent(Bool.self, forKey: .useCustomBackground) ?? false
        let decodedPath = try c.decodeIfPresent(String.self, forKey: .customBackgroundPath)
        if let decodedPath,
           (decodedPath.contains("/VoltGuard/wallpapers/") || decodedPath.contains("/VoltGuard/custom_wallpaper")),
           !decodedPath.contains("..") {
            self.customBackgroundPath = decodedPath
        } else {
            self.customBackgroundPath = nil
            if decodedPath != nil { self.useCustomBackground = false }
        }
        let rawScrim = try c.decodeIfPresent(Double.self, forKey: .backgroundScrimOpacity) ?? 0.68
        self.backgroundScrimOpacity = rawScrim.isFinite ? min(max(rawScrim, 0.0), 0.92) : 0.68
        let rawBlur = try c.decodeIfPresent(Double.self, forKey: .backgroundBlurRadius) ?? 0.0
        self.backgroundBlurRadius = rawBlur.isFinite ? min(max(rawBlur, 0.0), 24.0) : 0.0
        self.batteryColorStyle = (try? c.decodeIfPresent(String.self, forKey: .batteryColorStyle)).flatMap(BatteryColorStyle.init(rawValue:)) ?? .adaptiveSpectrum
    }
}

public enum iOSThermalLevel: String, Codable, Equatable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    public var approximateCelsiusBadge: Double {
        switch self {
        case .nominal: return 28.0
        case .fair: return 34.0
        case .serious: return 39.0
        case .critical: return 44.0
        }
    }
}

public struct iOSBatteryTelemetry: Codable, Equatable, Sendable {
    public let percentage: Int
    public let isPluggedIn: Bool
    public let isCharging: Bool
    public let isLowPowerModeEnabled: Bool
    public let thermalLevel: iOSThermalLevel
    public let isBatterySensorLive: Bool
    public let timestamp: Date

    public init(
        percentage: Int,
        isPluggedIn: Bool,
        isCharging: Bool,
        isLowPowerModeEnabled: Bool,
        thermalLevel: iOSThermalLevel = .nominal,
        isBatterySensorLive: Bool = true,
        timestamp: Date = Date()
    ) {
        self.percentage = min(max(percentage, 0), 100)
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
        self.isLowPowerModeEnabled = isLowPowerModeEnabled
        self.thermalLevel = thermalLevel
        self.isBatterySensorLive = isBatterySensorLive
        self.timestamp = timestamp
    }

    /// iOS gives apps a rounded battery level, so the app value can differ from the status bar by a few percent.
    public var percentageLabel: String {
        isBatterySensorLive ? "≈\(percentage)%" : "--"
    }
}

public enum ProfileTier: String, Codable, CaseIterable, Sendable {
    case balanced
    case mobility
    case longevity
}

public struct ChargeAlertPolicy: Codable, Equatable, Sendable {
    public var limitPercent: Int
    public var topUpActive: Bool
    public var thermalAlertEnabled: Bool
    public var lowBatteryAlertEnabled: Bool
    public var sailingReminderEnabled: Bool
    public var sailingDeltaPercent: Int

    public init(
        limitPercent: Int = VoltGuardiOSLimits.defaultLimitPercent,
        topUpActive: Bool = false,
        thermalAlertEnabled: Bool = true,
        lowBatteryAlertEnabled: Bool = true,
        sailingReminderEnabled: Bool = true,
        sailingDeltaPercent: Int = VoltGuardiOSLimits.defaultSailingDeltaPercent
    ) {
        self.limitPercent = min(max(limitPercent, VoltGuardiOSLimits.minLimitPercent), VoltGuardiOSLimits.maxLimitPercent)
        self.topUpActive = topUpActive
        self.thermalAlertEnabled = thermalAlertEnabled
        self.lowBatteryAlertEnabled = lowBatteryAlertEnabled
        self.sailingReminderEnabled = sailingReminderEnabled
        self.sailingDeltaPercent = min(max(sailingDeltaPercent, VoltGuardiOSLimits.minSailingDeltaPercent), VoltGuardiOSLimits.maxSailingDeltaPercent)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawLimit = try c.decodeIfPresent(Int.self, forKey: .limitPercent) ?? VoltGuardiOSLimits.defaultLimitPercent
        self.limitPercent = min(max(rawLimit, VoltGuardiOSLimits.minLimitPercent), VoltGuardiOSLimits.maxLimitPercent)
        self.topUpActive = try c.decodeIfPresent(Bool.self, forKey: .topUpActive) ?? false
        self.thermalAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .thermalAlertEnabled) ?? true
        self.lowBatteryAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .lowBatteryAlertEnabled) ?? true
        self.sailingReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .sailingReminderEnabled) ?? true
        let rawDelta = try c.decodeIfPresent(Int.self, forKey: .sailingDeltaPercent) ?? VoltGuardiOSLimits.defaultSailingDeltaPercent
        self.sailingDeltaPercent = min(max(rawDelta, VoltGuardiOSLimits.minSailingDeltaPercent), VoltGuardiOSLimits.maxSailingDeltaPercent)
    }

    public var effectiveTargetPercent: Int {
        topUpActive ? VoltGuardiOSLimits.maxLimitPercent : limitPercent
    }
}

public enum ScheduleAction: String, Codable, CaseIterable, Sendable {
    case setLimit80
    case topUp100
}

public struct ScheduleRule: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var hour: Int
    public var minute: Int
    public var weekdays: Set<Int>
    public var action: ScheduleAction
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        hour: Int,
        minute: Int,
        weekdays: Set<Int> = [2, 3, 4, 5, 6],
        action: ScheduleAction = .setLimit80,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.title = title
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.weekdays = Set(weekdays.filter { (1...7).contains($0) })
        self.action = action
        self.isEnabled = isEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = String((try c.decodeIfPresent(String.self, forKey: .title) ?? "").prefix(80))
        let h = try c.decodeIfPresent(Int.self, forKey: .hour) ?? 8
        let m = try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0
        self.hour = min(max(h, 0), 23)
        self.minute = min(max(m, 0), 59)
        let w = try c.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? [2, 3, 4, 5, 6]
        self.weekdays = Set(w.filter { (1...7).contains($0) })
        self.action = (try? c.decodeIfPresent(String.self, forKey: .action)).flatMap(ScheduleAction.init(rawValue:)) ?? .setLimit80
        self.isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
    }
}

public struct ActivityLogEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let messageKey: String

    public init(id: UUID = UUID(), timestamp: Date = Date(), messageKey: String) {
        self.id = id
        self.timestamp = timestamp
        self.messageKey = messageKey
    }
}

public struct FeatureCapabilityStatus: Codable, Equatable, Sendable {
    public let supported: Bool
    public let reasonCode: String

    public init(supported: Bool, reasonCode: String = "ok") {
        self.supported = supported
        self.reasonCode = reasonCode
    }
}

public struct iOSHardwareProfile: Codable, Equatable, Sendable {
    public let modelIdentifier: String
    public let iOSVersionString: String
    public let iOSMajorVersion: Int
    public let iOSMinorVersion: Int
    public let isSimulator: Bool
    public let supportsNative80LimitSetting: Bool

    public init(
        modelIdentifier: String,
        iOSVersionString: String,
        iOSMajorVersion: Int,
        iOSMinorVersion: Int = 0,
        isSimulator: Bool = false,
        supportsNative80LimitSetting: Bool
    ) {
        self.modelIdentifier = modelIdentifier
        self.iOSVersionString = iOSVersionString
        self.iOSMajorVersion = iOSMajorVersion
        self.iOSMinorVersion = iOSMinorVersion
        self.isSimulator = isSimulator
        self.supportsNative80LimitSetting = supportsNative80LimitSetting
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let model = try c.decodeIfPresent(String.self, forKey: .modelIdentifier) ?? "iPhone"
        let verStr = try c.decodeIfPresent(String.self, forKey: .iOSVersionString) ?? "17.0.0"
        let major = try c.decodeIfPresent(Int.self, forKey: .iOSMajorVersion) ?? 17
        let minor = try c.decodeIfPresent(Int.self, forKey: .iOSMinorVersion) ?? 0
        let sim = try c.decodeIfPresent(Bool.self, forKey: .isSimulator) ?? false
        let native80 = try c.decodeIfPresent(Bool.self, forKey: .supportsNative80LimitSetting)
            ?? Self.supportsNativeChargeLimit(modelIdentifier: model, iOSMajor: major, iOSMinor: minor)
        self.modelIdentifier = model
        self.iOSVersionString = verStr
        self.iOSMajorVersion = major
        self.iOSMinorVersion = minor
        self.isSimulator = sim
        self.supportsNative80LimitSetting = native80
    }

    public var displayModelName: String {
        Self.friendlyModelName(for: modelIdentifier)
    }

    public static func friendlyModelName(for identifier: String) -> String {
        let map: [String: String] = [
            "iPhone12,1": "iPhone 11",
            "iPhone12,3": "iPhone 11 Pro",
            "iPhone12,5": "iPhone 11 Pro Max",
            "iPhone12,8": "iPhone SE (2nd gen)",
            "iPhone13,1": "iPhone 12 mini",
            "iPhone13,2": "iPhone 12",
            "iPhone13,3": "iPhone 12 Pro",
            "iPhone13,4": "iPhone 12 Pro Max",
            "iPhone14,2": "iPhone 13 Pro",
            "iPhone14,3": "iPhone 13 Pro Max",
            "iPhone14,4": "iPhone 13 mini",
            "iPhone14,5": "iPhone 13",
            "iPhone14,6": "iPhone SE (3rd gen)",
            "iPhone14,7": "iPhone 14",
            "iPhone14,8": "iPhone 14 Plus",
            "iPhone15,2": "iPhone 14 Pro",
            "iPhone15,3": "iPhone 14 Pro Max",
            "iPhone15,4": "iPhone 15",
            "iPhone15,5": "iPhone 15 Plus",
            "iPhone16,1": "iPhone 15 Pro",
            "iPhone16,2": "iPhone 15 Pro Max",
            "iPhone17,1": "iPhone 16 Pro",
            "iPhone17,2": "iPhone 16 Pro Max",
            "iPhone17,3": "iPhone 16",
            "iPhone17,4": "iPhone 16 Plus",
            "iPhone17,5": "iPhone 16e"
        ]
        return map[identifier] ?? identifier
    }

    public static func detectCurrent() -> iOSHardwareProfile {
        let simModel = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        let rawModel = simModel ?? readSysctlString("hw.machine") ?? "iPhone"
        let ver = ProcessInfo.processInfo.operatingSystemVersion
        let verStr = "\(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)"
        return iOSHardwareProfile(
            modelIdentifier: rawModel,
            iOSVersionString: verStr,
            iOSMajorVersion: ver.majorVersion,
            iOSMinorVersion: ver.minorVersion,
            isSimulator: simModel != nil,
            supportsNative80LimitSetting: supportsNativeChargeLimit(
                modelIdentifier: rawModel,
                iOSMajor: ver.majorVersion,
                iOSMinor: ver.minorVersion
            )
        )
    }

    public static func supportsNativeChargeLimit(modelIdentifier: String, iOSMajor: Int, iOSMinor: Int = 5) -> Bool {
        let lower = modelIdentifier.lowercased()
        if lower.hasPrefix("iphone") {
            guard iOSMajor >= 17 else { return false }
            let parts = lower.replacingOccurrences(of: "iphone", with: "").split(separator: ",")
            guard let major = parts.first.flatMap({ Int($0) }),
                  let minor = parts.dropFirst().first.flatMap({ Int($0) }) else {
                return false
            }
            return major >= 16 || (major == 15 && minor >= 4)
        }
        if lower.hasPrefix("ipad") {
            guard iOSMajor > 17 || (iOSMajor == 17 && iOSMinor >= 5) else { return false }
            let parts = lower.replacingOccurrences(of: "ipad", with: "").split(separator: ",")
            guard let major = parts.first.flatMap({ Int($0) }),
                  let minor = parts.dropFirst().first.flatMap({ Int($0) }) else {
                return false
            }
            return major >= 15 || (major == 14 && minor >= 8)
        }
        if lower.contains("x86_64") || lower.contains("arm64") {
            return iOSMajor >= 17
        }
        return false
    }

    private static func readSysctlString(_ name: String) -> String? {
        var size: Int = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }
}

public struct iOSDeviceCompatibilityReport: Codable, Equatable, Sendable {
    public let fingerprint: String
    public let hardwareProfile: iOSHardwareProfile
    public let liveTelemetry: FeatureCapabilityStatus
    public let smartChargeAlerts: FeatureCapabilityStatus
    public let thermalMonitor: FeatureCapabilityStatus
    public let native80HardwareLimit: FeatureCapabilityStatus
    public let kernelSMCAndDischarge: FeatureCapabilityStatus
    public let checkedAt: Date

    public init(
        fingerprint: String,
        hardwareProfile: iOSHardwareProfile,
        liveTelemetry: FeatureCapabilityStatus,
        smartChargeAlerts: FeatureCapabilityStatus,
        thermalMonitor: FeatureCapabilityStatus,
        native80HardwareLimit: FeatureCapabilityStatus,
        kernelSMCAndDischarge: FeatureCapabilityStatus,
        checkedAt: Date = Date()
    ) {
        self.fingerprint = fingerprint
        self.hardwareProfile = hardwareProfile
        self.liveTelemetry = liveTelemetry
        self.smartChargeAlerts = smartChargeAlerts
        self.thermalMonitor = thermalMonitor
        self.native80HardwareLimit = native80HardwareLimit
        self.kernelSMCAndDischarge = kernelSMCAndDischarge
        self.checkedAt = checkedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let profile = try c.decodeIfPresent(iOSHardwareProfile.self, forKey: .hardwareProfile) ?? .detectCurrent()
        let smartAlerts = try c.decodeIfPresent(FeatureCapabilityStatus.self, forKey: .smartChargeAlerts)
            ?? FeatureCapabilityStatus(supported: true)
        let fp = try c.decodeIfPresent(String.self, forKey: .fingerprint)
            ?? Self.makeFingerprint(profile: profile, notificationsAuthorized: smartAlerts.supported)
        let native80Default = profile.supportsNative80LimitSetting
            ? FeatureCapabilityStatus(supported: true)
            : FeatureCapabilityStatus(supported: false, reasonCode: "requires_iphone15_plus")

        self.fingerprint = fp
        self.hardwareProfile = profile
        self.liveTelemetry = try c.decodeIfPresent(FeatureCapabilityStatus.self, forKey: .liveTelemetry)
            ?? FeatureCapabilityStatus(supported: true)
        self.smartChargeAlerts = smartAlerts
        self.thermalMonitor = try c.decodeIfPresent(FeatureCapabilityStatus.self, forKey: .thermalMonitor)
            ?? FeatureCapabilityStatus(supported: true)
        self.native80HardwareLimit = try c.decodeIfPresent(FeatureCapabilityStatus.self, forKey: .native80HardwareLimit)
            ?? native80Default
        self.kernelSMCAndDischarge = try c.decodeIfPresent(FeatureCapabilityStatus.self, forKey: .kernelSMCAndDischarge)
            ?? FeatureCapabilityStatus(supported: false, reasonCode: "ios_sandbox_restricted")
        self.checkedAt = try c.decodeIfPresent(Date.self, forKey: .checkedAt) ?? Date()
    }

    public static func makeFingerprint(profile: iOSHardwareProfile, notificationsAuthorized: Bool) -> String {
        "\(profile.modelIdentifier)|\(profile.iOSVersionString)|\(profile.supportsNative80LimitSetting)|notif=\(notificationsAuthorized)"
    }

    public static func evaluateOnce(
        profile: iOSHardwareProfile = .detectCurrent(),
        notificationsAuthorized: Bool,
        now: Date = Date()
    ) -> iOSDeviceCompatibilityReport {
        let fp = makeFingerprint(profile: profile, notificationsAuthorized: notificationsAuthorized)
        let alertStatus = notificationsAuthorized
            ? FeatureCapabilityStatus(supported: true)
            : FeatureCapabilityStatus(supported: false, reasonCode: "notifications_denied")
        let native80Status = profile.supportsNative80LimitSetting
            ? FeatureCapabilityStatus(supported: true)
            : FeatureCapabilityStatus(supported: false, reasonCode: "requires_iphone15_plus")
        let smcDenied = FeatureCapabilityStatus(supported: false, reasonCode: "ios_sandbox_restricted")

        return iOSDeviceCompatibilityReport(
            fingerprint: fp,
            hardwareProfile: profile,
            liveTelemetry: FeatureCapabilityStatus(supported: true),
            smartChargeAlerts: alertStatus,
            thermalMonitor: FeatureCapabilityStatus(supported: true),
            native80HardwareLimit: native80Status,
            kernelSMCAndDischarge: smcDenied,
            checkedAt: now
        )
    }
}

public struct iOSSettings: Codable, Equatable, Sendable {
    public var policy: ChargeAlertPolicy
    public var schedules: [ScheduleRule]
    public var theme: ThemeConfig
    public var locale: AppLocale
    public var alertsEnabled: Bool
    public var cachedCompatibility: iOSDeviceCompatibilityReport?
    public var chargeOffWebhookURL: String?
    public var chargeOnWebhookURL: String?
    public var hasCompletedOnboarding: Bool

    public init(
        policy: ChargeAlertPolicy = ChargeAlertPolicy(),
        schedules: [ScheduleRule] = [],
        theme: ThemeConfig = ThemeConfig(),
        locale: AppLocale = .en,
        alertsEnabled: Bool = true,
        cachedCompatibility: iOSDeviceCompatibilityReport? = nil,
        chargeOffWebhookURL: String? = nil,
        chargeOnWebhookURL: String? = nil,
        hasCompletedOnboarding: Bool = false
    ) {
        self.policy = policy
        self.schedules = schedules
        self.theme = theme
        self.locale = locale
        self.alertsEnabled = alertsEnabled
        self.cachedCompatibility = cachedCompatibility
        self.chargeOffWebhookURL = chargeOffWebhookURL
        self.chargeOnWebhookURL = chargeOnWebhookURL
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.policy = try c.decodeIfPresent(ChargeAlertPolicy.self, forKey: .policy) ?? ChargeAlertPolicy()
        self.schedules = try c.decodeIfPresent([ScheduleRule].self, forKey: .schedules) ?? []
        self.theme = try c.decodeIfPresent(ThemeConfig.self, forKey: .theme) ?? ThemeConfig()
        self.locale = (try? c.decodeIfPresent(String.self, forKey: .locale)).flatMap(AppLocale.init(rawValue:)) ?? .en
        self.alertsEnabled = try c.decodeIfPresent(Bool.self, forKey: .alertsEnabled) ?? true
        self.cachedCompatibility = try c.decodeIfPresent(iOSDeviceCompatibilityReport.self, forKey: .cachedCompatibility)
        self.chargeOffWebhookURL = try c.decodeIfPresent(String.self, forKey: .chargeOffWebhookURL)
        self.chargeOnWebhookURL = try c.decodeIfPresent(String.self, forKey: .chargeOnWebhookURL)
        self.hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? c.contains(.policy)
    }
}

public struct iOSReleaseChangelogEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let version: String
    public let date: String
    public let titleEN: String
    public let titleID: String
    public let highlightsEN: [String]
    public let highlightsID: [String]

    public init(
        version: String,
        date: String,
        titleEN: String,
        titleID: String,
        highlightsEN: [String],
        highlightsID: [String]
    ) {
        self.id = version
        self.version = version
        self.date = date
        self.titleEN = titleEN
        self.titleID = titleID
        self.highlightsEN = highlightsEN
        self.highlightsID = highlightsID
    }
}

public struct iOSUpdateCheckResult: Codable, Equatable, Sendable {
    public let currentVersion: String
    public let latestVersion: String
    public let latestBuild: String
    public let publishedAt: String
    public let isUpdateAvailable: Bool
    public let updatePageURL: String
    public let latestChangesEN: [String]
    public let latestFixesEN: [String]
    public let latestChangesID: [String]
    public let latestFixesID: [String]
    public let checkedAt: Date

    public init(
        currentVersion: String,
        latestVersion: String,
        latestBuild: String = iOSReleaseInfo.buildNumber,
        publishedAt: String = iOSReleaseInfo.latestPublishedDate,
        isUpdateAvailable: Bool,
        updatePageURL: String = iOSReleaseInfo.websiteURL,
        latestChangesEN: [String] = iOSReleaseInfo.latestChangesEN,
        latestFixesEN: [String] = iOSReleaseInfo.latestFixesEN,
        latestChangesID: [String] = iOSReleaseInfo.latestChangesID,
        latestFixesID: [String] = iOSReleaseInfo.latestFixesID,
        checkedAt: Date = Date()
    ) {
        self.currentVersion = currentVersion
        self.latestVersion = latestVersion
        self.latestBuild = latestBuild
        self.publishedAt = publishedAt
        self.isUpdateAvailable = isUpdateAvailable
        self.updatePageURL = updatePageURL
        self.latestChangesEN = latestChangesEN
        self.latestFixesEN = latestFixesEN
        self.latestChangesID = latestChangesID
        self.latestFixesID = latestFixesID
        self.checkedAt = checkedAt
    }
}

public enum iOSReleaseInfo {
    public static let currentVersion = "3.1.0"
    public static let buildNumber = "19"
    public static let latestPublishedDate = "2026-12-02"
    public static let websiteURL = "https://voltguard-mocha.vercel.app"
    public static let feedURL = "https://voltguard-mocha.vercel.app/appcast-ios.json"

    public static let latestChangesEN: [String] = [
        "Added VoltGuardWidget (Home Screen & Lock Screen widgets) with App Group battery telemetry sync",
        "Eliminated redundant offscreen wallpaper layers and added async CGImageSource thumbnail preloading"
    ]

    public static let latestFixesEN: [String] = [
        "Paused idle TimelineViews when off-tab or backgrounded and removed unnecessary drawingGroup offscreen pass",
        "Fixed NotificationCenter observer cleanup on deinit and reused a single ephemeral URLSession"
    ]

    public static let latestChangesID: [String] = [
        "Menambahkan VoltGuardWidget (widget Layar Utama & Layar Terkunci) dengan sinkronisasi telemetri App Group",
        "Menghapus layer wallpaper offscreen berlebih dan menambahkan preload thumbnail CGImageSource secara asinkron"
    ]

    public static let latestFixesID: [String] = [
        "Menjeda TimelineView saat tidak berada di tab aktif atau di latar belakang serta menghapus drawingGroup yang tidak perlu",
        "Memperbaiki pembersihan observer NotificationCenter saat deinit dan menggunakan ulang satu URLSession ephemeral"
    ]

    public static let changelog: [iOSReleaseChangelogEntry] = [
        iOSReleaseChangelogEntry(
            version: "3.0.3",
            date: "2026-12-02",
            titleEN: "What's New & Fixes in v3.0.3",
            titleID: "Perubahan & Perbaikan Versi 3.0.3",
            highlightsEN: latestChangesEN + latestFixesEN,
            highlightsID: latestChangesID + latestFixesID
        ),
        iOSReleaseChangelogEntry(
            version: "3.0.2",
            date: "2026-12-01",
            titleEN: "What's New & Fixes in v3.0.2",
            titleID: "Perubahan & Perbaikan Versi 3.0.2",
            highlightsEN: [
                "Unified Travel / Mobility profile to 100% and streamlined Overview recommendations",
                "Added resilient JSON decoding, Reduce Motion support, and ephemeral no-redirect networking",
                "Removed leftover technical jargon and unused automation strings",
                "Fixed preset theme wallpaper cleanup and notification schedule resync on import/reset"
            ],
            highlightsID: [
                "Menyeragamkan profil Mobilitas / Travel ke 100% dan menyederhanakan rekomendasi Overview",
                "Menambahkan decoding JSON yang tangguh, dukungan Reduce Motion, dan jaringan ephemeral tanpa redirect",
                "Menghapus sisa istilah teknis dan string otomasi yang tidak terpakai",
                "Memperbaiki pembersihan wallpaper tema preset dan sinkronisasi jadwal notifikasi saat impor/reset"
            ]
        ),
        iOSReleaseChangelogEntry(
            version: "2.0.0",
            date: "2026-11-29",
            titleEN: "What's New & Fixes in v2.0.0",
            titleID: "Perubahan & Perbaikan Versi 2.0.0",
            highlightsEN: [
                "Interactive (?) feature explainers, Battery Health Coach, and First-Run Onboarding",
                "Local Apple Shortcuts integration for target and Sailing alerts",
                "Full UI/UX parity with VoltGuard macOS 2.0 and Windows 2.1",
                "Clear iOS sandbox compatibility badges disabling unsupported hardware SMC/EC controls",
                "Improved dark/light TabView and navigation bar contrast across all 4 themes"
            ],
            highlightsID: [
                "Tombol info (?) interaktif, kartu Battery Health Coach, dan Onboarding pengguna baru",
                "Integrasi lokal Apple Shortcuts untuk pengingat target dan Sailing",
                "Penyelarasan penuh UI/UX dengan VoltGuard macOS 2.0 dan Windows 2.1",
                "Badge kompatibilitas iOS yang menonaktifkan fitur hardware SMC/EC secara jelas",
                "Perbaikan kontras TabView & navigasi pada seluruh 4 tema gelap dan terang"
            ]
        )
    ]

    public static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        let parse: (String) -> [Int] = { raw in
            raw.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
                .split(separator: ".")
                .compactMap { Int($0.filter(\.isNumber)) }
        }
        let a = parse(candidate)
        let b = parse(current)
        let count = max(a.count, b.count)
        for idx in 0..<count {
            let av = idx < a.count ? a[idx] : 0
            let bv = idx < b.count ? b[idx] : 0
            if av != bv { return av > bv }
        }
        return false
    }
}

public struct WidgetBatterySnapshot: Codable, Equatable, Sendable {
    public static let appGroupSuiteName = "group.id.zixew.voltguard.ios"
    public static let storageKey = "voltguard.widget.battery_snapshot.v1"

    public var percentage: Int
    public var targetLimitPercent: Int
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var thermalLevel: iOSThermalLevel
    public var isBatterySensorLive: Bool
    public var updatedAt: Date

    public init(
        percentage: Int = 80,
        targetLimitPercent: Int = 80,
        isCharging: Bool = false,
        isPluggedIn: Bool = false,
        thermalLevel: iOSThermalLevel = .nominal,
        isBatterySensorLive: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.percentage = min(max(percentage, 0), 100)
        self.targetLimitPercent = min(max(targetLimitPercent, VoltGuardiOSLimits.minLimitPercent), VoltGuardiOSLimits.maxLimitPercent)
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.thermalLevel = thermalLevel
        self.isBatterySensorLive = isBatterySensorLive
        self.updatedAt = updatedAt
    }

    public var percentageLabel: String {
        isBatterySensorLive ? "~\(min(max(percentage, 0), 100))%" : "N/A"
    }

    public static func resolveUserDefaults(suiteName: String = appGroupSuiteName) -> UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func save(to defaults: UserDefaults? = nil) {
        let store = defaults ?? Self.resolveUserDefaults()
        if let data = try? JSONEncoder().encode(self) {
            store.set(data, forKey: Self.storageKey)
        }
    }

    public static func load(from defaults: UserDefaults? = nil) -> WidgetBatterySnapshot? {
        let store = defaults ?? Self.resolveUserDefaults()
        guard let data = store.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WidgetBatterySnapshot.self, from: data)
    }

    public func hasSameTelemetryState(as other: WidgetBatterySnapshot) -> Bool {
        percentage == other.percentage
            && targetLimitPercent == other.targetLimitPercent
            && isCharging == other.isCharging
            && isPluggedIn == other.isPluggedIn
            && thermalLevel == other.thermalLevel
            && isBatterySensorLive == other.isBatterySensorLive
    }
}
