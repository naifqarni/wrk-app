import SwiftUI

/// Circular rest ring. The ring sweeps smoothly; the digits roll with a numeric content transition.
struct RestRing: View {
    let timer: RestTimer
    var lineWidth: CGFloat = 10
    var showsDigits = true
    var digitsStyle: Font.TextStyle = .largeTitle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : nil, paused: !timer.isRunning)) { context in
            let remaining = timer.remaining(at: context.date)
            let progress = timer.isRunning ? remaining / timer.total : 0
            let seconds = Int(remaining.rounded(.up))
            ZStack {
                Circle().stroke(.quaternary, lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.accentColor.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if showsDigits {
                    Text(Format.duration(TimeInterval(seconds)))
                        .numeral(digitsStyle)
                        .contentTransition(.numericText(countsDown: true))
                        .animation(reduceMotion ? nil : .snappy, value: seconds)
                        .minimumScaleFactor(0.5)
                        .padding(lineWidth * 1.6)
                }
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
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 12) {
                    RestRing(timer: timer, lineWidth: 5, showsDigits: false)
                        .frame(width: 34, height: 34)
                        .matchedGeometryEffect(id: "rest-ring", in: namespace)
                    VStack(alignment: .leading, spacing: 0) {
                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                            let s = Int(timer.remaining(at: ctx.date).rounded(.up))
                            Text(Format.duration(TimeInterval(s)))
                                .numeral(.title3)
                                .contentTransition(.numericText(countsDown: true))
                                .animation(.snappy, value: s)
                        }
                        Text(timer.nextSet).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .frame(height: 58)
                .glassEffect(.regular, in: .capsule)

                RestAdjustButtons(timer: timer, compact: true)
            }
        }
    }
}

struct RestAdjustButtons: View {
    let timer: RestTimer
    var compact = false

    var body: some View {
        HStack(spacing: 10) {
            Button { timer.add(-15) } label: {
                Text("−15").numeral(.headline).frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Remove 15 seconds")
            Button { timer.add(15) } label: {
                Text("+15").numeral(.headline).frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Add 15 seconds")
            Button { timer.skip() } label: {
                Image(systemName: "forward.end.fill").font(.headline).frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Skip rest")
        }
        .buttonStyle(.glass)
        .controlSize(compact ? .regular : .large)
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
