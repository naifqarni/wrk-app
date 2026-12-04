import Charts
import SwiftData
import SwiftUI

/// Daily protein counter. Each day starts at zero; the last 7 days are kept as a chart.
struct ProteinView: View {
    @Query(sort: \ProteinEntry.date, order: .reverse) private var entries: [ProteinEntry]
    @Query(sort: \ProteinPreset.order) private var presets: [ProteinPreset]
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Pref.proteinTarget) private var target = 125
    @State private var addedTick = 0
    @State private var custom = false
    @State private var newPreset = false

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { ctx in
                content(now: ctx.date)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Protein")
            .sensoryFeedback(.impact(weight: .light), trigger: addedTick)
            .sheet(isPresented: $custom) {
                ProteinCustomSheet(title: "Add protein", askName: false) { _, grams in add(grams, label: "Custom") }
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $newPreset) {
                ProteinCustomSheet(title: "New preset", askName: true) { name, grams in
                    context.insert(ProteinPreset(name: name, grams: grams, order: (presets.last?.order ?? 0) + 1))
                    try? context.save()
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func content(now: Date) -> some View {
        let cal = Calendar.current
        let today = entries.filter { cal.isDate($0.date, inSameDayAs: now) }
        let total = today.reduce(0) { $0 + $1.grams }
        let progress = min(1, Double(total) / Double(max(1, target)))
        let week: [(day: Date, grams: Int)] = (0..<7).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now)) else { return nil }
            let g = entries.filter { cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.grams }
            return (day: day, grams: g)
        }

        return ScrollView {
            VStack(spacing: 18) {
                // Ring
                ZStack {
                    Circle().stroke(.quaternary, lineWidth: 20)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(Color.accentColor.gradient, style: StrokeStyle(lineWidth: 20, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? .wrkReduced : .wrkBouncy, value: progress)
                    VStack(spacing: 2) {
                        Text("\(total)")
                            .font(.system(size: 64, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(total)))
                            .animation(.snappy, value: total)
                        Text("of \(target) g").font(.headline).foregroundStyle(.secondary)
                        if total >= target {
                            Label("Target hit", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .wrkAnimation(value: total >= target)
                }
                .frame(width: 240, height: 240)
                .padding(.top, 8)
                .accessibilityElement(children: .combine)

                // Quick add
                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        ForEach([10, 25, 30], id: \.self) { g in
                            Button { add(g, label: "+\(g) g") } label: {
                                Text("+\(g) g").numeral(.title3).frame(maxWidth: .infinity, minHeight: 56)
                            }
                            .buttonStyle(.glass)
                        }
                        Button { custom = true } label: {
                            Image(systemName: "plus").font(.title3.weight(.semibold)).frame(width: 56, height: 56)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel("Custom amount")
                    }
                }

                // Presets
                VStack(alignment: .leading, spacing: 10) {
                    CardTitle(title: "Presets", symbol: "fork.knife") {
                        Button("New", systemImage: "plus") { newPreset = true }.buttonStyle(.glass)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                        ForEach(presets) { preset in
                            Button { add(preset.grams, label: preset.name) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Text("\(preset.grams) g").numeral(.headline).foregroundStyle(Color.accentColor)
                                }
                                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                .padding(.horizontal, 12)
                                .background(.fill.tertiary, in: .rect(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(PressableStyle())
                            .contextMenu {
                                Button("Delete preset", systemImage: "trash", role: .destructive) {
                                    context.delete(preset)
                                    try? context.save()
                                }
                            }
                        }
                    }
                }
                .card()

                // Today
                if !today.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        CardTitle(title: "Today", symbol: "list.bullet")
                        ForEach(today) { e in
                            HStack {
                                Text(e.label)
                                Spacer()
                                Text("\(e.grams) g").monospacedDigit().foregroundStyle(.secondary)
                                Button {
                                    withWrkAnimation(reduceMotion) {
                                        context.delete(e)
                                        try? context.save()
                                    }
                                } label: {
                                    Image(systemName: "minus.circle.fill").font(.title3).foregroundStyle(.secondary)
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove \(e.label)")
                            }
                            .font(.subheadline)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .card()
                }

                // 7 days
                VStack(alignment: .leading, spacing: 10) {
                    CardTitle(title: "Last 7 days", symbol: "chart.bar.fill")
                    Chart {
                        ForEach(week, id: \.day) { item in
                            BarMark(x: .value("Day", item.day, unit: .day), y: .value("Protein", item.grams))
                                .foregroundStyle(item.grams >= target ? Color.accentColor : Color.accentColor.opacity(0.45))
                                .clipShape(.rect(cornerRadius: 6))
                        }
                        RuleMark(y: .value("Target", target))
                            .foregroundStyle(.secondary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                        }
                    }
                    .frame(height: 160)
                    let hit = week.filter { $0.grams >= target }.count
                    Text("Target hit \(hit) of 7 days").font(.subheadline).foregroundStyle(.secondary)
                }
                .card()
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.bottom, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .wrkAnimation(value: today.count)
        }
    }

    private func add(_ grams: Int, label: String) {
        guard grams > 0 else { return }
        let entry = ProteinEntry(date: .now, grams: grams, label: label)
        context.insert(entry)
        try? context.save()
        addedTick += 1
    }
}

private struct ProteinCustomSheet: View {
    let title: String
    let askName: Bool
    let onSave: (String, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var grams: Double = 20

    var body: some View {
        NavigationStack {
            Form {
                if askName {
                    TextField("Name, e.g. 3 eggs", text: $name)
                }
                HStack {
                    Text("Protein")
                    Spacer()
                    NumberField(value: grams, integer: true, accessibilityLabel: "Grams of protein") { grams = $0 }
                        .frame(width: 110)
                    Text("g").foregroundStyle(.secondary)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name.trimmingCharacters(in: .whitespaces), Int(grams))
                        dismiss()
                    }
                    .disabled(grams <= 0 || (askName && name.trimmingCharacters(in: .whitespaces).isEmpty))
                }
            }
        }
    }
}
