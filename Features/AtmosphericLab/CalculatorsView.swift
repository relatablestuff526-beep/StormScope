import SwiftUI

/// Interactive suite containing all 12 meteorological calculators and unit converters.
public struct AtmosphericCalculatorsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedCalc: CalculatorKind = .heatIndex

    // Shared inputs (canonical display strings/values)
    @State private var tempF: Double = 86
    @State private var rh: Double = 65
    @State private var windMph: Double = 15
    @State private var dewPointF: Double = 68
    @State private var pressureHPa: Double = 1013.25
    @State private var fieldElevationFt: Double = 600
    @State private var upperTempC: Double = -12
    @State private var lowerTempC: Double = 18
    @State private var layerThicknessM: Double = 4500

    public enum CalculatorKind: String, CaseIterable, Identifiable, Sendable {
        case heatIndex = "Heat Index"
        case windChill = "Wind Chill"
        case dewPoint = "Dew Point"
        case relativeHumidity = "Rel. Humidity"
        case wetBulb = "Wet-Bulb"
        case tempConvert = "Temp Conv"
        case pressureConvert = "Pressure Conv"
        case windConvert = "Wind Conv"
        case densityAltitude = "Density Alt"
        case cloudBase = "Cloud Base"
        case lcl = "Bolton LCL"
        case lapseRate = "Lapse Rate"

        public var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(CalculatorKind.allCases) { kind in
                        let selected = selectedCalc == kind
                        Button {
                            StormHaptics.selection()
                            selectedCalc = kind
                        } label: {
                            Text(kind.rawValue)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .foregroundStyle(selected ? .white : StormTheme.primaryText(for: colorScheme))
                                .background(selected ? StormTheme.accentBlue : StormTheme.cardFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            GlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(selectedCalc.rawValue)
                            .font(.headline)
                        Spacer()
                        DataOriginBadge(origin: .estimated, customLabel: "FORMULA")
                    }

                    calculatorBody
                }
            }
        }
    }

    @ViewBuilder
    private var calculatorBody: some View {
        switch selectedCalc {
        case .heatIndex:
            let hiC = MeteorologyCalculations.heatIndexCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(tempF), relativeHumidity: rh)
            sliderRow("Air Temperature", value: $tempF, range: 70...118, unit: "°F")
            sliderRow("Relative Humidity", value: $rh, range: 5...100, unit: "%")
            resultBox("NWS Heat Index", value: String(format: "%.1f °F (%.1f °C)", StormUnitConverter.celsiusToFahrenheit(hiC), hiC), note: "Rothfusz regression + Steadman & NWS low/high-RH adjustments.")

        case .windChill:
            let wcC = MeteorologyCalculations.windChillCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(tempF), windSpeedMs: StormUnitConverter.mphToMs(windMph))
            sliderRow("Air Temperature", value: $tempF, range: -40...55, unit: "°F")
            sliderRow("Wind Speed", value: $windMph, range: 0...65, unit: "mph")
            resultBox("NWS Wind Chill", value: String(format: "%.1f °F (%.1f °C)", StormUnitConverter.celsiusToFahrenheit(wcC), wcC), note: "Valid for T ≤ 50°F (10°C) and wind > 3 mph.")

        case .dewPoint:
            let tdC = MeteorologyCalculations.dewPointCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(tempF), relativeHumidity: rh)
            sliderRow("Air Temperature", value: $tempF, range: -20...115, unit: "°F")
            sliderRow("Relative Humidity", value: $rh, range: 1...100, unit: "%")
            resultBox("Dew Point (Td)", value: String(format: "%.1f °F (%.1f °C)", StormUnitConverter.celsiusToFahrenheit(tdC), tdC), note: "Bolton (1980) Magnus-Tetens inversion.")

        case .relativeHumidity:
            let tC = StormUnitConverter.fahrenheitToCelsius(tempF)
            let tdC = min(tC, StormUnitConverter.fahrenheitToCelsius(dewPointF))
            let calcRH = MeteorologyCalculations.relativeHumidityPercent(tempC: tC, dewPointC: tdC)
            sliderRow("Air Temperature", value: $tempF, range: -20...115, unit: "°F")
            sliderRow("Dew Point", value: $dewPointF, range: -30...90, unit: "°F")
            resultBox("Relative Humidity", value: String(format: "%.1f%%", calcRH), note: "Ratio of actual vapor pressure e(Td) to saturation es(T).")

        case .wetBulb:
            let twC = MeteorologyCalculations.wetBulbCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(tempF), relativeHumidity: rh)
            sliderRow("Air Temperature", value: $tempF, range: -4...115, unit: "°F")
            sliderRow("Relative Humidity", value: $rh, range: 5...100, unit: "%")
            resultBox("Wet-Bulb Temp (Tw)", value: String(format: "%.1f °F (%.1f °C)", StormUnitConverter.celsiusToFahrenheit(twC), twC), note: "Stull (2011) empirical approximation (±0.3°C typical).")

        case .tempConvert:
            let c = StormUnitConverter.fahrenheitToCelsius(tempF)
            let k = StormUnitConverter.celsiusToKelvin(c)
            sliderRow("Temperature (°F)", value: $tempF, range: -60...130, unit: "°F")
            conversionGrid([
                ("Fahrenheit", String(format: "%.2f °F", tempF)),
                ("Celsius", String(format: "%.2f °C", c)),
                ("Kelvin", String(format: "%.2f K", k))
            ])

        case .pressureConvert:
            sliderRow("Pressure (hPa/mb)", value: $pressureHPa, range: 870...1060, unit: "hPa")
            conversionGrid([
                ("hPa / mb", String(format: "%.2f", pressureHPa)),
                ("inHg", String(format: "%.3f", StormUnitConverter.hPaToInHg(pressureHPa))),
                ("mmHg", String(format: "%.1f", StormUnitConverter.hPaToMmHg(pressureHPa))),
                ("psi", String(format: "%.3f", StormUnitConverter.hPaToPsi(pressureHPa)))
            ])

        case .windConvert:
            let ms = StormUnitConverter.mphToMs(windMph)
            sliderRow("Wind Speed (mph)", value: $windMph, range: 0...180, unit: "mph")
            conversionGrid([
                ("mph", String(format: "%.1f", windMph)),
                ("knots (kt)", String(format: "%.1f", StormUnitConverter.msToKnots(ms))),
                ("km/h", String(format: "%.1f", StormUnitConverter.msToKmh(ms))),
                ("m/s", String(format: "%.2f", ms))
            ])

        case .densityAltitude:
            let tC = StormUnitConverter.fahrenheitToCelsius(tempF)
            let elevM = StormUnitConverter.feetToMeters(fieldElevationFt)
            let daM = MeteorologyCalculations.densityAltitudeMeters(fieldElevationMeters: elevM, altimeterHPa: pressureHPa, outsideTempC: tC)
            sliderRow("Field Elevation", value: $fieldElevationFt, range: 0...10000, unit: "ft")
            sliderRow("Altimeter", value: $pressureHPa, range: 960...1045, unit: "hPa")
            sliderRow("Outside Air Temp", value: $tempF, range: -20...120, unit: "°F")
            resultBox("Density Altitude", value: String(format: "%.0f ft (%.0f m)", StormUnitConverter.metersToFeet(daM), daM), note: "Estimated from ISA pressure altitude + OAT deviation.")

        case .cloudBase:
            let tC = StormUnitConverter.fahrenheitToCelsius(tempF)
            let tdC = min(tC, StormUnitConverter.fahrenheitToCelsius(dewPointF))
            let baseM = MeteorologyCalculations.approximateCloudBaseMeters(tempC: tC, dewPointC: tdC)
            sliderRow("Surface Temp", value: $tempF, range: 0...115, unit: "°F")
            sliderRow("Surface Dew Point", value: $dewPointF, range: -10...85, unit: "°F")
            resultBox("Approx. Cloud Base (AGL)", value: String(format: "%.0f ft (%.0f m)", StormUnitConverter.metersToFeet(baseM), baseM), note: "Espy's rule: 125 m (~400 ft) per °C dew point depression.")

        case .lcl:
            let tC = StormUnitConverter.fahrenheitToCelsius(tempF)
            let tdC = min(tC, StormUnitConverter.fahrenheitToCelsius(dewPointF))
            let lcl = MeteorologyCalculations.liftingCondensationLevel(tempC: tC, dewPointC: tdC, surfacePressureHPa: pressureHPa)
            sliderRow("Surface Temp", value: $tempF, range: 10...115, unit: "°F")
            sliderRow("Surface Dew Point", value: $dewPointF, range: 0...85, unit: "°F")
            sliderRow("Surface Pressure", value: $pressureHPa, range: 940...1045, unit: "hPa")
            resultBox("Bolton LCL", value: String(format: "%.0f m (%.0f hPa)", lcl.heightMeters, lcl.pressureHPa), note: String(format: "T_LCL ≈ %.1f°C · Low LCL (<1000 m) aids tornadogenesis when shear & CAPE align.", lcl.temperatureC))

        case .lapseRate:
            let rate = MeteorologyCalculations.lapseRateCPerKm(lowerTempC: lowerTempC, lowerHeightM: 0, upperTempC: upperTempC, upperHeightM: layerThicknessM)
            sliderRow("Lower Temp (°C)", value: $lowerTempC, range: -30...45, unit: "°C")
            sliderRow("Upper Temp (°C)", value: $upperTempC, range: -65...20, unit: "°C")
            sliderRow("Layer Depth (m)", value: $layerThicknessM, range: 500...10000, unit: "m")
            resultBox("Environmental Lapse Rate", value: String(format: "%.2f °C/km", rate), note: MeteorologyCalculations.classifyLapseRate(rate))
        }
    }

    private func sliderRow(_ label: String, value: Binding<Double>, range: ClosedRange<Double>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.caption.weight(.semibold))
                Spacer()
                Text(String(format: "%.1f %@", value.wrappedValue, unit))
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(StormTheme.accentBlue)
            }
            Slider(value: value, in: range)
                .tint(StormTheme.accentBlue)
        }
    }

    private func resultBox(_ title: String, value: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(StormTheme.accentCyan)
            Text(note)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))
    }

    private func conversionGrid(_ pairs: [(String, String)]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(pairs, id: \.0) { pair in
                VStack(alignment: .leading, spacing: 2) {
                    Text(pair.0).font(.caption2).foregroundStyle(.secondary)
                    Text(pair.1).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(StormTheme.accentCyan)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(StormTheme.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}
