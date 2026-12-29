import SwiftUI
import ThermoPeekCore

struct SettingsView: View {
    let model: AppModel
    @Bindable var settings: AppSettings

    private var strings: Strings { model.strings }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { model.page = .readings } label: {
                Label(strings.settings, systemImage: "chevron.left").font(.headline)
            }
            .buttonStyle(QuietButtonStyle())
            .help(strings.back)
            .accessibilityLabel(strings.back)
            .padding(.horizontal, PanelView.margin - QuietButtonStyle.inset)
            .padding(.vertical, 8)
            Divider().padding(.horizontal, PanelView.margin)

            VStack(alignment: .leading, spacing: 14) {
                SettingRow(strings.unit) {
                    Picker(strings.unit, selection: $settings.unit) {
                        Text("°C").tag(TemperatureUnit.celsius)
                        Text("°F").tag(TemperatureUnit.fahrenheit)
                    }
                    .pickerStyle(.segmented)
                }
                SettingRow(strings.language) {
                    Picker(strings.language, selection: $settings.language) {
                        Text(strings.systemLanguage).tag(LanguageChoice.system)
                        Text(verbatim: "English").tag(LanguageChoice.english)
                        Text(verbatim: "Tiếng Việt").tag(LanguageChoice.vietnamese)
                    }
                }
                launchAtLogin
                alert
            }
            .padding(PanelView.margin)
        }
        .task {
            model.loginItem.refresh()
            await model.notifier.refresh()
        }
        // The user may come straight back from System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.loginItem.refresh()
            Task { await model.notifier.refresh() }
        }
    }

    @ViewBuilder private var launchAtLogin: some View {
        let login = model.loginItem
        VStack(alignment: .leading, spacing: 4) {
            SettingRow(strings.launchAtLogin) {
                Toggle(strings.launchAtLogin, isOn: Binding {
                    login.state == .on || login.state == .needsApproval
                } set: { login.set($0) })
                .disabled(login.state == .unavailable)
            }
            if login.state == .unavailable {
                Note(strings.needsBundle)
            } else if login.state == .needsApproval {
                Note(strings.launchNeedsApproval, action: strings.openSystemSettings) { login.openSystemSettings() }
            } else if login.failed {
                Note(strings.launchFailed)
            }
        }
    }

    @ViewBuilder private var alert: some View {
        let notifier = model.notifier
        VStack(alignment: .leading, spacing: 4) {
            SettingRow(strings.alert) {
                Toggle(strings.alert, isOn: Binding { settings.alertEnabled } set: { enabled in
                    settings.alertEnabled = enabled
                    if enabled { Task { await notifier.requestPermission() } }
                })
                .disabled(notifier.permission == .unavailable)
            }
            if notifier.permission == .unavailable {
                Note(strings.needsBundle)
            } else if settings.alertEnabled, notifier.permission == .denied {
                Note(strings.alertDenied, action: strings.openSystemSettings) { notifier.openSystemSettings() }
            } else if settings.alertEnabled, notifier.permission == .unknown {
                Note(strings.alertUnanswered, action: strings.allow) { Task { await notifier.requestPermission() } }
            }
        }
    }
}

/// Name on the left, control on the right.
private struct SettingRow<Control: View>: View {
    let title: String
    let control: Control

    init(_ title: String, @ViewBuilder control: () -> Control) {
        self.title = title
        self.control = control()
    }

    var body: some View {
        HStack {
            Text(title).fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
            Spacer(minLength: 8)
            control.labelsHidden().toggleStyle(.switch).controlSize(.small).fixedSize()
        }
    }
}

/// Why something does not work, and the way out when there is one.
private struct Note: View {
    let text: String
    var action: String?
    var perform: () -> Void = {}

    init(_ text: String, action: String? = nil, perform: @escaping () -> Void = {}) {
        self.text = text
        self.action = action
        self.perform = perform
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
            if let action { Button(action, action: perform).buttonStyle(.link) }
        }
        .font(.subheadline)
    }
}
