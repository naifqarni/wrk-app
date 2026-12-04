import SwiftUI

/// The workout in progress. One column when folded, two panes when unfolded, top/bottom halves when standing.
struct WorkoutView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var ns

    @State private var confirmFinish = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Group {
                if let state = workout.state {
                    GeometryReader { proxy in
                        let posture = PostureResolver.resolve(proxy, horizontalSizeClass: hSize, leadingFraction: 0.38)
                        layout(for: posture, state: state)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .wrkAnimation(value: posture.kind)
                    }
                    .ignoresSafeArea(.keyboard)
                } else {
                    ContentUnavailableView("No workout", systemImage: "figure.strengthtraining.traditional")
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: workout.setCompletedTick)
        .sensoryFeedback(.success, trigger: workout.prTick)
        .sensoryFeedback(.impact(weight: .heavy), trigger: workout.timer.finishedCount)
        .sensoryFeedback(.selection, trigger: workout.state?.currentIndex)
        .confirmationDialog("Finish workout?", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Finish and save") {
                withWrkAnimation(reduceMotion) { _ = workout.finish() }
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("\(workout.completedSetCount) sets done.")
        }
        .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { workout.discard() }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("Nothing from this session will be saved.")
        }
    }

    // MARK: Layouts

    @ViewBuilder
    private func layout(for posture: Posture, state: ActiveWorkoutState) -> some View {
        switch posture {
        case .single:
            singleColumn(state)
        case let .sideBySide(leadingWidth, gap):
            HStack(spacing: 0) {
                ExerciseList(state: state, namespace: ns)
                    .frame(width: leadingWidth)
                if gap > 0 { Color.clear.frame(width: gap) }
                currentPane(state)
                    .frame(maxWidth: .infinity)
            }
        case let .stacked(topHeight, gap):
            VStack(spacing: 0) {
                standingTop(state)
                    .frame(height: topHeight)
                Color.clear.frame(height: gap)
                standingBottom(state)
                    .frame(maxHeight: .infinity)
            }
        }
    }

    /// Folded: one exercise at a time. Swipe sideways or tap the strip to move; rest timer floats within thumb reach.
    private func singleColumn(_ state: ActiveWorkoutState) -> some View {
        VStack(spacing: 0) {
            ExerciseStrip(state: state, namespace: ns)
            TabView(selection: Binding(get: { state.currentIndex }, set: { i in workout.select(i) })) {
                ForEach(Array(state.exercises.enumerated()), id: \.element.id) { index, ex in
                    ScrollView {
                        ExercisePage(exercise: ex, index: index, count: state.exercises.count, namespace: ns,
                                     next: state.exercises.indices.contains(index + 1) ? state.exercises[index + 1] : nil)
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                            .padding(.bottom, 110)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollIndicators(.hidden)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .safeAreaInset(edge: .bottom) {
            WorkoutBottomBar(state: state, namespace: ns)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }

    /// Unfolded, right pane: the exercise being logged, with the rest ring beside or below it.
    private func currentPane(_ state: ActiveWorkoutState) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                if let ex = workout.current {
                    ExerciseCard(exercise: ex, namespace: ns)
                        .id(ex.id)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                }
                RestPanel(timer: workout.timer, namespace: ns, ringSize: 200)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .padding(20)
            .wrkAnimation(value: state.currentIndex)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// Standing (half folded): timer and current exercise on the top half…
    private func standingTop(_ state: ActiveWorkoutState) -> some View {
        HStack(spacing: 24) {
            if let ex = workout.current {
                ExerciseArt(name: ex.name, size: 88)
            }
            VStack(alignment: .leading, spacing: 10) {
                ElapsedText(start: state.startedAt)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let ex = workout.current {
                    Text(ex.name)
                        .font(.largeTitle.weight(.bold))
                        .minimumScaleFactor(0.6)
                        .lineLimit(2)
                        .contentTransition(.opacity)
                    Text("Set \(min(ex.doneCount + 1, ex.sets.count)) of \(ex.sets.count) · \(ex.repText)")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RestPanel(timer: workout.timer, namespace: ns, ringSize: 150)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 12)
        .wrkAnimation(value: state.currentIndex)
    }

    /// …and logging controls on the bottom half.
    private func standingBottom(_ state: ActiveWorkoutState) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                if let ex = workout.current {
                    SetTable(exercise: ex)
                        .card(padding: 14)
                }
                HStack(spacing: 12) {
                    Button {
                        workout.select(max(0, state.currentIndex - 1))
                    } label: {
                        Label("Previous", systemImage: "chevron.left").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .disabled(state.currentIndex == 0)
                    Button {
                        workout.select(min(state.exercises.count - 1, state.currentIndex + 1))
                    } label: {
                        Label("Next", systemImage: "chevron.right").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .disabled(state.currentIndex >= state.exercises.count - 1)
                }
                .buttonStyle(.glass)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                hideKeyboard()
                workout.isPresented = false
            } label: {
                Image(systemName: "chevron.down")
            }
            .accessibilityLabel("Minimize workout")
        }
        ToolbarItem(placement: .principal) {
            if let state = workout.state {
                VStack(spacing: 0) {
                    Text(state.dayName).font(.headline)
                    ElapsedText(start: state.startedAt).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button("Discard workout", systemImage: "trash", role: .destructive) { confirmDiscard = true }
            } label: {
                Image(systemName: "ellipsis")
            }
            .accessibilityLabel("More")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                if workout.completedSetCount == 0 { confirmDiscard = true } else { confirmFinish = true }
            } label: {
                Text("Finish").fontWeight(.semibold).foregroundStyle(Color.onWrk)
            }
            .buttonStyle(.glassProminent)
            .tint(Color.wrk)
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { hideKeyboard() }.fontWeight(.semibold)
        }
    }
}

/// Unfolded, left pane: every exercise with its progress. Tap to log it on the right.
private struct ExerciseList: View {
    let state: ActiveWorkoutState
    let namespace: Namespace.ID
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                WorkoutHeader(state: state)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 8)
                ForEach(Array(state.exercises.enumerated()), id: \.element.id) { index, ex in
                    Button {
                        workout.select(index)
                    } label: {
                        HStack(spacing: 12) {
                            ExerciseArt(name: ex.name, size: 44)
                                .overlay(alignment: .bottomTrailing) {
                                    ProgressRing(done: ex.doneCount, total: ex.sets.count)
                                        .frame(width: 20, height: 20)
                                        .background(Circle().fill(Theme.cardFill).padding(-3))
                                        .offset(x: 5, y: 5)
                                }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name).font(.headline).lineLimit(2)
                                HStack(spacing: 6) {
                                    Text(ex.repText).font(.caption).foregroundStyle(.secondary)
                                    if ex.suggestIncrease { Image(systemName: "arrow.up.circle.fill").font(.caption).foregroundStyle(Color.wrk) }
                                    if ex.stalled { Image(systemName: "pause.circle.fill").font(.caption).foregroundStyle(.orange) }
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            if index == state.currentIndex {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color.wrk.opacity(0.14))
                                    .matchedGeometryEffect(id: "selection", in: namespace)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .wrkAnimation(value: state.currentIndex)
        }
    }
}

struct ProgressRing: View {
    let done: Int
    let total: Int

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 4)
            Circle()
                .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                .stroke(Color.wrk, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if done == total && total > 0 {
                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color.wrk)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Text("\(done)").font(.caption.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
            }
        }
        .wrkAnimation(value: done)
        .accessibilityLabel("\(done) of \(total) sets")
    }
}

private struct WorkoutHeader: View {
    let state: ActiveWorkoutState

    var body: some View {
        let done = state.exercises.reduce(0) { $0 + $1.doneCount }
        let total = state.exercises.reduce(0) { $0 + $1.sets.count }
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.dayName).font(.largeTitle.weight(.bold))
                ElapsedText(start: state.startedAt).font(.headline).foregroundStyle(.secondary)
            }
            Spacer()
            StatNumber(value: "\(done)/\(total)", unit: "sets", style: .title2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Workout clock that ticks once a second with a rolling digit transition.
struct ElapsedText: View {
    let start: Date

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { ctx in
            let seconds = Int(ctx.date.timeIntervalSince(start))
            Text(Format.duration(TimeInterval(max(0, seconds))))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: seconds)
        }
    }
}

/// Horizontal strip of the workout's exercises with progress; the current one is highlighted.
private struct ExerciseStrip: View {
    let state: ActiveWorkoutState
    let namespace: Namespace.ID
    @Environment(WorkoutController.self) private var workout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Array(state.exercises.enumerated()), id: \.element.id) { index, ex in
                        let selected = index == state.currentIndex
                        Button {
                            workout.select(index)
                        } label: {
                            HStack(spacing: 8) {
                                ProgressRing(done: ex.doneCount, total: ex.sets.count)
                                    .frame(width: 22, height: 22)
                                Text(ex.name)
                                    .font(.subheadline.weight(selected ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .foregroundStyle(selected ? Color.primary : Color.secondary)
                            .background {
                                if selected {
                                    Capsule().fill(Color.wrk.opacity(0.18))
                                        .matchedGeometryEffect(id: "strip-selection", in: namespace)
                                } else {
                                    Capsule().fill(Theme.rowFill)
                                }
                            }
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .id(ex.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .onChange(of: state.currentIndex, initial: true) { _, i in
                guard state.exercises.indices.contains(i) else { return }
                withWrkAnimation(reduceMotion) { reader.scrollTo(state.exercises[i].id, anchor: .center) }
            }
        }
        .wrkAnimation(value: state.currentIndex)
    }
}

/// Bottom bar of the folded layout: the rest timer while resting, otherwise progress and Finish.
private struct WorkoutBottomBar: View {
    let state: ActiveWorkoutState
    let namespace: Namespace.ID
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let done = state.exercises.reduce(0) { $0 + $1.doneCount }
        let total = max(1, state.exercises.reduce(0) { $0 + $1.sets.count })
        GlassEffectContainer(spacing: 10) {
            if workout.timer.isRunning {
                RestPill(timer: workout.timer, namespace: namespace)
                    .transition(.blurReplace)
            } else {
                HStack(spacing: 10) {
                    HStack(spacing: 12) {
                        ProgressRing(done: done, total: total)
                            .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(done) of \(total) sets")
                                .font(.headline.monospacedDigit())
                                .contentTransition(.numericText())
                            ElapsedText(start: state.startedAt).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 60)
                    .frame(maxWidth: .infinity)
                    .glassEffect(.regular, in: .capsule)

                }
                .transition(.blurReplace)
            }
        }
        .wrkAnimation(value: workout.timer.isRunning)
        .animation(.snappy, value: done)
    }
}
