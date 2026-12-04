import Charts
import SwiftData
import SwiftUI

/// Per-exercise top set over time. Animates in, and can be scrubbed with a haptic tick per point.
struct LiftChartSection: View {
    enum Metric: String, CaseIterable, Identifiable {
        case weight = "Weight", reps = "Reps"
        var id: String { rawValue }
    }

    struct Point: Identifiable, Hashable {
        var id: Date { date }
        var date: Date
        var weight: Double
        var reps: Int
    }

    @Query(sort: \WorkoutSession.startedAt) private var sessions: [WorkoutSession]
    @Query(sort: \ProgramDay.order) private var days: [ProgramDay]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedName: String?
    @State private var metric: Metric = .weight
    @State private var rawSelection: Date?
    @State private var revealed = false

    private func names(_ index: HistoryIndex) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        let program = days.flatMap { $0.sortedExercises.flatMap { [$0.name] + ($0.alternative.map { [$0] } ?? []) } }
        let logged = index.names(from: sessions)
        for n in program + logged where seen.insert(HistoryIndex.key(n)).inserted { out.append(n) }
        return out
    }

    var body: some View {
        let index = HistoryIndex(sessions: sessions)
        let names = names(index)
        let name = selectedName ?? names.first ?? ""
        let history = index.history(for: name)
        let points = history.compactMap { e in Progression.topSet(e.sets).map { Point(date: e.date, weight: $0.weight, reps: $0.reps) } }
        let values = points.map { metric == .weight ? $0.weight : Double($0.reps) }
        let lo = (values.min() ?? 0), hi = (values.max() ?? 1)
        let pad = max(1, (hi - lo) * 0.25)
        let domain = (lo - pad)...(hi + pad)
        let selected = nearest(to: rawSelection, in: points)
        let stalled = Progression.isStalled(history, now: .now)
        let increase = Progression.shouldIncreaseWeight(last: history.last)

        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Lifts", symbol: "chart.xyaxis.line") {
                Menu {
                    Picker("Exercise", selection: Binding(get: { name }, set: { selectedName = $0 })) {
                        ForEach(names, id: \.self) { Text($0).tag($0) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(name).lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.caption)
                    }
                    .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.glass)
            }

            HStack(spacing: 8) {
                if increase { Badge(text: "Increase weight next session", symbol: "arrow.up.circle.fill") }
                if stalled { Badge(text: "Stalled 3 weeks", symbol: "pause.circle.fill", tint: .orange) }
            }

            Picker("Metric", selection: $metric) {
                ForEach(Metric.allCases) { Text("Top set \($0.rawValue.lowercased())").tag($0) }
            }
            .pickerStyle(.segmented)

            if points.isEmpty {
                ContentUnavailableView("No sets yet", systemImage: "chart.line.uptrend.xyaxis",
                                       description: Text("Log \(name) to see it here."))
                    .frame(height: 220)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    if let p = selected ?? points.last {
                        StatNumber(value: metric == .weight ? Format.kg(p.weight) : "\(p.reps)",
                                   unit: metric == .weight ? "kg × \(p.reps)" : "reps @ \(Format.kg(p.weight)) kg",
                                   style: .title)
                        Spacer()
                        Text(p.date.formatted(.dateTime.day().month(.abbreviated)))
                            .font(.subheadline).foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }
                }
                .animation(.snappy, value: selected)

                Chart {
                    ForEach(points) { p in
                        let v = metric == .weight ? p.weight : Double(p.reps)
                        LineMark(x: .value("Date", p.date), y: .value(metric.rawValue, revealed ? v : domain.lowerBound))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Color.wrk)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        AreaMark(x: .value("Date", p.date),
                                 yStart: .value("Base", domain.lowerBound),
                                 yEnd: .value(metric.rawValue, revealed ? v : domain.lowerBound))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(LinearGradient(colors: [Color.wrk.opacity(0.28), .clear],
                                                            startPoint: .top, endPoint: .bottom))
                        PointMark(x: .value("Date", p.date), y: .value(metric.rawValue, revealed ? v : domain.lowerBound))
                            .foregroundStyle(Color.wrk)
                            .symbolSize(selected == p ? 120 : 30)
                    }
                    if let selected {
                        RuleMark(x: .value("Selected", selected.date))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartYScale(domain: domain)
                .chartXSelection(value: $rawSelection)
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 220)
                .sensoryFeedback(.selection, trigger: selected?.date)
                .accessibilityLabel("\(name) top set \(metric.rawValue.lowercased()) chart")
            }
        }
        .card()
        .onAppear { reveal() }
        .onChange(of: name) { _, _ in revealed = false; reveal() }
        .onChange(of: metric) { _, _ in revealed = false; reveal() }
    }

    private func reveal() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(reduceMotion ? .wrkReduced : .spring(response: 0.9, dampingFraction: 0.86)) { revealed = true }
        }
    }

    private func nearest(to date: Date?, in points: [Point]) -> Point? {
        guard let date else { return nil }
        return points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
}
