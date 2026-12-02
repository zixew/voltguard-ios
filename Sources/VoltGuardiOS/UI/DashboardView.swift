import SwiftUI
#if os(iOS)
import PhotosUI
import UIKit
import UniformTypeIdentifiers
#endif
import VoltGuardDomain

public struct DashboardView: View {
    @StateObject private var store: VoltGuardiOSStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: Int = 0
    @State private var newScheduleTitle: String = ""
    @State private var newScheduleTime: Date = Date()
    @State private var newScheduleAction: ScheduleAction = .setLimit80
    @State private var customHexInput: String = ""
    @State private var showSupportSheet: Bool = false
    @State private var supportCategory: String = "Bug / Defect"
    @State private var supportTitle: String = ""
    @State private var supportDesc: String = ""
    @State private var supportEmail: String = ""
    @State private var supportIncludeDiag: Bool = true
    @State private var supportMedia: [(name: String, mime: String, data: Data)] = []
    @State private var supportSubmitting: Bool = false
    @State private var supportTicketResult: String?
    #if os(iOS)
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedSupportItems: [PhotosPickerItem] = []
    #endif

    @MainActor
    public init(store: VoltGuardiOSStore? = nil) {
        _store = StateObject(wrappedValue: store ?? VoltGuardiOSStore())
    }

    public var body: some View {
        let palette = store.palette
        let locale = store.settings.locale
        let isOverviewActive = (selectedTab == 0 && scenePhase == .active)

        NavigationStack {
            ZStack {
                backgroundLayer(palette: palette)

                TabView(selection: $selectedTab) {
                    OverviewTabContent(store: store, palette: palette, locale: locale, isOverviewActive: isOverviewActive)
                        .scrollContentBackground(.hidden)
                        .transparentTabHostBackground()
                        .tabItem { Label(L10n.text(.tabOverview, locale: locale), systemImage: "battery.100percent") }
                        .tag(0)

                    AlertsTabContent(store: store, palette: palette, locale: locale)
                        .scrollContentBackground(.hidden)
                        .transparentTabHostBackground()
                        .tabItem { Label(L10n.text(.tabAlerts, locale: locale), systemImage: "bell.badge.fill") }
                        .tag(1)

                    ScheduleTabContent(
                        store: store,
                        palette: palette,
                        locale: locale,
                        newScheduleTitle: $newScheduleTitle,
                        newScheduleTime: $newScheduleTime,
                        newScheduleAction: $newScheduleAction
                    )
                    .scrollContentBackground(.hidden)
                    .transparentTabHostBackground()
                    .tabItem { Label(L10n.text(.tabSchedule, locale: locale), systemImage: "calendar.badge.clock") }
                    .tag(2)

                    #if os(iOS)
                    AppearanceTabContent(
                        store: store,
                        palette: palette,
                        locale: locale,
                        customHexInput: $customHexInput,
                        selectedPhotoItem: $selectedPhotoItem
                    )
                    .scrollContentBackground(.hidden)
                    .transparentTabHostBackground()
                    .tabItem { Label(L10n.text(.tabAppearance, locale: locale), systemImage: "paintpalette.fill") }
                    .tag(3)
                    #else
                    AppearanceTabContent(
                        store: store,
                        palette: palette,
                        locale: locale,
                        customHexInput: $customHexInput
                    )
                    .scrollContentBackground(.hidden)
                    .transparentTabHostBackground()
                    .tabItem { Label(L10n.text(.tabAppearance, locale: locale), systemImage: "paintpalette.fill") }
                    .tag(3)
                    #endif

                    SystemTabContent(
                        store: store,
                        palette: palette,
                        locale: locale,
                        showSupportSheet: $showSupportSheet
                    )
                    .scrollContentBackground(.hidden)
                    .transparentTabHostBackground()
                    .tabItem { Label(L10n.text(.tabSystem, locale: locale), systemImage: "gearshape.2.fill") }
                    .tag(4)
                }
                .tint(palette.accent)

                if !store.settings.hasCompletedOnboarding {
                    onboardingOverlay(palette: palette, locale: locale)
                }
            }
            .preferredColorScheme(palette.isDark ? .dark : .light)
            .toolbar {
                ToolbarItem(placement: .topBarLeadingOrAutomatic) {
                    BrandLogoView(size: 22, accentColor: palette.accent)
                        .frame(width: 26, height: 26)
                }
                ToolbarItem(placement: .principal) {
                    Text("\(L10n.text(.appTitle, locale: locale)) 3.0")
                        .font(.headline.bold())
                        .foregroundStyle(palette.primaryText)
                }
                ToolbarItem(placement: .topBarTrailingOrAutomatic) {
                    Button {
                        showSupportSheet = true
                    } label: {
                        Image(systemName: "questionmark.bubble.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.accent)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(locale == .id ? "Hubungi Support" : "Contact Support")
                }
                trailingToolbarSpacer
                ToolbarItem(placement: .topBarTrailingOrAutomatic) {
                    Button {
                        store.setLocale(locale == .en ? .id : .en)
                    } label: {
                        Text(locale == .en ? "EN" : "ID")
                            .font(.caption.bold())
                            .foregroundStyle(palette.accent)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityIdentifier("locale-toggle-button")
                }
            }
            .sheet(isPresented: $showSupportSheet) {
                supportSheetView(palette: palette, locale: locale)
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .compatOnChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    var loadedData = try? await newItem.loadTransferable(type: PickedWallpaperData.self)?.data
                    if loadedData == nil {
                        loadedData = try? await newItem.loadTransferable(type: Data.self)
                    }
                    await MainActor.run {
                        if let data = loadedData {
                            store.saveWallpaperImageData(data)
                        }
                        selectedPhotoItem = nil
                    }
                }
            }
            #endif
            .onAppear {
                customHexInput = store.settings.theme.customAccentHex ?? palette.accentHex
                store.refreshTelemetry()
            }
        }
    }

    @ViewBuilder
    private func backgroundLayer(palette: ThemePalette) -> some View {
        WallpaperBackdropView(store: store, palette: palette)
    }

    @ViewBuilder
    private func onboardingOverlay(palette: ThemePalette, locale: AppLocale) -> some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    BrandLogoView(size: 28, accentColor: palette.accent)
                    Text(L10n.text(.onboardingTitle, locale: locale))
                        .font(.headline.bold())
                        .foregroundStyle(palette.primaryText)
                }
                Text(L10n.text(.onboardingSubtitle, locale: locale))
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)

