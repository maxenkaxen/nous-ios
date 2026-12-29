import XCTest

/// Sveper på riktigt i simulatorn, med påhittat innehåll. Körs när bygget tar bilder.
final class SwipeTests: XCTestCase {
    @MainActor private func start(_ page: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Stilla linjer, annars väntar provet på att teckningarna ska sluta röra sig.
        app.launchArguments = ["-demo", "-vy", page, "-stilla"]
        app.launch()
        return app
    }

    @MainActor private func row(_ name: String, _ app: XCUIApplication) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch }

    /// Knappen som går att trycka på. Fler än en vore ett fel för den som använder VoiceOver.
    @MainActor private func press(_ name: String, _ app: XCUIApplication) {
        let all = app.buttons.matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex
        XCTAssertEqual(all.count, 1, "\(name): \(all.map { "\($0.frame) \($0.isHittable)" })")
        all.first { $0.isHittable }?.tap()
    }

    @MainActor func testSwipingBetweenChatAndBots() {
        let app = start("ny"), chat = app.buttons["Ny chatt"], vera = row("Vera", app)
        XCTAssertTrue(chat.waitForExistence(timeout: 60))
        app.swipeLeft()
        XCTAssertTrue(vera.waitForExistence(timeout: 5), "ett svep åt vänster visar bottarna")
        XCTAssertTrue(chat.waitForNonExistence(timeout: 5))
        // Ett svep som börjar på en rad öppnar inte boten.
        vera.swipeRight()
        XCTAssertTrue(chat.waitForExistence(timeout: 5), "ett svep åt höger går tillbaka till chatten")
        XCTAssertTrue(vera.waitForNonExistence(timeout: 5))
        // Flikarna gör samma sak.
        press("Bottar", app)
        XCTAssertTrue(vera.waitForExistence(timeout: 5))
        press("Chatt", app)
        XCTAssertTrue(chat.waitForExistence(timeout: 5))
        XCTAssertTrue(vera.waitForNonExistence(timeout: 5))
    }

    @MainActor func testABotOpensAndSwipesBack() {
        let app = start("bottar"), ivar = row("Ivar", app), back = app.buttons["Alla bottar"]
        XCTAssertTrue(ivar.waitForExistence(timeout: 60))
        // Listan går att rulla, och ett tryck öppnar.
        app.swipeUp()
        app.swipeDown()
        ivar.tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["Sover"].waitForExistence(timeout: 5) || app.staticTexts["Sover"].exists || app.images["Sover"].exists, "det syns i chatten att boten sover")
        app.swipeRight()
        XCTAssertTrue(row("Vera", app).waitForExistence(timeout: 5))
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
    }

    @MainActor func testTheConversationIsStillThere() {
        let app = start("chatt"), copy = app.buttons["Kopiera svaret"].firstMatch, vera = row("Vera", app)
        XCTAssertTrue(copy.waitForExistence(timeout: 60))
        app.swipeLeft()
        XCTAssertTrue(vera.waitForExistence(timeout: 5))
        app.swipeRight()
        XCTAssertTrue(copy.waitForExistence(timeout: 5), "samtalet är kvar när man kommer tillbaka")
    }

    /// Går till hemskärmen medan Vera jobbar och tar bilder av Dynamic Island, liten och stor.
    @MainActor func testTheIslandShowsTheWork() throws {
        let app = start("on"), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(app.buttons["Ny chatt"].waitForExistence(timeout: 60))
        // Provläget provar ön tre gånger, och den sista står kvar.
        sleep(17)
        XCUIDevice.shared.press(.home)
        sleep(3)
        try photo("on-hem")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1.2)
        sleep(2)
        try photo("on-stor")
        let seen = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Vera' OR label CONTAINS 'värmepumpar'")).allElementsBoundByIndex
        XCTAssertFalse(seen.isEmpty, "ön syns inte på hemskärmen")
    }

    /// Bygget säger var bilderna ska ligga.
    @MainActor private func photo(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["MAPP"] else { return }
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }
}
