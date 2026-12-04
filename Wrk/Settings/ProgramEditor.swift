import SwiftData
import SwiftUI

struct ProgramEditorView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ProgramDay.order) private var days: [ProgramDay]

    var body: some View {
        List {
            Section {
                ForEach(days) { day in
                    NavigationLink {
                        DayEditor(day: day)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.name).font(.headline)
                            Text("\(Schedule.weekdayName(day.weekday)) · \(day.exercises.count) exercises")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(days[i]) }
                    try? context.save()
                }
                .onMove { from, to in
                    var ordered = days
                    ordered.move(fromOffsets: from, toOffset: to)
                    for (i, d) in ordered.enumerated() { d.order = i }
                    try? context.save()
                }
            } footer: {
                Text("Today opens on the workout scheduled for the current weekday.")
            }
        }
        .navigationTitle("Program")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .bottomBar) {
                Button("Add workout", systemImage: "plus") {
                    let used = Set(days.map(\.weekday))
                    let free = (1...7).first { !used.contains($0) } ?? 0
                    let day = ProgramDay(name: "New workout", weekday: free, order: (days.last?.order ?? -1) + 1)
                    context.insert(day)
                    try? context.save()
                }
            }
        }
        .onDisappear {
            let scheduled = days.map(\.scheduled)
            Task { await Reminders.reschedule(days: scheduled) }
        }
    }
}

struct DayEditor: View {
    @Bindable var day: ProgramDay
    @Environment(\.modelContext) private var context

    var body: some View {
        Form {
            Section("Workout") {
                TextField("Name", text: $day.name)
                Picker("Day", selection: $day.weekday) {
                    Text("Any day").tag(0)
                    ForEach(1...7, id: \.self) { Text(Schedule.weekdayName($0)).tag($0) }
                }
            }
            Section("Exercises") {
                ForEach(day.sortedExercises) { ex in
                    NavigationLink {
                        ExerciseEditor(exercise: ex)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ex.name)
                            Text(ex.repText + (ex.alternative.map { " · alt: \($0)" } ?? ""))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let sorted = day.sortedExercises
                    for i in offsets { context.delete(sorted[i]) }
                    try? context.save()
                }
                .onMove { from, to in
                    var sorted = day.sortedExercises
                    sorted.move(fromOffsets: from, toOffset: to)
                    for (i, ex) in sorted.enumerated() { ex.order = i }
                    try? context.save()
                }
                Button("Add exercise", systemImage: "plus") {
                    let ex = ExerciseTemplate(name: "New exercise", sets: 3, repMin: 8, repMax: 12,
                                              order: (day.sortedExercises.last?.order ?? -1) + 1)
                    ex.day = day
                    context.insert(ex)
                    try? context.save()
                }
            }
        }
        .navigationTitle(day.name)
        .toolbar { EditButton() }
        .onDisappear { try? context.save() }
    }
}

struct ExerciseEditor: View {
    @Bindable var exercise: ExerciseTemplate
    @Environment(\.modelContext) private var context

    var body: some View {
        Form {
            Section("Exercise") {
                TextField("Name", text: $exercise.name)
                TextField("Alternative (optional)", text: Binding(
                    get: { exercise.alternative ?? "" },
                    set: { exercise.alternative = $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }))
            }
            Section("Sets and reps") {
                Stepper("Sets: \(exercise.sets)", value: $exercise.sets, in: 1...10)
                Toggle("Max reps (no range)", isOn: $exercise.toFailure)
                if !exercise.toFailure {
                    Stepper("Min reps: \(exercise.repMin)", value: $exercise.repMin, in: 1...max(1, exercise.repMax))
                    Stepper("Max reps: \(exercise.repMax)", value: $exercise.repMax, in: max(1, exercise.repMin)...50)
                }
            }
            Section {
                Toggle("Bodyweight", isOn: $exercise.isBodyweight)
            } footer: {
                Text("Bodyweight exercises log reps, with optional added or assist weight.")
            }
        }
        .navigationTitle(exercise.name)
        .onDisappear { try? context.save() }
    }
}
