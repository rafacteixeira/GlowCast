import Foundation
import IOKit.hid
import GlowCastCore

/// Listens for the QuadCast S's pickup knob and tap-to-mute. Values stay nil until the
/// mic reports a change, and go back to nil when it is unplugged.
@MainActor
final class MicStatusMonitor: ObservableObject {
    @Published private(set) var pattern: PickupPattern?
    @Published private(set) var tapMuted: Bool?

    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

    func start() {
        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: QuadCastSProtocol.vendorID,
            kIOHIDProductIDKey as String: QuadCastSProtocol.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputReportCallback(manager, { ctx, _, _, _, _, bytes, length in
            let report = Array(UnsafeBufferPointer(start: bytes, count: length))
            MainActor.assumeIsolated {
                Unmanaged<MicStatusMonitor>.fromOpaque(ctx!).takeUnretainedValue().handle(report)
            }
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, _ in
            MainActor.assumeIsolated {
                let monitor = Unmanaged<MicStatusMonitor>.fromOpaque(ctx!).takeUnretainedValue()
                monitor.pattern = nil
                monitor.tapMuted = nil
            }
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        if result != kIOReturnSuccess {
            NSLog("GlowCast: can't listen to the QuadCast S: 0x%08x", UInt32(bitPattern: result))
        }
    }

    private func handle(_ report: [UInt8]) {
        switch QuadCastSStatusEvent(report: report) {
        case .pattern(let p): pattern = p
        case .tapMute(let muted): tapMuted = muted
        case nil: break
        }
    }
}
