import AppKit
import AVFoundation
import SwiftUI
import GlowCastCore

/// Reads how loud the mic is while the popover is open. It uses only the level that
/// AVFoundation reports; no sound is stored or looked at.
@MainActor
final class MicLevelMonitor: ObservableObject {
    @Published private(set) var access = AVCaptureDevice.authorizationStatus(for: .audio)
    @Published private(set) var meter = LevelMeter()

    private let capture = LevelCapture()
    private var visibleDevice: String?

    /// Pass the mic's Core Audio UID while the meter is on screen, nil when it is not.
    func show(deviceUID: String?) {
        access = AVCaptureDevice.authorizationStatus(for: .audio)
        visibleDevice = deviceUID
        guard let deviceUID, access == .authorized else {
            capture.stop()
            meter = LevelMeter()
            return
        }
        capture.start(deviceUID: deviceUID) { [weak self] peak in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, self.visibleDevice != nil else { return }
                    self.meter.update(peak: Double(peak), at: ProcessInfo.processInfo.systemUptime)
                }
            }
        }
    }

    /// Asks for microphone permission, or opens System Settings if it was refused before.
    func requestAccess() {
        guard access == .notDetermined else {
            NSWorkspace.shared.open(URL(string:
                "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            return
        }
        AVCaptureDevice.requestAccess(for: .audio) { @Sendable _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self.show(deviceUID: self.visibleDevice) }
            }
        }
    }
}

/// Owns the capture session. Everything runs on its private queue.
private final class LevelCapture: @unchecked Sendable {
    private let queue = DispatchQueue(label: "glowcast.level")
    private var session: AVCaptureSession?
    private var timer: DispatchSourceTimer?

    func start(deviceUID: String, onPeak: @escaping @Sendable (Float) -> Void) {
        queue.async { [self] in
            guard session == nil else { return }
            guard let device = AVCaptureDevice(uniqueID: deviceUID),
                  let input = try? AVCaptureDeviceInput(device: device) else {
                NSLog("GlowCast: can't read the mic level")
                return
            }
            let new = AVCaptureSession()
            let output = AVCaptureAudioDataOutput()
            guard new.canAddInput(input), new.canAddOutput(output) else { return }
            new.addInput(input)
            new.addOutput(output)
            new.startRunning()
            session = new

            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now(), repeating: 0.05)
            t.setEventHandler {
                let levels = output.connections.flatMap(\.audioChannels).map(\.peakHoldLevel)
                if let peak = levels.max() { onPeak(peak) }
            }
            t.resume()
            timer = t
        }
    }

    func stop() {
        queue.async { [self] in
            timer?.cancel()
            timer = nil
            session?.stopRunning()
            session = nil
        }
    }
}

/// Reports whether its window is on screen. SwiftUI's onAppear isn't dependable for this
/// in a menu bar popover, which can keep its content alive while closed.
struct WindowVisibility: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> Probe { Probe(onChange: onChange) }
    func updateNSView(_ view: Probe, context: Context) { view.onChange = onChange }
    static func dismantleNSView(_ view: Probe, coordinator: ()) { view.report(false) }

    final class Probe: NSView {
        var onChange: (Bool) -> Void
        private var last = false

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }
        required init?(coder: NSCoder) { fatalError("not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                    name: NSWindow.didChangeOcclusionStateNotification, object: window)
            }
            occlusionChanged()
        }

        @objc private func occlusionChanged() {
            report(window?.occlusionState.contains(.visible) ?? false)
        }

        func report(_ visible: Bool) {
            guard visible != last else { return }
            last = visible
            // Later, because SwiftUI may be in the middle of an update.
            DispatchQueue.main.async { [onChange] in onChange(visible) }
        }
    }
}
