import SwiftUI

struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SettingsSection<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content
    @Environment(\.settingsQuery) private var query

    var body: some View {
        Group(subviews: content) { subviews in
            let visible = subviews.filter { rowIsVisible($0) }
            if !visible.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    if let title {
                        Text(title)
                            .font(.headline)
                            .padding(.horizontal, 4)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(visible.enumerated()), id: \.offset) { index, subview in
                            if index > 0 { Divider().padding(.leading, 14) }
                            subview
                        }
                    }
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                }
            }
        }
    }

    private func rowIsVisible(_ subview: Subview) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        if text.isEmpty || SettingsSearch.matches(text, in: [title ?? ""]) { return true }
        return subview.containerValues.settingsItem?.matches(text) ?? false
    }
}

struct SettingsRow<Control: View>: View {
    let item: SettingsItem?
    let title: String
    var subtitle: String?
    /// `.top` keeps the control from moving when the subtitle's line count changes.
    var controlAlignment: VerticalAlignment = .center
    @ViewBuilder var control: Control

    init(
        _ item: SettingsItem,
        subtitle: String? = nil,
        controlAlignment: VerticalAlignment = .center,
        @ViewBuilder control: () -> Control
    ) {
        assert(SettingsItem.all.contains(item), "Add \(item.title) to SettingsItem.all")
        self.item = item
        self.title = item.title
        self.subtitle = subtitle ?? item.subtitle
        self.controlAlignment = controlAlignment
        self.control = control()
    }

    init(title: String, subtitle: String? = nil, @ViewBuilder control: () -> Control) {
        self.item = nil
        self.title = title
        self.subtitle = subtitle
        self.control = control()
    }

    var body: some View {
        HStack(alignment: controlAlignment, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .containerValue(\.settingsItem, item)
    }
}

extension View {
    func settingsMenu() -> some View { modifier(SettingsMenuStyle()) }
}

private struct SettingsMenuStyle: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .pickerStyle(.menu)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.trailing, 14)
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(hovering ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
            .frame(width: 220, alignment: .trailing)
            .padding(.trailing, -8)
    }
}

struct SettingsSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
    }
}

extension View {
    /// Settings that don't apply right now stay in place, dimmed and inactive, rather than
    /// disappearing, so the page doesn't jump around.
    func settingsEnabled(_ enabled: Bool) -> some View {
        disabled(!enabled).opacity(enabled ? 1 : 0.4)
    }
}

struct SettingsSlider<Readout: View>: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    @ViewBuilder var readout: Readout

    var body: some View {
        HStack {
            // Snapped by hand: passing `step` to Slider draws tick marks under the track.
            Slider(value: snapped, in: range)
                .frame(width: 140)
            readout
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }

    private var snapped: Binding<Double> {
        Binding {
            value
        } set: {
            let stepped = range.lowerBound + (($0 - range.lowerBound) / step).rounded() * step
            value = min(max(stepped, range.lowerBound), range.upperBound)
        }
    }
}

struct ErrorLabel: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red).font(.callout).lineLimit(2)
        }
    }
}
