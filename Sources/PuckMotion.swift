import CoreGraphics

/// Convert Graphire mouse coordinates to relative screen movement.
struct PuckMotion {
    static let jitterLevels = 0...8
    static let defaultJitterLevel = 3
    // One level adds 0.025 mm of tolerance on each side of the current position.
    static func unitsPerJitterLevel(resolution: Double) -> Double { resolution / 40 }

    private var anchor: CGPoint?
    private var remainder = CGVector.zero
    private var lastJitterLevel: Int?

    mutating func delta(for raw: CGPoint, resolution: Double, scale: Double, jitterLevel: Int) -> CGVector {
        guard let previous = anchor, jitterLevel == lastJitterLevel else {
            anchor = raw
            lastJitterLevel = jitterLevel
            remainder = .zero
            return .zero
        }

        // The stationary puck wanders by several tablet counts. Keep the anchor inside
        // a small band around each sample. Slow travel accumulates until it leaves the band.
        let margin = Double(jitterLevel) * Self.unitsPerJitterLevel(resolution: resolution)
        let next = CGPoint(x: min(max(previous.x, raw.x - margin), raw.x + margin),
                           y: min(max(previous.y, raw.y - margin), raw.y + margin))
        anchor = next

        // Keep sub-point movement even when the shared cursor is read back at whole points.
        let dx = (next.x - previous.x) * scale + remainder.dx
        let dy = (next.y - previous.y) * scale + remainder.dy
        let result = CGVector(dx: dx.rounded(.towardZero), dy: dy.rounded(.towardZero))
        remainder = CGVector(dx: dx - result.dx, dy: dy - result.dy)
        return result
    }
}
