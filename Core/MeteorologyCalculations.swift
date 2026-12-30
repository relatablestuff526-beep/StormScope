import Foundation

/// Pure Swift meteorological computation engine based on published NWS, WMO, Bolton (1980),
/// Stull (2011), and ISA standard atmosphere formulas.
/// All internal calculations accept and return SI/standard meteorological units unless documented otherwise.
public enum MeteorologyCalculations {

    // MARK: - Vapor Pressure & Moisture

    /// Saturation vapor pressure in hPa using Bolton's (1980) refinement of Magnus-Tetens.
    public static func saturationVaporPressureHPa(tempC: Double) -> Double {
        6.112 * exp((17.67 * tempC) / (tempC + 243.5))
    }

    /// Dew point (°C) from ambient temperature (°C) and relative humidity (%).
    public static func dewPointCelsius(tempC: Double, relativeHumidity: Double) -> Double {
        let rh = max(0.1, min(100.0, relativeHumidity))
        let es = saturationVaporPressureHPa(tempC: tempC)
        let e = es * (rh / 100.0)
        let lnRatio = log(max(e, 1e-9) / 6.112)
        return (243.5 * lnRatio) / (17.67 - lnRatio)
    }

    /// Relative humidity (%) from temperature (°C) and dew point (°C).
    public static func relativeHumidityPercent(tempC: Double, dewPointC: Double) -> Double {
        let es = saturationVaporPressureHPa(tempC: tempC)
        let e = saturationVaporPressureHPa(tempC: dewPointC)
        return max(0.0, min(100.0, (e / es) * 100.0))
    }

    /// Wet-bulb temperature (°C) via Stull (2011) empirical formula (valid across typical surface conditions).
    /// Accuracy is generally within ±0.3 °C for RH 5–99% and T -20 to 50 °C.
    public static func wetBulbCelsius(tempC: Double, relativeHumidity: Double) -> Double {
        let rh = max(1.0, min(100.0, relativeHumidity))
        return tempC * atan(0.151977 * sqrt(rh + 8.313659))
            + atan(tempC + rh)
            - atan(rh - 1.676331)
            + 0.00391838 * pow(rh, 1.5) * atan(0.023101 * rh)
            - 4.686035
    }

    // MARK: - Apparent Temperature (NWS Rothfusz Heat Index & Wind Chill)

    /// NWS Heat Index (°C). Returns input temperature when below typical Heat Index applicability (T < 26.7°C / 80°F).
    public static func heatIndexCelsius(tempC: Double, relativeHumidity: Double) -> Double {
        let tF = StormUnitConverter.celsiusToFahrenheit(tempC)
        let rh = max(0.0, min(100.0, relativeHumidity))
        // Steadman simple formula check first per NWS guidance
        let simple = 0.5 * (tF + 61.0 + ((tF - 68.0) * 1.2) + (rh * 0.094))
        if (simple + tF) / 2.0 < 80.0 {
            return StormUnitConverter.fahrenheitToCelsius(simple)
        }
        // Full Rothfusz regression
        var hi = -42.379
            + 2.04901523 * tF
            + 10.14333127 * rh
            - 0.22475541 * tF * rh
            - 0.00683783 * tF * tF
            - 0.05481717 * rh * rh
            + 0.00122874 * tF * tF * rh
            + 0.00085282 * tF * rh * rh
            - 0.00000199 * tF * tF * rh * rh

        if rh < 13.0 && tF >= 80.0 && tF <= 112.0 {
            hi -= ((13.0 - rh) / 4.0) * sqrt((17.0 - abs(tF - 95.0)) / 17.0)
        } else if rh > 85.0 && tF >= 80.0 && tF <= 87.0 {
            hi += ((rh - 85.0) / 10.0) * ((87.0 - tF) / 5.0)
        }
        return StormUnitConverter.fahrenheitToCelsius(hi)
    }

