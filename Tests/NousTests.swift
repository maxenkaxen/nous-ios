import SwiftUI
import XCTest
@testable import Nous

final class NousTests: XCTestCase {
    func testAppIsOneDarkSwedishApp() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "se.nous.app")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String, "Dark")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDevelopmentRegion") as? String, "sv")
        XCTAssertNotEqual(Signing.build, "?")
    }

    func testColorFromHex() {
        let color = Color(hex: 0x3B0B17).resolve(in: EnvironmentValues())
        XCTAssertEqual(color.red, 59 / 255, accuracy: 0.002)
        XCTAssertEqual(color.green, 11 / 255, accuracy: 0.002)
        XCTAssertEqual(color.blue, 23 / 255, accuracy: 0.002)
    }

    func testExpiryIsReadFromProfile() throws {
        let plist = #"<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>ExpirationDate</key><date>2027-01-04T17:05:00Z</date></dict></plist>"#
        // Runt om ligger signaturen, som inte är text.
        let profile = Data([0x30, 0x82, 0xFF]) + Data(plist.utf8) + Data([0x00, 0xA0])
        let date = try XCTUnwrap(Signing.date(in: profile))
        XCTAssertEqual(date.timeIntervalSince1970, 1_799_082_300)
        let text = Signing.text(date, zone: try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm")))
        XCTAssertTrue(text.contains("måndag") && text.contains("4 januari") && text.contains("18:05"), text)
    }

    func testBrokenProfileGivesNothing() {
        XCTAssertNil(Signing.date(in: Data()))
        XCTAssertNil(Signing.date(in: Data("</plist><?xml".utf8)))
    }
}
