import CoreAudio
import Foundation
import GlowCastCore

/// The QuadCast S volumes that macOS exposes, kept in step with System Settings.
@MainActor
final class MicAudioControls: ObservableObject {
    enum Control: CaseIterable {
        case microphone, headphones, monitoring

        fileprivate var scope: AudioObjectPropertyScope {
            switch self {
            case .microphone: return kAudioObjectPropertyScopeInput
            case .headphones: return kAudioObjectPropertyScopeOutput
            case .monitoring: return kAudioObjectPropertyScopePlayThrough
            }
        }
    }

    struct Level: Equatable {
        var volume: Double   // 0...1
        var muted: Bool
    }

    /// Empty while the mic is not connected.
    @Published private(set) var levels: [Control: Level] = [:]

    private var devices: [Control: AudioObjectID] = [:]
    private var listening: Set<AudioObjectID> = []
    private static let channels: [AudioObjectPropertyElement] = [1, 2]

    func start() {
        var list = Self.address(kAudioHardwarePropertyDevices)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &list, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.findDevices() }
        }
        findDevices()
    }

    func setVolume(_ volume: Double, for control: Control) {
        guard let device = devices[control] else { return }
        for channel in Self.channels {
            Self.write(Float32(min(1, max(0, volume))), device,
                       Self.address(kAudioDevicePropertyVolumeScalar, control.scope, channel))
        }
        levels[control]?.volume = volume
    }

    func setMuted(_ muted: Bool, for control: Control) {
        guard let device = devices[control] else { return }
        Self.write(UInt32(muted ? 1 : 0), device, Self.address(kAudioDevicePropertyMute, control.scope))
        refresh()
    }

    /// Identifies the recording side of the mic to AVFoundation.
    var microphoneUID: String? {
        devices[.microphone].map { Self.string(kAudioDevicePropertyDeviceUID, $0) }
    }

    // MARK: - Reading

    private func findDevices() {
        let mics = Self.allDevices().filter {
            QuadCastSProtocol.isAudioDevice(modelUID: Self.string(kAudioDevicePropertyModelUID, $0))
        }
        devices = [:]
        for control in Control.allCases {
            devices[control] = mics.first {
                var a = Self.address(kAudioDevicePropertyVolumeScalar, control.scope, 1)
                return AudioObjectHasProperty($0, &a)
            }
        }
        // Core Audio drops the listeners of devices that went away.
        listening.formIntersection(mics)
        for mic in mics where listening.insert(mic).inserted {
            for selector in [kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyMute] {
                var a = Self.address(selector, kAudioObjectPropertyScopeWildcard, kAudioObjectPropertyElementWildcard)
                AudioObjectAddPropertyListenerBlock(mic, &a, .main) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.refresh() }
                }
            }
        }
        refresh()
    }

    private func refresh() {
        var new: [Control: Level] = [:]
        for (control, device) in devices {
            guard let volume = Self.read(Float32(0), device,
                                         Self.address(kAudioDevicePropertyVolumeScalar, control.scope, 1)) else { continue }
            let muted = Self.read(UInt32(0), device, Self.address(kAudioDevicePropertyMute, control.scope)) ?? 0
            new[control] = Level(volume: Double(volume), muted: muted != 0)
        }
        if new != levels { levels = new }
    }

    // MARK: - Core Audio

    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                                _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    private static func read<T: BitwiseCopyable>(_ initial: T, _ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> T? {
        var address = address, value = initial, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func write<T: BitwiseCopyable>(_ value: T, _ object: AudioObjectID, _ address: AudioObjectPropertyAddress) {
        var address = address, value = value
        let status = AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
        if status != noErr { NSLog("GlowCast: Core Audio write failed: \(status)") }
    }

    private static func allDevices() -> [AudioObjectID] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var a = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    private static func string(_ selector: AudioObjectPropertySelector, _ device: AudioObjectID) -> String {
        var a = address(selector), size = UInt32(MemoryLayout<CFString?>.size)
        var uid: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(device, &a, 0, nil, &size, &uid) == noErr else { return "" }
        return uid?.takeRetainedValue() as String? ?? ""
    }
}
