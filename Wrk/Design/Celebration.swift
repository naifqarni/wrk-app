import SwiftUI

/// A short particle burst for personal records. Draws nothing when Reduce Motion is on.
struct ParticleBurst: View {
    var trigger: Int
    var colors: [Color] = [.accentColor, .white, .accentColor.opacity(0.7), .yellow]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: Date?
    @State private var particles: [Particle] = []

    private struct Particle {
        var angle: Double
        var speed: Double
        var size: Double
        var spin: Double
        var color: Int
    }

    private let lifetime: TimeInterval = 1.1

    var body: some View {
        TimelineView(.animation(paused: startedAt == nil)) { context in
            Canvas { gc, size in
                guard let startedAt else { return }
                let t = context.date.timeIntervalSince(startedAt)
                guard t < lifetime else { return }
                let progress = t / lifetime
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for p in particles {
                    // Ease-out travel with a little gravity.
                    let travel = p.speed * (1 - pow(1 - progress, 3))
                    let x = center.x + cos(p.angle) * travel
                    let y = center.y + sin(p.angle) * travel + 60 * progress * progress
                    let rect = CGRect(x: x - p.size / 2, y: y - p.size / 2, width: p.size, height: p.size * 0.6)
                    var shape = gc
                    shape.opacity = 1 - progress
                    shape.translateBy(x: rect.midX, y: rect.midY)
                    shape.rotate(by: .radians(p.spin * progress * 6))
                    shape.fill(Path(roundedRect: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height), cornerRadius: 1.5),
                               with: .color(colors[p.color % colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { old, new in if new > old { fire() } }
    }

    private func fire() {
        guard !reduceMotion else { return }
        particles = (0..<36).map { _ in
            Particle(angle: .random(in: 0..<(2 * .pi)), speed: .random(in: 50...150),
                     size: .random(in: 5...9), spin: .random(in: -1...1), color: .random(in: 0..<4))
        }
        startedAt = .now
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(lifetime + 0.05))
            startedAt = nil
        }
    }
}