    /// NWS / Environment Canada Wind Chill (°C). Defined for T <= 10°C (50°F) and wind > 1.34 m/s (3 mph).
    public static func windChillCelsius(tempC: Double, windSpeedMs: Double) -> Double {
        let tF = StormUnitConverter.celsiusToFahrenheit(tempC)
        let vMph = StormUnitConverter.msToMph(max(0.0, windSpeedMs))
        guard tF <= 50.0, vMph > 3.0 else { return tempC }
        let wcF = 35.74 + 0.6215 * tF - 35.75 * pow(vMph, 0.16) + 0.4275 * tF * pow(vMph, 0.16)
        return StormUnitConverter.fahrenheitToCelsius(wcF)
    }

    /// Combined feels-like temperature (°C).
    public static func feelsLikeCelsius(tempC: Double, relativeHumidity: Double, windSpeedMs: Double) -> Double {
        if tempC <= 10.0 && windSpeedMs > 1.34 {
            return windChillCelsius(tempC: tempC, windSpeedMs: windSpeedMs)
        }
        if tempC >= 26.7 && relativeHumidity >= 40.0 {
            return heatIndexCelsius(tempC: tempC, relativeHumidity: relativeHumidity)
        }
        return tempC
    }

    // MARK: - Altitude, Cloud Base, LCL & Lapse Rate

    /// Approximate cloud base AGL (meters) using Espy's rule: 125 m per °C dew point depression.
    public static func approximateCloudBaseMeters(tempC: Double, dewPointC: Double) -> Double {
        max(0.0, 125.0 * (tempC - dewPointC))
    }

    /// Bolton (1980) Lifting Condensation Level (LCL) temperature (°C) and height estimate AGL (m).
    public static func liftingCondensationLevel(tempC: Double, dewPointC: Double, surfacePressureHPa: Double = 1013.25) -> (temperatureC: Double, pressureHPa: Double, heightMeters: Double) {
        let tK = tempC + 273.15
        let tdK = min(tempC, dewPointC) + 273.15
        let denom = (1.0 / max(tdK - 56.0, 1.0)) + log(tK / max(tdK, 1.0)) / 800.0
        let tLclK = (1.0 / denom) + 56.0
        let tLclC = tLclK - 273.15
        // Dry adiabatic Poisson relation for pressure at LCL (kappa = 0.2857)
        let pLcl = surfacePressureHPa * pow(tLclK / tK, 1.0 / 0.285714)
        let heightM = max(0.0, (tK - tLclK) / 0.00976) // Dry adiabatic lapse ~9.76 °C/km
        return (tLclC, pLcl, heightM)
    }

    /// Pressure altitude (meters) using ISA troposphere relation.
    public static func pressureAltitudeMeters(fieldElevationMeters: Double, altimeterHPa: Double) -> Double {
        let stdHPa = 1013.25
        let deltaMeters = 44330.769 * (1.0 - pow(max(altimeterHPa, 100.0) / stdHPa, 0.190263))
        return fieldElevationMeters + deltaMeters
    }

    /// Density altitude (meters) using ISA deviation approximation.
    /// DA = PA + 120 * (OAT_C - ISA_C) in feet, converted to meters.
    public static func densityAltitudeMeters(fieldElevationMeters: Double, altimeterHPa: Double, outsideTempC: Double) -> Double {
        let paMeters = pressureAltitudeMeters(fieldElevationMeters: fieldElevationMeters, altimeterHPa: altimeterHPa)
        let paFeet = StormUnitConverter.metersToFeet(paMeters)
        let isaTempC = 15.0 - 0.006496 * paMeters
        let daFeet = paFeet + 118.8 * (outsideTempC - isaTempC)
        return StormUnitConverter.feetToMeters(daFeet)
    }

    /// Environmental lapse rate (°C / km) between lower and upper temperatures/heights.
    /// Positive value means temperature decreases with height.
    public static func lapseRateCPerKm(lowerTempC: Double, lowerHeightM: Double, upperTempC: Double, upperHeightM: Double) -> Double {
        let dzKm = (upperHeightM - lowerHeightM) / 1000.0
        guard abs(dzKm) > 0.001 else { return 0 }
        return (lowerTempC - upperTempC) / dzKm
    }

