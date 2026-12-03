import Foundation

// swiftc Sources/{MouseCalibration,MouseJitterCalibration,PuckMotion,Settings,Displays}.swift Tests/MouseCalibrationTests.swift -o /tmp/test-calibration && /tmp/test-calibration
@main
enum MouseCalibrationTests {
    static func main() {
        var time: TimeInterval = 0
        var saves = [(rest: Int, cutoff: Int)]()
        let calibration = MouseCalibration(now: { time }) { rest, cutoff in
            saves.append((rest, cutoff))
        }

        func report(_ distance: Int, x: Int) {
            calibration.record(distance: distance, point: CGPoint(x: x, y: 1000))
        }
        func finishSweep() {
            time += 10
            calibration.updateTime()
            precondition(calibration.secondsRemaining == nil)
        }

        calibration.start()
        report(32, x: 100)
        report(35, x: 5000)
        report(25, x: 8000)
        time = 9.9
        calibration.updateTime()
        precondition(calibration.secondsRemaining == 1 && calibration.peakHeight == 7 && saves.isEmpty)
        time = 10
        report(60, x: 8000) // A late packet must finish the previous sweep without extending its peak.
        precondition(saves.count == 1 && saves[0].rest == 32 && saves[0].cutoff == 8)

        calibration.start()
        report(0, x: 100)
        report(0, x: 5000)
        finishSweep()
        precondition(saves.count == 2 && saves[1].cutoff == 1)

        calibration.start()
        finishSweep() // No reports.
        calibration.start()
        report(32, x: 100)
        report(34, x: 102)
        finishSweep() // Stationary jitter.
        calibration.start()
        report(0, x: 100)
        report(63, x: 5000)
        finishSweep() // No representable cutoff above 63.
        calibration.start()
        report(25, x: 100)
        report(27, x: 5000)
        calibration.interrupted()
        finishSweep()
        calibration.start()
        report(25, x: 100)
        report(26, x: 5000)
        calibration.cancel()
        finishSweep()
        precondition(saves.count == 2, "An unsuccessful sweep must keep the previous calibration")
        checkJitterCalibration()
        print("Mouse calibration checks passed")
    }

    static func checkJitterCalibration() {
        var time = 0.0
        var saves = [Int]()
        let calibration = MouseJitterCalibration(now: { time }) { saves.append($0) }
        func report(x: Int = 0, y: Int = 0, resolution: Double = 80) {
            calibration.record(point: CGPoint(x: x, y: y), resolution: resolution)
        }
        func startSampling() {
            calibration.start()
            report(x: 5000) // Ignore travel while letting go of the puck.
            time += 2
        }
        func finish() {
            time += 4
            calibration.updateTime()
            precondition(calibration.secondsRemaining == nil)
        }
        startSampling()
        report(x: 95, y: 300)
        time += 1
        report(x: 100, y: 313)
        time += 3
        report(y: 1000) // A packet arriving at the deadline cannot change the measured spread.
        precondition(saves == [4], "A 13-unit spread needs level 4 at 80 units/mm")

        startSampling()
        report()
        time += 2
        report()
        finish()
        precondition(saves == [4, 0], "Identical readings should select Off")

        startSampling()
        report(resolution: 40)
        time += 1
        report(x: 16, resolution: 40)
        finish()
        precondition(saves == [4, 0, 8], "The largest supported spread should fit exactly")

        startSampling()
        report()
        time += 2
        report(x: 33)
        finish() // Outside the supported range; likely moved during the measurement.
        startSampling()
        finish() // No samples.
        startSampling()
        report()
        time += 0.1
        report(x: 1)
        finish() // Too little time between samples.
        startSampling()
        report()
        time += 2
        report(x: 2)
        calibration.interrupted()
        finish()
        startSampling()
        calibration.cancel()
        finish()
        precondition(saves == [4, 0, 8], "Failed or cancelled measurements must keep the current level")
    }
}
