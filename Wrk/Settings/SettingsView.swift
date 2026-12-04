import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ProgramDay.order) private var days: [ProgramDay]

    @AppStorage(Pref.restSeconds) private var restSeconds = 120
    @AppStorage(Pref.appearance) private var appearance = "dark"
    @AppStorage(Pref.proteinTarget) private var proteinTarget = 125
    @AppStorage(Pref.startWeight) private var startWeight = 57.0
    @AppStorage(Pref.goalWeight) private var goalWeight = 61.0
    @AppStorage(Pref.nightReminder) private var nightReminder = false
    @AppStorage(Pref.nightReminderMinutes) private var nightMinutes = 21 * 60 + 30
    @AppStorage(Pref.weighInReminder) private var weighInReminder = false
    @AppStorage(Pref.weighInWeekday) private var weighInWeekday = 6
    @AppStorage(Pref.weighInMinutes) private var weighInMinutes = 8 * 60

    @State private var exportJSON: URL?
    @State private var exportCSV: [URL] = []
    @State private var exportError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $appearance.animation(.wrk)) {
                        Text("Dark").tag("dark")
                        Text("Light").tag("light")
                        Text("System").tag("system")
                    }
                    .pickerStyle(.segmented)
                    AccentPicker()
                }

                Section("Program") {
                    NavigationLink {
                        ProgramEditorView()
                    } label: {
                        LabeledContent("Edit program", value: "\(days.count) workouts")
                    }
                }

                Section {
                    Stepper(value: $restSeconds, in: 30...600, step: 15) {
                        LabeledContent("Default rest") {
                            Text(Format.duration(TimeInterval(restSeconds)))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .animation(.snappy, value: restSeconds)
                        }
                    }
                } header: {
                    Text("Rest timer")
                } footer: {
                    Text("Starts when you check a set. You get a haptic and a notification when it ends.")
                }

                Section("Goals") {
                    Stepper(value: $proteinTarget, in: 40...300, step: 5) {
                        LabeledContent("Daily protein", value: "\(proteinTarget) g")
                    }
                    Stepper(value: $startWeight, in: 30...150, step: 0.5) {
                        LabeledContent("Start weight", value: "\(Format.kg(startWeight)) kg")
                    }
                    Stepper(value: $goalWeight, in: 30...150, step: 0.5) {
                        LabeledContent("Goal weight", value: "\(Format.kg(goalWeight)) kg")
                    }
                }

                Section {
                    Toggle("Night before a workout", isOn: $nightReminder)
                    if nightReminder {
                        DatePicker("Time", selection: minutesBinding($nightMinutes), displayedComponents: .hourAndMinute)
                    }
                    Toggle("Weekly weigh-in", isOn: $weighInReminder)
                    if weighInReminder {
                        Picker("Day", selection: $weighInWeekday) {
                            ForEach(1...7, id: \.self) { Text(Schedule.weekdayName($0)).tag($0) }
                        }
                        DatePicker("Time", selection: minutesBinding($weighInMinutes), displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("“Sleep early, workout tomorrow” arrives the evening before each workout day.")
                }

                Section {
                    if let exportJSON {
                        ShareLink(item: exportJSON) {
                            Label("Export JSON", systemImage: "curlybraces")
                        }
                    }
                    if !exportCSV.isEmpty {
                        ShareLink(items: exportCSV) {
                            Label("Export CSV (\(exportCSV.count) files)", systemImage: "tablecells")
                        }
                    }
                    if let exportError {
                        Text(exportError).foregroundStyle(.red)
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("Everything stays on this iPhone. No account, no servers. Progress photos are not included in the export.")
                }

                Section {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                }
            }
            .navigationTitle("Settings")
            .task { prepareExport() }
            .onChange(of: nightReminder) { _, on in remindersChanged(requesting: on) }
            .onChange(of: weighInReminder) { _, on in remindersChanged(requesting: on) }
            .onChange(of: nightMinutes) { _, _ in remindersChanged() }
            .onChange(of: weighInMinutes) { _, _ in remindersChanged() }
            .onChange(of: weighInWeekday) { _, _ in remindersChanged() }
        }
    }

    private func minutesBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }

    private func remindersChanged(requesting: Bool = false) {
        let scheduled = days.map(\.scheduled)
        Task {
            if requesting { await Reminders.requestAuthorization() }
            await Reminders.reschedule(days: scheduled)
        }
    }

    private func prepareExport() {
        do {
            let files = try ExportSnapshot.make(context: context).writeFiles()
            exportJSON = files.json
            exportCSV = files.csv
            exportError = nil
        } catch {
            exportError = "Couldn't prepare the export: \(error.localizedDescription)"
        }
    }
}

/// Row of colour swatches. The whole app (and the Lock Screen timer) follows the choice.
private struct AccentPicker: View {
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.volt.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Accent colour")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                ForEach(AccentChoice.allCases) { choice in
                    let selected = accent == choice.rawValue
                    Button {
                        accent = choice.rawValue
                    } label: {
                        VStack(spacing: 6) {
                            Circle()
                                .fill(choice.color.gradient)
                                .frame(width: 40, height: 40)
                                .overlay {
                                    if selected {
                                        Image(systemName: "checkmark")
                                            .font(.headline.weight(.bold))
                                            .foregroundStyle(choice.onColor)
                                    }
                                }
                                .overlay {
                                    Circle().strokeBorder(Color.primary.opacity(selected ? 0.9 : 0), lineWidth: 2)
                                        .padding(-4)
                                }
                            Text(choice.name).font(.caption).foregroundStyle(selected ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(choice.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: accent)
    }
}
