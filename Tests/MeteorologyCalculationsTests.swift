import XCTest
@testable import StormScope

final class MeteorologyCalculationsTests: XCTestCase {

    func testDewPointAndRelativeHumidityRoundTrip() {
        let tempC = 25.0
        let rh = 60.0
        let td = MeteorologyCalculations.dewPointCelsius(tempC: tempC, relativeHumidity: rh)
        XCTAssertEqual(td, 16.7, accuracy: 0.3)

        let recomputedRH = MeteorologyCalculations.relativeHumidityPercent(tempC: tempC, dewPointC: td)
        XCTAssertEqual(recomputedRH, rh, accuracy: 0.2)
    }

    func testHeatIndexNWSReference() {
        // Known NWS table value: 90°F (32.22°C), 70% RH -> Heat Index ~105°F–106°F
        let hiC = MeteorologyCalculations.heatIndexCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(90.0), relativeHumidity: 70.0)
        let hiF = StormUnitConverter.celsiusToFahrenheit(hiC)
        XCTAssertEqual(hiF, 105.0, accuracy: 2.0)
    }

    func testWindChillNWSReference() {
        // Known NWS table value: 0°F (-17.78°C), 15 mph -> Wind Chill ~-19°F
        let wcC = MeteorologyCalculations.windChillCelsius(tempC: StormUnitConverter.fahrenheitToCelsius(0.0), windSpeedMs: StormUnitConverter.mphToMs(15.0))
        let wcF = StormUnitConverter.celsiusToFahrenheit(wcC)
        XCTAssertEqual(wcF, -19.0, accuracy: 1.0)
    }

    func testWetBulbStullReference() {
        // Stull (2011) benchmark: T = 20°C, RH = 50% -> Tw ≈ 13.7°C
        let tw = MeteorologyCalculations.wetBulbCelsius(tempC: 20.0, relativeHumidity: 50.0)
        XCTAssertEqual(tw, 13.7, accuracy: 0.5)
    }

    func testCloudBaseAndBoltonLCL() {
        // T=25°C, Td=15°C -> Espy cloud base = 125 * 10 = 1250 m
        let espy = MeteorologyCalculations.approximateCloudBaseMeters(tempC: 25.0, dewPointC: 15.0)
        XCTAssertEqual(espy, 1250.0, accuracy: 0.1)

        let lcl = MeteorologyCalculations.liftingCondensationLevel(tempC: 25.0, dewPointC: 15.0, surfacePressureHPa: 1013.25)
        XCTAssertGreaterThan(lcl.heightMeters, 1100)
        XCTAssertLessThan(lcl.heightMeters, 1400)
        XCTAssertLessThan(lcl.pressureHPa, 1013.25)
    }

    func testDensityAltitudeAtStandardConditions() {
        let da = MeteorologyCalculations.densityAltitudeMeters(fieldElevationMeters: 0.0, altimeterHPa: 1013.25, outsideTempC: 15.0)
        XCTAssertEqual(da, 0.0, accuracy: 5.0)
    }

    func testLapseRateAndClassification() {
        let rate = MeteorologyCalculations.lapseRateCPerKm(lowerTempC: 20, lowerHeightM: 0, upperTempC: -15, upperHeightM: 5000)
        XCTAssertEqual(rate, 7.0, accuracy: 0.01)
        XCTAssertEqual(MeteorologyCalculations.classifyLapseRate(rate), "Conditionally Unstable")
        XCTAssertEqual(MeteorologyCalculations.classifyLapseRate(-2.0), "Inversion (Very Stable)")
    }

    func testBulkWindShearAndSRHProxy() {
        // South wind 10 m/s at surface, West wind 30 m/s at 500 hPa -> shear magnitude = sqrt(10^2 + 30^2) ≈ 31.62 m/s
        let shear = MeteorologyCalculations.bulkWindShearMs(lowerSpeedMs: 10, lowerDirDeg: 180, upperSpeedMs: 30, upperDirDeg: 270)
        XCTAssertEqual(shear, sqrt(1000.0), accuracy: 0.1)

        let srh = MeteorologyCalculations.estimatedSRHProxy(
            surfaceSpeedMs: 8, surfaceDirDeg: 140,
            wind850SpeedMs: 20, wind850DirDeg: 210,
            wind500SpeedMs: 30, wind500DirDeg: 255
        )
        XCTAssertGreaterThan(srh, 0.0) // Veering clockwise hodograph should yield positive helicity
    }

    func testMoonPhaseBounds() {
        let m = MeteorologyCalculations.moonPhase(for: Date())
        XCTAssertGreaterThanOrEqual(m.phase, 0.0)
        XCTAssertLessThanOrEqual(m.phase, 1.0)
        XCTAssertGreaterThanOrEqual(m.illumination, 0.0)
        XCTAssertLessThanOrEqual(m.illumination, 1.0)
        XCTAssertFalse(m.name.isEmpty)
    }

    func testAirMassAndFrontHint() {
        XCTAssertTrue(MeteorologyCalculations.classifyAirMass(tempC: 28, dewPointC: 21).contains("mT"))
        let hint = MeteorologyCalculations.detectFrontHint(tempDeltaC: -5.0, dewPointDeltaC: -4.0, pressureDeltaHPa: 2.5, windShiftDegrees: 60)
        XCTAssertEqual(hint, "Possible Cold Front Passage")
    }
}
