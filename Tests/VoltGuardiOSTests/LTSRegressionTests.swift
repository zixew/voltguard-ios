import CoreGraphics
import ImageIO
import XCTest
@testable import VoltGuardDomain
@testable import VoltGuardiOSCore

final class LTSRegressionTests: XCTestCase {
    private static let allKnownModels: [(id: String, expectedName: String, expectsNativeLimitOn17Plus: Bool, isIPad: Bool)] = [
        ("iPhone10,6", "iPhone10,6", false, false),
        ("iPhone12,1", "iPhone 11", false, false),
        ("iPhone12,3", "iPhone 11 Pro", false, false),
        ("iPhone12,5", "iPhone 11 Pro Max", false, false),
        ("iPhone12,8", "iPhone SE (2nd gen)", false, false),
        ("iPhone13,1", "iPhone 12 mini", false, false),
        ("iPhone13,2", "iPhone 12", false, false),
        ("iPhone13,3", "iPhone 12 Pro", false, false),
        ("iPhone13,4", "iPhone 12 Pro Max", false, false),
        ("iPhone14,2", "iPhone 13 Pro", false, false),
        ("iPhone14,3", "iPhone 13 Pro Max", false, false),
        ("iPhone14,4", "iPhone 13 mini", false, false),
        ("iPhone14,5", "iPhone 13", false, false),
        ("iPhone14,6", "iPhone SE (3rd gen)", false, false),
        ("iPhone14,7", "iPhone 14", false, false),
        ("iPhone14,8", "iPhone 14 Plus", false, false),
        ("iPhone15,2", "iPhone 14 Pro", false, false),
        ("iPhone15,3", "iPhone 14 Pro Max", false, false),
        ("iPhone15,4", "iPhone 15", true, false),
        ("iPhone15,5", "iPhone 15 Plus", true, false),
        ("iPhone16,1", "iPhone 15 Pro", true, false),
        ("iPhone16,2", "iPhone 15 Pro Max", true, false),
        ("iPhone17,1", "iPhone 16 Pro", true, false),
        ("iPhone17,2", "iPhone 16 Pro Max", true, false),
        ("iPhone17,3", "iPhone 16", true, false),
        ("iPhone17,4", "iPhone 16 Plus", true, false),
        ("iPhone17,5", "iPhone 16e", true, false),
        ("iPhone18,1", "iPhone18,1", true, false),
        ("iPad13,1", "iPad13,1", false, true),
        ("iPad14,8", "iPad14,8", true, true),
        ("iPad16,1", "iPad16,1", true, true),
        ("iPad16,3", "iPad16,3", true, true)
    ]

    /// 32 hardware models x 12 iOS major versions (15...26) = 384 combinatorial cases.
    func testHardwareProfileMatrixAllModelsAcrossiOS15Through26() {
        var totalCases = 0
        for model in Self.allKnownModels {
            XCTAssertEqual(iOSHardwareProfile.friendlyModelName(for: model.id), model.expectedName)
            for major in 15...26 {
                let minor = (model.isIPad && major == 17) ? 5 : 0
                let supported = iOSHardwareProfile.supportsNativeChargeLimit(
                    modelIdentifier: model.id,
                    iOSMajor: major,
                    iOSMinor: minor
                )
                let expected = model.expectsNativeLimitOn17Plus && major >= 17
                XCTAssertEqual(
                    supported,
                    expected,
                    "Mismatch for \(model.id) on iOS \(major).\(minor)"
                )

                let profile = iOSHardwareProfile(
                    modelIdentifier: model.id,
                    iOSVersionString: "\(major).\(minor).0",
                    iOSMajorVersion: major,
                    iOSMinorVersion: minor,
                    isSimulator: false,
                    supportsNative80LimitSetting: supported
                )
                let report = iOSDeviceCompatibilityReport.evaluateOnce(profile: profile, notificationsAuthorized: true)
                XCTAssertEqual(report.native80HardwareLimit.supported, expected)
                XCTAssertTrue(report.liveTelemetry.supported)
                XCTAssertTrue(report.thermalMonitor.supported)
                XCTAssertFalse(report.kernelSMCAndDischarge.supported)
                totalCases += 1
            }
        }
        XCTAssertGreaterThanOrEqual(totalCases, 300)
    }

