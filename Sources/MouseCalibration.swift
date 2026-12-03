import Combine
import Foundation

/// Drives the settings countdowns even when the mouse sends no reports.
final class CalibrationCountdown {
    private let now: () -> TimeInterval
    private var deadline: TimeInterval?
    private var timer: Timer?

    init(now: @escaping () -> TimeInterval) { self.now = now }

    var remaining: TimeInterval? { deadline.map { $0 - now() } }

    func start(seconds: Int, tick: @escaping () -> Void) {
        stop()
        deadline = now() + Double(seconds)
        let timer = Timer(timeInterval: 0.2, repeats: true) { _ in tick() }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        deadline = nil
    }

    deinit { stop() }
}

/// A ten-second surface sweep of the original Graphire mouse. Called on the main run loop.
final class MouseCalibration: ObservableObject {
    static let shared = MouseCalibration { rest, cutoff in
        let settings = Settings.shared
        settings.mouseRestingDistance = rest
        settings.mouseSurfacePeak = cutoff - 1
        settings.mouseLiftOffHeight = Double(cutoff)
    }

    @Published private(set) var secondsRemaining: Int?
    @Published private(set) var peakHeight: Int?
    @Published private(set) var message: String?

    private let countdown: CalibrationCountdown
    private let save: (Int, Int) -> Void
    private var first: (distance: Int, point: CGPoint)?
    private var moved = false

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         save: @escaping (Int, Int) -> Void) {
        countdown = CalibrationCountdown(now: now)
        self.save = save
    }

    func start() {
        cancel()
        secondsRemaining = 10
        countdown.start(seconds: 10) { [weak self] in self?.updateTime() }
    }

    func record(distance: Int, point: CGPoint) {
        guard let remaining = countdown.remaining else { return }
        guard remaining > 0 else { updateTime(); return }
        guard let first else {
            first = (distance, point)
            peakHeight = 0
            return
        }
        if !moved {
            // One millimetre of travel on the ET-0405-U distinguishes a sweep from idle jitter.
            moved = hypot(point.x - first.point.x, point.y - first.point.y) >= 80
        }
        let height = abs(distance - first.distance)
        if height > (peakHeight ?? 0) { peakHeight = height }
    }

    func updateTime() {
        guard let time = countdown.remaining else { return }
        let remaining = Int(ceil(time))
        if remaining > 0 {
            if secondsRemaining != remaining { secondsRemaining = remaining }
            return
        }

        guard let first, let peak = peakHeight, moved else {
            finish("Too little mouse movement. Try again and sweep across the tablet.")
            return
        }
        guard peak < 63 else {
            finish("The sweep reached the height limit. Keep the mouse flat and try again.")
            return
        }
        let cutoff = peak + 1
        save(first.distance, cutoff)
        finish("Highest reading was \(peak) / 63. Lift-off height set to \(cutoff) / 63.")
    }

    func cancel() { finish(nil) }

    func interrupted() {
        if secondsRemaining != nil { finish("Calibration interrupted. Keep the mouse on the tablet and try again.") }
    }

    private func finish(_ result: String?) {
        countdown.stop()
        first = nil
        moved = false
        secondsRemaining = nil
        peakHeight = nil
        message = result
    }
}
