import SwiftUI
#if os(iOS)
import PhotosUI
#endif
import VoltGuardDomain

#if os(iOS)
struct PickedWallpaperData: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            PickedWallpaperData(data: data)
        }
    }
}
#endif

struct AppearanceTabContent: View {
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

