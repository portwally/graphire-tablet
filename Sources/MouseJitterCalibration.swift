import Combine
import CoreGraphics
import Foundation

/// Measure resting X/Y noise before the motion filter or pointer speed is applied.
final class MouseJitterCalibration: ObservableObject {
    static let shared = MouseJitterCalibration { Settings.shared.mouseJitterThreshold = $0 }
    static let settlingSeconds = 2
    static let samplingSeconds = 4

    @Published private(set) var secondsRemaining: Int?
    @Published private(set) var message: String?

    private let countdown: CalibrationCountdown
    private let save: (Int) -> Void
    private var bounds = CGRect.null
    private var resolution = 0.0
    private var firstRemaining: TimeInterval?
    private var sampledOverOneSecond = false

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         save: @escaping (Int) -> Void) {
        countdown = CalibrationCountdown(now: now)
        self.save = save
    }

    func start() {
        cancel()
        let duration = Self.settlingSeconds + Self.samplingSeconds
        secondsRemaining = duration
        countdown.start(seconds: duration) { [weak self] in self?.updateTime() }
    }

    func record(point: CGPoint, resolution: Double) {
        guard let remaining = countdown.remaining else { return }
        guard remaining > 0 else { updateTime(); return }
        guard remaining <= Double(Self.samplingSeconds) else { return }
        self.resolution = resolution
        bounds = bounds.union(CGRect(origin: point, size: .zero))
        if let firstRemaining {
            sampledOverOneSecond = firstRemaining - remaining >= 1
        } else {
            firstRemaining = remaining
        }
    }

    func updateTime() {
        guard let time = countdown.remaining else { return }
        let seconds = Int(ceil(time))
        if seconds > 0 {
            if secondsRemaining != seconds { secondsRemaining = seconds }
            return
        }
        guard sampledOverOneSecond else {
            finish("Too few readings. Rest the mouse on the tablet and try again.")
            return
        }
        // The smallest band that covers the full spread on both axes stops repeat
        // movement between the measured extremes without hiding extra travel.
        let radius = max(bounds.width, bounds.height) / 2
        let level = Int(ceil(radius / PuckMotion.unitsPerJitterLevel(resolution: resolution)))
        guard PuckMotion.jitterLevels.contains(level) else {
            finish("The mouse moved too far. Let go of it and try again.")
            return
        }
        save(level)
        finish(level == 0 ? "No jitter measured. Jitter reduction is off."
                          : "Jitter reduction set to level \(level).")
    }

    func cancel() { finish(nil) }

    func interrupted() {
        if secondsRemaining != nil { finish("Measurement interrupted. Rest the mouse on the tablet and try again.") }
    }

    private func finish(_ result: String?) {
        countdown.stop()
        bounds = .null
        firstRemaining = nil
        sampledOverOneSecond = false
        secondsRemaining = nil
        message = result
    }
}
