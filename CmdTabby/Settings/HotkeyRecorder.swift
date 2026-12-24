import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Click-to-record field for a window shortcut, with clear and reset buttons.
struct HotkeyRecorder: View {
    let preferences: Preferences
    @Binding var shortcut: HotkeyShortcut
    let defaultValue: HotkeyShortcut

    @State private var id = UUID()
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

            Button(action: clear) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help("Remove shortcut")
            .accessibilityLabel("Remove shortcut")
            .disabled(shortcut == .none)

            Button {
                stop()
                guard !preferences.isWindowShortcutTaken(defaultValue, replacing: shortcut) else {
                    message = "Already used by another shortcut"
                    return
                }
                message = nil
                shortcut = defaultValue
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Reset to \(defaultValue.displayString)")
            .disabled(shortcut == defaultValue)
        }
        .onDisappear(perform: stop)
        .onChange(of: preferences.activeHotkeyRecorder) { _, active in
            if active != id { stop() }
        }
    }

    private func clear() {
        stop()
        message = nil
        shortcut = .none
    }

    private func toggle() {
        if recording { stop() } else { start() }
    }

    private func start() {
        message = nil
        recording = true
        preferences.activeHotkeyRecorder = id
        preferences.isRecordingShortcut = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        guard recording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        if preferences.activeHotkeyRecorder == id {
            preferences.activeHotkeyRecorder = nil
            preferences.isRecordingShortcut = false
        }
    }

    private func handle(_ event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape {
            stop()
            return
        }
        let modifiers = HotkeyShortcut.modifiers(from: event.modifierFlags)
        // Delete on its own clears the field, as in System Settings.
        if modifiers == 0, [kVK_Delete, kVK_ForwardDelete].contains(Int(event.keyCode)) {
            clear()
            return
        }
        let candidate = HotkeyShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers, keyLabel: Self.label(for: event))
        guard candidate.isValid else {
            message = "Hold ⌘, ⌥ or ⌃ too"
            return
        }
        guard !preferences.isWindowShortcutTaken(candidate, replacing: shortcut) else {
            message = "Already used by another shortcut"
            return
        }
        shortcut = candidate
        message = nil
        stop()
    }

    private static func label(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Tab: return "⇥"
        case kVK_Space: return "Space"
        case kVK_Return, kVK_ANSI_KeypadEnter: return "↩"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_DownArrow: return "↓"
        case kVK_UpArrow: return "↑"
        default:
            let text = (event.charactersIgnoringModifiers ?? "").uppercased()
            let printable = text.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
            return text.isEmpty || !printable ? "Key \(event.keyCode)" : text
        }
    }
}
