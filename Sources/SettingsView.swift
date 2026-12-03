import AppKit
import ServiceManagement
import SwiftUI

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Log.write("login item \(on ? "register" : "unregister") failed: \(error)")
        }
    }
}

enum Privacy {
    static func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

struct PressureBar: View {
    var value: Double
    var threshold: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                Capsule().fill(Color.accentColor).frame(width: max(0, geo.size.width * value))
                Rectangle().fill(Color.red.opacity(0.8)).frame(width: 2)
                    .offset(x: geo.size.width * threshold - 1)
            }
        }
        .frame(width: 180, height: 8)
        .help("The filled bar shows pen pressure. The red mark shows where the tip starts to click.")
    }
}

private struct TabletIllustration: View {
    let name: String
    private static let images = NSCache<NSString, NSImage>()

    private var image: NSImage? {
        if let image = Self.images.object(forKey: name as NSString) { return image }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "DeviceArt"),
              let image = NSImage(contentsOf: url) else { return nil }
        Self.images.setObject(image, forKey: name as NSString)
        return image
    }

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName: "pencil.and.outline").font(.largeTitle).foregroundStyle(.secondary)
            }
        }
        .frame(width: 154, height: 94)
        .accessibilityHidden(true)
    }
}

private struct SettingWithInfo<Control: View>: View {
    let title: String
    let explanation: String
    let detail: String?
    let control: Control
    @State private var showingInfo = false

