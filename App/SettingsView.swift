import SwiftUI

public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable public var appState: AppState
    @State private var showDashboardCustomizer = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Units & Display") {
                    Picker("Unit System", selection: $appState.unitSystem) {
                        ForEach(UnitSystem.allCases) { sys in
                            Text(sys.rawValue).tag(sys)
                        }
                    }
                    Picker("Temperature", selection: Binding(
                        get: { appState.unitPreferences.temperature },
                        set: { appState.unitPreferences.temperature = $0 }
                    )) {
                        ForEach(TemperatureUnit.allCases) { u in Text(u.rawValue).tag(u) }
                    }
                    Picker("Wind Speed", selection: Binding(
                        get: { appState.unitPreferences.windSpeed },
                        set: { appState.unitPreferences.windSpeed = $0 }
                    )) {
                        ForEach(WindSpeedUnit.allCases) { u in Text(u.rawValue).tag(u) }
                    }
                    Picker("Pressure", selection: Binding(
                        get: { appState.unitPreferences.pressure },
                        set: { appState.unitPreferences.pressure = $0 }
                    )) {
                        ForEach(PressureUnit.allCases) { u in Text(u.rawValue).tag(u) }
                    }
                    Picker("Appearance", selection: $appState.colorTheme) {
                        ForEach(AppColorTheme.allCases) { theme in Text(theme.rawValue).tag(theme) }
                    }
                }

                Section("Dashboard & Experience") {
                    Button {
                        showDashboardCustomizer = true
                    } label: {
                        Label("Customize Command Center Layout", systemImage: "slider.horizontal.3")
                    }
                    Toggle("Haptic Feedback", isOn: $appState.hapticsEnabled)
                    Picker("Auto-Refresh Hint", selection: $appState.autoRefreshMinutes) {
                        Text("5 min").tag(5)
                        Text("15 min").tag(15)
                        Text("30 min").tag(30)
                        Text("60 min").tag(60)
                    }
                }

                Section("Severe Alert Notifications") {
                    Toggle("Enable NWS Alert Notifications", isOn: $appState.alertNotificationsEnabled)
                        .onChange(of: appState.alertNotificationsEnabled) { _, on in
                            if on {
                                Task { _ = await AlertNotificationManager.shared.requestAuthorization() }
                            }
                        }
                    Toggle("Warnings Only", isOn: $appState.warningsOnlyNotifications)
                    Picker("Minimum Severity", selection: $appState.minimumAlertSeverity) {
                        ForEach(AlertSeverity.allCases.filter { $0 != .unknown }, id: \.self) { sev in
                            Text(sev.rawValue).tag(sev)
                        }
                    }
                    Text("Standard iOS notification delivery is used (Critical Alerts bypass requires a special Apple entitlement). Never rely on any app alone for life-safety warnings.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("About & Safety Disclaimers") {
                    LabeledContent("Version", value: "\(StormConstants.appVersion) (\(StormConstants.buildNumber))")
                    LabeledContent("API Keys Required", value: "None (0)")
                    Text(StormConstants.emergencyDisclaimer).font(.caption2).foregroundStyle(.secondary)
                    Text(StormConstants.radioHardwareDisclaimer).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showDashboardCustomizer) {
                DashboardCustomizationView(order: $appState.dashboardOrder, hidden: $appState.hiddenDashboardModules)
            }
        }
    }
}
