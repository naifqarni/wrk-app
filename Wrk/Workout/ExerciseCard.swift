import SwiftUI

struct ExerciseCard: View {
    let exercise: ActiveExercise
    var isCurrent = false
    var namespace: Namespace.ID

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExerciseHeader(exercise: exercise, namespace: namespace)
            SetTable(exercise: exercise)
        }
        .card(padding: 16)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(isCurrent ? 0.45 : 0), lineWidth: 1.5)
        }
        .wrkAnimation(value: isCurrent)
    }
}

struct ExerciseHeader: View {
    let exercise: ActiveExercise
    var namespace: Namespace.ID
    var large = false

    @Environment(WorkoutController.self) private var workout

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(large ? .title.weight(.bold) : .title3.weight(.semibold))
                        .contentTransition(.opacity)
                        .matchedGeometryEffect(id: "title-\(exercise.id)", in: namespace, isSource: true)
                    Text(exercise.repText + (exercise.isBodyweight ? " · bodyweight" : ""))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if exercise.alternative != nil {
                    Button {
                        workout.swap(exercise: exercise.id)
                    } label: {
                        Label("Swap", systemImage: "arrow.triangle.2.circlepath")
                            .symbolEffect(.rotate, value: exercise.usingAlternative)
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .accessibilityHint("Switch to \(exercise.usingAlternative ? exercise.primaryName : exercise.alternative ?? "")")
                }
            }
            if exercise.alternative != nil {
                Text(exercise.usingAlternative ? "Instead of \(exercise.primaryName)" : "Alternative: \(exercise.alternative ?? "")")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .contentTransition(.opacity)
            }
            if exercise.suggestIncrease || exercise.stalled {
                HStack(spacing: 8) {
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
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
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
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("SET").frame(width: 28)
                Text("LAST").frame(width: 66, alignment: .leading)
                Text(exercise.isBodyweight ? "± KG" : "KG").frame(maxWidth: .infinity)
                Text("REPS").frame(maxWidth: .infinity)
                Image(systemName: "checkmark").frame(width: 52)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)

            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                SetRow(exercise: exercise, set: set, index: index)
                    .contextMenu {
                        if exercise.sets.count > 1 {
                            Button("Remove set", systemImage: "minus.circle", role: .destructive) {
                                workout.removeSet(exercise: exercise.id, set: set.id)
                            }
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Button {
                workout.addSet(exercise: exercise.id)
            } label: {
                Label("Add set", systemImage: "plus")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderless)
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
        guard let p = set.previous else { return "—" }
        return Format.set(p, bodyweight: exercise.isBodyweight)
    }

    var body: some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .numeral(.headline)
                .foregroundStyle(set.done ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            Text(previousText)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(width: 66, alignment: .leading)
                .accessibilityLabel("Last time \(previousText)")

            if exercise.isBodyweight {
                BodyweightLoadField(exercise: exercise, set: set)
            } else {
                NumberField(value: set.weight, accessibilityLabel: "Weight, set \(index + 1)") {
                    workout.setWeight($0, exercise: exercise.id, set: set.id)
                }
            }

            NumberField(value: Double(set.reps), integer: true, accessibilityLabel: "Reps, set \(index + 1)") {
                workout.setReps(Int($0), exercise: exercise.id, set: set.id)
            }

            Button {
                hideKeyboard()
                workout.toggle(exercise: exercise.id, set: set.id)
            } label: {
                Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(set.done ? Color.accentColor : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: set.done)
                    .frame(width: 52, height: 52)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.done ? "Set \(index + 1) done" : "Complete set \(index + 1)")
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(set.done ? Color.accentColor.opacity(0.12) : Color.clear,
                    in: .rect(cornerRadius: 16, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if set.isPR {
                Badge(text: "PR", symbol: "trophy.fill", tint: .yellow)
                    .offset(x: 4, y: -12)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .overlay {
            ParticleBurst(trigger: workout.lastPRSetID == set.id ? workout.prTick : 0)
                .frame(width: 260, height: 160)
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
                    .frame(width: 30, height: 52)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .foregroundStyle(isAssist ? Color.orange : Color.accentColor)
            .accessibilityLabel(isAssist ? "Assist weight. Tap for added weight" : "Added weight. Tap for assist weight")
            NumberField(value: abs(set.weight), accessibilityLabel: isAssist ? "Assist kilograms" : "Added kilograms") { value in
                workout.setWeight(isAssist ? -abs(value) : abs(value), exercise: exercise.id, set: set.id)
            }
        }
    }
}
