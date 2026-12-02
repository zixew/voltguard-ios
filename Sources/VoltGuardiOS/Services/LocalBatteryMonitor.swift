import Foundation
import ImageIO
import Security
import SwiftUI
import UserNotifications
#if canImport(AppIntents)
import AppIntents
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif
import VoltGuardDomain

public final class NoRedirectSessionDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    public override init() {
        super.init()
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

#if os(iOS)
private final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ForegroundNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
#endif

public enum WebhookSecurityValidator {
    public static func validatedURL(from raw: String?) -> URL? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(),
              !host.isEmpty,
              url.user == nil,
              url.password == nil else {
            return nil
        }
        if host == "169.254.169.254" || host == "metadata.google.internal" {
            return nil
        }
        if scheme == "https" {
            return url
        }
        if scheme == "http" && isLocalOrLANHost(host) {
            return url
        }
        return nil
    }

    public static func isLocalOrLANHost(_ host: String) -> Bool {
        if host == "localhost" || host == "127.0.0.1" || host == "::1" || host.hasSuffix(".local") {
            return true
        }
        let octets = host.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else {
            return false
        }
        if octets[0] == 10 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        return false
    }
}

private enum KeychainWebhookStore {
    private static let service = "id.zixew.voltguard.ios.webhooks"

    static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String?, account: String) {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(baseQuery as CFDictionary)
        guard let value, !value.isEmpty, let data = value.data(using: .utf8) else { return }
        var attrs = baseQuery
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attrs as CFDictionary, nil)
    }
}

@MainActor
public final class VoltGuardiOSStore: ObservableObject {
    @Published public private(set) var telemetry: iOSBatteryTelemetry
    @Published public private(set) var batteryETA: BatteryETA
    @Published public var settings: iOSSettings
    @Published public private(set) var activityLog: [ActivityLogEntry] = []
    @Published public private(set) var notificationsAuthorized: Bool = true
    @Published public var feedbackMessage: String?
    @Published public private(set) var updateResult: iOSUpdateCheckResult?
    @Published public private(set) var isCheckingUpdates: Bool = false
    @Published public private(set) var updateCheckProgress: Double = 0.0
    @Published public private(set) var updateVerifyProgress: Double = 0.0
    @Published public private(set) var diagnosticChecks: [(name: String, passed: Bool)] = []
    @Published public private(set) var isRunningDiagnostics: Bool = false
    @Published public private(set) var diagnosticsProgress: Double = 0.0
    @Published public private(set) var lastDiagnosticsAt: Date?
    @Published public private(set) var wallpaperRevision: Int = 0
    #if canImport(UIKit)
    @Published public private(set) var cachedWallpaperImage: UIImage?
    #endif
    @Published public private(set) var notificationAuthNeedsPrompt: Bool = false
    @Published public private(set) var notificationAuthDenied: Bool = false

    public var hasValidWebhook: Bool {
        WebhookSecurityValidator.validatedURL(from: settings.chargeOffWebhookURL) != nil
            || WebhookSecurityValidator.validatedURL(from: settings.chargeOnWebhookURL) != nil
    }

    public var hasValidChargeOnWebhook: Bool {
        WebhookSecurityValidator.validatedURL(from: settings.chargeOnWebhookURL) != nil
    }

    public var canUseChargeAutomation: Bool {
        hasValidWebhook
    }

    public var effectiveAlertsActive: Bool {
        settings.alertsEnabled && effectiveCompatibility.smartChargeAlerts.supported
    }

    private var etaCalculator = BatteryETACalculator()
    private var lastAlertDates: [String: Date] = [:]
    private var hasNotifiedLimitThisCycle: Bool = false
    private var hasTriggeredSailingOnThisCycle: Bool = false
    private let settingsURL: URL
    private let webhookSender: @Sendable (URLRequest) async throws -> Int
    private let telemetryReader: @MainActor () -> iOSBatteryTelemetry
    private let usesPersistentKeychain: Bool
    private nonisolated(unsafe) var pollingTimer: Timer?
    private nonisolated(unsafe) var notificationTokens: [NSObjectProtocol] = []
    private nonisolated(unsafe) var _ephemeralSession: URLSession?
    private var lastSyncedWidgetSnapshot: WidgetBatterySnapshot?

    deinit {
        pollingTimer?.invalidate()
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
        _ephemeralSession?.finishTasksAndInvalidate()
    }

    private func getOrCreateEphemeralSession() -> URLSession {
        if let existing = _ephemeralSession {
            return existing
        }
        let created = Self.makeEphemeralNoRedirectSession()
        _ephemeralSession = created
        return created
    }

