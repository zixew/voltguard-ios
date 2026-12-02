import SwiftUI
#if os(iOS)
import UIKit
import UniformTypeIdentifiers
#endif
import VoltGuardDomain

struct SystemTabContent: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette
    let locale: AppLocale
    @Binding var showSupportSheet: Bool

    var body: some View {
        let compat = store.effectiveCompatibility

        ScrollView {
            VStack(spacing: 16) {
                cardContainer(palette: palette) {
                    Text(L10n.text(.compatCardTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    HStack {
                        Text(L10n.text(.compatCachedBadge, locale: locale))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.accent.opacity(0.18))
                            .foregroundStyle(palette.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        Text(compat.checkedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2.monospaced())
                            .foregroundStyle(palette.secondaryText)
                        Spacer()
                        Button {
                            store.refreshCompatibilityOnce(force: true)
                        } label: {
                            Text(L10n.text(.compatRecheckButton, locale: locale))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(palette.accent.opacity(0.15))
                                .foregroundStyle(palette.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    HStack(spacing: 10) {
                        statCard(title: L10n.text(.compatModelLabel, locale: locale), value: compat.hardwareProfile.displayModelName, tint: palette.primaryText, palette: palette)
                        statCard(title: L10n.text(.compatOSLabel, locale: locale), value: "iOS \(compat.hardwareProfile.iOSVersionString)", tint: palette.accent, palette: palette)
                    }

                    let deviceContext = "\(compat.hardwareProfile.displayModelName) · iOS \(compat.hardwareProfile.iOSVersionString)"
                    compatRow(title: L10n.text(.compatFeatureTelemetry, locale: locale), status: compat.liveTelemetry, deviceContext: deviceContext, locale: locale, palette: palette)
                    compatRow(title: L10n.text(.compatFeatureAlerts, locale: locale), status: compat.smartChargeAlerts, deviceContext: deviceContext, locale: locale, palette: palette)
                    compatRow(title: L10n.text(.compatFeatureThermal, locale: locale), status: compat.thermalMonitor, deviceContext: deviceContext, locale: locale, palette: palette)
                    compatRow(title: L10n.text(.compatFeatureNative80, locale: locale), status: compat.native80HardwareLimit, deviceContext: deviceContext, locale: locale, palette: palette)
                    compatRow(title: L10n.text(.compatFeatureSMC, locale: locale), status: compat.kernelSMCAndDischarge, deviceContext: deviceContext, locale: locale, palette: palette)
                }

                cardContainer(palette: palette) {
                    HStack {
                        Text(L10n.text(.diagTitle, locale: locale))
                            .font(.headline)
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Button {
                            store.runDiagnosticsSelfTest()
                        } label: {
                            Text(
                                store.isRunningDiagnostics
                                    ? (locale == .id ? "Memindai..." : "Scanning...")
                                    : L10n.text(.diagRunTest, locale: locale)
                            )
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 14)
                            .frame(minWidth: 112, minHeight: 34)
                            .background(palette.accent.opacity(store.isRunningDiagnostics ? 0.55 : 1.0))
                            .foregroundStyle(palette.isDark ? Color.black : Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .disabled(store.isRunningDiagnostics)
                    }

                    if store.isRunningDiagnostics || !store.diagnosticChecks.isEmpty {
                        let diagPct = store.diagnosticsProgress > 0 ? store.diagnosticsProgress : (store.diagnosticChecks.isEmpty ? 0.0 : 1.0)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(locale == .id ? "Pemeriksaan Sistem" : "System Check")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(palette.secondaryText)
                                Spacer()
                                Text("\(Int(diagPct * 100))%")
                                    .font(.caption2.monospacedDigit().bold())
                                    .foregroundStyle(palette.accent)
                                    .contentTransition(.numericText())
                            }
                            fluidProgressBar(progress: diagPct, tint: palette.accent, active: store.isRunningDiagnostics, palette: palette)
                        }
                    }

                    if !store.diagnosticChecks.isEmpty {
                        if !store.isRunningDiagnostics && store.diagnosticChecks.allSatisfy({ $0.passed }) {
                            Label(L10n.text(.diagAllPassed, locale: locale), systemImage: "checkmark.seal.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(palette.accent)
                        }
                        ForEach(Array(store.diagnosticChecks.enumerated()), id: \.offset) { _, check in
                            HStack {
                                Image(systemName: check.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                    .foregroundStyle(check.passed ? palette.accent : palette.warning)
                                Text(check.name)
                                    .font(.caption)
                                    .foregroundStyle(palette.primaryText)
                                Spacer()
                                Text(check.passed ? "OK" : "WARN")
                                    .font(.caption2.monospaced().bold())
                                    .foregroundStyle(check.passed ? palette.accent : palette.warning)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }

                updatesSectionCards(palette: palette, locale: locale)

                cardContainer(palette: palette) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(locale == .id ? "Hubungi Support" : "Contact Support")
                                .font(.headline)
                                .foregroundStyle(palette.primaryText)
                            Text(locale == .id ? "Kirim keluhan dengan gambar, video, & diagnostik." : "Send bug reports with images, video, & diagnostics.")
                                .font(.caption)
                                .foregroundStyle(palette.secondaryText)
                        }
                        Spacer()
                        Button {
                            showSupportSheet = true
                        } label: {
                            Text(locale == .id ? "Buat Tiket" : "Report Issue")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(palette.accent)
                                .foregroundStyle(palette.isDark ? Color.black : Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }

                cardContainer(palette: palette) {
                    Text(L10n.text(.architectureNoteTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)
                    Text(L10n.text(.architectureNoteBody, locale: locale))
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                }

                cardContainer(palette: palette) {
                    Text(L10n.text(.settingsBackupTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    HStack(spacing: 8) {
                        Button {
                            let json = store.exportSettingsJSON()
                            #if os(iOS)
                            UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: json]], options: [.localOnly: true])
                            #endif
                            store.feedbackMessage = L10n.text(.settingsCopied, locale: locale)
                        } label: {
                            Text(L10n.text(.exportSettings, locale: locale))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(palette.accent.opacity(0.15))
                                .foregroundStyle(palette.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        Button {
                            #if os(iOS)
                            let text = UIPasteboard.general.string ?? ""
                            store.feedbackMessage = store.importSettingsJSON(text) ? nil : L10n.text(.settingsImportInvalid, locale: locale)
                            #endif
                        } label: {
                            Text(L10n.text(.importSettings, locale: locale))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(palette.accent.opacity(0.15))
                                .foregroundStyle(palette.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        Button {
                            store.resetSettings()
                            store.feedbackMessage = L10n.text(.settingsResetDone, locale: locale)
                        } label: {
                            Text(L10n.text(.resetSettings, locale: locale))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(palette.danger.opacity(0.15))
                                .foregroundStyle(palette.danger)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    if let msg = store.feedbackMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(palette.accent)
                    }
                }
            }
            .padding()
        }
    }

    @ViewBuilder
    private func updatesSectionCards(palette: ThemePalette, locale: AppLocale) -> some View {
        let latest = store.updateResult
        let activeVersion = latest?.latestVersion ?? iOSReleaseInfo.currentVersion
        let activeDate = latest?.publishedAt ?? iOSReleaseInfo.latestPublishedDate
        let changes = locale == .id
            ? (latest?.latestChangesID ?? iOSReleaseInfo.latestChangesID)
            : (latest?.latestChangesEN ?? iOSReleaseInfo.latestChangesEN)
        let fixes = locale == .id
            ? (latest?.latestFixesID ?? iOSReleaseInfo.latestFixesID)
            : (latest?.latestFixesEN ?? iOSReleaseInfo.latestFixesEN)

        VStack(spacing: 16) {
            cardContainer(palette: palette) {
                    HStack(spacing: 12) {
                        BrandLogoView(size: 38, accentColor: palette.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text(.appUpdatesTitle, locale: locale))
                                .font(.headline)
                                .foregroundStyle(palette.primaryText)
                            Text("VoltGuard iOS v\(iOSReleaseInfo.currentVersion) (Build \(iOSReleaseInfo.buildNumber))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.secondaryText)
                        }
                        Spacer()
                        Button {
                            store.checkForUpdates()
                        } label: {
                            Text(
                                store.isCheckingUpdates
                                    ? (locale == .id ? "Memeriksa..." : "Checking...")
                                    : L10n.text(.checkUpdatesButton, locale: locale)
                            )
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 14)
                            .frame(minWidth: 112, minHeight: 36)
                            .background(palette.accent.opacity(store.isCheckingUpdates ? 0.55 : 1.0))
                            .foregroundStyle(palette.isDark ? Color.black : Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .disabled(store.isCheckingUpdates)
                    }

                    if store.isCheckingUpdates || latest != nil {
                        let checkPct = store.updateCheckProgress > 0 ? store.updateCheckProgress : (latest != nil ? 1.0 : 0.0)
                        let readyPct = store.updateVerifyProgress > 0 ? store.updateVerifyProgress : (latest != nil ? 1.0 : 0.0)
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(locale == .id ? "1. Cek Feed" : "1. Check Feed")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(palette.secondaryText)
                                    Spacer()
                                    Text("\(Int(checkPct * 100))%")
                                        .font(.caption2.monospacedDigit().bold())
                                        .foregroundStyle(palette.accent)
                                        .contentTransition(.numericText())
                                }
                                fluidProgressBar(progress: checkPct, tint: palette.accent, active: store.isCheckingUpdates && checkPct < 1.0, palette: palette)
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(locale == .id ? "2. Status Paket IPA" : "2. IPA Readiness")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(palette.secondaryText)
                                    Spacer()
                                    Text(readyPct <= 0.01 && store.isCheckingUpdates ? "..." : "\(Int(readyPct * 100))%")
                                        .font(.caption2.monospacedDigit().bold())
                                        .foregroundStyle(Color.green)
                                        .contentTransition(.numericText())
                                }
                                fluidProgressBar(progress: readyPct, tint: Color.green, active: store.isCheckingUpdates && checkPct >= 1.0 && readyPct < 1.0, palette: palette)
                            }
                        }
                        .padding(10)
                        .background(palette.background.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }

                    if let update = latest {
                        HStack(spacing: 8) {
                            Image(systemName: update.isUpdateAvailable ? "arrow.down.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(update.isUpdateAvailable ? palette.warning : palette.accent)
                            Text(
                                String(
                                    format: L10n.text(update.isUpdateAvailable ? .updateAvailableBanner : .upToDateBanner, locale: locale),
                                    update.latestVersion
                                )
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryText)
                            Spacer()
                            if update.isUpdateAvailable, let url = URL(string: update.updatePageURL) {
                                Link(L10n.text(.openDownloadPage, locale: locale), destination: url)
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .padding(10)
                        .background((update.isUpdateAvailable ? palette.warning : palette.accent).opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    Text(L10n.text(.updatesCleanHint, locale: locale))
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                }

                cardContainer(palette: palette) {
                    HStack {
                        Text(String(format: L10n.text(.updatesWhatsNewSection, locale: locale), activeVersion))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Text(activeDate)
                            .font(.caption2.monospaced())
                            .foregroundStyle(palette.secondaryText)
                    }

                    ForEach(Array(changes.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .font(.caption)
                                .foregroundStyle(palette.accent)
                                .padding(.top, 2)
                            Text(line)
                                .font(.caption)
                                .foregroundStyle(palette.primaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !fixes.isEmpty {
                        Divider()
                        Text(String(format: L10n.text(.updatesFixesSection, locale: locale), activeVersion))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryText)

                        ForEach(Array(fixes.enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "wrench.and.screwdriver.fill")
                                    .font(.caption)
                                    .foregroundStyle(palette.warning)
                                    .padding(.top, 2)
                                Text(line)
                                    .font(.caption)
                                    .foregroundStyle(palette.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
        }
        .onAppear {
            if store.updateResult == nil && !store.isCheckingUpdates {
                store.checkForUpdates()
            }
        }
    }

    @ViewBuilder
    private func compatRow(title: String, status: FeatureCapabilityStatus, deviceContext: String, locale: AppLocale, palette: ThemePalette) -> some View {
        HStack {
            Image(systemName: status.supported ? "checkmark.circle.fill" : "minus.circle.fill")
                .foregroundStyle(status.supported ? palette.accent : palette.warning)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.primaryText)
            Spacer()
            Text(compatReason(status, deviceContext: deviceContext, locale: locale))
                .font(.caption2)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(status.supported ? palette.accent : palette.warning)
        }
        .padding(.vertical, 3)
    }

    private func compatReason(_ status: FeatureCapabilityStatus, deviceContext: String, locale: AppLocale) -> String {
        if status.supported { return L10n.text(.compatStatusSupported, locale: locale) }
        let base: String
        switch status.reasonCode {
        case "notifications_denied": base = L10n.text(.compatReasonNotifDenied, locale: locale)
        case "requires_iphone15_plus": base = L10n.text(.compatReasonOlderIPhone, locale: locale)
        case "ios_sandbox_restricted": base = L10n.text(.compatReasonSandboxSMC, locale: locale)
        default: base = status.reasonCode
        }
        return "\(base) (\(deviceContext))"
    }
}

