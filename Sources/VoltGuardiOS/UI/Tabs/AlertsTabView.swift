import SwiftUI
import VoltGuardDomain

struct AlertsTabContent: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette
    let locale: AppLocale

    var body: some View {
        let compat = store.effectiveCompatibility
        let policy = store.settings.policy

        ScrollView {
            VStack(spacing: 16) {
                cardContainer(palette: palette) {
                    Label(L10n.text(.nativeLimitGuideTitle, locale: locale), systemImage: "bolt.shield.fill")
                        .font(.headline)
                        .foregroundStyle(palette.accent)
                    Text(L10n.text(compat.hardwareProfile.supportsNative80LimitSetting ? .nativeLimitGuideBody15Plus : .nativeLimitGuideBodyOlder, locale: locale))
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)

                    HStack(spacing: 10) {
                        Button(L10n.text(.openSettingsButton, locale: locale)) {
                            #if os(iOS)
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                            #endif
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.accent)

                        Button(L10n.text(.testAlertButton, locale: locale)) {
                            store.sendTestNotification()
                        }
                        .buttonStyle(.bordered)
                        .tint(palette.accent)
                        .disabled(!compat.smartChargeAlerts.supported)
                    }
                }

                cardContainer(palette: palette) {
                    Text(L10n.text(.smartAlertsTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)
                    Text(L10n.text(.alertsScopeHint, locale: locale))
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)

                    if !compat.smartChargeAlerts.supported {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.text(store.notificationAuthNeedsPrompt ? .guideEnableNotifPrompt : .guideEnableNotifSettings, locale: locale))
                                .font(.caption)
                                .foregroundStyle(palette.warning)
                            if store.notificationAuthNeedsPrompt {
                                Button(L10n.text(.allowNotificationsButton, locale: locale)) {
                                    store.requestNotificationPermission()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(palette.accent)
                            } else {
                                Button(L10n.text(.openSettingsButton, locale: locale)) {
                                    #if os(iOS)
                                    if let url = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                    #endif
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(palette.accent)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.warning.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    let alertsReady = compat.smartChargeAlerts.supported
                    let subAlertsActive = store.effectiveAlertsActive
                    let subAlertDisabledHint = alertsReady
                        ? L10n.text(.guideEnableMasterAlerts, locale: locale)
                        : L10n.text(store.notificationAuthNeedsPrompt ? .guideEnableNotifPrompt : .guideEnableNotifSettings, locale: locale)

                    toggleRow(
                        icon: "bell.badge.fill",
                        title: L10n.text(.smartAlertsToggle, locale: locale),
                        subtitle: alertsReady ? L10n.text(.smartAlertsDesc, locale: locale) : L10n.text(.compatReasonNotifDenied, locale: locale),
                        infoText: L10n.text(.infoSmartAlerts, locale: locale),
                        isOn: subAlertsActive,
                        disabled: !alertsReady,
                        palette: palette
                    ) { store.toggleSmartNotifications() }

                    toggleRow(
                        icon: "bolt.fill",
                        title: L10n.text(.topUp100, locale: locale),
                        subtitle: subAlertsActive ? L10n.text(.topUpDesc, locale: locale) : subAlertDisabledHint,
                        infoText: L10n.text(.infoTopUp, locale: locale),
                        isOn: policy.topUpActive && subAlertsActive,
                        disabled: !subAlertsActive,
                        palette: palette
                    ) { store.toggleTopUp() }

                    toggleRow(
                        icon: "thermometer.sun.fill",
                        title: L10n.text(.thermalAlert, locale: locale),
                        subtitle: subAlertsActive ? L10n.text(.thermalAlertDesc, locale: locale) : subAlertDisabledHint,
                        infoText: L10n.text(.infoThermal, locale: locale),
                        isOn: policy.thermalAlertEnabled && subAlertsActive,
                        disabled: !subAlertsActive,
                        palette: palette
                    ) { store.toggleThermalAlert() }

                    toggleRow(
                        icon: "battery.25",
                        title: L10n.text(.lowBatteryAlert, locale: locale),
                        subtitle: subAlertsActive ? L10n.text(.lowBatteryAlertDesc, locale: locale) : subAlertDisabledHint,
                        infoText: L10n.text(.infoLowBattery, locale: locale),
                        isOn: policy.lowBatteryAlertEnabled && subAlertsActive,
                        disabled: !subAlertsActive,
                        palette: palette
                    ) { store.toggleLowBatteryAlert() }

                    toggleRow(
                        icon: "wind",
                        title: L10n.text(.sailingReminder, locale: locale),
                        subtitle: subAlertsActive ? L10n.text(.sailingReminderDesc, locale: locale) : subAlertDisabledHint,
                        infoText: L10n.text(.infoSailing, locale: locale),
                        isOn: policy.sailingReminderEnabled && subAlertsActive,
                        disabled: !subAlertsActive,
                        palette: palette
                    ) { store.toggleSailingReminder() }

                    if policy.sailingReminderEnabled && subAlertsActive {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(L10n.text(.sailingDeltaLabel, locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(palette.secondaryText)
                                Spacer()
                                Text("\(policy.sailingDeltaPercent)% (\(max(policy.limitPercent - policy.sailingDeltaPercent, 10))% - \(policy.limitPercent)%)")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(palette.accent)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(policy.sailingDeltaPercent) },
                                    set: { store.setSailingDelta(Int($0.rounded())) }
                                ),
                                in: Double(VoltGuardiOSLimits.minSailingDeltaPercent)...Double(VoltGuardiOSLimits.maxSailingDeltaPercent),
                                step: 1
                            )
                            .tint(palette.accent)
                        }
                        .padding(.horizontal, 10)
                    }
                }

                cardContainer(palette: palette) {
                    Label(L10n.text(.shortcutsGuideTitle, locale: locale), systemImage: "command.square.fill")
                        .font(.headline)
                        .foregroundStyle(palette.accent)
                    Text(L10n.text(.shortcutsGuideBody, locale: locale))
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding()
        }
    }
}

