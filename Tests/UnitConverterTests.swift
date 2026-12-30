import XCTest
@testable import StormScope

final class UnitConverterTests: XCTestCase {

    func testTemperatureConversions() {
        XCTAssertEqual(StormUnitConverter.celsiusToFahrenheit(0), 32, accuracy: 0.001)
        XCTAssertEqual(StormUnitConverter.celsiusToFahrenheit(100), 212, accuracy: 0.001)
        XCTAssertEqual(StormUnitConverter.fahrenheitToCelsius(-40), -40, accuracy: 0.001)
        XCTAssertEqual(StormUnitConverter.celsiusToKelvin(0), 273.15, accuracy: 0.001)
    }

    func testWindSpeedConversions() {
        XCTAssertEqual(StormUnitConverter.msToKmh(10), 36, accuracy: 0.001)
        XCTAssertEqual(StormUnitConverter.msToMph(10), 22.369, accuracy: 0.01)
        XCTAssertEqual(StormUnitConverter.msToKnots(10), 19.438, accuracy: 0.01)
        XCTAssertEqual(StormUnitConverter.convertWind(50, from: .knots, to: .mph), 57.539, accuracy: 0.05)
    }

    func testPressureConversions() {
        XCTAssertEqual(StormUnitConverter.hPaToInHg(1013.25), 29.921, accuracy: 0.01)
        XCTAssertEqual(StormUnitConverter.paToHPa(101896.44), 1018.96, accuracy: 0.01)
        XCTAssertEqual(StormUnitConverter.convertPressure(1000, from: .hPa, to: .mmHg), 750.06, accuracy: 0.1)
    }

    func testDistanceAndPrecipConversions() {
        XCTAssertEqual(StormUnitConverter.mmToInches(25.4), 1.0, accuracy: 0.001)
        XCTAssertEqual(StormUnitConverter.kmToMiles(16.09344), 10.0, accuracy: 0.01)
        XCTAssertEqual(StormUnitConverter.metersToFeet(1000), 3280.84, accuracy: 0.1)
    }

    func testCompassCardinalDirections() {
        XCTAssertEqual(StormUnitConverter.cardinalDirection(fromDegrees: 0), "N")
        XCTAssertEqual(StormUnitConverter.cardinalDirection(fromDegrees: 360), "N")
        XCTAssertEqual(StormUnitConverter.cardinalDirection(fromDegrees: 90), "E")
        XCTAssertEqual(StormUnitConverter.cardinalDirection(fromDegrees: 225), "SW")
        XCTAssertEqual(StormUnitConverter.degrees(fromCardinal: "NW"), 315)
        XCTAssertEqual(StormUnitConverter.cardinalDirection(fromDegrees: nil), "--")
    }

    func testFormattingPreferences() {
        XCTAssertEqual(StormUnitConverter.formatTemperature(0, prefs: .imperial), "32°F")
        XCTAssertEqual(StormUnitConverter.formatTemperature(0, prefs: .metric), "0°C")
        XCTAssertEqual(StormUnitConverter.formatTemperature(nil, prefs: .imperial), "--")
    }
}