    /// 251 percentage values (-50...200) x 2 sensor states = 502 clamping checks.
    func testPercentageClampingMinus50Through200() {
        for raw in -50...200 {
            let live = iOSBatteryTelemetry(
                percentage: raw,
                isPluggedIn: raw >= 50,
                isCharging: raw < 100 && raw >= 50,
                isLowPowerModeEnabled: raw < 20,
                thermalLevel: .nominal,
                isBatterySensorLive: true
            )
            XCTAssertGreaterThanOrEqual(live.percentage, 0)
            XCTAssertLessThanOrEqual(live.percentage, 100)
            XCTAssertEqual(live.percentage, min(max(raw, 0), 100))
            XCTAssertEqual(live.percentageLabel, "≈\(min(max(raw, 0), 100))%")

            let missingSensor = iOSBatteryTelemetry(
                percentage: raw,
                isPluggedIn: false,
                isCharging: false,
                isLowPowerModeEnabled: false,
                thermalLevel: .nominal,
                isBatterySensorLive: false
            )
            XCTAssertEqual(missingSensor.percentageLabel, "--")
        }
    }

    func testThermalLevelsAcrossChargingAndDischargingStates() {
        let levels: [iOSThermalLevel] = [.nominal, .fair, .serious, .critical]
        for level in levels {
            for isCharging in [false, true] {
                let telemetry = iOSBatteryTelemetry(
                    percentage: 65,
                    isPluggedIn: isCharging,
                    isCharging: isCharging,
                    isLowPowerModeEnabled: false,
                    thermalLevel: level
                )
                XCTAssertEqual(telemetry.thermalLevel, level)
                XCTAssertEqual(telemetry.isCharging, isCharging)
            }
        }
    }

    func testBatteryETACalculatorCombinatorialMatrix() {
        let percentages = [5, 20, 50, 79, 80, 95, 100]
        let targets = [70, 80, 90, 100]
        let lpmStates = [false, true]

        for pct in percentages {
            for target in targets {
                for lpm in lpmStates {
                    var chargingCalc = BatteryETACalculator()
                    let charging = iOSBatteryTelemetry(
                        percentage: pct,
                        isPluggedIn: true,
                        isCharging: pct < 100,
                        isLowPowerModeEnabled: lpm,
                        thermalLevel: .nominal
                    )
                    let etaCharging = chargingCalc.update(telemetry: charging, targetLimit: target)
                    if pct >= target {
                        XCTAssertEqual(etaCharging.kind, .steady)
                        XCTAssertNil(etaCharging.minutes)
                    } else if charging.isCharging {
                        XCTAssertEqual(etaCharging.kind, .toTargetLimit)
                        XCTAssertGreaterThan(etaCharging.minutes ?? 0, 0)
                    }

                    var dischargingCalc = BatteryETACalculator()
                    let unplugged = iOSBatteryTelemetry(
                        percentage: pct,
                        isPluggedIn: false,
                        isCharging: false,
                        isLowPowerModeEnabled: lpm,
                        thermalLevel: .nominal
                    )
                    let etaEmpty = dischargingCalc.update(telemetry: unplugged, targetLimit: target)
                    XCTAssertEqual(etaEmpty.kind, .toEmpty)
                    XCTAssertGreaterThanOrEqual(etaEmpty.minutes ?? 0, 0)
                }
            }
        }
    }

