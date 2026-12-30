import SwiftUI

/// Adaptive meteorological workstation shell hosting top command bar, all 10 hubs,
/// offline status ribbon, translucent bottom navigation dock, and full 10-hub launcher sheet.
public struct RootView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var appState: AppState
    private let network = NetworkMonitor.shared

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            StormTheme.backgroundGradient(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topWorkstationBar

                if !network.isConnected {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.slash").font(.caption2.weight(.bold))
                        Text("Offline Mode · Showing cached weather, observations, calculators & reference library")
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(StormTheme.accentAmber.opacity(0.88))
                }

                activeHubView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            bottomDockBar
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
        }
        .sheet(isPresented: $appState.showLocationSheet) {
            LocationManagerView(appState: appState)
        }
        .sheet(isPresented: $appState.showGlobalSearch) {
            GlobalSearchView(appState: appState)
        }
        .sheet(isPresented: $appState.showSettingsSheet) {
            SettingsView(appState: appState)
        }
        .sheet(isPresented: $appState.showAllHubsSheet) {
            allHubsLauncherSheet
        }
    }

    private var topWorkstationBar: some View {
        HStack(spacing: 10) {
            Button {
                StormHaptics.selection()
                appState.showLocationSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: appState.selectedLocation.isCurrentGPS ? "location.fill" : "mappin.and.ellipse")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(StormTheme.accentCyan)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(appState.selectedLocation.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                            .lineLimit(1)
                        Text(appState.selectedHub.fullTitle)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(StormTheme.accentBlue)
                            .lineLimit(1)
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(StormTheme.cardFill(for: colorScheme), in: Capsule())
                .overlay(Capsule().strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Select location. Current: \(appState.selectedLocation.name)")

            Spacer()

            Button {
                StormHaptics.selection()
                appState.showGlobalSearch = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 36, height: 36)
                    .background(StormTheme.cardFill(for: colorScheme), in: Circle())
                    .overlay(Circle().strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Global Search")

            Button {
                StormHaptics.selection()
                appState.showSettingsSheet = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 36, height: 36)
                    .background(StormTheme.cardFill(for: colorScheme), in: Circle())
                    .overlay(Circle().strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, StormTheme.horizontalPadding)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var activeHubView: some View {
        switch appState.selectedHub {
        case .commandCenter: CommandCenterView(appState: appState)
        case .radar: RadarView(appState: appState)
        case .severeWeather: SevereWeatherView(appState: appState)
        case .forecastLab: ForecastLabView(appState: appState)
        case .satellite: SatelliteView()
        case .atmosphericLab: AtmosphericLabView(appState: appState)
        case .observations: ObservationsView(appState: appState)
        case .weatherRadio: WeatherRadioView()
        case .referenceLibrary: ReferenceLibraryView()
        case .dataCenter: DataCenterView(appState: appState)
        }
    }

    private var bottomDockBar: some View {
        HStack(spacing: 4) {
            ForEach(AppHub.primaryTabs) { hub in
                let selected = appState.selectedHub == hub
                Button {
                    StormHaptics.selection()
                    withAnimation(.snappy(duration: 0.22)) {
                        appState.selectedHub = hub
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: hub.sfSymbol)
                                .font(.system(size: 17, weight: selected ? .bold : .medium))
                            if hub == .severeWeather && appState.activeAlertCount > 0 {
                                Text("\(min(99, appState.activeAlertCount))")
                                    .font(.system(size: 8, weight: .heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(StormTheme.accentCrimson, in: Capsule())
                                    .offset(x: 9, y: -5)
                            }
                        }
                        Text(hub.rawValue)
                            .font(.system(size: 10, weight: selected ? .bold : .medium))
                    }
                    .foregroundStyle(selected ? StormTheme.accentBlue : StormTheme.secondaryText(for: colorScheme))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(selected ? StormTheme.accentBlue.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hub.fullTitle)
            }

            // All 10 Hubs Tactical Switcher button
            let isSecondaryActive = !AppHub.primaryTabs.contains(appState.selectedHub)
            Button {
                StormHaptics.impact(.light)
                appState.showAllHubsSheet = true
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: isSecondaryActive ? appState.selectedHub.sfSymbol : "square.grid.3x3.fill")
                        .font(.system(size: 17, weight: .semibold))
                    Text(isSecondaryActive ? appState.selectedHub.rawValue : "All Hubs")
                        .font(.system(size: 10, weight: isSecondaryActive ? .bold : .medium))
                }
                .foregroundStyle(isSecondaryActive ? StormTheme.accentCyan : StormTheme.secondaryText(for: colorScheme))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(isSecondaryActive ? StormTheme.accentCyan.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open All Ten Hubs")
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.9)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.12), radius: 14, x: 0, y: 6)
    }

    private var allHubsLauncherSheet: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(AppHub.allCases) { hub in
                        let selected = appState.selectedHub == hub
                        Button {
                            StormHaptics.selection()
                            appState.selectedHub = hub
                            appState.showAllHubsSheet = false
                        } label: {
                            GlassCard(padding: 14, accentBorder: selected ? StormTheme.accentBlue : nil) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: hub.sfSymbol)
                                            .font(.title2)
                                            .foregroundStyle(selected ? StormTheme.accentCyan : StormTheme.accentBlue)
                                        Spacer()
                                        if hub == .severeWeather && appState.activeAlertCount > 0 {
                                            Text("\(appState.activeAlertCount)")
                                                .font(.caption2.weight(.heavy))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(StormTheme.accentCrimson, in: Capsule())
                                        }
                                    }
                                    Text(hub.fullTitle)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .navigationTitle("All 10 StormScope Hubs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { appState.showAllHubsSheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
