import SwiftUI
import UIKit

/// The accent colours you can pick in Settings. Each has a dark-mode and a light-mode shade.
enum AccentChoice: String, CaseIterable, Identifiable {
    case volt, blue, teal, purple, pink, red, orange, yellow

    static let storageKey = "accent"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .volt: "Volt"
        case .blue: "Blue"
        case .teal: "Teal"
        case .purple: "Purple"
        case .pink: "Pink"
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        }
    }

    private var shades: (dark: (Double, Double, Double), light: (Double, Double, Double)) {
        switch self {
        case .volt: ((0.776, 0.957, 0.294), (0.345, 0.545, 0.0))
        case .blue: ((0.29, 0.62, 1.0), (0.0, 0.44, 0.9))
        case .teal: ((0.33, 0.86, 0.80), (0.0, 0.52, 0.52))
        case .purple: ((0.70, 0.54, 1.0), (0.48, 0.30, 0.88))
        case .pink: ((1.0, 0.45, 0.64), (0.86, 0.18, 0.44))
        case .red: ((1.0, 0.38, 0.36), (0.84, 0.14, 0.14))
        case .orange: ((1.0, 0.60, 0.22), (0.86, 0.40, 0.0))
        case .yellow: ((1.0, 0.85, 0.24), (0.70, 0.52, 0.0))
        }
    }

    private static func ui(_ c: (Double, Double, Double)) -> UIColor {
        UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
    }

    /// Adapts to light and dark mode.
    var uiColor: UIColor {
        let s = shades
        return UIColor { traits in
            Self.ui(traits.userInterfaceStyle == .light ? s.light : s.dark)
        }
    }

    /// Text and icons drawn on top of the accent: black on bright shades, white on deep ones.
    var onUIColor: UIColor {
        let s = shades
        return UIColor { traits in
            let c = traits.userInterfaceStyle == .light ? s.light : s.dark
            let luminance = 0.2126 * c.0 + 0.7152 * c.1 + 0.0722 * c.2
            return luminance > 0.55 ? .black : .white
        }
    }

    var color: Color { Color(uiColor: uiColor) }
    var onColor: Color { Color(uiColor: onUIColor) }

    static var current: AccentChoice {
        AccentChoice(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .volt
    }
}

extension Color {
    /// The chosen accent colour (Settings → Appearance). The root view rebuilds when it changes.
    static var wrk: Color { AccentChoice.current.color }
    /// Text or icons placed on the accent colour.
    static var onWrk: Color { AccentChoice.current.onColor }
    /// The original volt green, still used by the app icon.
    static let volt = AccentChoice.volt.color
}