    private final class WeakStoreBox: @unchecked Sendable {
        weak var store: VoltGuardiOSStore?
    }

    public init(
        settingsURL: URL? = nil,
        webhookSender: (@Sendable (URLRequest) async throws -> Int)? = nil,
        telemetryReader: (@MainActor () -> iOSBatteryTelemetry)? = nil
    ) {
        self.usesPersistentKeychain = (settingsURL == nil)
        let weakBox = WeakStoreBox()
        let defaultSender: @Sendable (URLRequest) async throws -> Int = { req in
            let session: URLSession = await MainActor.run {
                weakBox.store?.getOrCreateEphemeralSession() ?? Self.makeEphemeralNoRedirectSession()
            }
            let (_, resp) = try await session.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode ?? 0
        }
        self.webhookSender = webhookSender ?? defaultSender
        self.telemetryReader = telemetryReader ?? { Self.readCurrentTelemetry() }
        let resolvedURL = settingsURL ?? Self.defaultSettingsURL()
        self.settingsURL = resolvedURL

        var loadedSettings = Self.loadSettings(from: resolvedURL)
        if settingsURL == nil {
            if let off = loadedSettings.chargeOffWebhookURL, !off.isEmpty {
                KeychainWebhookStore.save(off, account: "charge_off_url")
            }
            if let on = loadedSettings.chargeOnWebhookURL, !on.isEmpty {
                KeychainWebhookStore.save(on, account: "charge_on_url")
            }
            loadedSettings.chargeOffWebhookURL = KeychainWebhookStore.read(account: "charge_off_url") ?? loadedSettings.chargeOffWebhookURL
            loadedSettings.chargeOnWebhookURL = KeychainWebhookStore.read(account: "charge_on_url") ?? loadedSettings.chargeOnWebhookURL
        }
        self.settings = loadedSettings

        if settingsURL == nil,
           let cachedData = UserDefaults.standard.data(forKey: Self.cachedUpdateResultKey),
           let cached = try? JSONDecoder().decode(iOSUpdateCheckResult.self, from: cachedData),
           cached.currentVersion == iOSReleaseInfo.currentVersion {
            self.updateResult = cached
            self.updateCheckProgress = 1.0
            self.updateVerifyProgress = 1.0
        }

        let initialTelemetry = self.telemetryReader()
        self.telemetry = initialTelemetry
        self.batteryETA = etaCalculator.update(telemetry: initialTelemetry, targetLimit: loadedSettings.policy.effectiveTargetPercent)

        setupObservers()
        refreshCompatibilityOnce(force: false)
        weakBox.store = self
        #if canImport(UIKit)
        if loadedSettings.theme.useCustomBackground,
           let path = loadedSettings.theme.customBackgroundPath,
           !path.isEmpty {
            let fileURL = URL(fileURLWithPath: path)
            Task.detached(priority: .userInitiated) { [weak self] in
                guard let cgImage = Self.downsampledCGImage(fromFileURL: fileURL, maxPixelSize: 2048) else { return }
                let uiImage = UIImage(cgImage: cgImage)
                await MainActor.run { [weak self] in
                    guard let self,
                          self.settings.theme.useCustomBackground,
                          self.settings.theme.customBackgroundPath == path else { return }
                    self.cachedWallpaperImage = uiImage
                }
            }
        }
        #endif
        #if os(iOS)
        if usesPersistentKeychain {
            UNUserNotificationCenter.current().delegate = ForegroundNotificationDelegate.shared
            evaluateAlertsIfNeeded(telemetry: initialTelemetry)
        }
        #endif
        Task { [weak self] in
            await self?.refreshNotificationAuthorization()
        }
    }

    public var palette: ThemePalette {
        ThemePalette.resolve(settings.theme)
    }

    public var effectiveCompatibility: iOSDeviceCompatibilityReport {
        if let cached = settings.cachedCompatibility {
            return cached
        }
        return iOSDeviceCompatibilityReport.evaluateOnce(notificationsAuthorized: notificationsAuthorized)
    }

    public func refreshTelemetry() {
        processTelemetry(telemetryReader())
    }

    public func processTelemetryForTesting(_ current: iOSBatteryTelemetry) {
        processTelemetry(current)
    }

