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
}
