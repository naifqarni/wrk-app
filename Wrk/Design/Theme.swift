import SwiftUI

enum Theme {
    static let corner: CGFloat = 24
    static let cardFill = Color(uiColor: .secondarySystemGroupedBackground)
    /// Set rows inside a card: one step lighter than the card in dark mode, a soft grey in light mode.
    static let rowFill = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.06) : UIColor(white: 0, alpha: 0.04)
    })
    static let pagePadding: CGFloat = 20
}

extension Animation {
    /// The app's default spring: quick, slightly soft, interruptible.
    static let wrk = Animation.spring(duration: 0.42, bounce: 0.12)
    static let wrkBouncy = Animation.spring(duration: 0.5, bounce: 0.32)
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

    /// Cards ease in as they scroll onto the screen (off with Reduce Motion).
    func scrollReveal() -> some View {
        modifier(ScrollRevealModifier())
    }

    /// Spring for normal motion, cross-fade for Reduce Motion.
    func wrkAnimation<V: Equatable>(value: V) -> some View {
        modifier(WrkAnimationModifier(value: value))
    }
}

private struct ScrollRevealModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.scrollTransition(.interactive, axis: .vertical) { view, phase in
            view
                .opacity(reduceMotion || phase.isIdentity ? 1 : 0.55)
                .scaleEffect(reduceMotion || phase.isIdentity ? 1 : 0.96)
                .blur(radius: reduceMotion || phase.isIdentity ? 0 : 1.5)
        }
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
    var tint: Color = .wrk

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