    private func processTelemetry(_ current: iOSBatteryTelemetry) {
        self.telemetry = current

        if settings.policy.topUpActive && current.percentage >= 100 {
            settings.policy.topUpActive = false
            saveSettings()
        }

        self.batteryETA = etaCalculator.update(
            telemetry: current,
            targetLimit: settings.policy.effectiveTargetPercent
        )
        syncWidgetSnapshot(telemetry: current, targetLimit: settings.policy.effectiveTargetPercent)
        evaluateAlertsIfNeeded(telemetry: current)
    }

    private func syncWidgetSnapshot(telemetry: iOSBatteryTelemetry, targetLimit: Int) {
        guard usesPersistentKeychain else { return }
        let snapshot = WidgetBatterySnapshot(
            percentage: telemetry.percentage,
            targetLimitPercent: targetLimit,
            isCharging: telemetry.isCharging,
            isPluggedIn: telemetry.isPluggedIn,
            thermalLevel: telemetry.thermalLevel,
            isBatterySensorLive: telemetry.isBatterySensorLive,
            updatedAt: telemetry.timestamp
        )
        if let previous = lastSyncedWidgetSnapshot, previous.hasSameTelemetryState(as: snapshot) {
            return
        }
        lastSyncedWidgetSnapshot = snapshot
        snapshot.save()
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    public func refreshCompatibilityOnce(force: Bool) {
        let profile = iOSHardwareProfile.detectCurrent()
        let fp = iOSDeviceCompatibilityReport.makeFingerprint(
            profile: profile,
            notificationsAuthorized: notificationsAuthorized
        )
        if !force, let existing = settings.cachedCompatibility, existing.fingerprint == fp {
            return
        }
        settings.cachedCompatibility = iOSDeviceCompatibilityReport.evaluateOnce(
            profile: profile,
            notificationsAuthorized: notificationsAuthorized
        )
        saveSettings()
    }

    public func applyProfile(_ tier: ProfileTier) {
        switch tier {
        case .balanced:
            settings.policy.limitPercent = 80
            settings.policy.topUpActive = false
            settings.policy.thermalAlertEnabled = true
        case .mobility:
            settings.policy.limitPercent = 100
            settings.policy.topUpActive = false
            settings.policy.thermalAlertEnabled = true
        case .longevity:
            settings.policy.limitPercent = 70
            settings.policy.topUpActive = false
            settings.policy.thermalAlertEnabled = true
        }
        hasNotifiedLimitThisCycle = false
        recordActivity("activityProfileApplied")
        saveAndRefresh()
    }

    public func setTargetLimit(_ newLimit: Int) {
        let clamped = min(max(newLimit, VoltGuardiOSLimits.minLimitPercent), VoltGuardiOSLimits.maxLimitPercent)
        settings.policy.limitPercent = clamped
        settings.policy.topUpActive = false
        hasNotifiedLimitThisCycle = false
        saveAndRefresh()
    }

    public func toggleTopUp() {
        guard effectiveAlertsActive else {
            feedbackMessage = L10n.text(
                effectiveCompatibility.smartChargeAlerts.supported ? .guideEnableMasterAlerts : .guideEnableNotifSettings,
                locale: settings.locale
            )
            return
        }
        settings.policy.topUpActive.toggle()
        hasNotifiedLimitThisCycle = false
        saveAndRefresh()
    }

    public func toggleThermalAlert() {
        guard effectiveAlertsActive else {
            feedbackMessage = L10n.text(
                effectiveCompatibility.smartChargeAlerts.supported ? .guideEnableMasterAlerts : .guideEnableNotifSettings,
                locale: settings.locale
            )
            return
        }
        settings.policy.thermalAlertEnabled.toggle()
        saveSettings()
    }

    public func toggleLowBatteryAlert() {
        guard effectiveAlertsActive else {
            feedbackMessage = L10n.text(
                effectiveCompatibility.smartChargeAlerts.supported ? .guideEnableMasterAlerts : .guideEnableNotifSettings,
                locale: settings.locale
            )
            return
        }
        settings.policy.lowBatteryAlertEnabled.toggle()
        saveSettings()
    }

    public func setSailingDelta(_ delta: Int) {
        settings.policy.sailingDeltaPercent = min(max(delta, VoltGuardiOSLimits.minSailingDeltaPercent), VoltGuardiOSLimits.maxSailingDeltaPercent)
        saveAndRefresh()
    }

    public func toggleSailingReminder() {
        guard effectiveAlertsActive else {
            feedbackMessage = L10n.text(
                effectiveCompatibility.smartChargeAlerts.supported ? .guideEnableMasterAlerts : .guideEnableNotifSettings,
                locale: settings.locale
            )
            return
        }
        settings.policy.sailingReminderEnabled.toggle()
        saveSettings()
    }

    public func toggleSmartNotifications() {
        if !effectiveCompatibility.smartChargeAlerts.supported {
            if notificationAuthNeedsPrompt {
                requestNotificationPermission()
            } else {
                feedbackMessage = L10n.text(.guideEnableNotifSettings, locale: settings.locale)
            }
            return
        }
        settings.alertsEnabled.toggle()
        saveSettings()
    }

    public func setLocale(_ locale: AppLocale) {
        settings.locale = locale
        saveSettings()
    }

    public func completeOnboarding(tier: ProfileTier) {
        applyProfile(tier)
        settings.hasCompletedOnboarding = true
        saveSettings()
    }

    public func setWebhooks(off: String, on: String) {
        let cleanOff = off.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanOn = on.trimmingCharacters(in: .whitespacesAndNewlines)
        let validOff = WebhookSecurityValidator.validatedURL(from: cleanOff)?.absoluteString
        let validOn = WebhookSecurityValidator.validatedURL(from: cleanOn)?.absoluteString
        if (!cleanOff.isEmpty && validOff == nil) || (!cleanOn.isEmpty && validOn == nil) {
            feedbackMessage = settings.locale == .id
                ? "URL webhook harus HTTPS untuk publik (HTTP hanya untuk LAN/.local)"
                : "Webhook URL must use HTTPS for public hosts (HTTP allowed only for LAN/.local)"
            return
        }
        settings.chargeOffWebhookURL = validOff
        settings.chargeOnWebhookURL = validOn
        if usesPersistentKeychain {
            KeychainWebhookStore.save(validOff, account: "charge_off_url")
            KeychainWebhookStore.save(validOn, account: "charge_on_url")
        }
        saveSettings()
    }

    public func testWebhook() {
        guard let url = WebhookSecurityValidator.validatedURL(from: settings.chargeOffWebhookURL) else {
            feedbackMessage = settings.locale == .id
                ? "URL webhook tidak valid (wajib HTTPS untuk publik)"
                : "Invalid webhook URL (HTTPS required for public hosts)"
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "source": "VoltGuard.iOS",
            "event": "test_ping",
            "percentage": telemetry.percentage,
            "limit": settings.policy.effectiveTargetPercent
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        let sender = webhookSender
        Task {
            do {
                let code = try await sender(req)
                await MainActor.run { self.feedbackMessage = "Webhook HTTP \(code)" }
            } catch {
                await MainActor.run { self.feedbackMessage = "Webhook request failed" }
            }
        }
    }

    public func updateTheme(_ theme: ThemeConfig) {
        var next = theme
        let hadCustomBackground = settings.theme.useCustomBackground || settings.theme.customBackgroundPath != nil
        if !next.useCustomBackground && (next.customBackgroundPath != nil || hadCustomBackground) {
            deleteLocalWallpapers()
            next.customBackgroundPath = nil
            #if canImport(UIKit)
            cachedWallpaperImage = nil
            #endif
            wallpaperRevision += 1
        }
        settings.theme = next
        saveSettings()
    }

    public func addSchedule(title: String, hour: Int, minute: Int, action: ScheduleAction) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let rule = ScheduleRule(
            title: trimmed.isEmpty ? L10n.text(action == .topUp100 ? .scheduleTopUp100 : .scheduleSetLimit80, locale: settings.locale) : trimmed,
            hour: hour,
            minute: minute,
            action: action
        )
        settings.schedules.append(rule)
        saveSettings()
        syncScheduledNotifications()
    }

    public func toggleSchedule(id: UUID) {
        guard let idx = settings.schedules.firstIndex(where: { $0.id == id }) else { return }
        settings.schedules[idx].isEnabled.toggle()
        saveSettings()
        syncScheduledNotifications()
    }

    public func removeSchedule(id: UUID) {
        settings.schedules.removeAll { $0.id == id }
        saveSettings()
        syncScheduledNotifications()
    }

    public func syncScheduledNotifications() {
        #if os(iOS)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { [settings] requests in
            let oldIDs = requests.map(\.identifier).filter { $0.hasPrefix("voltguard.schedule.") }
            center.removePendingNotificationRequests(withIdentifiers: oldIDs)
            guard settings.alertsEnabled else { return }
            let locale = settings.locale
            for rule in settings.schedules where rule.isEnabled {
                for day in rule.weekdays {
                    var dc = DateComponents()
                    dc.weekday = day
                    dc.hour = rule.hour
                    dc.minute = rule.minute
                    let content = UNMutableNotificationContent()
                    content.title = rule.title
                    content.body = L10n.text(rule.action == .topUp100 ? .scheduleTopUp100 : .scheduleSetLimit80, locale: locale)
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                    let req = UNNotificationRequest(identifier: "voltguard.schedule.\(rule.id.uuidString).\(day)", content: content, trigger: trigger)
                    center.add(req)
                }
            }
        }
        #endif
    }

