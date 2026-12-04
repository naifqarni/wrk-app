import SwiftData
import SwiftUI

struct RootView: View {
    enum TabID: Hashable { case today, progress, protein, settings }

    @Environment(WorkoutController.self) private var workout
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @AppStorage(Pref.appearance) private var appearance = "dark"
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.volt.rawValue
    @State private var tab: TabID = RootView.initialTab
    @Namespace private var zoom

    var body: some View {
        @Bindable var workout = workout
        TabView(selection: $tab) {
            Tab("Today", systemImage: "figure.strengthtraining.traditional", value: TabID.today) {
                TodayView(zoom: zoom)
            }
            Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: TabID.progress) {
                ProgressScreen()
            }
            Tab("Protein", systemImage: "fork.knife", value: TabID.protein) {
                ProteinView()
            }
            Tab("Settings", systemImage: "gearshape", value: TabID.settings) {
                SettingsView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(Color.wrk)
        // Rebuild everything with the new accent when it changes (rare, from Settings).
        .id(accent)
        .preferredColorScheme(Self.scheme(appearance))
        .fullScreenCover(isPresented: $workout.isPresented) {
            Group {
                if let summary = workout.summary {
                    WorkoutSummaryView(summary: summary)
                        .transition(.blurReplace)
                } else {
                    WorkoutView()
                        .transition(.blurReplace)
                }
            }
            .wrkAnimation(value: workout.summary?.id)
            .navigationTransition(.zoom(sourceID: workout.state?.dayID ?? UUID(), in: zoom))
            .environment(workout)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { workout.timer.refresh() }
            if phase == .background { workout.flush() }
        }
        .confirmationDialog("A workout is in progress", isPresented: Binding(
            get: { workout.pendingStart != nil },
            set: { if !$0 { workout.pendingStart = nil } }), titleVisibility: .visible) {
            if let day = workout.pendingStart {
                Button("Resume \(workout.state?.dayName ?? "workout")") {
                    workout.pendingStart = nil
                    workout.isPresented = true
                }
                Button("Discard it and start \(day.name)", role: .destructive) {
                    workout.start(day, force: true)
                }
            }
            Button("Cancel", role: .cancel) { workout.pendingStart = nil }
        }
        .task {
            workout.configure(context: context)
            await UITestHooks.run(workout: workout)
        }
    }

    static func scheme(_ value: String) -> ColorScheme? {
        switch value {
        case "light": .light
        case "system": nil
        default: .dark
        }
    }

    private static var initialTab: TabID {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count else { return .today }
        switch args[i + 1] {
        case "progress": return .progress
        case "protein": return .protein
        case "settings": return .settings
        default: return .today
        }
    }
}

/// Launch arguments used by the screenshot tests. They do nothing in normal use.
enum UITestHooks {
    @MainActor
    static func run(workout: WorkoutController) async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-openWorkout"), i + 1 < args.count else { return }
        guard let context = workout.contextForTests else { return }
        let name = args[i + 1]
        let days = (try? context.fetch(FetchDescriptor<ProgramDay>())) ?? []
        guard let day = days.first(where: { $0.name == name }) else { return }
        workout.start(day)
        // Complete the first two sets so the timer, check marks and progress are visible.
        if let ex = workout.state?.exercises.first {
            for set in ex.sets.prefix(2) { workout.toggle(exercise: ex.id, set: set.id) }
        }
        if args.contains("-summary") {
            try? await Task.sleep(for: .milliseconds(300))
            workout.finish()
        }
    }
}