    public static func classifyLapseRate(_ rateCPerKm: Double) -> String {
        switch rateCPerKm {
        case ..<0: return "Inversion (Very Stable)"
        case 0..<4.5: return "Strongly Stable"
        case 4.5..<6.0: return "Weakly Stable / Moist"
        case 6.0..<8.0: return "Conditionally Unstable"
        case 8.0..<9.8: return "Steep / Unstable"
        default: return "Superadiabatic"
        }
    }

    // MARK: - Kinematics: Wind Vectors, Shear & SRH Proxy

    public static func windComponents(speedMs: Double, directionFromDeg: Double) -> (u: Double, v: Double) {
        let rad = directionFromDeg * .pi / 180.0
        return (-speedMs * sin(rad), -speedMs * cos(rad))
    }

    /// Magnitude (m/s) of bulk vector wind shear between two atmospheric levels.
    public static func bulkWindShearMs(
        lowerSpeedMs: Double, lowerDirDeg: Double,
        upperSpeedMs: Double, upperDirDeg: Double
    ) -> Double {
        let l = windComponents(speedMs: lowerSpeedMs, directionFromDeg: lowerDirDeg)
        let u = windComponents(speedMs: upperSpeedMs, directionFromDeg: upperDirDeg)
        return hypot(u.u - l.u, u.v - l.v)
    }

    /// Estimated 0–3 km / 3-level Storm-Relative Helicity proxy (m²/s²) using surface, 850 hPa, and 500 hPa winds
    /// and a simplified Bunkers right-mover storm motion vector (75% of mean wind + 7.5 m/s deviated 90° right of shear).
    /// NOTE: Always label as an estimated multi-level proxy (not a full rawinsonde hodograph integration).
    public static func estimatedSRHProxy(
        surfaceSpeedMs: Double, surfaceDirDeg: Double,
        wind850SpeedMs: Double, wind850DirDeg: Double,
        wind500SpeedMs: Double, wind500DirDeg: Double
    ) -> Double {
        let w0 = windComponents(speedMs: surfaceSpeedMs, directionFromDeg: surfaceDirDeg)
        let w1 = windComponents(speedMs: wind850SpeedMs, directionFromDeg: wind850DirDeg)
        let w2 = windComponents(speedMs: wind500SpeedMs, directionFromDeg: wind500DirDeg)

        let meanU = (w0.u + w1.u + w2.u) / 3.0
        let meanV = (w0.v + w1.v + w2.v) / 3.0
        let shearU = w2.u - w0.u
        let shearV = w2.v - w0.v
        let shearMag = max(hypot(shearU, shearV), 0.001)
        // Right-of-shear unit vector: (shearV, -shearU) / |shear|
        let stormU = meanU + 7.5 * (shearV / shearMag)
        let stormV = meanV - 7.5 * (shearU / shearMag)

        // Shoelace-equivalent discrete helicity sum between layer segments (0 -> 850 -> ~700 proxy midpoint)
        let sr0 = (u: w0.u - stormU, v: w0.v - stormV)
        let sr1 = (u: w1.u - stormU, v: w1.v - stormV)
        let sr2 = (u: 0.5 * (w1.u + w2.u) - stormU, v: 0.5 * (w1.v + w2.v) - stormV)

        let h01 = (sr1.u * sr0.v) - (sr0.u * sr1.v)
        let h12 = (sr2.u * sr1.v) - (sr1.u * sr2.v)
        return h01 + h12
    }

