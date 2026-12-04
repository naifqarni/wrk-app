import SwiftUI

/// One exercise, fully: illustration, muscles, cue, suggestions and its sets.
struct ExercisePage: View {
    let exercise: ActiveExercise
    let index: Int
    let count: Int
    var namespace: Namespace.ID
    var showsUpNext = true
    var next: ActiveExercise?

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExerciseHeader(exercise: exercise, index: index, count: count, namespace: namespace)
            SetTable(exercise: exercise)
            if showsUpNext, let next {
                Button {
                    workout.select(exercise: next.id)
                } label: {
                    HStack(spacing: 12) {
                        ExerciseArt(name: next.name, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Up next").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                            Text(next.name).font(.headline).foregroundStyle(.primary)
                        }
                        Spacer()
                        Text(next.repText).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .background(Theme.cardFill, in: .rect(cornerRadius: 20, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

/// Card kept for the unfolded right pane: the same page inside a card.
struct ExerciseCard: View {
    let exercise: ActiveExercise
    var isCurrent = false
    var namespace: Namespace.ID

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let count = workout.state?.exercises.count ?? 1
        let index = workout.state?.exercises.firstIndex { $0.id == exercise.id } ?? 0
        ExercisePage(exercise: exercise, index: index, count: count, namespace: namespace, showsUpNext: false)
            .card(padding: 16)
    }
}

struct ExerciseHeader: View {
    let exercise: ActiveExercise
    var index: Int = 0
    var count: Int = 1
    var namespace: Namespace.ID
    var large = false

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let info = ExerciseCatalog.info(for: exercise.name)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                ExerciseArt(name: exercise.name, size: 92)
                    .matchedGeometryEffect(id: "art-\(exercise.id)", in: namespace, isSource: true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Exercise \(index + 1) of \(count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    Text(exercise.name)
                        .font(.title2.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.interpolate)
                    Text(exercise.repText + (exercise.isBodyweight ? " · bodyweight" : ""))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            MuscleChips(info: info)

            if !info.cue.isEmpty {
                Label {
                    Text(info.cue)
                } icon: {
                    Image(systemName: "lightbulb.fill").foregroundStyle(.yellow)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            if exercise.alternative != nil || exercise.suggestIncrease || exercise.stalled {
                FlowLayout(spacing: 8) {
                    if exercise.suggestIncrease {
                        Button {
                            workout.bump(exercise: exercise.id, by: 2.5)
                        } label: {
                            Badge(text: "Increase weight · +2.5 kg", symbol: "arrow.up.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("You hit the top of the rep range on every set last time. Adds 2.5 kg to the remaining sets.")
                    }
                    if exercise.stalled {
                        Badge(text: "Stalled 3 weeks", symbol: "pause.circle.fill", tint: .orange)
                    }
                    if let alt = exercise.alternative {
                        Button {
                            workout.swap(exercise: exercise.id)
                        } label: {
                            Label(exercise.usingAlternative ? "Back to \(exercise.primaryName)" : "Swap to \(alt)",
                                  systemImage: "arrow.triangle.2.circlepath")
                                .symbolEffect(.rotate, value: exercise.usingAlternative)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(.fill.tertiary, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
            }
        }
        .wrkAnimation(value: exercise.usingAlternative)
        .wrkAnimation(value: exercise.suggestIncrease)
    }
}

struct SetTable: View {
    let exercise: ActiveExercise
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                SetRow(exercise: exercise, set: set, index: index)
                    .contextMenu {
                        if exercise.sets.count > 1 {
                            Button("Remove set", systemImage: "minus.circle", role: .destructive) {
                                workout.removeSet(exercise: exercise.id, set: set.id)
                            }
                        }
                    }
                    .transition(.asymmetric(insertion: .push(from: .bottom), removal: .opacity))
            }

            Button {
                workout.addSet(exercise: exercise.id)
            } label: {
                Label("Add set", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .wrkAnimation(value: exercise.sets.count)
    }
}

struct SetRow: View {
    let exercise: ActiveExercise
    let set: ActiveSet
    let index: Int

    @Environment(WorkoutController.self) private var workout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var previousText: String {
        guard let p = set.previous else { return "First time" }
        return "Last " + Format.set(p, bodyweight: exercise.isBodyweight)
    }

    var body: some View {
        HStack(spacing: 12) {
            // Set number badge, filled when done.
            ZStack {
                Circle()
                    .fill(set.done ? Color.wrk : Color.clear)
                Circle()
                    .strokeBorder(set.done ? Color.clear : Color.secondary.opacity(0.4), lineWidth: 1.5)
                Text("\(index + 1)")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(set.done ? Color.onWrk : Color.secondary)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    if exercise.isBodyweight {
                        BodyweightLoadField(exercise: exercise, set: set)
                    } else {
                        NumberField(value: set.weight, unit: "kg", accessibilityLabel: "Weight, set \(index + 1)") {
                            workout.setWeight($0, exercise: exercise.id, set: set.id)
                        }
                    }
                    Text("×").font(.headline).foregroundStyle(.tertiary)
                    NumberField(value: Double(set.reps), integer: true, unit: "reps", accessibilityLabel: "Reps, set \(index + 1)") {
                        workout.setReps(Int($0), exercise: exercise.id, set: set.id)
                    }
                }
                Text(previousText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.leading, 2)
            }

            Button {
                hideKeyboard()
                workout.toggle(exercise: exercise.id, set: set.id)
            } label: {
                Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(set.done ? Color.wrk : Color.secondary.opacity(0.6))
                    .contentTransition(.symbolEffect(.replace.downUp))
                    .symbolEffect(.bounce, value: set.done)
                    .frame(width: 54, height: 54)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.done ? "Set \(index + 1) done" : "Complete set \(index + 1)")
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(set.done ? Color.wrk.opacity(0.13) : Theme.rowFill,
                    in: .rect(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if set.isPR {
                Badge(text: "PR", symbol: "trophy.fill", tint: .yellow)
                    .offset(x: 4, y: -10)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .overlay {
            // Only the row that just set a record carries the particle view.
            if workout.lastPRSetID == set.id {
                ParticleBurst(trigger: workout.prTick)
                    .frame(width: 280, height: 170)
            }
        }
        // The row "settles": a quick press-in and spring back when completed.
        .keyframeAnimator(initialValue: CGFloat(1), trigger: set.done) { content, scale in
            content.scaleEffect(reduceMotion ? 1 : scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(CGFloat(0.97), duration: 0.1)
                SpringKeyframe(CGFloat(1.0), duration: 0.45, spring: .bouncy)
            }
        }
        .wrkAnimation(value: set.done)
        .wrkAnimation(value: set.isPR)
    }
}

/// Pull-ups and other bodyweight work: reps are the main number; weight is optional, added (+) or assist (−).
struct BodyweightLoadField: View {
    let exercise: ActiveExercise
    let set: ActiveSet
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let isAssist = set.assist
        HStack(spacing: 4) {
            Button {
                workout.toggleAssist(exercise: exercise.id, set: set.id)
            } label: {
                Image(systemName: isAssist ? "minus" : "plus")
                    .font(.headline)
                    .frame(width: 30, height: 58)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .foregroundStyle(isAssist ? Color.orange : Color.wrk)
            .accessibilityLabel(isAssist ? "Assist weight. Tap for added weight" : "Added weight. Tap for assist weight")
            NumberField(value: abs(set.weight), unit: isAssist ? "assist kg" : "added kg",
                        accessibilityLabel: isAssist ? "Assist kilograms" : "Added kilograms") { value in
                workout.setWeight(isAssist ? -abs(value) : abs(value), exercise: exercise.id, set: set.id)
            }
        }
    }
}