    func testScheduleRulesCombinatorialCreationAndCodable() throws {
        let hours = [0, 6, 12, 18, 23]
        let minutes = [0, 15, 30, 45]
        for hour in hours {
            for minute in minutes {
                for action in ScheduleAction.allCases {
                    let rule = ScheduleRule(
                        title: "Rule \(hour):\(minute)",
                        hour: hour,
                        minute: minute,
                        action: action,
                        isEnabled: (hour + minute) % 2 == 0
                    )
                    let data = try JSONEncoder().encode(rule)
                    let decoded = try JSONDecoder().decode(ScheduleRule.self, from: data)
                    XCTAssertEqual(decoded.id, rule.id)
                    XCTAssertEqual(decoded.hour, hour)
                    XCTAssertEqual(decoded.minute, minute)
                    XCTAssertEqual(decoded.action, action)
                    XCTAssertEqual(decoded.isEnabled, rule.isEnabled)
                }
            }
        }
    }

    func testThemePresetsAndBatteryColorStylesCombinatorial() {
        let radii: [Double] = [-10, 0, 14, 24, 99]
        let opacities: [Double] = [0.1, 0.5, 0.85, 1.0, 2.0]

        for preset in ThemePreset.allCases {
            for style in BatteryColorStyle.allCases {
                for radius in radii {
                    for opacity in opacities {
                        let config = ThemeConfig(
                            preset: preset,
                            cornerRadius: radius,
                            surfaceOpacity: opacity,
                            batteryColorStyle: style
                        )
                        let palette = ThemePalette.resolve(config)
                        XCTAssertFalse(palette.backgroundHex.isEmpty)
                        XCTAssertFalse(palette.accentHex.isEmpty)
                        XCTAssertGreaterThanOrEqual(palette.cornerRadius, VoltGuardiOSLimits.minCornerRadius)
                        XCTAssertLessThanOrEqual(palette.cornerRadius, VoltGuardiOSLimits.maxCornerRadius)
                        XCTAssertGreaterThanOrEqual(palette.surfaceOpacity, VoltGuardiOSLimits.minSurfaceOpacity)
                        XCTAssertLessThanOrEqual(palette.surfaceOpacity, VoltGuardiOSLimits.maxSurfaceOpacity)
                    }
                }
            }
        }
    }

    func testLocalizationCompletenessAllKeysAndLocales() {
        for locale in AppLocale.allCases {
            for key in L10nKey.allCases {
                let value = L10n.text(key, locale: locale)
                XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty localization for \(key.rawValue) in \(locale.rawValue)")
                XCTAssertFalse(value.contains("\u{2014}"), "Unexpected em dash in \(key.rawValue) for \(locale.rawValue)")
            }
        }
    }

    func testLegacyHardwareProfileAndCompatibilityDecodingWithUnknownEnumFallbacks() throws {
        // Legacy / partial iOSHardwareProfile JSON
        let partialProfileJSON = #"{"modelIdentifier":"iPhone13,2"}"#.data(using: .utf8)!
        let decodedProfile = try JSONDecoder().decode(iOSHardwareProfile.self, from: partialProfileJSON)
        XCTAssertEqual(decodedProfile.modelIdentifier, "iPhone13,2")
        XCTAssertEqual(decodedProfile.displayModelName, "iPhone 12")
        XCTAssertEqual(decodedProfile.iOSVersionString, "17.0.0")
        XCTAssertEqual(decodedProfile.iOSMajorVersion, 17)
        XCTAssertFalse(decodedProfile.supportsNative80LimitSetting)

        // Legacy / partial iOSDeviceCompatibilityReport JSON
        let emptyReportJSON = #"{}"#.data(using: .utf8)!
        let decodedReport = try JSONDecoder().decode(iOSDeviceCompatibilityReport.self, from: emptyReportJSON)
        XCTAssertTrue(decodedReport.liveTelemetry.supported)
        XCTAssertFalse(decodedReport.kernelSMCAndDischarge.supported)

        // Unknown enum fallbacks in ThemeConfig, ScheduleRule, and iOSSettings
        let unknownEnumsJSON = """
        {
            "locale": "unknown_locale",
            "theme": {
                "preset": "nonexistent_preset",
                "batteryColorStyle": "nonexistent_style"
            },
            "schedules": [
                {
                    "title": "Morning",
                    "hour": 8,
                    "minute": 30,
                    "action": "unknown_action"
                }
            ]
        }
        """.data(using: .utf8)!
        let decodedSettings = try JSONDecoder().decode(iOSSettings.self, from: unknownEnumsJSON)
        XCTAssertEqual(decodedSettings.locale, .en)
        XCTAssertEqual(decodedSettings.theme.preset, .obsidianSlate)
        XCTAssertEqual(decodedSettings.theme.batteryColorStyle, .adaptiveSpectrum)
        XCTAssertEqual(decodedSettings.schedules.count, 1)
        XCTAssertEqual(decodedSettings.schedules.first?.action, .setLimit80)
    }

