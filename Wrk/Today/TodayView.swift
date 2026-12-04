import SwiftData
import SwiftUI

struct TodayView: View {
    let zoom: Namespace.ID

    @Environment(WorkoutController.self) private var workout
    @Query(sort: \ProgramDay.order) private var days: [ProgramDay]
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { ctx in
                content(now: ctx.date)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(Date.now.formatted(.dateTime.weekday(.wide)))
        }
    }

    private func content(now: Date) -> some View {
        let scheduled = days.map(\.scheduled)
        let todayDay = Schedule.today(scheduled, now: now).flatMap { s in days.first { $0.id == s.id } }
        let doneToday = sessions.contains { Calendar.current.isDate($0.startedAt, inSameDayAs: now) }
        let missed = Schedule.missed(scheduled, sessions: sessions.map { (dayID: $0.dayID, date: $0.startedAt) }, now: now)
            .compactMap { m in days.first { $0.id == m.id } }
        let next = Schedule.next(scheduled, after: now)
        let streak = Streak.weekly(sessionDates: sessions.map(\.startedAt), now: now)

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let state = workout.state, !workout.isPresented {
                    ResumeBanner(state: state) { workout.isPresented = true }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                if let day = todayDay {
                    SectionTitle(doneToday ? "Done today" : "Today")
                    WorkoutHeroCard(day: day, subtitle: doneToday ? "Completed · tap to train again" : "Scheduled for today",
                                    zoom: zoom, prominent: !doneToday)
                } else {
                    RestDayCard(next: next.flatMap { n in days.first { $0.id == n.day.id }.map { ($0, n.date) } })
                }

                if !missed.isEmpty {
                    SectionTitle("Missed this week")
                    ForEach(missed) { day in
                        WorkoutHeroCard(day: day, subtitle: "Missed \(Schedule.weekdayName(day.weekday)) · do it today",
                                        zoom: zoom, prominent: todayDay == nil)
                    }
                }

                StreakCard(streak: streak.streak, thisWeek: streak.thisWeek)

                SectionTitle("Start any workout")
                ForEach(days.filter { d in d.id != todayDay?.id && !missed.contains { $0.id == d.id } }) { day in
                    WorkoutRowCard(day: day, zoom: zoom)
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.bottom, 24)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .wrkAnimation(value: workout.state == nil)
            .wrkAnimation(value: workout.isPresented)
        }
    }
}

private struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.title3.weight(.semibold)).padding(.top, 6)
    }
}

/// The big card for today's workout. It is the source of the zoom transition into the workout.
struct WorkoutHeroCard: View {
    let day: ProgramDay
    let subtitle: String
    let zoom: Namespace.ID
    var prominent = true

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        Button {
            workout.start(day)
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(day.name).font(.largeTitle.weight(.bold)).foregroundStyle(.primary)
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.wrk)
                }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(day.sortedExercises) { ex in
                        HStack(spacing: 12) {
                            Image(systemName: ExerciseCatalog.info(for: ex.name).symbol)
                                .font(.body)
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(Color.wrk)
                                .frame(width: 26)
                            Text(ex.name).font(.body).foregroundStyle(.primary)
                            Spacer()
                            Text(ex.repText).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
                HStack {
                    Text(workout.state?.dayID == day.id ? "Resume workout" : "Start workout")
                        .font(.headline)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.headline)
                }
                .padding(.horizontal, 18)
                .frame(minHeight: 52)
                .foregroundStyle(prominent ? Color.onWrk : Color.wrk)
                .background(prominent ? Color.wrk : Color.wrk.opacity(0.15), in: .capsule)
            }
            .padding(20)
            .background(Theme.cardFill, in: .rect(cornerRadius: 28, style: .continuous))
            .contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(PressableStyle())
        .matchedTransitionSource(id: day.id, in: zoom) { source in
            source.clipShape(.rect(cornerRadius: 28, style: .continuous))
        }
        .scrollReveal()
    }
}

struct WorkoutRowCard: View {
    let day: ProgramDay
    let zoom: Namespace.ID
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        Button {
            workout.start(day)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(day.name).font(.headline).foregroundStyle(.primary)
                    Text("\(Schedule.weekdayName(day.weekday)) · \(day.exercises.count) exercises")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.wrk)
            }
            .padding(16)
            .frame(minHeight: 72)
            .background(Theme.cardFill, in: .rect(cornerRadius: 22, style: .continuous))
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(PressableStyle())
        .matchedTransitionSource(id: day.id, in: zoom) { source in
            source.clipShape(.rect(cornerRadius: 22, style: .continuous))
        }
        .scrollReveal()
    }
}

private struct RestDayCard: View {
    let next: (ProgramDay, Date)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Rest day", systemImage: "moon.zzz.fill")
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.wrk)
                .symbolEffect(.breathe)
            if let next {
                Text("Next: \(next.0.name), \(next.1.formatted(.dateTime.weekday(.wide)))")
                    .font(.headline)
                Text("Recover well. You can still start any workout below.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("No workout days set. Add them in Settings → Program.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20)
    }
}

private struct StreakCard: View {
    let streak: Int
    let thisWeek: Int

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "flame.fill")
                .font(.system(size: 30))
                .foregroundStyle(streak > 0 ? Color.orange : Color.secondary)
                .symbolEffect(.bounce, value: streak)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(streak)").numeral(.title).contentTransition(.numericText())
                    Text(streak == 1 ? "week streak" : "weeks streak").font(.subheadline).foregroundStyle(.secondary)
                }
                Text("3 sessions a week").font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(i < thisWeek ? Color.wrk : Color.secondary.opacity(0.25))
                        .frame(width: 14, height: 14)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(min(thisWeek, 3)) of 3 sessions this week")
        }
        .card()
    }
}

private struct ResumeBanner: View {
    let state: ActiveWorkoutState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: "figure.strengthtraining.traditional").font(.title3)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(state.dayName) in progress").font(.headline)
                    ElapsedText(start: state.startedAt).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Resume").font(.headline)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 60)
            .glassEffect(.regular.tint(Color.wrk.opacity(0.25)).interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }
}

/// Gentle press-in for cards.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
