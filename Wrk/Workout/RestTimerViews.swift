import SwiftUI

/// Circular rest ring. The ring sweeps smoothly; the digits roll with a numeric content transition.
struct RestRing: View {
    let timer: RestTimer
    var lineWidth: CGFloat = 10
    var showsDigits = true
    var digitsStyle: Font.TextStyle = .largeTitle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: lineWidth)
            // Only the arc redraws every frame; the digits update once a second.
            TimelineView(.animation(minimumInterval: reduceMotion ? 1 : nil, paused: !timer.isRunning)) { context in
                let progress = timer.isRunning ? timer.remaining(at: context.date) / timer.total : 0
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.wrk, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if showsDigits {
                RestDigits(timer: timer, style: digitsStyle)
                    .minimumScaleFactor(0.5)
                    .padding(lineWidth * 1.6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rest timer")
        .accessibilityValue(Format.duration(timer.remaining()))
    }
}

/// Floating Liquid Glass bar for the one-column (folded) layout: rest timer, adjust, skip.
struct RestPill: View {
    let timer: RestTimer
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 12) {
                RestRing(timer: timer, lineWidth: 5, showsDigits: false)
                    .frame(width: 34, height: 34)
                    .matchedGeometryEffect(id: "rest-ring", in: namespace)
                VStack(alignment: .leading, spacing: 0) {
                    RestDigits(timer: timer, style: .title3)
                    Text(timer.nextSet).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .glassEffect(.regular, in: .capsule)

            RestAdjustButtons(timer: timer, size: 48)
        }
    }
}

/// Remaining rest as rolling digits, updated once a second.
struct RestDigits: View {
    let timer: RestTimer
    var style: Font.TextStyle = .title3

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let s = Int(timer.remaining(at: ctx.date).rounded(.up))
            Text(Format.duration(TimeInterval(s)))
                .numeral(style)
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy, value: s)
        }
    }
}

struct RestAdjustButtons: View {
    let timer: RestTimer
    var size: CGFloat = 56

    var body: some View {
        HStack(spacing: 8) {
            circle(label: Text("−15").numeral(.subheadline), a11y: "Remove 15 seconds") { timer.add(-15) }
            circle(label: Text("+15").numeral(.subheadline), a11y: "Add 15 seconds") { timer.add(15) }
            circle(label: Image(systemName: "forward.end.fill").font(.subheadline), a11y: "Skip rest") { timer.skip() }
        }
    }

    private func circle<L: View>(label: L, a11y: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label
                .frame(width: size, height: size)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(a11y)
    }
}

/// Large rest panel for the unfolded and standing layouts.
struct RestPanel: View {
    let timer: RestTimer
    let namespace: Namespace.ID
    var ringSize: CGFloat = 220

    var body: some View {
        VStack(spacing: 18) {
            if timer.isRunning {
                RestRing(timer: timer, lineWidth: 14)
                    .frame(width: ringSize, height: ringSize)
                    .matchedGeometryEffect(id: "rest-ring", in: namespace)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                Text(timer.nextSet.isEmpty ? " " : "Next · \(timer.nextSet)")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                RestAdjustButtons(timer: timer)
            } else {
                ZStack {
                    Circle().stroke(.quaternary, lineWidth: 14)
                    VStack(spacing: 4) {
                        Image(systemName: "timer").font(.title).foregroundStyle(.secondary)
                        Text(Format.duration(Pref.restDuration)).numeral(.title2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: ringSize * 0.8, height: ringSize * 0.8)
                .transition(.opacity)
                Text("Check a set to start rest").font(.subheadline).foregroundStyle(.tertiary)
            }
        }
        .wrkAnimation(value: timer.isRunning)
    }
}
