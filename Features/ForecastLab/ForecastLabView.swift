import SwiftUI
import Charts

/// Hub Four: Advanced Multi-Model Forecast Laboratory & NWS Area Forecast Discussions.
public struct ForecastLabView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var appState: AppState
    @State private var viewModel = ForecastLabViewModel()

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Section", selection: $viewModel.selectedTab) {
                    Text("Model Compare").tag(0)
                    Text("Hourly Matrix").tag(1)
                    Text("NWS AFD").tag(2)
                }
                .pickerStyle(.segmented)

                if let err = viewModel.error {
                    StormErrorBanner(error: err) {
                        Task { await viewModel.load(location: appState.selectedLocation, forceRefresh: true) }
                    }
                }

                if viewModel.isLoading && viewModel.comparison == nil {
                    StormLoadingView("Loading GFS, ICON, GEM, ECMWF & NWS AFD…")
                } else {
                    switch viewModel.selectedTab {
                    case 0: modelComparisonSection
                    case 1: hourlyMatrixSection
                    default: afdSection
                    }
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .refreshable {
            await viewModel.load(location: appState.selectedLocation, forceRefresh: true)
        }
        .task(id: appState.selectedLocation.id) {
            await viewModel.load(location: appState.selectedLocation, forceRefresh: false)
        }
    }

    // MARK: - Model Comparison

    private var modelComparisonSection: some View {
        VStack(spacing: 12) {
            if let comp = viewModel.comparison {
                FreshnessBar(metadata: comp.freshness)

                // Model Selector Pills
                GlassCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(title: "Active Public NWP Models", icon: "square.stack.3d.up.fill")
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(ForecastModelType.allCases) { model in
                                let active = viewModel.selectedModels.contains(model)
                                let available = comp.availableModels.contains(model)
                                Button {
                                    StormHaptics.selection()
                                    if active && viewModel.selectedModels.count > 1 {
                                        viewModel.selectedModels.remove(model)
                                    } else {
                                        viewModel.selectedModels.insert(model)
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle().fill(Color(hex: model.colorHex)).frame(width: 8, height: 8)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(model.displayName)
                                                .font(.caption.weight(.bold))
                                            Text(available ? model.originAgency : "Unavailable")
                                                .font(.system(size: 8))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        if active {
                                            Image(systemName: "checkmark")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(Color(hex: model.colorHex))
                                        }
                                    }
                                    .padding(8)
                                    .background(active ? Color(hex: model.colorHex).opacity(0.14) : StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Multi-Model Chart
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderRow(title: "48–72 Hour Spread", icon: "chart.line.uptrend.xyaxis")
                            Picker("Metric", selection: $viewModel.selectedMetric) {
                                ForEach(ForecastLabViewModel.ComparisonMetric.allCases) { m in
                                    Text(m.rawValue).tag(m)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 170)
                        }

                        let p = appState.unitPreferences
                        let filteredPts = comp.points.filter { viewModel.selectedModels.contains($0.model) }
                        Chart(filteredPts) { pt in
                            if let val = metricValue(pt, prefs: p) {
                                LineMark(
                                    x: .value("Time", pt.time),
                                    y: .value(viewModel.selectedMetric.rawValue, val),
                                    series: .value("Model", pt.model.shortName)
                                )
                                .foregroundStyle(Color(hex: pt.model.colorHex))
                                .lineStyle(StrokeStyle(lineWidth: 2))
                                .interpolationMethod(.catmullRom)
                            }
                        }
                        .frame(height: 220)

                        Text("Observed mathematical differences between live free public model runs — StormScope does not invent synthetic confidence percentages.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                // Quantitative Difference Cards
                if let spread = viewModel.spreadSummary(prefs: appState.unitPreferences) {
                    HStack(spacing: 8) {
                        MetricTile(title: "AVG TEMP SPREAD", value: spread.tempRange, icon: "thermometer.medium", accent: StormTheme.accentOrange, origin: comp.freshness.origin)
                        MetricTile(title: "MAX PRECIP DIFF", value: spread.precipRange, icon: "drop.fill", accent: StormTheme.accentBlue, origin: comp.freshness.origin)
                        MetricTile(title: "AVG WIND DIFF", value: spread.windRange, icon: "wind", accent: StormTheme.accentCyan, origin: comp.freshness.origin)
                    }
                }
            } else {
                StormEmptyStateView(icon: "chart.xyaxis.line", title: "Model Comparison Unavailable", message: "Refresh to query GFS, ICON, GEM, and ECMWF Open Data via Open-Meteo.")
            }
        }
    }

    private func metricValue(_ pt: ModelComparisonPoint, prefs: UnitPreferences) -> Double? {
        switch viewModel.selectedMetric {
        case .temperature:
            return pt.temperatureC.map { StormUnitConverter.convertTemperature($0, from: .celsius, to: prefs.temperature) }
        case .precipitation:
            return pt.precipitationMm.map { prefs.precipitation == .inches ? StormUnitConverter.mmToInches($0) : $0 }
        case .wind:
            return pt.windSpeedMs.map { StormUnitConverter.convertWind($0, from: .ms, to: prefs.windSpeed) }
        }
    }

    // MARK: - Hourly Workstation Matrix

    private var hourlyMatrixSection: some View {
        let hours = Array((viewModel.weatherBundle?.hourly ?? []).prefix(24))
        let p = appState.unitPreferences
        return GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeaderRow(title: "24-Hour Atmospheric Workstation", icon: "tablecells")
                if hours.isEmpty {
                    Text("Hourly matrix unavailable.").font(.caption).foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 10) {
                                Text("TIME").frame(width: 46, alignment: .leading)
                                Text("TEMP").frame(width: 48)
                                Text("DEW").frame(width: 48)
                                Text("RH").frame(width: 38)
                                Text("WIND / GUST").frame(width: 96)
                                Text("POP / QPF").frame(width: 82)
                                Text("CLD").frame(width: 42)
                                Text("PRES").frame(width: 68)
                                Text("VIS").frame(width: 56)
                                Text("UV").frame(width: 34)
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(StormTheme.accentBlue)

                            Divider().opacity(0.3)

                            ForEach(hours) { h in
                                HStack(spacing: 10) {
                                    Text(StormDateFormatters.hourLabel(from: h.time)).frame(width: 46, alignment: .leading)
                                    Text(StormUnitConverter.formatTemperature(h.temperatureC, prefs: p, includeUnit: false)).frame(width: 48)
                                    Text(StormUnitConverter.formatTemperature(h.dewPointC, prefs: p, includeUnit: false)).frame(width: 48)
                                    Text(h.humidityPercent.map { String(format: "%.0f%%", $0) } ?? "--").frame(width: 38)
                                    Text("\(StormUnitConverter.cardinalDirection(fromDegrees: h.windDirectionDeg)) \(StormUnitConverter.formatWind(h.windSpeedMs, prefs: p))/\(h.windGustMs.map { String(format: "%.0f", StormUnitConverter.convertWind($0, from: .ms, to: p.windSpeed)) } ?? "-")").frame(width: 96)
                                    Text("\(h.precipitationProbabilityPercent.map { String(format: "%.0f%%", $0) } ?? "--") / \(StormUnitConverter.formatPrecipitation(h.precipitationMm, prefs: p))").frame(width: 82)
                                    Text(h.cloudCoverPercent.map { String(format: "%.0f%%", $0) } ?? "--").frame(width: 42)
                                    Text(StormUnitConverter.formatPressure(h.pressureHPa, prefs: p)).frame(width: 68)
                                    Text(StormUnitConverter.formatVisibility(h.visibilityKm, prefs: p)).frame(width: 56)
                                    Text(h.uvIndex.map { String(format: "%.1f", $0) } ?? "--").frame(width: 34)
                                }
                                .font(.system(size: 10, design: .monospaced))
                                .padding(.vertical, 3)
                                Divider().opacity(0.12)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - NWS Area Forecast Discussion

    private var afdSection: some View {
        VStack(spacing: 12) {
            if let afd = viewModel.afd {
                FreshnessBar(metadata: afd.freshness)
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(afd.productName)
                                .font(.headline)
                            Spacer()
                            ShareLink(item: afd.productText) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                        Text("\(afd.issuingOffice) · \(afd.wmoCollectiveID ?? "AFD") · Issued \(afd.issuanceTime.map { StormDateFormatters.monthDayTime(from: $0) } ?? "--")")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                ForEach(afd.parsedSections, id: \.title) { section in
                    DisclosureGroup {
                        Text(section.body)
                            .font(.footnote.monospaced())
                            .foregroundStyle(StormTheme.primaryText(for: colorScheme))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                    } label: {
                        Text(section.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(StormTheme.accentCyan)
                    }
                    .padding(12)
                    .background(StormTheme.cardFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(StormTheme.cardBorder(for: colorScheme), lineWidth: 0.7))
                }
            } else {
                StormEmptyStateView(
                    icon: "doc.text.magnifyingglass",
                    title: "NWS AFD Unavailable",
                    message: "Official Area Forecast Discussions are published for US Weather Forecast Offices (e.g., DTX). Pull down to retry."
                )
            }
        }
    }
}