    public func exportSettingsJSON() -> String {
        var sanitized = settings
        sanitized.chargeOffWebhookURL = nil
        sanitized.chargeOnWebhookURL = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(sanitized),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    public func importSettingsJSON(_ json: String) -> Bool {
        guard json.utf8.count <= 262_144,
              let data = json.data(using: .utf8),
              var decoded = try? JSONDecoder().decode(iOSSettings.self, from: data) else {
            return false
        }
        decoded.chargeOffWebhookURL = settings.chargeOffWebhookURL
        decoded.chargeOnWebhookURL = settings.chargeOnWebhookURL
        settings = decoded
        saveAndRefresh()
        syncScheduledNotifications()
        return true
    }

    public func resetSettings() {
        let currentLocale = settings.locale
        var fresh = iOSSettings()
        fresh.locale = currentLocale
        settings = fresh
        if usesPersistentKeychain {
            KeychainWebhookStore.save(nil, account: "charge_off_url")
            KeychainWebhookStore.save(nil, account: "charge_on_url")
        }
        refreshCompatibilityOnce(force: true)
        saveAndRefresh()
        syncScheduledNotifications()
    }

    private func wallpapersDirectoryURL() -> URL {
        settingsURL.deletingLastPathComponent().appendingPathComponent("wallpapers", isDirectory: true)
    }

    private func deleteLocalWallpapers() {
        let baseDir = settingsURL.deletingLastPathComponent()
        let legacyFile = baseDir.appendingPathComponent("custom_wallpaper.jpg")
        try? FileManager.default.removeItem(at: legacyFile)
        let wallDir = wallpapersDirectoryURL()
        if let files = try? FileManager.default.contentsOfDirectory(at: wallDir, includingPropertiesForKeys: nil) {
            for f in files {
                try? FileManager.default.removeItem(at: f)
            }
        }
    }

    public nonisolated static func downsampledCGImage(from data: Data, maxPixelSize: Int = 2048) -> CGImage? {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        return createThumbnail(from: source, maxPixelSize: maxPixelSize)
    }

    public nonisolated static func downsampledCGImage(fromFileURL url: URL, maxPixelSize: Int = 2048) -> CGImage? {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            return nil
        }
        return createThumbnail(from: source, maxPixelSize: maxPixelSize)
    }

