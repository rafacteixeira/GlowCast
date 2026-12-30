import Foundation

/// Turns raw peak levels (dBFS, 0 is the loudest the mic can record) into a steady reading.
public struct LevelMeter: Equatable, Sendable {
    public enum Zone: Equatable, Sendable { case silent, quiet, good, loud }

    public static let floor = -60.0
    /// The bar drops this many dB per second, so short peaks stay visible.
    public static let decay = 30.0
    /// The zone follows the loudest peak of the last moments, so it doesn't flicker between words.
    public static let hold: TimeInterval = 2

    public private(set) var level = LevelMeter.floor
    private var peak = LevelMeter.floor
    private var peakTime: TimeInterval = 0
    private var lastTime: TimeInterval?

    public init() {}

    public mutating func update(peak raw: Double, at time: TimeInterval) {
        let new = raw.isFinite ? min(0, max(Self.floor, raw)) : Self.floor
        let elapsed = max(0, time - (lastTime ?? time))
        lastTime = time
        level = max(new, level - Self.decay * elapsed, Self.floor)
        if new >= peak || time - peakTime >= Self.hold { peak = new; peakTime = time }
    }

    /// Bar length, 0...1.
    public var fraction: Double { 1 - level / Self.floor }

    public var zone: Zone { Self.zone(peak) }

    public static func zone(_ dB: Double) -> Zone {
        switch dB {
        case ..<(-50): return .silent
        case ..<(-24): return .quiet
        case ..<(-4): return .good
        default: return .loud
        }
    }
}
