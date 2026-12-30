import SwiftUI
import MapKit
import SwiftData

/// Hub Three: Severe Weather & Official NWS Alert Center.
public struct SevereWeatherView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AlertHistoryRecord.lastSeenAt, order: .reverse) private var alertHistory: [AlertHistoryRecord]

    @Bindable public var appState: AppState
    @State private var viewModel = SevereWeatherViewModel()
    @State private var selectedAlert: WeatherAlert?
    @State private var showCountySettings = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                DisclaimerBanner(text: StormConstants.emergencyDisclaimer, icon: "exclamationmark.shield.fill", tint: StormTheme.accentOrange)

                if let fresh = viewModel.freshness {
                    FreshnessBar(metadata: fresh)
                }

                // Controls row
                HStack(spacing: 8) {
                    Picker("Scope", selection: $viewModel.scope) {
                        ForEach(AlertScope.allCases) { s in
                            Text(s.rawValue).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: viewModel.scope) { _, _ in
                        Task { await loadAlerts(force: false) }
                    }

                    Button {
                        showCountySettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .padding(8)
                            .background(StormTheme.cardFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .accessibilityLabel("Configure Monitored Counties")
                }

                // Regional Alert Polygon Map
                let filtered = viewModel.filteredAlerts(monitoredCounties: appState.monitoredCountyUGCs)
                if !filtered.isEmpty {
                    let polygonAlerts = filtered.filter { !$0.polygons.isEmpty }
                    if !polygonAlerts.isEmpty {
                        Map {
                            ForEach(polygonAlerts) { alert in
                                ForEach(alert.polygons) { poly in
                                    MapPolygon(coordinates: poly.coordinates.map(\.clLocation))
                                        .foregroundStyle(StormTheme.color(for: alert.severity).opacity(0.24))
                                        .stroke(StormTheme.color(for: alert.severity), lineWidth: 1.8)
                                }
                            }
                        }
                        .frame(height: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }

                // Category Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        categoryChip(title: "All", category: nil)
                        ForEach(AlertCategory.allCases, id: \.self) { cat in
                            categoryChip(title: cat.rawValue, category: cat)
                        }
                    }
                }

                // Toggle Active vs History
                Picker("List", selection: $viewModel.showExpiredHistory) {
                    Text("Active (\(filtered.count))").tag(false)
                    Text("History (\(alertHistory.count))").tag(true)
                }
                .pickerStyle(.segmented)

                if let err = viewModel.error {
                    StormErrorBanner(error: err) {
                        Task { await loadAlerts(force: true) }
                    }
                }

                if viewModel.showExpiredHistory {
                    historyListSection
                } else if viewModel.isLoading && viewModel.alerts.isEmpty {
                    StormLoadingView("Checking official NWS CAP alerts…")
                } else if filtered.isEmpty {
                    StormEmptyStateView(
                        icon: "checkmark.shield.fill",
                        title: "No Active Alerts",
                        message: "No official National Weather Service alerts currently match your selected scope and county filters.",
                        actionTitle: "Refresh Alerts"
                    ) {
                        Task { await loadAlerts(force: true) }
                    }
                } else {
                    ForEach(filtered) { alert in
                        Button {
                            StormHaptics.selection()
                            selectedAlert = alert
                        } label: {
                            alertCard(alert)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .refreshable {
            await loadAlerts(force: true)
        }
        .task(id: appState.selectedLocation.id) {
            await loadAlerts(force: false)
        }
        .sheet(item: $selectedAlert) { alert in
            AlertDetailView(alert: alert, locationName: appState.selectedLocation.name) {
                Task {
                    await LiveActivityManager.shared.startOrUpdate(
                        alert: alert,
                        locationName: appState.selectedLocation.name,
                        temperatureText: "--",
                        windText: "--"
                    )
                }
            }
        }
        .sheet(isPresented: $showCountySettings) {
            CountyMonitorSettingsView(appState: appState)
        }
    }

    private func loadAlerts(force: Bool) async {
        await viewModel.load(
            location: appState.selectedLocation,
            monitoredCounties: appState.monitoredCountyUGCs,
            minimumNotificationSeverity: appState.minimumAlertSeverity,
            warningsOnlyNotifications: appState.warningsOnlyNotifications,
            notificationsEnabled: appState.alertNotificationsEnabled,
            modelContext: modelContext,
            forceRefresh: force
        )
        appState.activeAlertCount = viewModel.filteredAlerts(monitoredCounties: appState.monitoredCountyUGCs).count
    }

    private func categoryChip(title: String, category: AlertCategory?) -> some View {
        let selected = viewModel.selectedCategory == category
        return Button {
            StormHaptics.selection()
            viewModel.selectedCategory = category
        } label: {
            Text(title)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                .background(selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func alertCard(_ alert: WeatherAlert) -> some View {
        GlassCard(padding: 13, accentBorder: StormTheme.color(for: alert.severity).opacity(0.75)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: alert.category.sfSymbol)
                        .foregroundStyle(StormTheme.color(for: alert.severity))
                    Text(alert.event)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                    Spacer()
                    SeverityPill(severity: alert.severity)
                }
                Text(alert.areaDesc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                HStack {
                    Text(alert.senderName)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(StormTheme.accentBlue)
                    Spacer()
                    Text(StormDateFormatters.relativeExpiration(until: alert.ends ?? alert.expires))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var historyListSection: some View {
        if alertHistory.isEmpty {
            StormEmptyStateView(
                icon: "clock.arrow.circlepath",
                title: "No Alert History Yet",
                message: "Official NWS alerts observed while using StormScope are automatically archived locally for offline review."
            )
        } else {
            ForEach(alertHistory.prefix(50), id: \.alertID) { record in
                GlassCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(record.event)
                                .font(.caption.weight(.bold))
                            Spacer()
                            Text(record.wasExpired ? "EXPIRED" : "RECORDED")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        Text(record.areaDesc)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Text("Seen \(StormDateFormatters.monthDayTime(from: record.lastSeenAt)) · \(record.senderName)")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .onTapGesture {
                    if let decoded = record.toAlert() {
                        selectedAlert = decoded
                    }
                }
            }
        }
    }
}

public struct CountyMonitorSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Official Alert Notifications") {
                    Toggle("Enable NWS Alert Notifications", isOn: $appState.alertNotificationsEnabled)
                        .onChange(of: appState.alertNotificationsEnabled) { _, on in
                            if on {
                                Task { _ = await AlertNotificationManager.shared.requestAuthorization() }
                            }
                        }
                    Toggle("Warnings Only (ignore Advisories/Watches)", isOn: $appState.warningsOnlyNotifications)
                    Picker("Minimum Severity", selection: $appState.minimumAlertSeverity) {
                        ForEach(AlertSeverity.allCases.filter { $0 != .unknown }, id: \.self) { sev in
                            Text(sev.rawValue).tag(sev)
                        }
                    }
                }

                Section("Favorite Southeast Michigan Counties") {
                    ForEach(SoutheastMichiganPresets.counties) { county in
                        let isSelected = appState.monitoredCountyUGCs.contains(county.id)
                        Button {
                            if isSelected {
                                appState.monitoredCountyUGCs.remove(county.id)
                            } else {
                                appState.monitoredCountyUGCs.insert(county.id)
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(county.name).foregroundStyle(.primary)
                                    Text("UGC \(county.id) · SAME \(county.sameCode)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(StormTheme.accentBlue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("County Monitoring")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
