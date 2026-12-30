import SwiftUI
import Charts

/// Hub Six: Atmospheric Laboratory — Calculators, Live Upper-Air Analysis & Severe Weather Education.
public struct AtmosphericLabView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var appState: AppState
    @State private var selectedTab: Int = 0 // 0 = Calculators, 1 = Upper Air, 2 = Severe Ingredients
    @State private var upperAir: AtmosphericAnalysisBundle?
    @State private var isLoading: Bool = false
    @State private var error: StormScopeError?

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Lab Mode", selection: $selectedTab) {
                    Text("Calculators").tag(0)
                    Text("Upper Air").tag(1)
                    Text("Severe Setup").tag(2)
                }
                .pickerStyle(.segmented)

                switch selectedTab {
                case 0:
                    AtmosphericCalculatorsView()
                case 1:
                    upperAirSection
                default:
                    severeEducationSection
                }
            }
            .padding(.horizontal, StormTheme.horizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .task(id: appState.selectedLocation.id) {
            await loadUpperAir()
        }
    }

    private func loadUpperAir() async {
        isLoading = true
        error = nil
        do {
            upperAir = try await WeatherRepository.shared.loadUpperAir(for: appState.selectedLocation)
        } catch let err as StormScopeError {
            error = err
        } catch {
            self.error = .unknown(source: "Upper Air", detail: error.localizedDescription)
        }
        isLoading = false
    }

    @ViewBuilder
    private var upperAirSection: some View {
        if let err = error {
            StormErrorBanner(error: err) { Task { await loadUpperAir() } }
        }
        if isLoading && upperAir == nil {
            StormLoadingView("Loading Open-Meteo model sounding profile…")
        } else if let bundle = upperAir,
                  let currentHour = bundle.hours.min(by: { abs($0.time.timeIntervalSinceNow) < abs($1.time.timeIntervalSinceNow) }) {
            FreshnessBar(metadata: bundle.freshness)

            // Convective Parameters Grid
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                MetricTile(title: "CAPE", value: currentHour.capeJkg.map { String(format: "%.0f J/kg", $0) } ?? "--", subtitle: "Model MUCAPE/SBCAPE", icon: "flame.fill", accent: StormTheme.accentOrange, origin: bundle.freshness.origin)
                MetricTile(title: "CIN", value: currentHour.cinJkg.map { String(format: "%.0f J/kg", $0) } ?? "--", subtitle: "Convective cap", icon: "lock.fill", accent: StormTheme.accentViolet, origin: bundle.freshness.origin)
                MetricTile(title: "LIFTED INDEX", value: currentHour.liftedIndex.map { String(format: "%.1f °C", $0) } ?? "--", subtitle: (currentHour.liftedIndex ?? 0) < 0 ? "Unstable" : "Stable", icon: "arrow.up.circle.fill", accent: StormTheme.accentCyan, origin: bundle.freshness.origin)
                MetricTile(title: "FREEZING LEVEL", value: StormUnitConverter.formatAltitude(currentHour.freezingLevelM, prefs: appState.unitPreferences), icon: "snowflake", accent: StormTheme.accentBlue, origin: bundle.freshness.origin)

                let shearPair = computeBulkShearAndSRH(hour: currentHour)
                MetricTile(title: "BULK SHEAR (SFC-500)", value: shearPair.shearText, subtitle: "Vector diff (est.)", icon: "wind", accent: StormTheme.accentEmerald, origin: .estimated)
                MetricTile(title: "SRH PROXY (0-3 KM)", value: shearPair.srhText, subtitle: "3-level proxy (est.)", icon: "arrow.triangle.2.circlepath", accent: StormTheme.accentAmber, origin: .estimated)
            }

            // Vertical Temperature Profile Chart (Skew-T inspired)
            GlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderRow(title: "Vertical Temperature Profile", icon: "chart.xyaxis.line", trailingText: "°C vs hPa")
                    let validLevels = currentHour.levels.filter { $0.temperatureC != nil }
                    Chart(validLevels) { lvl in
                        LineMark(
                            x: .value("Temp °C", lvl.temperatureC ?? 0),
                            y: .value("Pressure (hPa)", -lvl.pressureHPa)
                        )
                        .foregroundStyle(StormTheme.accentOrange)
                        .symbol(Circle())
                    }
                    .chartYAxis {
                        AxisMarks { value in
                            if let p = value.as(Int.self) {
                                AxisValueLabel("\(-p) hPa")
                            }
                        }
                    }
                    .frame(height: 200)
                }
            }

            // Pressure Level Table
            GlassCard(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderRow(title: "Standard Pressure Levels", icon: "list.bullet.rectangle")
                    ForEach(currentHour.levels) { lvl in
                        HStack {
                            Text("\(lvl.pressureHPa) hPa")
                                .font(.caption.weight(.bold).monospaced())
                                .frame(width: 68, alignment: .leading)
                            Text(StormUnitConverter.formatTemperature(lvl.temperatureC, prefs: appState.unitPreferences))
                                .font(.caption.monospacedDigit())
                                .frame(width: 58)
                            Text(lvl.geopotentialHeightM.map { String(format: "%.0f m", $0) } ?? "--")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 68)
                            Spacer()
                            Text("\(StormUnitConverter.cardinalDirection(fromDegrees: lvl.windDirectionDeg)) \(StormUnitConverter.formatWind(lvl.windSpeedMs, prefs: appState.unitPreferences))")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(StormTheme.accentCyan)
                        }
                        Divider().opacity(0.18)
                    }
                }
            }

            // Air Mass, Inversions & Frontal Signature
            let inversions = detectInversions(levels: currentHour.levels)
            let airMass: String = {
                if let t = currentHour.surfaceTempC, let td = currentHour.surfaceDewPointC {
                    return MeteorologyCalculations.classifyAirMass(tempC: t, dewPointC: td)
                }
                return "Unavailable"
            }()
            let frontHint = computeFrontHint(hours: bundle.hours, current: currentHour)

            GlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderRow(title: "Synoptic Diagnostics", icon: "waveform.path.ecg")
                    diagnosticRow("Air Mass Estimate", airMass, origin: .estimated)
                    diagnosticRow("Frontal Hint (6h)", frontHint, origin: .estimated)
                    diagnosticRow("Effective Shear Note", "Computed proxy uses sfc/850/500 hPa model winds — not a full rawinsonde hodograph.", origin: .estimated)
                    if inversions.isEmpty {
                        diagnosticRow("Temperature Inversions", "None detected across standard model levels.", origin: bundle.freshness.origin)
                    } else {
                        ForEach(inversions) { inv in
                            diagnosticRow("Inversion \(inv.bottomHPa)→\(inv.topHPa) hPa", String(format: "+%.1f°C warming with height", inv.warmingDeltaC), origin: bundle.freshness.origin)
                        }
                    }
                }
            }
        } else {
            StormEmptyStateView(icon: "wind", title: "Upper-Air Profile Unavailable", message: "Tap Retry once connected to retrieve live model pressure levels.", actionTitle: "Retry") {
                Task { await loadUpperAir() }
            }
        }
    }

    private var severeEducationSection: some View {
        VStack(spacing: 12) {
            let cards: [(String, String, String, [String])] = [
                ("Supercell Ingredients", "hurricane", "Requires deep instability, strong 0–6 km bulk shear (≥ 35–40 kt), and directional veering.", ["CAPE ≥ 1,000+ J/kg (sometimes less in cool-season setups)", "0–6 km bulk wind shear ≥ 35–40 kt to separate updraft from downdraft", "Steep mid-level lapse rates (700–500 hPa ≥ 6.5–7.5 °C/km)", "Lift trigger along cold front, dryline, or lake breeze"]),
                ("Tornado Ingredients", "tornado", "Adds strong low-level horizontal vorticity and low cloud bases beneath a rotating updraft.", ["Elevated 0–1 km shear & SRH (≥ 150 m²/s²)", "Low LCL heights (< 1,000–1,200 m AGL)", "Rich boundary-layer moisture (Td ≥ 60°F typically)", "Minimal cold-pool undercutting"]),
                ("Hail Development", "cloud.hail.fill", "Large hail grows inside vigorous updrafts through the -10 °C to -30 °C hail growth zone.", ["Strong CAPE for high peak updraft speed", "Steep mid-level lapse rates", "Moderate-to-low freezing level helps stones survive descent", "Sustained residence time inside supercell updraft"]),
                ("Flash Flooding Ingredients", "water.waves", "Driven by precipitation efficiency and duration over a single basin.", ["High precipitable water (PWAT)", "Deep warm-cloud depth enabling collision-coalescence", "Slow cell motion or back-building 'training' echoes", "Urban runoff or saturated antecedent soils"]),
                ("Thunderstorm Development", "cloud.bolt.fill", "Needs the classic trio: Moisture, Instability, and Lift (MI&L).", ["Low-level moisture source (e.g., Gulf or Great Lakes)", "Positive buoyancy (parcel warmer than environment)", "Lifting mechanism breaking convective inhibition (CIN)"]),
                ("Atmospheric Instability", "flame.fill", "Evaluated via CAPE, Lifted Index, and environmental lapse rates.", ["Negative LI values indicate rising parcels remain warmer than air aloft", "Large CIN caps storms until peak heating or strong lift erodes it", "Compare surface-based vs elevated air parcels"])
            ]
            ForEach(cards, id: \.0) { title, icon, summary, bullets in
                GlassCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeaderRow(title: title, icon: icon, accent: StormTheme.accentAmber)
                        Text(summary).font(.caption.weight(.semibold))
                        ForEach(bullets, id: \.self) { b in
                            HStack(alignment: .top, spacing: 6) {
                                Text("•").foregroundStyle(StormTheme.accentBlue)
                                Text(b).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func diagnosticRow(_ title: String, _ detail: String, origin: DataSourceOrigin) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.caption.weight(.bold))
                Spacer()
                DataOriginBadge(origin: origin)
            }
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func computeBulkShearAndSRH(hour: UpperAirHour) -> (shearText: String, srhText: String) {
        guard let ws = hour.surfaceWindSpeedMs, let ds = hour.surfaceWindDirDeg,
              let l500 = hour.levels.first(where: { $0.pressureHPa == 500 }),
              let w5 = l500.windSpeedMs, let d5 = l500.windDirectionDeg else {
            return ("--", "--")
        }
        let shearMs = MeteorologyCalculations.bulkWindShearMs(lowerSpeedMs: ws, lowerDirDeg: ds, upperSpeedMs: w5, upperDirDeg: d5)
        let shearText = String(format: "%.0f kt", StormUnitConverter.msToKnots(shearMs))

        var srhText = "--"
        if let l850 = hour.levels.first(where: { $0.pressureHPa == 850 }),
           let w8 = l850.windSpeedMs, let d8 = l850.windDirectionDeg {
            let srh = MeteorologyCalculations.estimatedSRHProxy(
                surfaceSpeedMs: ws, surfaceDirDeg: ds,
                wind850SpeedMs: w8, wind850DirDeg: d8,
                wind500SpeedMs: w5, wind500DirDeg: d5
            )
            srhText = String(format: "%.0f m²/s²", srh)
        }
        return (shearText, srhText)
    }

    private func detectInversions(levels: [PressureLevelSample]) -> [InversionLayer] {
        var found: [InversionLayer] = []
        let sorted = levels.sorted { $0.pressureHPa > $1.pressureHPa } // bottom to top
        for i in 0..<(sorted.count - 1) {
            let low = sorted[i]
            let high = sorted[i + 1]
            if let lt = low.temperatureC, let ht = high.temperatureC, ht > lt {
                found.append(InversionLayer(
                    id: "\(low.pressureHPa)-\(high.pressureHPa)",
                    bottomHPa: low.pressureHPa,
                    topHPa: high.pressureHPa,
                    bottomTempC: lt,
                    topTempC: ht,
                    warmingDeltaC: ht - lt
                ))
            }
        }
        return found
    }

    private func computeFrontHint(hours: [UpperAirHour], current: UpperAirHour) -> String {
        guard let prev = hours.last(where: { $0.time <= current.time.addingTimeInterval(-6 * 3600) }),
              let t1 = current.surfaceTempC, let t0 = prev.surfaceTempC,
              let td1 = current.surfaceDewPointC, let td0 = prev.surfaceDewPointC,
              let p1 = current.surfacePressureHPa, let p0 = prev.surfacePressureHPa,
              let d1 = current.surfaceWindDirDeg, let d0 = prev.surfaceWindDirDeg else {
            return "Insufficient 6h history for frontal hint."
        }
        return MeteorologyCalculations.detectFrontHint(
            tempDeltaC: t1 - t0,
            dewPointDeltaC: td1 - td0,
            pressureDeltaHPa: p1 - p0,
            windShiftDegrees: d1 - d0
        )
    }
}
