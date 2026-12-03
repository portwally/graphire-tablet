import CoreGraphics

// Run with: swiftc Sources/PuckMotion.swift Tests/PuckMotionTests.swift -o /tmp/test-puck && /tmp/test-puck
@main
enum PuckMotionTests {
    static func main() {
        var puck = PuckMotion()
        let rest = CGPoint(x: 6200, y: 4900)
        let noise = [0, -2, 5, -4, 1, 3, -6, 4, 0]
        for jitter in noise {
            let raw = CGPoint(x: rest.x + CGFloat(jitter), y: rest.y - CGFloat(jitter))
            precondition(puck.delta(for: raw, resolution: 80, scale: 1.8,
                                    jitterLevel: PuckMotion.defaultJitterLevel) == .zero,
                         "A resting puck must stay silent, even at maximum speed")
        }

        // The same stroke should cover the same distance whether sent one count
        // at a time or in a single report, including at sub-point pointer speeds.
        for scale in [0.0375, 0.15, 0.6, 1.8] {
            let slow = travel(stride: 1, scale: scale)
            let fast = travel(stride: 480, scale: scale)
            precondition(slow > 0 && abs(slow - fast) <= 1, "Slow motion lost distance")
        }
        precondition(abs(travel(stride: 10, scale: 1.8) - 3 * travel(stride: 10, scale: 0.6)) <= 3,
                     "Top speed should be three times the previous maximum")

        puck = PuckMotion()
        precondition(puck.delta(for: .zero, resolution: 80, scale: 1.8, jitterLevel: 3) == .zero,
                     "First sample after set-down must only establish position")

        // Check physical thresholds at different tablet resolutions, including raw tracking.
        for resolution in [40.0, 80.0, 100.0] {
            for level in PuckMotion.jitterLevels {
                var motion = PuckMotion()
                _ = motion.delta(for: .zero, resolution: resolution, scale: 1, jitterLevel: level)
                let margin = 0.025 * Double(level) * resolution
                let point = CGPoint(x: margin + 2, y: -margin - 4)
                precondition(motion.delta(for: point, resolution: resolution, scale: 1,
                                          jitterLevel: level) == CGVector(dx: 2, dy: -4))
            }
        }
        let moved = CGPoint(x: 100, y: 50)
        _ = puck.delta(for: moved, resolution: 80, scale: 1.8, jitterLevel: 3)
        precondition(puck.delta(for: moved, resolution: 80, scale: 1, jitterLevel: 0) == .zero,
                     "Changing the filter while resting must not move the shared pointer")
        precondition(puck.delta(for: CGPoint(x: 101, y: 49), resolution: 80, scale: 1,
                                jitterLevel: 0) == CGVector(dx: 1, dy: -1))

        print("Puck motion checks passed")
    }

    static func travel(stride step: Int, scale: Double) -> CGFloat {
        var puck = PuckMotion()
        var total: CGFloat = 0
        for x in stride(from: 0, through: 480, by: step) {
            total += puck.delta(for: CGPoint(x: x, y: 0), resolution: 80, scale: scale,
                                jitterLevel: PuckMotion.defaultJitterLevel).dx
        }
        return total
    }
}
