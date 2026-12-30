import SwiftUI
import SwiftData

/// Hub Ten: Data Sources, Connectivity, Freshness, Cache Management & Diagnostics Center.
public struct DataCenterView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query private var cachedRecords: [CachedPayloadRecord]
    @Query private var obsRecords: [FieldObservationRecord]
    @Query private var historyRecords: [StoredWeatherSnapshotRecord]

    @Bindable public var appState: AppState
    @State private var cacheStats = CacheStatistics(diskFileCount: 0, diskSizeBytes: 0, swiftDataCacheCount: 0, memoryItemCount: 0)
    @State private var showClearConfirm = false
    @State private var isProbing = false

    private let diagnostics = DiagnosticsStore.shared
    private let network = NetworkMonitor.shared

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                // Connectivity & App Metadata
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    MetricTile(
                        title: "CONNECTIVITY",
                        value: network.isConnected ? network.connectionType : "Offline",
                        subtitle: network.isConstrained ? "Low Data Mode" : (network.isExpensive ? "Metered" : "Unrestricted"),
                        icon: network.isConnected ? "wifi" : "wifi.slash",
                        accent: network.isConnected ? StormTheme.accentEmerald : StormTheme.accentCrimson,
                        origin: network.isConnected ? .live : .unavailable
                    )
                    MetricTile(
                        title: "CACHE STORAGE",
                        value: cacheStats.formattedDiskSize,
                        subtitle: "\(cacheStats.diskFileCount) files · \(obsRecords.count) obs",
                        icon: "internaldrive.fill",
                        accent: StormTheme.accentBlue
                    )
                }

                // Action Row
                HStack(spacing: 10) {
                    Button {
                        Task { await probeAllSources() }
                    } label: {
                        Label(isProbing ? "Checking…" : "Check Sources", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(StormTheme.accentBlue)
                    .disabled(isProbing)

                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("Clear Cache", systemImage: "trash")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                // Data Sources Health Matrix
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(title: "Public Data Sources (Zero API Keys)", icon: "server.rack")
                        ForEach(diagnostics.services) { svc in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(svc.name).font(.caption.weight(.bold))
                                    Spacer()
                                    DataOriginBadge(origin: svc.status)
                                }
                                HStack {
                                    Text("\(svc.endpointHost) · \(svc.authRequirement)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if let ms = svc.lastLatencyMs {
                                        Text("\(ms) ms")
                                            .font(.system(size: 10).monospacedDigit())
                                            .foregroundStyle(StormTheme.accentCyan)
                                    }
                                }
                                if let err = svc.lastErrorMessage {
                                    Text("Last error: \(err)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(StormTheme.accentAmber)
                                } else if let ok = svc.lastSuccessAt {
                                    Text("Last refreshed: \(StormDateFormatters.shortTime(from: ok))")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Divider().opacity(0.18)
                        }
                    }
                }

                // Failed Request History
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SectionHeaderRow(title: "Request & Failure Log", icon: "list.bullet.rectangle.portrait", trailingText: "\(diagnostics.failedRequests.count) failures")
                            Button("Clear") { diagnostics.clearLog() }
                                .font(.caption2.weight(.bold))
                        }
                        if diagnostics.requestLog.isEmpty {
                            Text("No HTTP requests recorded in this session yet.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(diagnostics.requestLog.prefix(25)) { entry in
                                HStack {
                                    Circle()
                                        .fill(entry.success ? StormTheme.accentEmerald : StormTheme.accentCrimson)
                                        .frame(width: 6, height: 6)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(entry.source) · \(entry.urlPath)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .lineLimit(1)
                                        if let err = entry.errorDetail {
                                            Text(err).font(.system(size: 9)).foregroundStyle(StormTheme.accentAmber)
                                        }
                                    }
                                    Spacer()
                                    Text("\(entry.statusCode.map(String.init) ?? "ERR") · \(entry.latencyMs)ms")
                                        .font(.system(size: 9).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                // Version, Storage & Attribution
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        SectionHeaderRow(title: "System & Attribution", icon: "info.circle.fill")
                        infoRow("App Version", "\(StormConstants.appVersion) (Build \(StormConstants.buildNumber))")
                        infoRow("SwiftData Local History", "\(historyRecords.count) snapshots")
                        infoRow("Field Observations", "\(obsRecords.count) entries")
                        infoRow("Cached DB Blobs", "\(cachedRecords.count) records")
                        Divider().opacity(0.2)
                        Text("Public Data Attribution:\n• National Weather Service / NOAA (api.weather.gov)\n• Open-Meteo Public API & Open Data Models (open-meteo.com)\n• NOAA / NESDIS STAR GOES-19 Imagery\n• NOAA / NCEP OpenGeo MRMS WMS\n• Iowa Environmental Mesonet (NEXRAD/Q2)\n• Aviation Weather Center (aviationweather.gov)\n• RainViewer Public Weather Maps API")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .task {
            cacheStats = await CacheManager.shared.stats(swiftDataCount: cachedRecords.count)
        }
        .confirmationDialog("Clear Cached Weather & Imagery?", isPresented: $showClearConfirm) {
            Button("Clear Cache Only", role: .destructive) {
                Task {
                    await CacheManager.shared.clearAll()
                    for rec in cachedRecords { modelContext.delete(rec) }
                    try? modelContext.save()
                    cacheStats = await CacheManager.shared.stats(swiftDataCount: 0)
                    StormHaptics.notification(.success)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Saved locations, observations, settings, and offline encyclopedia articles are preserved.")
        }
    }

    private func infoRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(v).font(.caption.weight(.semibold).monospacedDigit())
        }
    }

    private func probeAllSources() async {
        isProbing = true
        defer { isProbing = false }
        _ = try? await WeatherRepository.shared.loadWeatherBundle(for: appState.selectedLocation, forceRefresh: true)
        _ = try? await WeatherRepository.shared.loadAlerts(area: appState.selectedLocation.stateCode, forceRefresh: true)
        _ = try? await WeatherRepository.shared.loadRadarFrames(product: .rainViewerComposite)
        _ = try? await WeatherRepository.shared.loadRegionalMETARs()
        _ = try? await WeatherRepository.shared.loadSatellite(sector: .greatLakes, band: .geoColor, animated: false)
        cacheStats = await CacheManager.shared.stats(swiftDataCount: cachedRecords.count)
    }
}
