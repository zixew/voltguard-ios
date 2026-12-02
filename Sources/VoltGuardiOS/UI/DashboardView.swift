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
                    Text("\(L10n.text(.appTitle, locale: locale)) v\(iOSReleaseInfo.currentVersion)")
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
