import Charts
import SwiftData
import SwiftUI

/// Weekly body weight with start and goal lines.
struct BodyWeightSection: View {
    @Query(sort: \BodyWeightEntry.date) private var entries: [BodyWeightEntry]
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Pref.startWeight) private var start = 57.0
    @AppStorage(Pref.goalWeight) private var goal = 61.0
    @State private var adding = false
    @State private var revealed = false
    @State private var rawSelection: Date?

    var body: some View {
        let latest = entries.last?.kg ?? start
        let gained = latest - start
        let needed = goal - start
        let progress = needed == 0 ? 1 : min(1, max(0, gained / needed))
        let values = entries.map(\.kg) + [start, goal]
        let domain = ((values.min() ?? start) - 1)...((values.max() ?? goal) + 1)
        let selected = rawSelection.flatMap { d in entries.min { abs($0.date.timeIntervalSince(d)) < abs($1.date.timeIntervalSince(d)) } }

        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Body weight", symbol: "scalemass.fill") {
                Button("Weigh in", systemImage: "plus") { adding = true }
                    .buttonStyle(.glass)
            }
            HStack(alignment: .firstTextBaseline) {
                StatNumber(value: Format.kg((selected?.kg ?? latest)), unit: "kg")
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(gained >= 0 ? "+" : "−")\(Format.kg(abs(gained))) of +\(Format.kg(needed)) kg")
                        .font(.subheadline.monospacedDigit())
                    Text("Goal \(Format.kg(goal)) kg").font(.caption).foregroundStyle(.secondary)
                }
            }
            ProgressView(value: revealed ? progress : 0)
                .tint(Color.accentColor)
                .accessibilityLabel("Progress to goal weight")

            if entries.isEmpty {
                Text("Add a weekly weigh-in to see your trend.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                Chart {
                    RuleMark(y: .value("Goal", goal))
                        .foregroundStyle(Color.accentColor.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Goal \(Format.kg(goal))").font(.caption2.weight(.semibold)).foregroundStyle(Color.accentColor)
                        }
                    RuleMark(y: .value("Start", start))
                        .foregroundStyle(.secondary.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        .annotation(position: .bottom, alignment: .leading) {
                            Text("Start \(Format.kg(start))").font(.caption2).foregroundStyle(.secondary)
                        }
                    ForEach(entries) { e in
                        LineMark(x: .value("Date", e.date), y: .value("kg", revealed ? e.kg : domain.lowerBound))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(.primary)
                        PointMark(x: .value("Date", e.date), y: .value("kg", revealed ? e.kg : domain.lowerBound))
                            .foregroundStyle(.primary)
                            .symbolSize(selected?.persistentModelID == e.persistentModelID ? 110 : 26)
                    }
                }
                .chartYScale(domain: domain)
                .chartXSelection(value: $rawSelection)
                .sensoryFeedback(.selection, trigger: selected?.date)
                .frame(height: 190)
            }
        }
        .card()
        .sheet(isPresented: $adding) {
            MeasureEntrySheet(title: "Weigh-in", unit: "kg", initial: latest) { date, value in
                context.insert(BodyWeightEntry(date: date, kg: value))
                try? context.save()
            }
            .presentationDetents([.medium])
        }
        .contextMenu {
            if let last = entries.last {
                Button("Delete last weigh-in", systemImage: "trash", role: .destructive) {
                    context.delete(last)
                    try? context.save()
                }
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? .wrkReduced : .spring(response: 0.9, dampingFraction: 0.86).delay(0.1)) { revealed = true }
        }
    }
}

/// Monthly waist measurement in cm.
struct WaistSection: View {
    @Query(sort: \WaistEntry.date) private var entries: [WaistEntry]
    @Environment(\.modelContext) private var context
    @State private var adding = false

    var body: some View {
        let due = entries.last.map { Date.now.timeIntervalSince($0.date) > 28 * 86400 } ?? true
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Waist", symbol: "ruler") {
                Button("Measure", systemImage: "plus") { adding = true }
                    .buttonStyle(.glass)
            }
            HStack(alignment: .firstTextBaseline) {
                StatNumber(value: entries.last.map { Format.kg($0.cm) } ?? "—", unit: "cm")
                Spacer()
                if due {
                    Badge(text: "Due this month", symbol: "calendar.badge.clock", tint: .orange)
                } else if let last = entries.last {
                    Text(last.date.formatted(.dateTime.month(.wide).year()))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if entries.count > 1 {
                Chart(entries) { e in
                    LineMark(x: .value("Month", e.date, unit: .month), y: .value("cm", e.cm))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Color.accentColor)
                    PointMark(x: .value("Month", e.date, unit: .month), y: .value("cm", e.cm))
                        .foregroundStyle(Color.accentColor)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 140)
            }
            ForEach(entries.suffix(4).reversed()) { e in
                HStack {
                    Text(e.date.formatted(.dateTime.month(.wide).year()))
                    Spacer()
                    Text("\(Format.kg(e.cm)) cm").monospacedDigit().foregroundStyle(.secondary)
                }
                .font(.subheadline)
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        context.delete(e)
                        try? context.save()
                    }
                }
            }
        }
        .card()
        .sheet(isPresented: $adding) {
            MeasureEntrySheet(title: "Waist", unit: "cm", initial: entries.last?.cm ?? 70) { date, value in
                context.insert(WaistEntry(date: date, cm: value))
                try? context.save()
            }
            .presentationDetents([.medium])
        }
    }
}

struct MeasureEntrySheet: View {
    let title: String
    let unit: String
    let initial: Double
    let onSave: (Date, Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var value: Double = 0
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                HStack(spacing: 16) {
                    stepButton("minus", delta: -0.1)
                    VStack(spacing: 0) {
                        Text(Format.kg((value * 10).rounded() / 10))
                            .font(.system(size: 64, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: value))
                            .animation(.snappy, value: value)
                        Text(unit).font(.headline).foregroundStyle(.secondary)
                    }
                    .frame(minWidth: 170)
                    stepButton("plus", delta: 0.1)
                }
                .sensoryFeedback(.selection, trigger: value)
                NumberField(value: value, accessibilityLabel: "\(title) in \(unit)") { value = $0 }
                    .frame(maxWidth: 200)
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .padding(.horizontal)
                Spacer()
            }
            .padding(.top, 24)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(date, (value * 10).rounded() / 10)
                        dismiss()
                    }
                    .disabled(value <= 0)
                }
            }
            .onAppear { value = initial }
        }
    }

    private func stepButton(_ symbol: String, delta: Double) -> some View {
        Button {
            value = max(0, value + delta)
        } label: {
            Image(systemName: symbol).font(.title2.weight(.semibold)).frame(width: 56, height: 56)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .buttonRepeatBehavior(.enabled)
    }
}
