import SwiftData
import SwiftUI

/// Weekly consistency and every past workout. Rows zoom into their detail.
struct HistorySection: View {
    let zoom: Namespace.ID
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]

    var body: some View {
        let streak = Streak.weekly(sessionDates: sessions.map(\.startedAt), now: .now)
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "History", symbol: "clock.arrow.circlepath")
            ConsistencyStrip(sessions: sessions, streak: streak.streak)
            if sessions.isEmpty {
                Text("Finished workouts appear here.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            LazyVStack(spacing: 8) {
                ForEach(sessions) { session in
                    NavigationLink(value: session) {
                        HStack(spacing: 12) {
                            VStack(spacing: 0) {
                                Text(session.startedAt.formatted(.dateTime.day())).numeral(.title3)
                                Text(session.startedAt.formatted(.dateTime.month(.abbreviated)))
                                    .font(.caption2.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                            }
                            .frame(width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.dayName).font(.headline)
                                Text("\(Format.minutes(session.duration)) · \(Format.kg(session.volume.rounded())) kg")
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if session.prCount > 0 {
                                Badge(text: "\(session.prCount)", symbol: "trophy.fill", tint: .yellow)
                            }
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(Color(uiColor: .tertiarySystemGroupedBackground), in: .rect(cornerRadius: 18, style: .continuous))
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .matchedTransitionSource(id: session.id, in: zoom)
                    .scrollReveal()
                }
            }
        }
        .card()
    }
}

/// The last 8 weeks as dots, filled when the week hit 3 sessions.
private struct ConsistencyStrip: View {
    let sessions: [WorkoutSession]
    let streak: Int

    var body: some View {
        let cal = Streak.calendar()
        let current = Streak.weekStart(.now, calendar: cal)
        let weeks = (0..<8).reversed().compactMap { cal.date(byAdding: .weekOfYear, value: -$0, to: current) }
        let counts = Dictionary(grouping: sessions) { Streak.weekStart($0.startedAt, calendar: cal) }.mapValues(\.count)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: "flame.fill").foregroundStyle(.orange)
                Text("\(streak)").numeral(.title3).contentTransition(.numericText())
                Text("week streak · goal 3 a week").font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(weeks, id: \.self) { week in
                    let n = counts[week] ?? 0
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(n >= 3 ? Color.wrk : Color.wrk.opacity(Double(n) * 0.18 + 0.08))
                            .frame(height: 28)
                            .overlay { Text("\(n)").font(.caption2.weight(.bold)).foregroundStyle(n >= 3 ? Color.onWrk : Color.secondary) }
                        Text(week.formatted(.dateTime.day().month(.narrow))).font(.system(size: 9)).foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sessions per week for the last 8 weeks")
        }
    }
}

struct SessionDetailView: View {
    let session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        let groups = Dictionary(grouping: session.sortedSets, by: \.exerciseOrder).sorted { $0.key < $1.key }
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    stat("Duration", Format.minutes(session.duration))
                    stat("Volume", "\(Format.kg(session.volume.rounded())) kg")
                    stat("Sets", "\(session.sets.count)")
                }
                ForEach(groups, id: \.key) { group in
                    let logs = group.value
                    VStack(alignment: .leading, spacing: 8) {
                        Text(logs.first?.exerciseName ?? "").font(.headline)
                        ForEach(logs, id: \.persistentModelID) { log in
                            HStack {
                                Text("Set \(log.setIndex + 1)").foregroundStyle(.secondary)
                                Spacer()
                                if log.isPR { Badge(text: "PR", symbol: "trophy.fill", tint: .yellow) }
                                Text(Format.set(LoggedSet(weight: log.weight, reps: log.reps), bodyweight: log.isBodyweight))
                                    .numeral(.body)
                            }
                            .font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 16)
                }
            }
            .padding(Theme.pagePadding)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(session.dayName)
        .navigationSubtitle(session.startedAt.formatted(date: .complete, time: .shortened))
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = true }
            }
        }
        .confirmationDialog("Delete this workout?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(session)
                try? context.save()
                dismiss()
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).numeral(.headline).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14)
    }
}
