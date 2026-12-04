import SwiftUI

/// Shown when a workout is finished: duration, volume, sets and new records, counting up as they appear.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    @Environment(WorkoutController.self) private var workout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var burst = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(Color.wrk)
                        .symbolEffect(.bounce, value: revealed)
                    Text("Workout complete").font(.largeTitle.weight(.bold))
                    Text(summary.dayName).font(.title3).foregroundStyle(.secondary)
                }
                .padding(.top, 40)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    tile("Duration", value: revealed ? Format.minutes(summary.duration) : "0 min", symbol: "clock")
                    tile("Volume", value: revealed ? Format.kg(summary.volume.rounded()) : "0", unit: "kg", symbol: "scalemass")
                    tile("Sets", value: revealed ? "\(summary.sets)" : "0", symbol: "checklist")
                    tile("Exercises", value: revealed ? "\(summary.exercises)" : "0", symbol: "figure.strengthtraining.traditional")
                }

                if !summary.records.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("New personal records", systemImage: "trophy.fill")
                            .font(.headline)
                            .foregroundStyle(.yellow)
                        ForEach(Array(summary.records.enumerated()), id: \.element.id) { i, record in
                            HStack {
                                Text(record.exercise).font(.body.weight(.medium))
                                Spacer()
                                Text(Format.set(record.set, bodyweight: record.bodyweight)).numeral(.headline)
                                Badge(text: "PR", symbol: "trophy.fill", tint: .yellow)
                            }
                            .opacity(revealed ? 1 : 0)
                            .offset(y: revealed ? 0 : 14)
                            .animation(reduceMotion ? .wrkReduced : .wrk.delay(0.35 + Double(i) * 0.08), value: revealed)
                        }
                    }
                    .card()
                    .overlay(alignment: .top) {
                        ParticleBurst(trigger: burst).frame(height: 240).offset(y: -40)
                    }
                }

                Button {
                    workout.closeSummary()
                } label: {
                    Text("Done").font(.headline).foregroundStyle(Color.onWrk).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.wrk)
            }
            .padding(24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .sensoryFeedback(.success, trigger: burst)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(reduceMotion ? .wrkReduced : .spring(response: 0.9, dampingFraction: 0.85)) { revealed = true }
            if !summary.records.isEmpty {
                try? await Task.sleep(for: .milliseconds(400))
                burst += 1
            }
        }
    }

    private func tile(_ title: String, value: String, unit: String = "", symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.subheadline).foregroundStyle(.secondary)
            StatNumber(value: value, unit: unit, style: .title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }
}
