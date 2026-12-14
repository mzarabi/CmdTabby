import AppKit
import SwiftUI

/// Click-to-record field for a switcher shortcut, with a reset button.
struct ShortcutRecorder: View {
    let preferences: Preferences
    @Binding var shortcut: Shortcut
    let defaultValue: Shortcut
    /// The other shortcut, which this one must not duplicate.
    let other: Shortcut

    @State private var recording = false
    @State private var message: String?
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 10) {
            if let message {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            Button(action: toggle) {
                Text(recording ? "Press shortcut…" : shortcut.displayString)
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .frame(minWidth: 96)
            }
            .buttonStyle(.bordered)
            .tint(recording ? .accentColor : nil)

            Button {
                stop()
                shortcut = defaultValue
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Reset to \(defaultValue.displayString)")
            .disabled(shortcut == defaultValue)
        }
        .onDisappear(perform: stop)
    }

    private func toggle() {
        if recording { stop() } else { start() }
    }

    private func start() {
        message = nil
        recording = true
        preferences.isRecordingShortcut = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        preferences.isRecordingShortcut = false
    }

    private func handle(_ event: NSEvent) {
        let keyCode = Int64(event.keyCode)
        if keyCode == Shortcut.escapeKeyCode {
            stop()
            return
        }
        let candidate = Shortcut(
            keyCode: keyCode,
            modifiers: Shortcut.Modifiers(event.modifierFlags),
            keyLabel: Self.label(for: event)
        )
        guard candidate.isValid else {
            message = "Hold ⌘, ⌥ or ⌃ too"
            return
        }
        guard candidate != other else {
            message = "Already used by the other shortcut"
            return
        }
        shortcut = candidate
        message = nil
        stop()
    }

    private static func label(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case 48: return "⇥"
        case 49: return "Space"
        case 36, 76: return "↩"
        case 51: return "⌫"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default:
            let text = (event.charactersIgnoringModifiers ?? "").uppercased()
            let printable = text.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
            return text.isEmpty || !printable ? "Key \(event.keyCode)" : text
        }
    }
}