    /// Approximate synoptic storm motion vector (speed m/s, direction moving *towards* deg) from 700/500 hPa mean wind.
    public static func estimatedSteeringMotion(
        wind850SpeedMs: Double, wind850DirDeg: Double,
        wind500SpeedMs: Double, wind500DirDeg: Double
    ) -> (speedMs: Double, headingDeg: Double) {
        let l = windComponents(speedMs: wind850SpeedMs, directionFromDeg: wind850DirDeg)
        let u = windComponents(speedMs: wind500SpeedMs, directionFromDeg: wind500DirDeg)
        let mu = 0.75 * (0.4 * l.u + 0.6 * u.u)
        let mv = 0.75 * (0.4 * l.v + 0.6 * u.v)
        let speed = hypot(mu, mv)
        var heading = atan2(mu, mv) * 180.0 / .pi
        if heading < 0 { heading += 360.0 }
        return (speed, heading)
    }

    // MARK: - Heat Index / Pressure Tendency / Moon Phase

    public static func pressureTrendLabel(deltaHPaOver3Hours: Double?) -> String {
        guard let d = deltaHPaOver3Hours else { return "Steady" }
        switch d {
        case 1.5...: return "Rising Rapidly"
        case 0.5..<1.5: return "Rising"
        case -0.5..<0.5: return "Steady"
        case -1.5 ..< -0.5: return "Falling"
        default: return "Falling Rapidly"
        }
    }

    /// Synodic moon phase calculation (0 = New Moon, 0.5 = Full Moon, 1.0 = New Moon).
    public static func moonPhase(for date: Date = Date()) -> (phase: Double, illumination: Double, name: String) {
        let knownNewMoon = Date(timeIntervalSince1970: 947182440) // 2000-01-06 18:14 UTC
        let synodicPeriod = 29.530588853 * 86400.0
        let elapsed = date.timeIntervalSince(knownNewMoon)
        var phase = elapsed.truncatingRemainder(dividingBy: synodicPeriod) / synodicPeriod
        if phase < 0 { phase += 1.0 }
        let illumination = 0.5 * (1.0 - cos(2.0 * .pi * phase))

        let name: String
        switch phase {
        case 0..<0.03, 0.97...1.0: name = "New Moon"
        case 0.03..<0.22: name = "Waxing Crescent"
        case 0.22..<0.28: name = "First Quarter"
        case 0.28..<0.47: name = "Waxing Gibbous"
        case 0.47..<0.53: name = "Full Moon"
        case 0.53..<0.72: name = "Waning Gibbous"
        case 0.72..<0.78: name = "Last Quarter"
        default: name = "Waning Crescent"
        }
        return (phase, illumination, name)
    }

    /// Air mass classification heuristic using surface temperature (°C) and dew point (°C).
    public static func classifyAirMass(tempC: Double, dewPointC: Double) -> String {
        switch (tempC, dewPointC) {
        case (..<(-2), _): return "Continental Polar / Arctic (cP/cA)"
        case (_, 18...): return "Maritime Tropical (mT)"
        case (24..., ..<10): return "Continental Tropical (cT)"
        case (5..<24, 10..<18): return "Modified Maritime / Warm Sector"
        case (5..<24, ..<10): return "Continental Polar (cP)"
        default: return "Maritime Polar (mP)"
        }
    }

    /// Qualitative frontal boundary hint from 6-hour temperature, dew point, pressure, and wind shift.
    public static func detectFrontHint(
        tempDeltaC: Double,
        dewPointDeltaC: Double,
        pressureDeltaHPa: Double,
        windShiftDegrees: Double
    ) -> String {
        let absShift = min(abs(windShiftDegrees), 360.0 - abs(windShiftDegrees))
        if tempDeltaC <= -3.0 && dewPointDeltaC <= -2.0 && pressureDeltaHPa >= 1.5 && absShift >= 35 {
            return "Possible Cold Front Passage"
        } else if tempDeltaC >= 3.0 && dewPointDeltaC >= 2.0 && absShift >= 30 {
            return "Possible Warm Front Passage"
        } else if pressureDeltaHPa <= -2.5 && dewPointDeltaC >= 1.5 {
            return "Approaching Trough / Low Pressure"
        } else if dewPointDeltaC <= -4.0 && abs(tempDeltaC) < 2.0 {
            return "Possible Dryline / Moisture Boundary"
        }
        return "No Strong Frontal Signature Detected"
    }
}