                HStack(spacing: 8) {
                    Button("English") { store.setLocale(.en) }
                        .buttonStyle(.borderedProminent)
                        .tint(locale == .en ? palette.accent : palette.surface)
                    Button("Bahasa Indonesia") { store.setLocale(.id) }
                        .buttonStyle(.borderedProminent)
                        .tint(locale == .id ? palette.accent : palette.surface)
                }

                HStack(spacing: 8) {
                    Button("Balanced (80%)") { store.completeOnboarding(tier: .balanced) }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.accent)
                    Button("Mobility (100%)") { store.completeOnboarding(tier: .mobility) }
                        .buttonStyle(.bordered)
                    Button("Longevity (70%)") { store.completeOnboarding(tier: .longevity) }
                        .buttonStyle(.bordered)
                }
            }
            .padding(20)
            .background(palette.surface)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding()
        }
    }

    @ViewBuilder
    private func supportSheetView(palette: ThemePalette, locale: AppLocale) -> some View {
        NavigationStack {
            Form {
                Section(locale == .id ? "Detail Keluhan" : "Issue Details") {
                    Picker(locale == .id ? "Kategori" : "Category", selection: $supportCategory) {
                        Text("Bug / Defect").tag("Bug / Defect")
                        Text("Charging / Thermal").tag("Charging / Thermal")
                        Text("UI / UX").tag("UI / UX")
                        Text("Feature Request").tag("Feature Request")
                    }
                    TextField(locale == .id ? "Judul singkat" : "Short summary", text: $supportTitle)
                    TextField(locale == .id ? "Email kontak (opsional)" : "Contact email (optional)", text: $supportEmail)
                    TextField(locale == .id ? "Jelaskan detail masalah..." : "Describe steps & expected behavior...", text: $supportDesc, axis: .vertical)
                        .lineLimit(4...8)
                }

                Section(locale == .id ? "Lampiran Foto / Video" : "Attach Photos / Videos") {
                    #if os(iOS)
                    PhotosPicker(selection: $selectedSupportItems, maxSelectionCount: 3, matching: .any(of: [.images, .videos])) {
                        Label(locale == .id ? "Pilih Foto atau Video (maks 3)" : "Choose Photos or Videos (max 3)", systemImage: "photo.on.rectangle.angled")
                    }
                    .onChange(of: selectedSupportItems) { items in
                        Task {
                            supportMedia = []
                            for (idx, item) in items.enumerated() {
                                if let data = try? await item.loadTransferable(type: Data.self),
                                   data.count <= 4 * 1024 * 1024 {
                                    let isVid = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
                                    let ext = isVid ? "mp4" : "jpg"
                                    let mime = isVid ? "video/mp4" : "image/jpeg"
                                    supportMedia.append(("ios-media-\(idx + 1).\(ext)", mime, data))
                                }
                            }
                        }
                    }
                    #endif
                    if !supportMedia.isEmpty {
                        Text("\(supportMedia.count) file(s) attached")
                            .font(.caption)
                            .foregroundStyle(palette.accent)
                    }
                    Toggle(locale == .id ? "Sertakan Diagnostik Perangkat" : "Include Device Diagnostics", isOn: $supportIncludeDiag)
                }

                if let result = supportTicketResult {
                    Section {
                        Text(result)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.accent)
                    }
                }
            }
            .navigationTitle(locale == .id ? "Hubungi Support" : "Contact Support")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(locale == .id ? "Tutup" : "Close") { showSupportSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(supportSubmitting ? "..." : (locale == .id ? "Kirim" : "Submit")) {
                        Task { await submitSupportTicket() }
                    }
                    .disabled(supportSubmitting || supportTitle.trimmingCharacters(in: .whitespaces).isEmpty || supportDesc.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func submitSupportTicket() async {
        supportSubmitting = true
        defer { supportSubmitting = false }
        guard let url = URL(string: "https://voltguard-mocha.vercel.app/api/support") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let diag = supportIncludeDiag
            ? "iOS \(store.effectiveCompatibility.hardwareProfile.iOSVersionString) | \(store.effectiveCompatibility.hardwareProfile.modelIdentifier) | Battery \(store.telemetry.percentageLabel) | Thermal \(store.telemetry.thermalLevel.rawValue)"
            : ""
        let atts: [[String: String]] = supportMedia.map {
            ["name": $0.name, "mimeType": $0.mime, "dataBase64": $0.data.base64EncodedString()]
        }
        let body: [String: Any] = [
            "platform": "iOS",
            "category": supportCategory,
            "appVersion": "v\(iOSReleaseInfo.currentVersion) (\(iOSReleaseInfo.buildNumber))",
            "deviceModel": store.effectiveCompatibility.hardwareProfile.modelIdentifier,
            "contactEmail": supportEmail,
            "title": supportTitle,
            "description": supportDesc,
            "diagnostics": diag,
            "attachments": atts
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let locale = store.settings.locale
        do {
            let session = VoltGuardiOSStore.makeEphemeralNoRedirectSession()
            defer { session.finishTasksAndInvalidate() }
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if (200..<300).contains(code),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tid = obj["ticketId"] as? String {
                supportTicketResult = locale == .id
                    ? "Tiket \(tid) terkirim! Pantau statusnya di voltguard-mocha.vercel.app/#support."
                    : "Ticket \(tid) submitted! Track it on voltguard-mocha.vercel.app/#support."
                supportTitle = ""
                supportDesc = ""
                supportMedia = []
            } else {
                supportTicketResult = locale == .id
                    ? "Pengiriman gagal (HTTP \(code))."
                    : "Submit failed (HTTP \(code))."
            }
        } catch {
            supportTicketResult = error.localizedDescription
        }
    }
}

private extension ToolbarItemPlacement {
    static var topBarLeadingOrAutomatic: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarLeading
        #else
        return .automatic
        #endif
    }

    static var topBarTrailingOrAutomatic: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarTrailing
        #else
        return .automatic
        #endif
    }
}


// MARK: - Extracted Tab Views (Prevents AttributeGraph / WritableKeyPath stack overflow on iOS)

#if os(iOS)
private struct PickedWallpaperData: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            PickedWallpaperData(data: data)
        }
    }
}
#endif

