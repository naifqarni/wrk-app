import SwiftData
import SwiftUI

struct ProgressScreen: View {
    enum Section: String, CaseIterable, Identifiable {
        case lifts = "Lifts", body = "Body", photos = "Photos", history = "History"
        var id: String { rawValue }
    }

    @State private var section: Section = .lifts
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
            AdaptiveSplit(leadingFraction: 0.56) {
                ScrollView {
                    VStack(spacing: 16) {
                        Picker("Section", selection: $section.animation(.wrk)) {
                            ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.large)

                        switch section {
                        case .lifts: LiftChartSection()
                        case .body:
                            BodyWeightSection()
                            WaistSection()
                        case .photos: PhotosSection()
                        case .history: HistorySection(zoom: zoom)
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.bottom, 24)
                }
            } primary: {
                // Unfolded: charts on one side…
                ScrollView {
                    VStack(spacing: 16) {
                        LiftChartSection()
                        BodyWeightSection()
                        WaistSection()
                        PhotosSection()
                    }
                    .padding(Theme.pagePadding)
                }
            } secondary: {
                // …history beside them.
                ScrollView {
                    HistorySection(zoom: zoom)
                        .padding(Theme.pagePadding)
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Progress")
            .navigationDestination(for: WorkoutSession.self) { session in
                SessionDetailView(session: session)
                    .navigationTransition(.zoom(sourceID: session.id, in: zoom))
            }
        }
    }
}

/// Title row used by every progress card.
struct CardTitle<Trailing: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack {
            Label(title, systemImage: symbol).font(.headline)
            Spacer()
            trailing()
        }
    }
}

extension CardTitle where Trailing == EmptyView {
    init(title: String, symbol: String) {
        self.init(title: title, symbol: symbol) { EmptyView() }
    }
}