    init(_ title: String, _ explanation: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.explanation = explanation
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        LabeledContent {
            control.labelsHidden()
        } label: {
            VStack(alignment: .leading) {
                HStack(spacing: 4) {
                    Text(title)
                    Button {
                        showingInfo.toggle()
                    } label: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("About \(title)")
                    .help(explanation)
                    .popover(isPresented: $showingInfo) {
                        Text(explanation)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(12)
                            .frame(width: 260, alignment: .leading)
                            .onExitCommand { showingInfo = false }
                    }
                }
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
    }
}

struct SettingsView: View {
    static let preferredSize = CGSize(width: 540, height: 640)

    private enum Tab: String, CaseIterable {
        case general = "General"
        case pen = "Pen"
        case mouse = "Mouse"
    }

    @State private var tab: Tab = .general
    @ObservedObject var settings = Settings.shared
    @ObservedObject var state = TabletState.shared
    @ObservedObject private var calibration = MouseCalibration.shared
    @ObservedObject private var jitterCalibration = MouseJitterCalibration.shared
    @State private var showingJitterCalibration = false
    @State private var displays = Displays.all()
    @State private var openAtLogin = LoginItem.isEnabled

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    /// Pressure curve slider runs on a log scale: -1 (soft) ... 0 (linear) ... +1 (firm).
    private var curveBinding: Binding<Double> {
        Binding(get: { log2(settings.pressureCurve) / 1.5 },
                set: { settings.pressureCurve = pow(2, $0 * 1.5) })
    }

    private var liftOffHeight: Binding<Double> {
        Binding(get: { settings.mouseLiftOffHeight },
                set: { settings.mouseLiftOffHeight = $0.rounded() })
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Settings tabs", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .padding(.top, 12)

            Group {
                switch tab {
                case .general: generalTab
                case .pen: penTab
                case .mouse: mouseTab
                }
            }
            .scrollContentBackground(.hidden)
        }
        .frame(minWidth: 440, idealWidth: Self.preferredSize.width, maxWidth: .infinity,
               minHeight: 280, idealHeight: Self.preferredSize.height, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displays = Displays.all()
        }
        .onAppear { openAtLogin = LoginItem.isEnabled }
    }

    private var generalTab: some View {
        Form {
            Section {
                deviceSummary
                if !state.accessibilityGranted {
                    HStack {
                        Text("Accessibility permission needed")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Open Settings…") { Privacy.openAccessibility() }
                    }
                }
            }

            Section("Tablet") {
                Toggle("Left-handed (rotate tablet 180°)", isOn: $settings.leftHanded)
                if state.hasPad {
                    Picker("Left tablet button", selection: $settings.padBackButton) {
                        ForEach(PadAction.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Right tablet button", selection: $settings.padForwardButton) {
                        ForEach(PadAction.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Tablet wheel", selection: $settings.padWheel) {
                        ForEach(PadWheelAction.allCases) { Text($0.title).tag($0) }
                    }
                }
            }

            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { openAtLogin },
                    set: { LoginItem.set($0); openAtLogin = LoginItem.isEnabled }))
                HStack {
                    Spacer()
                    Button("Restore Defaults") {
                        calibration.cancel()
                        jitterCalibration.cancel()
                        settings.resetToDefaults()
                    }
                }
            } footer: {
                VStack(spacing: 2) {
                    Text("Graphire Tablet \(appVersion)")
                    Text("© 2026 Walter Tengler · MIT License")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
    }

    private var deviceSummary: some View {
        let model = state.connection == .connected ? state.connectedModel : nil
        return HStack(spacing: 20) {
            TabletIllustration(name: model?.illustrationName ?? "disconnected")
            VStack(alignment: .leading, spacing: 5) {
                switch state.connection {
                case .connected:
                    Text(model.map { "Wacom " + $0.name } ?? "Wacom tablet")
                        .font(.title2.weight(.semibold))
                    HStack(spacing: 6) {
                        Circle().fill(.green).frame(width: 7, height: 7).accessibilityHidden(true)
                        Text("Connected via USB")
                    }
                    Text(state.tool == "—" ? "No tool in range" : "Active tool · \(state.tool)")
                        .foregroundStyle(.secondary)
                    if model?.tested == false {
                        Text("Untested model").font(.caption).foregroundStyle(.secondary)
                    }
                case .searching:
                    Text("No device found").font(.title2.weight(.semibold))
                    Text("Connect your tablet via USB.").foregroundStyle(.secondary)
                case .failed(let reason):
                    Text("Connection failed").font(.title2.weight(.semibold))
                    Text(reason).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var penTab: some View {
        Form {
            Section("Tracking") {
                SettingWithInfo("Mode", "In Pen mode, each spot on the tablet maps to a spot on the screen. In Mouse mode, you can lift and reposition the pen to keep moving from the current pointer position.") {
                    Picker("Mode", selection: $settings.mode) {
                        ForEach(TrackingMode.allCases) { Text($0.title).tag($0) }
                    }
                }
                if settings.mode == .pen {
                    Picker("Screen", selection: $settings.displayUUID) {
                        ForEach(displays) { Text($0.name).tag($0.id) }
                        Text("All Displays").tag(Settings.allDisplays)
                    }
                    SettingWithInfo("Force proportions", "Matches the shape of the active tablet area to your screen so a circle you draw stays round. This can leave part of the tablet unused.") {
                        Toggle("Force proportions", isOn: $settings.forceProportions)
                            .toggleStyle(.switch)
                    }
                    SettingWithInfo("Smoothing", "Increase smoothing to steady a shaky pen stroke. Lower it if the pointer feels slow to follow your hand.") {
                        Slider(value: $settings.smoothing, in: 0...0.8) {
                            Text("Smoothing")
                        } minimumValueLabel: { Text("Off") } maximumValueLabel: { Text("Max") }
                    }
                }
            }

            Section("Pressure") {
                LabeledContent("Current pressure") {
                    PressureBar(value: state.pressure, threshold: settings.tipThreshold)
                }
                SettingWithInfo("Tip feel", "Sets how firmly you need to press before the pen tip clicks. The red mark on the pressure meter shows that threshold.") {
                    Slider(value: $settings.tipThreshold, in: 0...0.4) {
                        Text("Tip feel")
                    } minimumValueLabel: { Text("Soft") } maximumValueLabel: { Text("Firm") }
                }
                SettingWithInfo("Pressure curve", "Soft sends more pressure to your drawing app for a light stroke. Firm takes a heavier touch to produce the same effect.") {
                    Slider(value: curveBinding, in: -1...1) {
                        Text("Pressure curve")
                    } minimumValueLabel: { Text("Soft") } maximumValueLabel: { Text("Firm") }
                }
            }

            Section("Side Switch") {
                Picker("Upper button", selection: $settings.upperButton) {
                    ForEach(ButtonAction.allCases) { Text($0.title).tag($0) }
                }
                Picker("Lower button", selection: $settings.lowerButton) {
                    ForEach(ButtonAction.allCases) { Text($0.title).tag($0) }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var mouseTab: some View {
        Form {
            Section("Tracking") {
                SettingWithInfo("Speed", "Sets how far the pointer travels when you move the cordless mouse. It also sets the pen speed in Mouse (relative) mode.") {
                    Slider(value: $settings.mouseSpeed, in: 0.25...12) {
                        Text("Speed")
                    } minimumValueLabel: { Text("Slow") } maximumValueLabel: { Text("Fast") }
                }
                SettingWithInfo("Jitter reduction", "Reduce pointer movement while the mouse is resting. Choose a lower level for finer movements, or Off to track every movement.") {
                    HStack {
                        Picker("Jitter reduction", selection: $settings.mouseJitterThreshold) {
                            ForEach(PuckMotion.jitterLevels, id: \.self) { level in
                                Text(level == 0 ? "Off" : "\(level)").tag(level)
                            }
                        }
                        .fixedSize()
                        .disabled(jitterCalibration.secondsRemaining != nil)
                        Button("Calibrate…") { showingJitterCalibration = true }
                            .accessibilityLabel("Calibrate jitter reduction")
                            .disabled(state.connection != .connected || calibration.secondsRemaining != nil)
                            .popover(isPresented: $showingJitterCalibration) { jitterCalibrationPopover }
                    }
                }
            }

            Section("Scroll wheel") {
                SettingWithInfo("Lines per notch", "Choose how far one notch of the cordless mouse wheel scrolls. Apps can interpret a line differently.") {
                    Picker("Lines per notch", selection: $settings.mouseScrollLines) {
                        ForEach(Settings.mouseScrollLineRange, id: \.self) { lines in
                            Text("\(lines)").tag(lines)
                        }
                    }
                }
                Picker("Wheel click", selection: $settings.mouseWheelButton) {
                    ForEach(ButtonAction.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Reverse scroll direction", isOn: $settings.mouseScrollReversed)
            }

            Section {
                if state.supportsMouseLiftOff {
                    Toggle("Stop tracking when lifted", isOn: $settings.mouseLiftOffEnabled)
                    if settings.mouseLiftOffEnabled { liftOffControls }
                } else {
                    Text("Connect a Graphire ET-0405-U to adjust lift-off height.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Lift-off")
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var liftOffControls: some View {
        SettingWithInfo("Lift-off height", "Zero is the calibrated resting height. Lower this setting to stop tracking with a smaller lift, or raise it if tracking stops while the mouse is flat.",
                        detail: "\(Int(settings.mouseLiftOffHeight)) / 63") {
            Slider(value: liftOffHeight, in: 1...63) {
                Text("Lift-off height")
            } minimumValueLabel: { Text("Lower") } maximumValueLabel: { Text("Higher") }
            .accessibilityValue("\(Int(settings.mouseLiftOffHeight)) out of 63")
            .disabled(calibration.secondsRemaining != nil)
        }

        if let seconds = calibration.secondsRemaining {
            HStack {
                VStack(alignment: .leading) {
                    Text("Calibrating · \(seconds) s left").monospacedDigit()
                    Text("Keep the mouse flat and sweep the whole tablet.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let peak = calibration.peakHeight {
                    Text("Highest reading \(peak) / 63").foregroundStyle(.secondary).monospacedDigit()
                }
                Button("Cancel") { calibration.cancel() }
            }
        } else {
            if let rest = settings.mouseRestingDistance {
                LabeledContent("Height above tablet") {
                    if let distance = state.mouseDistance {
                        let height = abs(distance - rest)
                        Text("\(height) / 63")
                            .monospacedDigit()
                            .accessibilityLabel("\(height) out of 63")
                    } else {
                        Text("Mouse out of range").foregroundStyle(.secondary)
                    }
                }
            }
            HStack {
                Text("For lift-off calibration, sweep the whole tablet with the mouse flat for 10 seconds.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(settings.mouseRestingDistance == nil ? "Calibrate" : "Recalibrate") {
                    calibration.start()
                }
                .disabled(jitterCalibration.secondsRemaining != nil)
                .help("Sets lift-off height one step above the highest reading during the sweep.")
            }
            if let message = calibration.message {
                Text(message).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var jitterCalibrationPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Calibrate jitter reduction").font(.headline)
            Text("Press Start, then let go of the mouse. After \(MouseJitterCalibration.settlingSeconds) seconds, calibration measures how much the mouse moves at rest for \(MouseJitterCalibration.samplingSeconds) seconds.")
                .fixedSize(horizontal: false, vertical: true)
            if let seconds = jitterCalibration.secondsRemaining {
                HStack {
                    Text("\(seconds) s remaining").monospacedDigit()
                    Spacer()
                    Button("Cancel") { jitterCalibration.cancel() }
                }
            } else {
                if let message = jitterCalibration.message {
                    Text(message).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Button("Close") { showingJitterCalibration = false }
                    Button("Start") { jitterCalibration.start() }
                        .disabled(state.connection != .connected || calibration.secondsRemaining != nil)
                }
            }
        }
        .padding()
        .frame(width: 300)
        .onExitCommand { showingJitterCalibration = false }
        .onDisappear {
            if jitterCalibration.secondsRemaining != nil { jitterCalibration.cancel() }
        }
    }
}
