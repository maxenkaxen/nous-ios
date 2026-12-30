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
        let send = app.webViews.buttons["Skicka"].firstMatch
        XCTAssertTrue(send.isHittable)
        send.tap()
        XCTAssertTrue(app.webViews.staticTexts["Tack"].waitForExistence(timeout: 10))
        // Ett svep från kanten går tillbaka.
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.45))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.45)))
        XCTAssertTrue(app.webViews.staticTexts["Flocken"].waitForExistence(timeout: 10), "ett svep från kanten går tillbaka")
    }

    /// Går till hemskärmen medan Skatan jobbar och tar bilder av Dynamic Island, liten och stor.
    @MainActor func testTheIslandShowsTheWork() throws {
        let app = start("on"), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 90))
        // Provläget provar ön två gånger, och den sista står kvar.
        sleep(14)
        XCUIDevice.shared.press(.home)
        sleep(3)
        try photo("on-hem")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1.2)
        sleep(2)
        try photo("on-stor")
        let seen = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Skatan' OR label CONTAINS 'butikens'")).allElementsBoundByIndex
        XCTAssertFalse(seen.isEmpty, "ön syns inte på hemskärmen")
    }

    /// Bygget säger var bilderna ska ligga.
    @MainActor private func photo(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["MAPP"] else { return }
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }
}