private struct TransparentTabHostHelper: View {
    var body: some View {
        #if os(iOS)
        TransparentTabHostRepresentable()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        #else
        Color.clear
        #endif
    }
}

#if os(iOS)
private struct TransparentTabHostRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        TransparentTabHostController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

private final class TransparentTabHostController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        clearHostBackgrounds()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        clearHostBackgrounds()
    }

    private func clearHostBackgrounds() {
        var current: UIViewController? = parent
        while let vc = current {
            vc.view.backgroundColor = .clear
            if vc is UITabBarController {
                break
            }
            current = vc.parent
        }
    }
}
#endif

private extension View {
    func transparentTabHostBackground() -> some View {
        background(TransparentTabHostHelper())
    }
}

private struct WallpaperBackdropView: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            #if os(iOS)
            if store.settings.theme.useCustomBackground,
               let img = store.cachedWallpaperImage {
                let _ = store.wallpaperRevision
                GeometryReader { geo in
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
                .id(store.wallpaperRevision)
                .ignoresSafeArea()
                .blur(radius: store.settings.theme.backgroundBlurRadius)
                Color.black
                    .opacity(store.settings.theme.backgroundScrimOpacity)
                    .ignoresSafeArea()
            }
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
}

private struct OverviewTabContent: View {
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

private struct AlertsTabContent: View {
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

private struct ScheduleTabContent: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette
    let locale: AppLocale
    @Binding var newScheduleTitle: String
    @Binding var newScheduleTime: Date
    @Binding var newScheduleAction: ScheduleAction

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                cardContainer(palette: palette) {
                    Text(L10n.text(.scheduleTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    TextField(L10n.text(.scheduleNamePlaceholder, locale: locale), text: $newScheduleTitle)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        DatePicker("", selection: $newScheduleTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                        Picker("", selection: $newScheduleAction) {
                            Text(L10n.text(.scheduleSetLimit80, locale: locale)).tag(ScheduleAction.setLimit80)
                            Text(L10n.text(.scheduleTopUp100, locale: locale)).tag(ScheduleAction.topUp100)
                        }
                        Spacer()
                        Button(L10n.text(.addScheduleButton, locale: locale)) {
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newScheduleTime)
                            store.addSchedule(
                                title: newScheduleTitle,
                                hour: comps.hour ?? 8,
                                minute: comps.minute ?? 0,
                                action: newScheduleAction
                            )
                            newScheduleTitle = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.accent)
                    }

                    if store.settings.schedules.isEmpty {
                        Text(L10n.text(.noSchedulesHint, locale: locale))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                    } else {
                        ForEach(store.settings.schedules) { rule in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.primaryText)
                                    Text(String(format: "%02d:%02d · %@", rule.hour, rule.minute, L10n.text(rule.action == .topUp100 ? .scheduleTopUp100 : .scheduleSetLimit80, locale: locale)))
                                        .font(.caption.monospaced())
                                        .foregroundStyle(palette.secondaryText)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(get: { rule.isEnabled }, set: { _ in store.toggleSchedule(id: rule.id) }))
                                    .labelsHidden()
                                    .tint(palette.accent)
                                Button(role: .destructive) {
                                    store.removeSchedule(id: rule.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(palette.danger)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                cardContainer(palette: palette) {
                    Text(L10n.text(.activityLogTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    if store.activityLog.isEmpty {
                        Text(L10n.text(.activityLogEmpty, locale: locale))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                    } else {
                        ForEach(store.activityLog.prefix(10)) { entry in
                            HStack {
                                Text(L10n.text(L10nKey(rawValue: entry.messageKey) ?? .activityProfileApplied, locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(palette.primaryText)
                                Spacer()
                                Text(entry.timestamp.formatted(date: .omitted, time: .shortened))
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(palette.secondaryText)
                            }
                        }
                    }
                }
            }
            .padding()
        }
    }
}

private struct AppearanceTabContent: View {
    @ObservedObject var store: VoltGuardiOSStore
    let palette: ThemePalette
    let locale: AppLocale
    @Binding var customHexInput: String
    #if os(iOS)
    @Binding var selectedPhotoItem: PhotosPickerItem?
    #endif

    var body: some View {
        let theme = store.settings.theme

        ScrollView {
            VStack(spacing: 16) {
                cardContainer(palette: palette) {
                    Text(L10n.text(.themePresetTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(ThemePreset.allCases, id: \.self) { preset in
                            let isSelected = theme.preset == preset
                            let specPalette = ThemePalette.resolve(ThemeConfig(preset: preset))
                            Button {
                                var next = theme
                                next.preset = preset
                                next.customAccentHex = nil
                                next.useCustomBackground = false
                                store.updateTheme(next)
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(specPalette.accent)
                                        .frame(width: 12, height: 12)
                                    Text(presetTitle(preset, locale: locale))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.primaryText)
                                    Spacer()
                                }
                                .padding(10)
                                .background(isSelected ? palette.accent.opacity(0.18) : palette.background.opacity(0.6))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? palette.accent : palette.border, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    Divider()

                    Text(L10n.text(.customAccentTitle, locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondaryText)

                    HStack(spacing: 10) {
                        ForEach(ThemeHexConstants.accentSwatches, id: \.self) { hex in
                            let selected = palette.accentHex.caseInsensitiveCompare(hex) == .orderedSame
                            Button {
                                var next = theme
                                next.customAccentHex = hex
                                customHexInput = hex
                                store.updateTheme(next)
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 26, height: 26)
                                    .overlay(Circle().stroke(selected ? palette.primaryText : Color.clear, lineWidth: 2))
                            }
                        }
                        TextField("#10B981", text: $customHexInput)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit {
                                var next = theme
                                next.customAccentHex = customHexInput
                                store.updateTheme(next)
                            }
                    }

                    Text(L10n.text(.batteryColorStyleTitle, locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondaryText)

                    HStack(spacing: 8) {
                        ForEach(BatteryColorStyle.allCases, id: \.self) { style in
                            let selected = theme.batteryColorStyle == style
                            Button {
                                var next = theme
                                next.batteryColorStyle = style
                                store.updateTheme(next)
                            } label: {
                                Text(colorStyleTitle(style, locale: locale))
                                    .font(.caption.weight(selected ? .semibold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .padding(.horizontal, 6)
                                    .background(selected ? palette.accent.opacity(0.18) : palette.background.opacity(0.55))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? palette.accent : palette.border, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(L10n.text(.cornerRadiusLabel, locale: locale)): \(Int(theme.cornerRadius))px")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                        Slider(
                            value: Binding(
                                get: { theme.cornerRadius },
                                set: {
                                    var next = theme
                                    next.cornerRadius = $0.rounded()
                                    store.updateTheme(next)
                                }
                            ),
                            in: VoltGuardiOSLimits.minCornerRadius...VoltGuardiOSLimits.maxCornerRadius
                        )
                        .tint(palette.accent)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(L10n.text(.surfaceOpacityLabel, locale: locale)): \(Int(theme.surfaceOpacity * 100))%")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryText)
                        Slider(
                            value: Binding(
                                get: { theme.surfaceOpacity },
                                set: {
                                    var next = theme
                                    next.surfaceOpacity = $0
                                    store.updateTheme(next)
                                }
                            ),
                            in: VoltGuardiOSLimits.minSurfaceOpacity...VoltGuardiOSLimits.maxSurfaceOpacity
                        )
                        .tint(palette.accent)
                    }
                }

                #if os(iOS)
                cardContainer(palette: palette) {
                    Text(L10n.text(.wallpaperTitle, locale: locale))
                        .font(.headline)
                        .foregroundStyle(palette.primaryText)

                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label(L10n.text(.wallpaperChoosePhoto, locale: locale), systemImage: "photo.on.rectangle")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(palette.accent.opacity(0.18))
                                .foregroundStyle(palette.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        if theme.useCustomBackground {
                            Button(L10n.text(.wallpaperRemovePhoto, locale: locale)) {
                                store.clearWallpaperImage()
                            }
                            .buttonStyle(.bordered)
                            .tint(palette.danger)
                        }
                    }

                    if theme.useCustomBackground {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(L10n.text(.wallpaperScrimLabel, locale: locale)): \(Int(theme.backgroundScrimOpacity * 100))%")
                                .font(.caption)
                                .foregroundStyle(palette.secondaryText)
                            Slider(
                                value: Binding(
                                    get: { theme.backgroundScrimOpacity },
                                    set: {
                                        var next = theme
                                        next.backgroundScrimOpacity = $0
                                        store.updateTheme(next)
                                    }
                                ),
                                in: 0.0...0.9
                            )
                            .tint(palette.accent)

                            Text("\(L10n.text(.wallpaperBlurLabel, locale: locale)): \(Int(theme.backgroundBlurRadius))px")
                                .font(.caption)
                                .foregroundStyle(palette.secondaryText)
                            Slider(
                                value: Binding(
                                    get: { theme.backgroundBlurRadius },
                                    set: {
                                        var next = theme
                                        next.backgroundBlurRadius = $0
                                        store.updateTheme(next)
                                    }
                                ),
                                in: 0.0...24.0
                            )
                            .tint(palette.accent)
                        }
                    }
                }
                #endif
            }
            .padding()
        }
    }

    private func presetTitle(_ preset: ThemePreset, locale: AppLocale) -> String {
        switch preset {
        case .obsidianSlate: return L10n.text(.presetObsidianSlate, locale: locale)
        case .paperLight: return L10n.text(.presetPaperLight, locale: locale)
        case .nordicMist: return L10n.text(.presetNordicMist, locale: locale)
        case .midnightAmber: return L10n.text(.presetMidnightAmber, locale: locale)
        }
    }

    private func colorStyleTitle(_ style: BatteryColorStyle, locale: AppLocale) -> String {
        switch style {
        case .adaptiveSpectrum: return L10n.text(.batteryColorSpectrum, locale: locale)
        case .thermalReactive: return L10n.text(.batteryColorThermal, locale: locale)
        case .themeAccent: return L10n.text(.batteryColorAccent, locale: locale)
        }
    }
}

private struct SystemTabContent: View {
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

// MARK: - Shared Tab Helpers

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
fileprivate func fluidProgressBar(progress: Double, tint: Color, active: Bool, palette: ThemePalette) -> some View {
    FluidProgressBarView(progress: progress, tint: tint, active: active, palette: palette)
}

@ViewBuilder
fileprivate func cardContainer<Content: View>(palette: ThemePalette, @ViewBuilder content: () -> Content) -> some View {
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
fileprivate func statCard(title: String, value: String, tint: Color, palette: ThemePalette) -> some View {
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
fileprivate func toggleRow(icon: String, title: String, subtitle: String, infoText: String? = nil, isOn: Bool, disabled: Bool, palette: ThemePalette, action: @escaping () -> Void) -> some View {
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


private struct InteractiveiOSThermalCard: View {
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

extension DashboardView {
    @ToolbarContentBuilder
    var trailingToolbarSpacer: some ToolbarContent {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
        #else
        ToolbarItem(placement: .automatic) { EmptyView() }
        #endif
    }
}

private struct FeatureInfoButton: View {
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

private struct AnimatediOSPowerFlowCard: View {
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
