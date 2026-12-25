import XCTest

final class DrowordUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing \(element)", file: file, line: line)
        element.tap()
    }

    @MainActor
    func testLessonOpensAndCloses() {
        let start = app.buttons["lesson.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        start.tap()

        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertFalse(start.isHittable)
        close.tap()

        XCTAssertTrue(start.waitForExistence(timeout: 5))
    }

    @MainActor
    func testPathStepRunsToResults() {
        tap(app.buttons["home.path"], timeout: 15)
        XCTAssertTrue(app.staticTexts["Your path"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["0 of 3 steps"].exists)

        tap(button(containing: "Start"))
        tap(button(containing: "Let's practice"))

        tap(button(containing: "la plage"))
        tap(button(containing: "Continue"))
        tap(button(containing: "le pain"))
        tap(button(containing: "Continue"))

        tap(button(containing: "Skip"))
        XCTAssertTrue(app.staticTexts["Step done"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2 of 2 right"].exists)
        tap(button(containing: "Done"))

        XCTAssertTrue(app.staticTexts["1 of 3 steps"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Être"].exists)
    }

    private func openLanguagePair() {
        tap(app.buttons["home.settings"], timeout: 15)
        tap(button(containing: "Language Pair"))
        XCTAssertTrue(app.buttons["native.Русский"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSwitchingTheAppLanguageAsksAndStaysOnLanguagePair() {
        openLanguagePair()

        tap(app.buttons["native.Русский"])
        XCTAssertTrue(app.staticTexts["Switch the app to Русский too?"].waitForExistence(timeout: 5))
        tap(app.buttons["alert.primary"])

        XCTAssertTrue(app.staticTexts["Языковая пара"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["native.English"].waitForExistence(timeout: 5))

        tap(app.buttons["native.English"])
        tap(app.buttons["alert.primary"])
        XCTAssertTrue(app.staticTexts["Language Pair"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testKeepingTheAppLanguage() {
        openLanguagePair()

        tap(app.buttons["native.Русский"])
        tap(app.buttons["alert.secondary"])

        XCTAssertTrue(app.staticTexts["Language Pair"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Языковая пара"].exists)
    }
}
