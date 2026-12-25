import SwiftUI

struct NotchSettingsSection: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Section {
            Toggle(isOn: $settings.notchEnabled) {
                SettingsRowTitle(.widgetsNotch, "Show in the Notch")
                Text("See the current song, your next meeting and volume changes. Point at it for controls.")
            }
            .toggleStyle(.switch)
        } header: {
            SettingsSectionHeader(.widgetsNotch)
        }
    }
}
