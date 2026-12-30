import Foundation

/// The direction the QuadCast S picks sound up from, set by the knob on its back.
/// Raw values are the codes the mic reports.
public enum PickupPattern: UInt8, CaseIterable, Sendable {
    case bidirectional = 0
    case cardioid = 1
    case omnidirectional = 2
    case stereo = 3

    public var displayName: String {
        switch self {
        case .bidirectional: return "Front and back"
        case .cardioid: return "Front only"
        case .omnidirectional: return "All around"
        case .stereo: return "Stereo"
        }
    }
}

/// What the QuadCast S reports when someone touches it. It sends these only on a change,
/// and has no known way to ask for the current state. The gain dial reports nothing.
public enum QuadCastSStatusEvent: Equatable, Sendable {
    case pattern(PickupPattern)
    case tapMute(Bool)

    /// Parses an input report: `05 11 <pattern>` or `05 10 <0 muted, 1 live>`.
    public init?(report: [UInt8]) {
        guard report.count >= 3, report[0] == 0x05 else { return nil }
        switch (report[1], report[2]) {
        case (0x11, let code):
            guard let pattern = PickupPattern(rawValue: code) else { return nil }
            self = .pattern(pattern)
        case (0x10, 0): self = .tapMute(true)
        case (0x10, 1): self = .tapMute(false)
        default: return nil
        }
    }
}

extension QuadCastSProtocol {
    /// Core Audio's model UID for the mic ends with the audio controller's USB ids.
    public static func isAudioDevice(modelUID: String) -> Bool {
        modelUID.uppercased().hasSuffix(":0951:171D")
    }
}
