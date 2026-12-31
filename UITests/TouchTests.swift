import UIKit
import XCTest

/// Trycker och skriver på riktigt i simulatorn, med påhittat innehåll. Körs när bygget tar bilder.
final class TouchTests: XCTestCase {
    @MainActor private func start(_ scene: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-demo", scene]
        app.launch()
        return app
    }

    @MainActor private func row(_ name: String, _ app: XCUIApplication) -> XCUIElement { app.webViews.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch }

    /// Menyn, flocken, en bot, tangentbordet och vägen tillbaka.
    @MainActor func testWritingToABot() throws {
        let app = start("chatt"), menu = app.webViews.buttons["Öppna menyn"]
        XCTAssertTrue(menu.waitForExistence(timeout: 90))
        menu.tap()
        let bots = app.webViews.buttons["Bottar"]
        XCTAssertTrue(bots.waitForExistence(timeout: 10))
        bots.tap()
        let duva = row("Duvan", app)
        XCTAssertTrue(duva.waitForExistence(timeout: 10))
        duva.tap()
        let field = app.webViews.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15))
        field.typeText("Tack")
        sleep(1)
        try photo("tangentbord")
        let keys = app.keyboards.firstMatch.frame
        XCTAssertLessThanOrEqual(field.frame.maxY, keys.minY + 1, "fältet ska synas ovanför tangentbordet")
        XCTAssertGreaterThan(field.frame.maxY, keys.minY - 90, "fältet ska ligga direkt ovanför tangentbordet")
        XCTAssertFalse(app.toolbars.firstMatch.exists, "ingen extra rad ovanför tangentbordet")
        // Kortet i chatten har också en knapp som heter så. Fältets är den sista.
        let all = app.webViews.buttons.matching(identifier: "Skicka"), send = all.element(boundBy: all.count - 1)
        XCTAssertTrue(send.isHittable)
        send.tap()
        XCTAssertTrue(app.webViews.staticTexts["Tack"].waitForExistence(timeout: 10))
        // Ett svep från kanten går tillbaka.
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.45))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.45)))
        XCTAssertTrue(app.webViews.staticTexts["Flocken"].waitForExistence(timeout: 10), "ett svep från kanten går tillbaka")
    }

    /// Sidochattarna dras fram var som helst i chatten, och en bot lämnas på samma sätt.
    @MainActor func testSwipingBetweenTheScreens() throws {
        let app = start("svar"), menu = app.webViews.buttons["Öppna menyn"], bots = app.webViews.buttons["Bottar"]
        func drag(_ from: CGVector, _ to: CGVector) { app.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to)) }
        XCTAssertTrue(menu.waitForExistence(timeout: 90))
        XCTAssertTrue(app.webViews.buttons["Svara om"].waitForExistence(timeout: 20), "svaret blir klart")
        // Flera gånger, på olika höjd: över texten, mellan styckena och i det tomma. Ett enda missat svep ska synas.
        var missed: [Int] = []
        for (turn, y) in [0.45, 0.33, 0.66, 0.52, 0.29].enumerated() {
            drag(CGVector(dx: 0.35, dy: y), CGVector(dx: 0.9, dy: y + 0.01))
            guard bots.waitForExistence(timeout: 6) else {
                missed.append(turn)
                try photo("svep-miss-\(turn)")
                continue
            }
            sleep(1)
            XCTAssertTrue(bots.isHittable)
            if turn == 0 { try photo("svep-meny") }
            drag(CGVector(dx: 0.7, dy: 0.6), CGVector(dx: 0.1, dy: 0.6))
            XCTAssertTrue(bots.waitForNonExistence(timeout: 10), "ett svep åt vänster stänger")
        }
        XCTAssertEqual(missed, [], "varje svep åt höger visar sidochattarna")
        drag(CGVector(dx: 0.5, dy: 0.3), CGVector(dx: 0.52, dy: 0.6))
        sleep(1)
        XCTAssertFalse(bots.exists, "att rulla öppnar inget")
        menu.tap()
        let duva = row("Duvan", app)
        XCTAssertTrue(duva.waitForExistence(timeout: 10))
        sleep(1)
        duva.tap()
        XCTAssertTrue(app.webViews.staticTexts["Sköter mejlen"].waitForExistence(timeout: 10))
        sleep(1)
        drag(CGVector(dx: 0.3, dy: 0.7), CGVector(dx: 0.9, dy: 0.7))
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "ett svep var som helst går tillbaka")
    }

    /// Ikonens meny leder rätt, och en länk från en widget ger en ny fråga med tangentbordet uppe.
    @MainActor func testTheShortcuts() throws {
        let app = start("svar"), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(app.webViews.buttons["Svara om"].waitForExistence(timeout: 90))
        XCUIDevice.shared.press(.home)
        sleep(2)
        let icon = home.icons["Hugin"].firstMatch
        for _ in 0..<4 where !(icon.exists && icon.isHittable) {
            home.swipeLeft()
            sleep(1)
        }
        icon.press(forDuration: 1.6)
        let row = home.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Bottar")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "ikonen har en meny")
        sleep(1)
        try photo("genvagar")
        row.tap()
        let flock = app.webViews.staticTexts["Flocken"].waitForExistence(timeout: 45)
        if !flock { try photo("fel-genvag") }
        XCTAssertTrue(flock, "raden Bottar öppnar flocken")
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: "nous://ny")))
        let keys = app.keyboards.firstMatch.waitForExistence(timeout: 45)
        if !keys { try photo("fel-genvag") }
        XCTAssertTrue(keys, "tangentbordet kommer upp av sig självt")
        XCTAssertTrue(app.webViews.staticTexts["Vad undrar du?"].exists)
        sleep(1)
        try photo("genvag-ny")
    }

    /// Går till hemskärmen medan Skatan jobbar och tar bilder av Dynamic Island, liten och stor.
    @MainActor func testTheIslandShowsTheWork() throws { try island("on", "Skatan", photos: "on") }

    /// En vanlig chatt har ingen fågel, så där ska ön visa prickarna.
    @MainActor func testTheIslandShowsTheDots() throws { try island("on.chatt", "Chatt", photos: "on-prickar") }

    /// Något ljust på svart i en ruta av skärmen. En tom ö är bara svart, och finns den inte syns hemskärmens bakgrund.
    @MainActor private func drawn(_ box: CGRect) -> Bool {
        guard let all = XCUIScreen.main.screenshot().image.cgImage,
              let part = all.cropping(to: CGRect(x: box.minX * CGFloat(all.width), y: box.minY * CGFloat(all.height), width: box.width * CGFloat(all.width), height: box.height * CGFloat(all.height)).integral) else { return false }
        let wide = part.width, high = part.height
        var pixels = [UInt8](repeating: 0, count: wide * high * 4)
        pixels.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: wide * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(part, in: CGRect(x: 0, y: 0, width: wide, height: high))
        }
        var dark = 0, light = 0
        for at in stride(from: 0, to: pixels.count, by: 4) {
            let most = max(pixels[at], pixels[at + 1], pixels[at + 2])
            if most < 40 { dark += 1 } else if most > 150 { light += 1 }
        }
        return dark > wide * high / 4 && light > 20
    }

    @MainActor private func island(_ scene: String, _ title: String, photos: String) throws {
        let app = start(scene), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 90))
        // Provläget provar ön två gånger, och bara den ena står kvar.
        sleep(14)
        XCUIDevice.shared.press(.home)
        sleep(3)
        // iOS ritar ön i bakgrunden och avbryter om det tar för lång tid. På en långsam Mac behövs fler försök.
        var small = drawn(CGRect(x: 0.262, y: 0.028, width: 0.063, height: 0.018))
        for _ in 0..<5 where !small {
            sleep(8)
            small = drawn(CGRect(x: 0.262, y: 0.028, width: 0.063, height: 0.018))
        }
        try photo("\(photos)-hem")
        XCTAssertTrue(small, "ön är tom på hemskärmen")
        var large = false
        for _ in 0..<3 where !large {
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1.2)
            sleep(2)
            large = drawn(CGRect(x: 0.4, y: 0.06, width: 0.2, height: 0.023))
            try photo("\(photos)-stor")
            if !large { sleep(5) }
        }
        XCTAssertTrue(large, "ön är tom när den är stor")
        let seen = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", title)).allElementsBoundByIndex
        XCTAssertFalse(seen.isEmpty, "ön syns inte på hemskärmen")
    }

    /// Bygget säger var bilderna ska ligga.
    @MainActor private func photo(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["MAPP"] else { return }
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }
}
