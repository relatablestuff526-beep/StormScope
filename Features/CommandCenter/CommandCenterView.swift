import SwiftUI
import Charts
import SwiftData

/// Hub One: Comprehensive Weather Command Center dashboard.
public struct CommandCenterView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StoredWeatherSnapshotRecord.recordedAt, order: .forward) private var savedSnapshots: [StoredWeatherSnapshotRecord]

    @Bindable public var appState: AppState
    @State private var viewModel = CommandCenterViewModel()
    @State private var showCustomizeSheet = false

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: StormTheme.sectionSpacing) {
                if let err = viewModel.lastError {
                    StormErrorBanner(error: err) {
                        Task { await refresh(force: true) }
                    }
                }

                if viewModel.isLoading && viewModel.bundle == nil {
                    StormLoadingView("Connecting to NWS & Open-Meteo…")
                } else if let bundle = viewModel.bundle {
                    heroHeader(bundle: bundle)
                    FreshnessBar(metadata: bundle.freshness)

                    if !viewModel.localAlerts.isEmpty {
                        activeAlertsBanner
                    }

                    ForEach(appState.dashboardOrder.filter { !appState.hiddenDashboardModules.contains($0) }) { module in
                        renderModule(module, bundle: bundle)
                    }

                    Button {
                        StormHaptics.selection()
                        showCustomizeSheet = true
                    } label: {
                        Label("Customize Dashboard Layout", systemImage: "slider.horizontal.3")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    DisclaimerBanner(text: StormConstants.emergencyDisclaimer)
                } else {
                    StormEmptyStateView(
                        icon: "cloud.sun.fill",
                        title: "No Weather Data Loaded",
                        message: "Tap Refresh to query live public weather data from NWS and Open-Meteo.",
                        actionTitle: "Refresh Now"
                    ) {
                        Task { await refresh(force: true) }
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .refreshable {
            await refresh(force: true)
        }
        .task(id: appState.selectedLocation.id) {
            await refresh(force: false)
        }
        .sheet(isPresented: $showCustomizeSheet) {
            DashboardCustomizationView(order: $appState.dashboardOrder, hidden: $appState.hiddenDashboardModules)
        }
    }

    private func refresh(force: Bool) async {
        await viewModel.load(
            location: appState.selectedLocation,
            unitSystem: appState.unitSystem,
            modelContext: modelContext,
            forceRefresh: force
        )
        appState.activeAlertCount = viewModel.localAlerts.count
    }

    // MARK: - Hero Header

    private func heroHeader(bundle: WeatherBundle) -> some View {
        let cur = bundle.current
        let today = bundle.daily.first
        let prefs = appState.unitPreferences
        return GlassCard(padding: 18) {
            VStack(spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(appState.selectedLocation.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                        Text(appState.selectedLocation.subtitle.isEmpty ? cur.rawSourceLabel : appState.selectedLocation.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            Text(StormUnitConverter.formatTemperature(cur.temperatureC, prefs: prefs, includeUnit: false))
                                .font(.system(size: 56, weight: .thin, design: .rounded).monospacedDigit())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(prefs.temperature.rawValue)
                                    .font(.headline)
                                    .foregroundStyle(StormTheme.accentBlue)
                                Text(cur.conditionText)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(2)
                                if let feels = cur.feelsLikeC {
                                    Text("Feels \(StormUnitConverter.formatTemperature(feels, prefs: prefs))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    Spacer()
                    WeatherIconView(condition: cur.condition, isDaytime: cur.isDaytime, size: 46)
                }

                HStack(spacing: 12) {
                    Label("H \(StormUnitConverter.formatTemperature(today?.tempMaxC, prefs: prefs))", systemImage: "arrow.up")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(StormTheme.accentOrange)
                    Label("L \(StormUnitConverter.formatTemperature(today?.tempMinC, prefs: prefs))", systemImage: "arrow.down")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(StormTheme.accentCyan)
                    Spacer()
                    if let pop = cur.precipitationProbabilityPercent {
                        Label(String(format: "%.0f%%", pop), systemImage: "drop.fill")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(StormTheme.accentBlue)
                    }
                    if let st = cur.stationID {
                        Text(st)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(StormTheme.accentBlue.opacity(0.15), in: Capsule())
                            .foregroundStyle(StormTheme.accentBlue)
                    }
                }
            }
        }
    }

    private var activeAlertsBanner: some View {
        Button {
            StormHaptics.impact(.medium)
            appState.selectedHub = .severeWeather
        } label: {
            let top = viewModel.localAlerts.first!
            GlassCard(padding: 12, accentBorder: StormTheme.color(for: top.severity)) {
                HStack(spacing: 10) {
                    Image(systemName: top.category.sfSymbol)
                        .font(.title3)
                        .foregroundStyle(StormTheme.color(for: top.severity))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(top.event)
                                .font(.subheadline.weight(.bold))
                            SeverityPill(severity: top.severity)
                        }
                        Text("\(viewModel.localAlerts.count) active alert\(viewModel.localAlerts.count == 1 ? "" : "s") · \(StormDateFormatters.relativeExpiration(until: top.ends ?? top.expires))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Module Renderer

    @ViewBuilder
    private func renderModule(_ module: DashboardModule, bundle: WeatherBundle) -> some View {
        switch module {
        case .metricsGrid: metricsGrid(bundle: bundle)
        case .windAndPressure: windAndPressureCard(bundle: bundle)
        case .hourlyChart: hourlyTemperatureCard(bundle: bundle)
        case .precipTimeline: precipitationCard(bundle: bundle)
        case .windChart: windTrendCard(bundle: bundle)
        case .pressureHistory: pressureAndHistoryCard(bundle: bundle)
        case .sevenDay: sevenDayCard(bundle: bundle)
        case .sunMoonAQ: sunMoonAirQualityCard(bundle: bundle)
        case .southeastMI:
            SoutheastMichiganPanel(
                currentLocationID: appState.selectedLocation.id,
                metars: viewModel.regionalMETARs,
                unitPrefs: appState.unitPreferences,
                onSelectLocation: { loc in
                    appState.selectLocation(loc)
                },
                onOpenAlerts: { appState.selectedHub = .severeWeather },
                onOpenAFD: { appState.selectedHub = .forecastLab }
            )
        }
    }

    private func metricsGrid(bundle: WeatherBundle) -> some View {
        let c = bundle.current
        let p = appState.unitPreferences
        let origin = bundle.freshness.origin
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            MetricTile(title: "HUMIDITY", value: c.humidityPercent.map { String(format: "%.0f%%", $0) } ?? "--", icon: "humidity.fill", accent: StormTheme.accentCyan, origin: origin)
            MetricTile(title: "DEW POINT", value: StormUnitConverter.formatTemperature(c.dewPointC, prefs: p), icon: "drop.degreesign.fill", accent: StormTheme.accentBlue, origin: origin)
            MetricTile(title: "VISIBILITY", value: StormUnitConverter.formatVisibility(c.visibilityKm, prefs: p), icon: "eye.fill", accent: StormTheme.accentEmerald, origin: origin)
            MetricTile(title: "CLOUD COVER", value: c.cloudCoverPercent.map { String(format: "%.0f%%", $0) } ?? "--", icon: "cloud.fill", accent: Color(hex: "#94A3B8"), origin: origin)
            MetricTile(title: "UV INDEX", value: c.uvIndex.map { String(format: "%.1f", $0) } ?? "--", subtitle: uvLabel(c.uvIndex), icon: "sun.max.trianglebadge.exclamationmark", accent: StormTheme.accentAmber, origin: origin)
            MetricTile(title: "PRECIP (1H)", value: StormUnitConverter.formatPrecipitation(c.precipitationLastHourMm, prefs: p), subtitle: c.precipitationProbabilityPercent.map { String(format: "Prob %.0f%%", $0) }, icon: "cloud.rain.fill", accent: StormTheme.accentIndigo, origin: origin)
        }
    }

    private func windAndPressureCard(bundle: WeatherBundle) -> some View {
        let c = bundle.current
        let p = appState.unitPreferences
        return GlassCard(padding: 14) {
            VStack(spacing: 12) {
                SectionHeaderRow(title: "Wind & Barometric Telemetry", icon: "gauge.with.dots.needle.33percent")
                HStack(spacing: 16) {
                    Spacer()
                    WindCompassView(
                        directionDeg: c.windDirectionDeg,
                        speedText: StormUnitConverter.formatWind(c.windSpeedMs, prefs: p),
                        gustText: c.windGustMs.map { StormUnitConverter.formatWind($0, prefs: p) }
                    )
                    Spacer()
                    PressureGaugeView(
                        pressureHPa: c.pressureHPa,
                        formattedValue: StormUnitConverter.formatPressure(c.pressureHPa, prefs: p),
                        trendHPa3h: c.pressureTrendHPa3h
                    )
                    Spacer()
                }
            }
        }
    }

    private func hourlyTemperatureCard(bundle: WeatherBundle) -> some View {
        let hours = Array(bundle.hourly.prefix(24))
        let p = appState.unitPreferences
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeaderRow(title: "24-Hour Temperature & Dew Point", icon: "chart.xyaxis.line", trailingText: p.temperature.rawValue)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(hours) { h in
                            VStack(spacing: 5) {
                                Text(StormDateFormatters.hourLabel(from: h.time))
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                Image(systemName: h.condition.sfSymbol(isDaytime: h.isDaytime))
                                    .font(.subheadline)
                                    .symbolRenderingMode(.multicolor)
                                Text(StormUnitConverter.formatTemperature(h.temperatureC, prefs: p, includeUnit: false))
                                    .font(.caption.weight(.bold).monospacedDigit())
                                if let pop = h.precipitationProbabilityPercent, pop >= 10 {
                                    Text(String(format: "%.0f%%", pop))
                                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(StormTheme.accentBlue)
                                } else {
                                    Text(" ").font(.system(size: 9))
                                }
                            }
                            .frame(width: 44)
                            .padding(.vertical, 6)
                            .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                if hours.count >= 2 {
                    Chart {
                        ForEach(hours) { h in
                            if let t = h.temperatureC {
                                LineMark(
                                    x: .value("Hour", h.time),
                                    y: .value("Temp", StormUnitConverter.convertTemperature(t, from: .celsius, to: p.temperature)),
                                    series: .value("Metric", "Temp")
                                )
                                .foregroundStyle(by: .value("Metric", "Temp"))
                                .interpolationMethod(.catmullRom)
                                .lineStyle(StrokeStyle(lineWidth: 2.5))
                            }
                            if let td = h.dewPointC {
                                LineMark(
                                    x: .value("Hour", h.time),
                                    y: .value("Temp", StormUnitConverter.convertTemperature(td, from: .celsius, to: p.temperature)),
                                    series: .value("Metric", "Dew Point")
                                )
                                .foregroundStyle(by: .value("Metric", "Dew Point"))
                                .interpolationMethod(.catmullRom)
                                .lineStyle(StrokeStyle(lineWidth: 1.8, dash: [4, 3]))
                            }
                        }
                    }
                    .chartForegroundStyleScale(["Temp": StormTheme.accentOrange, "Dew Point": StormTheme.accentCyan])
                    .frame(height: 150)
                }
            }
        }
    }

    private func precipitationCard(bundle: WeatherBundle) -> some View {
        let hours = Array(bundle.hourly.prefix(24))
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeaderRow(title: "Precipitation Probability (24h)", icon: "cloud.rain.fill", trailingText: "% Chance")
                Chart(hours) { h in
                    BarMark(
                        x: .value("Time", h.time, unit: .hour),
                        y: .value("Prob", h.precipitationProbabilityPercent ?? 0)
                    )
                    .foregroundStyle(StormTheme.accentBlue.gradient)
                    .cornerRadius(3)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 120)
            }
        }
    }

    private func windTrendCard(bundle: WeatherBundle) -> some View {
        let hours = Array(bundle.hourly.prefix(24))
        let p = appState.unitPreferences
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeaderRow(title: "Wind & Gust Forecast (24h)", icon: "wind", trailingText: p.windSpeed.rawValue)
                Chart {
                    ForEach(hours) { h in
                        if let w = h.windSpeedMs {
                            LineMark(
                                x: .value("Hour", h.time),
                                y: .value("Speed", StormUnitConverter.convertWind(w, from: .ms, to: p.windSpeed)),
                                series: .value("Series", "Sustained")
                            )
                            .foregroundStyle(by: .value("Series", "Sustained"))
                            .lineStyle(StrokeStyle(lineWidth: 2))
                        }
                        if let g = h.windGustMs {
                            LineMark(
                                x: .value("Hour", h.time),
                                y: .value("Speed", StormUnitConverter.convertWind(g, from: .ms, to: p.windSpeed)),
                                series: .value("Series", "Gusts")
                            )
                            .foregroundStyle(by: .value("Series", "Gusts"))
                            .lineStyle(StrokeStyle(lineWidth: 1.6, dash: [4, 2]))
                        }
                    }
                }
                .chartForegroundStyleScale(["Sustained": StormTheme.accentCyan, "Gusts": StormTheme.accentAmber])
                .frame(height: 130)
            }
        }
    }

    private func pressureAndHistoryCard(bundle: WeatherBundle) -> some View {
        let p = appState.unitPreferences
        let localHistory = savedSnapshots.filter { $0.locationID == appState.selectedLocation.id }
        let apiPast = Array(bundle.recentHistory.suffix(48))
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeaderRow(
                    title: "Pressure Trend & Observed History",
                    icon: "clock.arrow.circlepath",
                    trailingText: "\(localHistory.count) local logs"
                )
                if apiPast.count >= 2 {
                    Chart(apiPast) { pt in
                        if let pres = pt.pressureHPa {
                            LineMark(
                                x: .value("Time", pt.time),
                                y: .value("Pressure", StormUnitConverter.convertPressure(pres, from: .hPa, to: p.pressure))
                            )
                            .foregroundStyle(StormTheme.accentViolet)
                            .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 120)
                    Text("48-hour pressure trace via Open-Meteo · \(localHistory.count) locally archived StormScope snapshots stored in SwiftData.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Pressure history unavailable for this request.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func sevenDayCard(bundle: WeatherBundle) -> some View {
        let p = appState.unitPreferences
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeaderRow(title: "7-Day Forecast", icon: "calendar")
                    Picker("View", selection: $viewModel.selectedForecastTab) {
                        Text("Daily").tag(0)
                        Text("NWS Text").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                }

                if viewModel.selectedForecastTab == 0 {
                    ForEach(bundle.daily) { day in
                        HStack(spacing: 10) {
                            Text(StormDateFormatters.weekdayShort(from: day.date))
                                .font(.subheadline.weight(.bold))
                                .frame(width: 40, alignment: .leading)
                            Image(systemName: day.condition.sfSymbol(isDaytime: true))
                                .symbolRenderingMode(.multicolor)
                                .frame(width: 24)
                            if let pop = day.precipitationProbabilityMaxPercent, pop > 0 {
                                Text(String(format: "%.0f%%", pop))
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(StormTheme.accentBlue)
                                    .frame(width: 34)
                            } else {
                                Spacer().frame(width: 34)
                            }
                            Text(day.conditionText)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Text(StormUnitConverter.formatTemperature(day.tempMinC, prefs: p, includeUnit: false))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text(StormUnitConverter.formatTemperature(day.tempMaxC, prefs: p, includeUnit: false))
                                .font(.subheadline.weight(.bold).monospacedDigit())
                        }
                        .padding(.vertical, 3)
                    }
                } else if !bundle.nwsDetailedPeriods.isEmpty {
                    ForEach(bundle.nwsDetailedPeriods.prefix(8)) { period in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(period.conditionText)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(StormTheme.accentBlue)
                            if let detail = period.detailedSummary {
                                Text(detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                } else {
                    Text("Official NWS narrative unavailable for this coordinate.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func sunMoonAirQualityCard(bundle: WeatherBundle) -> some View {
        let today = bundle.daily.first
        let moon = MeteorologyCalculations.moonPhase()
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeaderRow(title: "Astronomy & Air Quality", icon: "aqi.medium")
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Sunrise: \(today?.sunrise.map { StormDateFormatters.shortTime(from: $0) } ?? "--")", systemImage: "sunrise.fill")
                            .font(.caption.monospacedDigit())
                        Label("Sunset: \(today?.sunset.map { StormDateFormatters.shortTime(from: $0) } ?? "--")", systemImage: "sunset.fill")
                            .font(.caption.monospacedDigit())
                        Text("\(moon.name) · \(Int(moon.illumination * 100))% lit")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    MoonPhaseView(phase: moon.phase)
                }

                Divider().opacity(0.25)

                if let aq = bundle.airQuality {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("US AQI")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                            Text(aq.usAQI.map(String.init) ?? "--")
                                .font(.title2.weight(.bold).monospacedDigit())
                            Text(aq.categoryLabel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(aqiColor(aq.usAQI))
                        }
                        Spacer()
                        LazyVGrid(columns: [GridItem(.fixed(78)), GridItem(.fixed(78))], spacing: 6) {
                            miniStat("PM2.5", aq.pm25.map { String(format: "%.1f", $0) } ?? "--")
                            miniStat("PM10", aq.pm10.map { String(format: "%.1f", $0) } ?? "--")
                            miniStat("O₃", aq.ozone.map { String(format: "%.0f", $0) } ?? "--")
                            miniStat("NO₂", aq.no2.map { String(format: "%.0f", $0) } ?? "--")
                        }
                    }
                } else {
                    HStack {
                        Text("Air quality unavailable for this request.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        DataOriginBadge(origin: .unavailable)
                    }
                }
            }
        }
    }

    private func miniStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            Text(value).font(.caption.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 8))
    }

    private func uvLabel(_ uv: Double?) -> String {
        guard let uv else { return "Unavailable" }
        switch uv {
        case ..<3: return "Low"
        case 3..<6: return "Moderate"
        case 6..<8: return "High"
        case 8..<11: return "Very High"
        default: return "Extreme"
        }
    }

    private func aqiColor(_ aqi: Int?) -> Color {
        guard let aqi else { return .secondary }
        switch aqi {
        case 0...50: return StormTheme.accentEmerald
        case 51...100: return Color(hex: "#EAB308")
        case 101...150: return StormTheme.accentOrange
        default: return StormTheme.accentCrimson
        }
    }
}
