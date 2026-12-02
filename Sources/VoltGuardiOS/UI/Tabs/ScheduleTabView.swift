import SwiftUI
import VoltGuardDomain

struct ScheduleTabContent: View {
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