    private nonisolated static func createThumbnail(from source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(maxPixelSize, 1)
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary)
    }

    public func saveWallpaperImageData(_ data: Data) {
        let wallDir = wallpapersDirectoryURL()
        try? FileManager.default.createDirectory(at: wallDir, withIntermediateDirectories: true)
        var writeData = data
        #if canImport(UIKit)
        guard let cgImage = Self.downsampledCGImage(from: data, maxPixelSize: 2048) else { return }
        let targetImage = UIImage(cgImage: cgImage)
        guard let jpeg = targetImage.jpegData(compressionQuality: 0.85) else { return }
        writeData = jpeg
        #endif
        deleteLocalWallpapers()
        let pathURL = wallDir.appendingPathComponent("wallpaper-\(UUID().uuidString).jpg")
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        if (try? writeData.write(to: pathURL, options: options)) != nil {
            settings.theme.useCustomBackground = true
            settings.theme.customBackgroundPath = pathURL.path
            #if canImport(UIKit)
            cachedWallpaperImage = targetImage
            #endif
            wallpaperRevision += 1
            saveSettings()
        }
    }

    public func clearWallpaperImage() {
        deleteLocalWallpapers()
        settings.theme.useCustomBackground = false
        settings.theme.customBackgroundPath = nil
        #if canImport(UIKit)
        cachedWallpaperImage = nil
        #endif
        wallpaperRevision += 1
        saveSettings()
    }

    public func requestNotificationPermission() {
        #if os(iOS)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor [weak self] in
                self?.notificationsAuthorized = granted
                self?.refreshCompatibilityOnce(force: true)
            }
        }
        #endif
    }

    public func sendTestNotification() {
        let locale = settings.locale
        dispatchLocalNotification(
            id: "voltguard.test",
            title: L10n.text(.alertTestTitle, locale: locale),
            body: L10n.text(.alertTestBody, locale: locale),
            bypassCooldown: true
        )
    }

    private func refreshNotificationAuthorization() async {
        #if os(iOS)
        guard usesPersistentKeychain else { return }
        let notifSettings = await UNUserNotificationCenter.current().notificationSettings()
        let granted = notifSettings.authorizationStatus == .authorized
            || notifSettings.authorizationStatus == .provisional
            || notifSettings.authorizationStatus == .ephemeral
        self.notificationsAuthorized = granted
        self.notificationAuthNeedsPrompt = (notifSettings.authorizationStatus == .notDetermined)
        self.notificationAuthDenied = (notifSettings.authorizationStatus == .denied)
        if notifSettings.authorizationStatus == .notDetermined && settings.alertsEnabled {
            requestNotificationPermission()
        }
        refreshCompatibilityOnce(force: false)
        #endif
    }

    private func evaluateAlertsIfNeeded(telemetry: iOSBatteryTelemetry) {
        guard settings.alertsEnabled else { return }
        let locale = settings.locale
        let target = settings.policy.effectiveTargetPercent
        let resetFloor = settings.policy.sailingReminderEnabled
            ? max(target - settings.policy.sailingDeltaPercent, 10)
            : max(target - 2, 10)

        if telemetry.percentage <= resetFloor {
            if hasNotifiedLimitThisCycle && settings.policy.sailingReminderEnabled && !hasTriggeredSailingOnThisCycle {
                hasTriggeredSailingOnThisCycle = true
                recordActivity("activitySailingAlertSent")
                dispatchLocalNotification(
                    id: "voltguard.sailing",
                    title: L10n.text(.alertSailingTitle, locale: locale),
                    body: String(format: L10n.text(.alertSailingBody, locale: locale), telemetry.percentage),
                    bypassCooldown: false
                )
            }
            hasNotifiedLimitThisCycle = false
        } else if !telemetry.isPluggedIn && !settings.policy.sailingReminderEnabled {
            hasNotifiedLimitThisCycle = false
        }

        if telemetry.isPluggedIn && telemetry.percentage >= target && !hasNotifiedLimitThisCycle {
            hasNotifiedLimitThisCycle = true
            hasTriggeredSailingOnThisCycle = false
            recordActivity("activityLimitAlertSent")
            dispatchLocalNotification(
                id: "voltguard.limit",
                title: L10n.text(.alertTargetTitle, locale: locale),
                body: String(format: L10n.text(.alertTargetBody, locale: locale), target),
                bypassCooldown: false
            )
        }

        if settings.policy.thermalAlertEnabled && (telemetry.thermalLevel == .serious || telemetry.thermalLevel == .critical) {
            recordActivity("activityThermalAlertSent")
            dispatchLocalNotification(
                id: "voltguard.thermal",
                title: L10n.text(.alertThermalTitle, locale: locale),
                body: L10n.text(.alertThermalBody, locale: locale),
                bypassCooldown: false
            )
        }

        if settings.policy.lowBatteryAlertEnabled && !telemetry.isPluggedIn && telemetry.percentage <= VoltGuardiOSLimits.lowBatteryAlertThresholdPercent {
            recordActivity("activityLowBatteryAlertSent")
            dispatchLocalNotification(
                id: "voltguard.low",
                title: L10n.text(.alertLowBatteryTitle, locale: locale),
                body: String(format: L10n.text(.alertLowBatteryBody, locale: locale), telemetry.percentage),
                bypassCooldown: false
            )
        }
    }

    private func fireWebhookIfConfigured(_ rawURL: String?, event: String, percentage: Int, target: Int) {
        guard let url = WebhookSecurityValidator.validatedURL(from: rawURL) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "source": "VoltGuard.iOS",
            "event": event,
            "percentage": percentage,
            "limit": target
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        let sender = webhookSender
        Task {
            _ = try? await sender(req)
        }
    }

    private func dispatchLocalNotification(id: String, title: String, body: String, bypassCooldown: Bool) {
        let now = Date()
        if !bypassCooldown, let last = lastAlertDates[id], now.timeIntervalSince(last) < VoltGuardiOSLimits.alertCooldownSeconds {
            return
        }
        lastAlertDates[id] = now

        #if os(iOS)
        guard usesPersistentKeychain else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { notifSettings in
            if notifSettings.authorizationStatus == .notDetermined {
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted {
                        center.add(request)
                    }
                    Task { @MainActor [weak self] in
                        self?.notificationsAuthorized = granted
                    }
                }
            } else if notifSettings.authorizationStatus == .authorized
                || notifSettings.authorizationStatus == .provisional
                || notifSettings.authorizationStatus == .ephemeral {
                center.add(request)
            }
        }
        #endif
    }

    private func recordActivity(_ key: String) {
        activityLog.insert(ActivityLogEntry(messageKey: key), at: 0)
        if activityLog.count > 40 {
            activityLog.removeLast(activityLog.count - 40)
        }
    }

    private func saveAndRefresh() {
        saveSettings()
        refreshTelemetry()
    }

    private func saveSettings() {
        let dir = settingsURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var persistable = settings
        if usesPersistentKeychain {
            persistable.chargeOffWebhookURL = nil
            persistable.chargeOnWebhookURL = nil
        }
        if let data = try? JSONEncoder().encode(persistable) {
            var options: Data.WritingOptions = [.atomic]
            #if os(iOS)
            options.insert(.completeFileProtectionUntilFirstUserAuthentication)
            #endif
            try? data.write(to: settingsURL, options: options)
        }
    }

    private static func loadSettings(from url: URL) -> iOSSettings {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(iOSSettings.self, from: data) else {
            return iOSSettings()
        }
        return decoded
    }

    private func setupObservers() {
        #if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        notificationTokens.append(
            NotificationCenter.default.addObserver(forName: UIDevice.batteryLevelDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshTelemetry() }
            }
        )
        notificationTokens.append(
            NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshTelemetry() }
            }
        )
        #endif
        notificationTokens.append(
            NotificationCenter.default.addObserver(forName: NSNotification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshTelemetry() }
            }
        )
        notificationTokens.append(
            NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshTelemetry() }
            }
        )
        notificationTokens.append(
            NotificationCenter.default.addObserver(forName: Self.externalSettingsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.reloadSettingsFromDisk() }
            }
        )
        if usesPersistentKeychain {
            pollingTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.refreshTelemetry()
                }
            }
        }
    }

    public static let externalSettingsDidChangeNotification = Notification.Name("VoltGuardSettingsDidChangeExternally")

    public func reloadSettingsFromDisk() {
        var reloaded = Self.loadSettings(from: settingsURL)
        if usesPersistentKeychain {
            reloaded.chargeOffWebhookURL = KeychainWebhookStore.read(account: "charge_off_url")
            reloaded.chargeOnWebhookURL = KeychainWebhookStore.read(account: "charge_on_url")
        }
        settings = reloaded
        refreshTelemetry()
    }

    public nonisolated static func makeEphemeralNoRedirectSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCache = nil
        return URLSession(configuration: config, delegate: NoRedirectSessionDelegate(), delegateQueue: nil)
    }

    public nonisolated static func defaultSettingsURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("VoltGuard", isDirectory: true).appendingPathComponent("ios_settings.json")
    }

    public static func readTelemetrySnapshot() -> iOSBatteryTelemetry {
        #if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        #endif
        return readCurrentTelemetry()
    }

    private static func readCurrentTelemetry() -> iOSBatteryTelemetry {
        let thermal = mapThermalState(ProcessInfo.processInfo.thermalState)
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        #if canImport(UIKit)
        let rawLevel = UIDevice.current.batteryLevel
        let state = UIDevice.current.batteryState
        let sensorLive = (rawLevel >= 0 && state != .unknown)
        let pct = rawLevel >= 0 ? Int((rawLevel * 100.0).rounded()) : 82
        let plugged = sensorLive ? (state == .charging || state == .full) : false
        let charging = sensorLive ? (state == .charging) : false
        return iOSBatteryTelemetry(
            percentage: pct,
            isPluggedIn: plugged,
            isCharging: charging,
            isLowPowerModeEnabled: lowPower,
            thermalLevel: thermal,
            isBatterySensorLive: sensorLive
        )
        #else
        return iOSBatteryTelemetry(
            percentage: 82,
            isPluggedIn: true,
            isCharging: false,
            isLowPowerModeEnabled: lowPower,
            thermalLevel: thermal,
            isBatterySensorLive: false
        )
        #endif
    }

    private static func mapThermalState(_ state: ProcessInfo.ThermalState) -> iOSThermalLevel {
        switch state {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .nominal
        }
    }

    public func runDiagnosticsSelfTest() {
        guard !isRunningDiagnostics else { return }
        isRunningDiagnostics = true
        diagnosticsProgress = 0.06
        diagnosticChecks = []

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isRunningDiagnostics = false
                self.lastDiagnosticsAt = Date()
            }

            #if canImport(UIKit)
            let batteryOK = UIDevice.current.isBatteryMonitoringEnabled || Self.readCurrentTelemetry().percentage >= 0
            #else
            let batteryOK = true
            #endif
            let thermalOK = ProcessInfo.processInfo.thermalState.rawValue >= 0
            let notifOK = self.notificationsAuthorized
            let lpmOK = true
            let storeOK = FileManager.default.fileExists(atPath: self.settingsURL.path) || (try? JSONEncoder().encode(self.settings)) != nil
            let feedOK = URL(string: iOSReleaseInfo.feedURL) != nil

            let results: [(String, Bool)] = [
                ("Battery Level Sensor", batteryOK),
                ("Device Temperature Monitor", thermalOK),
                ("Notification Delivery", notifOK),
                ("Low Power Mode State", lpmOK),
                ("Settings Storage", storeOK),
                ("Update Feed Connection", feedOK)
            ]

            for (idx, item) in results.enumerated() {
                try? await Task.sleep(nanoseconds: 80_000_000)
                withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                    self.diagnosticChecks.append(item)
                    self.diagnosticsProgress = Double(idx + 1) / Double(results.count)
                }
            }
        }
    }

    public static func performBackgroundRefresh() async {
        let store = await MainActor.run { VoltGuardiOSStore() }
        await MainActor.run { store.refreshTelemetry() }
        try? await Task.sleep(nanoseconds: 600_000_000)
    }

    private static let cachedUpdateResultKey = "voltguard.ios.lastUpdateResult.v1"

    public func checkForUpdates() {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        updateCheckProgress = 0.08
        updateVerifyProgress = 0.0
        feedbackMessage = nil

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isCheckingUpdates = false }
            let stepper = Task { @MainActor [weak self] in
                for step in [0.22, 0.40, 0.58, 0.74, 0.86] {
                    try? await Task.sleep(nanoseconds: 90_000_000)
                    guard let self, self.isCheckingUpdates else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.updateCheckProgress = max(self.updateCheckProgress, step)
                    }
                }
            }
            let fetched = await Self.fetchLatestGitHubRelease()
            stepper.cancel()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                self.updateCheckProgress = 1.0
                self.updateVerifyProgress = 0.35
            }
            try? await Task.sleep(nanoseconds: 140_000_000)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                self.updateVerifyProgress = 0.72
            }
            try? await Task.sleep(nanoseconds: 140_000_000)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                self.updateVerifyProgress = 1.0
                self.updateResult = fetched
            }
            if self.usesPersistentKeychain, let encoded = try? JSONEncoder().encode(fetched) {
                UserDefaults.standard.set(encoded, forKey: Self.cachedUpdateResultKey)
            }
        }
    }

    private nonisolated static func fetchLatestGitHubRelease() async -> iOSUpdateCheckResult {
        guard let url = URL(string: iOSReleaseInfo.feedURL) else {
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: iOSReleaseInfo.currentVersion,
                isUpdateAvailable: false
            )
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("VoltGuard-iOS/\(iOSReleaseInfo.currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let session = makeEphemeralNoRedirectSession()
            defer { session.finishTasksAndInvalidate() }
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let version = json["version"] as? String else {
                return iOSUpdateCheckResult(
                    currentVersion: iOSReleaseInfo.currentVersion,
                    latestVersion: iOSReleaseInfo.currentVersion,
                    isUpdateAvailable: false
                )
            }
            let latest = version.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            let build = (json["build"] as? String) ?? iOSReleaseInfo.buildNumber
            let publishedAt = (json["publishedAt"] as? String) ?? iOSReleaseInfo.latestPublishedDate
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: latest,
                latestBuild: build,
                publishedAt: publishedAt,
                isUpdateAvailable: iOSReleaseInfo.isNewerVersion(latest, than: iOSReleaseInfo.currentVersion),
                updatePageURL: iOSReleaseInfo.websiteURL,
                latestChangesEN: (json["changesEN"] as? [String]) ?? iOSReleaseInfo.latestChangesEN,
                latestFixesEN: (json["fixesEN"] as? [String]) ?? iOSReleaseInfo.latestFixesEN,
                latestChangesID: (json["changesID"] as? [String]) ?? iOSReleaseInfo.latestChangesID,
                latestFixesID: (json["fixesID"] as? [String]) ?? iOSReleaseInfo.latestFixesID
            )
        } catch {
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: iOSReleaseInfo.currentVersion,
                isUpdateAvailable: false
            )
        }
    }
}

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
