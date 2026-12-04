import SwiftUI

/// How a two-part screen should be arranged on iPhone Duo and other iPhones.
enum Posture: Equatable {
    /// Folded (outer display) or any compact width: one column.
    case single
    /// Unfolded and flat, or held like a book: panes side by side. `gap` is the hinge width when it's partially open.
    case sideBySide(leadingWidth: CGFloat, gap: CGFloat)
    /// Half-folded like a laptop (standing): top half and bottom half.
    case stacked(topHeight: CGFloat, gap: CGFloat)

    var kind: Int {
        switch self {
        case .single: 0
        case .sideBySide: 1
        case .stacked: 2
        }
    }
}

/// Testing hook: launch with `-posture stacked|side|single` to force a posture in screenshots and previews.
enum PostureOverride {
    static var forced: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-posture"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

enum PostureResolver {
    /// Reads the hinge as a reserved division region (iOS 27.1, iPhone Duo). A division is only active when the
    /// device is partially open; fully open it is inactive and the inner display is one flat regular-width canvas.
    static func resolve(_ proxy: GeometryProxy, horizontalSizeClass: UserInterfaceSizeClass?, leadingFraction: CGFloat = 0.42) -> Posture {
        let size = proxy.size
        switch PostureOverride.forced {
        case "stacked": return .stacked(topHeight: (size.height - 24) / 2, gap: 24)
        case "side": return .sideBySide(leadingWidth: size.width * leadingFraction, gap: 0)
        case "single": return .single
        default: break
        }
        if #available(iOS 27.1, *) {
            if let division = proxy.reservedRegions(kind: .division).first {
                let f = division.frame
                if f.width > f.height {
                    // Fold runs across the screen: standing / laptop posture.
                    return .stacked(topHeight: max(0, f.minY), gap: f.height)
                } else {
                    // Fold runs top to bottom: held like a book.
                    return .sideBySide(leadingWidth: max(0, f.minX), gap: f.width)
                }
            }
        }
        if horizontalSizeClass == .regular || size.width >= 700 {
            return .sideBySide(leadingWidth: (size.width * leadingFraction).rounded(), gap: 0)
        }
        return .single
    }
}

/// Lays out a leading/top and trailing/bottom pane around the fold, or a single column when compact.
/// Changes between postures animate with a spring; the panes' state lives outside, so nothing resets.
struct AdaptiveSplit<Single: View, Primary: View, Secondary: View>: View {
    var leadingFraction: CGFloat = 0.42
    @ViewBuilder var single: () -> Single
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        GeometryReader { proxy in
            let posture = PostureResolver.resolve(proxy, horizontalSizeClass: hSize, leadingFraction: leadingFraction)
            Group {
                switch posture {
                case .single:
                    single()
                case let .sideBySide(leadingWidth, gap):
                    HStack(spacing: 0) {
                        primary().frame(width: leadingWidth)
                        if gap > 0 { Color.clear.frame(width: gap) } else { Divider().opacity(0.4) }
                        secondary().frame(maxWidth: .infinity)
                    }
                case let .stacked(topHeight, gap):
                    VStack(spacing: 0) {
                        primary().frame(height: topHeight)
                        Color.clear.frame(height: gap)
                        secondary().frame(maxHeight: .infinity)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .wrkAnimation(value: posture.kind)
        }
    }
}
