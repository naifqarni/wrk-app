import SwiftUI

/// The exercise "illustration": its figure on a soft accent tile with concentric rings.
struct ExerciseArt: View {
    let name: String
    var size: CGFloat = 96

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let info = ExerciseCatalog.info(for: name)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(LinearGradient(colors: [Color.wrk.opacity(0.34), Color.wrk.opacity(0.08)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .stroke(Color.wrk.opacity(0.10 - Double(i) * 0.025), lineWidth: 1)
                    .frame(width: size * (0.55 + CGFloat(i) * 0.28))
            }
            Image(systemName: info.symbol)
                .font(.system(size: size * 0.46, weight: .regular))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.wrk)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? "" : name)
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.wrk.opacity(0.25), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Small rounded chips for target muscles and equipment.
struct MuscleChips: View {
    let info: ExerciseInfo

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(info.muscles, id: \.self) { m in
                Text(m)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .foregroundStyle(Color.wrk)
                    .background(Color.wrk.opacity(0.14), in: .capsule)
            }
            Text(info.equipment)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 9).padding(.vertical, 4)
                .foregroundStyle(.secondary)
                .background(.fill.tertiary, in: .capsule)
        }
    }
}

/// Wraps children onto new lines like text.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let s = view.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let s = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + s.width > bounds.maxX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}