    @MainActor
    func testUnifiedMobility100PercentProfileAndLocalization() {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("vg-ios-mobility-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = VoltGuardiOSStore(settingsURL: tempURL, telemetryReader: {
            iOSBatteryTelemetry(percentage: 55, isPluggedIn: true, isCharging: true, isLowPowerModeEnabled: false)
        })
        store.applyProfile(.mobility)
        XCTAssertEqual(store.settings.policy.limitPercent, 100)
        XCTAssertFalse(store.settings.policy.topUpActive)
        XCTAssertTrue(L10n.text(.quickMobilityChip, locale: .en).contains("100%"))
        XCTAssertTrue(L10n.text(.quickMobilityChip, locale: .id).contains("100%"))
        XCTAssertTrue(L10n.text(.profileMobilityDesc, locale: .en).contains("100%"))
        XCTAssertTrue(L10n.text(.profileMobilityDesc, locale: .id).contains("100%"))
    }

    func testNoRedirectSessionDelegateBlocksRedirectsAndUsesEphemeralConfig() {
        let delegate = NoRedirectSessionDelegate()
        let session = VoltGuardiOSStore.makeEphemeralNoRedirectSession()
        defer { session.finishTasksAndInvalidate() }

        XCTAssertNil(session.configuration.urlCache)
        XCTAssertFalse(session.configuration.httpShouldSetCookies)
        XCTAssertTrue(session.delegate is NoRedirectSessionDelegate)

        let exp = expectation(description: "Redirect blocked")
        let task = session.dataTask(with: URL(string: "https://example.com")!)
        let redirectResp = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 302,
            httpVersion: nil,
            headerFields: ["Location": "https://evil.example.com"]
        )!
        delegate.urlSession(session, task: task, willPerformHTTPRedirection: redirectResp, newRequest: URLRequest(url: URL(string: "https://evil.example.com")!)) { redirected in
            XCTAssertNil(redirected)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2.0)
    }

    @MainActor
    func testWallpaperCleanupOnPresetSwitchAndImportResetSync() throws {
        let baseDir = FileManager.default.temporaryDirectory.appendingPathComponent("vg-ios-wall-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseDir) }

        let settingsURL = baseDir.appendingPathComponent("ios_settings.json")
        let wallDir = baseDir.appendingPathComponent("wallpapers", isDirectory: true)
        try FileManager.default.createDirectory(at: wallDir, withIntermediateDirectories: true)
        let dummyWall = wallDir.appendingPathComponent("wallpaper-test.jpg")
        try Data("fake-jpg".utf8).write(to: dummyWall)

        let store = VoltGuardiOSStore(settingsURL: settingsURL, telemetryReader: {
            iOSBatteryTelemetry(percentage: 72, isPluggedIn: false, isCharging: false, isLowPowerModeEnabled: false)
        })
        store.updateTheme(ThemeConfig(preset: .obsidianSlate, useCustomBackground: true, customBackgroundPath: dummyWall.path))
        let revBefore = store.wallpaperRevision

        // Simulate switching to a preset theme without nilling customBackgroundPath first
        var presetTheme = store.settings.theme
        presetTheme.preset = .nordicMist
        presetTheme.customAccentHex = nil
        presetTheme.useCustomBackground = false
        store.updateTheme(presetTheme)

        XCTAssertGreaterThan(store.wallpaperRevision, revBefore)
        XCTAssertNil(store.settings.theme.customBackgroundPath)
        XCTAssertFalse(FileManager.default.fileExists(atPath: dummyWall.path))

        // Verify importSettingsJSON and resetSettings preserve state and invoke syncScheduledNotifications cleanly
        store.addSchedule(title: "Workday", hour: 9, minute: 0, action: .setLimit80)
        let exported = store.exportSettingsJSON()
        store.resetSettings()
        XCTAssertTrue(store.settings.schedules.isEmpty)
        XCTAssertTrue(store.importSettingsJSON(exported))
        XCTAssertEqual(store.settings.schedules.count, 1)
    }

    func testWidgetBatterySnapshotSerializationAndDefaultsFallback() throws {
        let suiteName = "group.id.zixew.voltguard.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_764_633_600)
        let snapshot = WidgetBatterySnapshot(
            percentage: 120,
            targetLimitPercent: 80,
            isCharging: true,
            isPluggedIn: true,
            thermalLevel: .fair,
            isBatterySensorLive: true,
            updatedAt: now
        )
        XCTAssertEqual(snapshot.percentage, 100)
        XCTAssertEqual(snapshot.percentageLabel, "~100%")

        snapshot.save(to: defaults)
        let loaded = WidgetBatterySnapshot.load(from: defaults)
        XCTAssertEqual(loaded, snapshot)
        XCTAssertTrue(snapshot.hasSameTelemetryState(as: loaded!))

        var different = snapshot
        different.thermalLevel = .serious
        XCTAssertFalse(snapshot.hasSameTelemetryState(as: different))

        let resolved = WidgetBatterySnapshot.resolveUserDefaults(suiteName: WidgetBatterySnapshot.appGroupSuiteName)
        XCTAssertNotNil(resolved)
    }

    @MainActor
    func testStoreDeinitReleasesNotificationObserversWithoutRetainCycle() {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("vg-ios-deinit-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        weak var weakStore: VoltGuardiOSStore?
        do {
            let store = VoltGuardiOSStore(settingsURL: tempURL, telemetryReader: {
                iOSBatteryTelemetry(percentage: 64, isPluggedIn: false, isCharging: false, isLowPowerModeEnabled: false)
            })
            weakStore = store
            XCTAssertNotNil(weakStore)
        }
        XCTAssertNil(weakStore, "VoltGuardiOSStore should deallocate without retain cycles")

        // Posting notifications after store deallocation should be a safe no-op
        NotificationCenter.default.post(name: VoltGuardiOSStore.externalSettingsDidChangeNotification, object: nil)
        NotificationCenter.default.post(name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
    }

    func testCGImageSourceThumbnailDownsamplingCapsMaxPixelSize() throws {
        let width = 3000
        let height = 2000
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let sourceImage = ctx.makeImage() else {
            XCTFail("Failed to create test CGImage")
            return
        }

        let mutableData = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(mutableData, "public.png" as CFString, 1, nil) else {
            XCTFail("Failed to create CGImageDestination")
            return
        }
        CGImageDestinationAddImage(dest, sourceImage, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))

        let pngData = mutableData as Data
        let downsampledFromData = VoltGuardiOSStore.downsampledCGImage(from: pngData, maxPixelSize: 2048)
        XCTAssertNotNil(downsampledFromData)
        XCTAssertEqual(downsampledFromData?.width, 2048)
        XCTAssertLessThanOrEqual(downsampledFromData?.height ?? Int.max, 2048)

        let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("vg-thumb-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tempFile) }
        try pngData.write(to: tempFile)

        let downsampledFromFile = VoltGuardiOSStore.downsampledCGImage(fromFileURL: tempFile, maxPixelSize: 1024)
        XCTAssertNotNil(downsampledFromFile)
        XCTAssertEqual(downsampledFromFile?.width, 1024)
        XCTAssertLessThanOrEqual(downsampledFromFile?.height ?? Int.max, 1024)
    }
}
