import SwiftUI
import GlowCastCore

/// Shows the microphone section only while a QuadCast S is connected.
struct MicSectionIfPresent: View {
    let status: MicStatusMonitor
    @ObservedObject var audio: MicAudioControls
    let level: MicLevelMonitor

    var body: some View {
        if !audio.levels.isEmpty {
            Divider().opacity(0.5)
            MicSection(status: status, audio: audio, level: level)
        }
    }
}

/// Pickup direction, mute state and volumes of the QuadCast S.
struct MicSection: View {
    @ObservedObject var status: MicStatusMonitor
    @ObservedObject var audio: MicAudioControls
    let level: MicLevelMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel(title: "Microphone", icon: "mic")
            row("Direction", icon: "dot.radiowaves.left.and.right",
                value: status.pattern?.displayName ?? "Turn the back knob to show")
                .help("Set with the knob on the back of the mic")
            row("Sound", icon: isMuted == true ? "mic.slash.fill" : "mic.fill", value: muteText,
                color: isMuted == true ? .red : .secondary)
                .help("Tap the top of the mic to mute or unmute")

            LevelRow(level: level)
                .background(WindowVisibility { level.show(deviceUID: $0 ? audio.microphoneUID : nil) })

            volume(.microphone, "Mic volume", icon: "mic")
            volume(.headphones, "Headphone volume", icon: "headphones")
            if let monitoring = audio.levels[.monitoring] {
                Toggle("Hear yourself in the headphones", isOn: Binding(
                    get: { !monitoring.muted },
                    set: { audio.setMuted(!$0, for: .monitoring) }
                ))
                .toggleStyle(.checkbox)
                .font(.caption)
                if !monitoring.muted {
                    volume(.monitoring, "Your voice", icon: "ear")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    /// nil until the mic reports a tap, unless macOS itself has it muted.
    private var isMuted: Bool? {
        audio.levels[.microphone]?.muted == true ? true : status.tapMuted
    }

    private var muteText: String {
        if status.tapMuted == true { return "Muted on the mic" }
        if audio.levels[.microphone]?.muted == true { return "Muted in macOS" }
        return status.tapMuted == false ? "On" : "Tap the mic to show"
    }

    private func row(_ label: String, icon: String, value: String, color: Color = .secondary) -> some View {
        HStack {
            Image(systemName: icon).frame(width: 14)
            Text(label)
            Spacer()
            Text(value)
        }
        .font(.caption)
        .foregroundStyle(color)
    }

    @ViewBuilder
    private func volume(_ control: MicAudioControls.Control, _ label: String, icon: String) -> some View {
        if let level = audio.levels[control] {
            // One line per slider keeps the popover short enough for a laptop screen.
            HStack {
                Image(systemName: icon).frame(width: 14)
                Text(label).frame(width: 105, alignment: .leading)
                Slider(value: Binding(get: { level.volume },
                                      set: { audio.setVolume($0, for: control) }))
                    .controlSize(.small)
                    .accessibilityLabel(label)
                Text("\(Int((level.volume * 100).rounded()))%")
                    .monospacedDigit()
                    .frame(width: 34, alignment: .trailing)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

/// How loud the mic is right now. The gain dial can't be read, but its effect shows here.
private struct LevelRow: View {
    @ObservedObject var level: MicLevelMonitor

    var body: some View {
        HStack {
            Image(systemName: "waveform").frame(width: 14)
            Text("Level")
            if level.access == .authorized {
                GeometryReader { geo in
                    Capsule().fill(.quaternary)
                    Capsule().fill(color).frame(width: geo.size.width * level.meter.fraction)
                }
                .frame(height: 6)
                Text(label)
                    .foregroundStyle(level.meter.zone == .loud ? .red : .secondary)
                    .frame(width: 62, alignment: .trailing)
            } else {
                Spacer()
                Button(level.access == .notDetermined ? "Show level…" : "Allow in System Settings…") {
                    level.requestAccess()
                }
                .controlSize(.small)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .help("Speak normally and turn the dial under the mic until this says Good")
        .accessibilityElement(children: .combine)
    }

    private var label: String {
        switch level.meter.zone {
        case .silent: return "No sound"
        case .quiet: return "Too quiet"
        case .good: return "Good"
        case .loud: return "Too loud"
        }
    }

    private var color: Color {
        switch level.meter.zone {
        case .silent, .quiet: return .yellow
        case .good: return .green
        case .loud: return .red
        }
    }
}
