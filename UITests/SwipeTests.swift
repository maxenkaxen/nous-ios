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
        app.buttons["Bottar"].tap()
        XCTAssertTrue(vera.waitForExistence(timeout: 5))
        app.buttons["Chatt"].tap()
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
}
