import SwiftUI

enum Theme {
    static let corner: CGFloat = 24
    static let cardFill = Color(uiColor: .secondarySystemGroupedBackground)
    static let pagePadding: CGFloat = 20
}

extension Animation {
    /// The app's default spring: quick, slightly soft, interruptible.
    static let wrk = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static let wrkBouncy = Animation.spring(response: 0.38, dampingFraction: 0.62)
    /// Used in place of springs when Reduce Motion is on.
    static let wrkReduced = Animation.easeInOut(duration: 0.2)
}

/// Runs a state change with the app spring, or a short cross-fade when Reduce Motion is on.
@MainActor
func withWrkAnimation(_ reduceMotion: Bool, bouncy: Bool = false, _ body: () -> Void) {
    withAnimation(reduceMotion ? .wrkReduced : (bouncy ? .wrkBouncy : .wrk), body)
}

extension View {
    /// A rounded content card (content stays solid; Liquid Glass is kept for controls that float above it).
    func card(padding: CGFloat = 18) -> some View {
        self.padding(padding)
            .background(Theme.cardFill, in: .rect(cornerRadius: Theme.corner, style: .continuous))
    }

    /// Large rounded numerals for weights, reps and timers. Scales with Dynamic Type.
    func numeral(_ style: Font.TextStyle = .title, weight: Font.Weight = .semibold) -> some View {
        self.font(.system(style, design: .rounded, weight: weight))
            .monospacedDigit()
    }

    /// Spring for normal motion, cross-fade for Reduce Motion.
    func wrkAnimation<V: Equatable>(value: V) -> some View {
        modifier(WrkAnimationModifier(value: value))
    }
}

private struct WrkAnimationModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: V
    func body(content: Content) -> some View {
        content.animation(reduceMotion ? .wrkReduced : .wrk, value: value)
    }
}

/// Small capsule label, used for "PR", "Stalled" and suggestions.
struct Badge: View {
    let text: String
    let symbol: String
    var tint: Color = .accentColor

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .foregroundStyle(tint)
            .background(tint.opacity(0.16), in: .capsule)
    }
}

/// A big number with a small unit, animating when it changes.
struct StatNumber: View {
    let value: String
    var unit: String = ""
    var style: Font.TextStyle = .largeTitle

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value)
                .numeral(style)
                .contentTransition(.numericText())
            if !unit.isEmpty {
                Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
        }
    }
}
