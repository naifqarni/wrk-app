import SwiftUI
import UIKit

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// A big, easy-to-hit number field. Commits each valid edit; shows the bound value again when focus leaves.
struct NumberField: View {
    let value: Double
    var integer = false
    var placeholder = "0"
    /// Small unit label under the number ("kg", "reps").
    var unit: String? = nil
    var accessibilityLabel: String
    let onChange: (Double) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(integer ? .numberPad : .decimalPad)
            .focused($focused)
            .multilineTextAlignment(.center)
            .numeral(.title2)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.bottom, unit == nil ? 0 : 10)
            .frame(minWidth: 60, maxWidth: .infinity, minHeight: unit == nil ? 52 : 58)
            .background(.fill.tertiary, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay(alignment: .bottom) {
                if let unit {
                    Text(unit)
                        .font(.system(size: 10, weight: .semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.tertiary)
                        .padding(.bottom, 6)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.wrk.opacity(focused ? 0.9 : 0), lineWidth: 2)
            }
            .wrkAnimation(value: focused)
            .accessibilityLabel(accessibilityLabel)
            .onAppear { text = Self.display(value, integer: integer) }
            .onChange(of: value) { _, newValue in
                if !focused { text = Self.display(newValue, integer: integer) }
            }
            .onChange(of: text) { _, newText in
                if let parsed = Format.parse(newText) { onChange(integer ? parsed.rounded() : parsed) }
            }
            .onChange(of: focused) { _, isFocused in
                if isFocused {
                    // Select-all feel: clear a zero so typing starts fresh.
                    if Format.parse(text) == 0 { text = "" }
                } else {
                    text = Self.display(value, integer: integer)
                }
            }
    }

    static func display(_ v: Double, integer: Bool) -> String {
        integer ? String(Int(v.rounded())) : Format.kg(v)
    }
}
