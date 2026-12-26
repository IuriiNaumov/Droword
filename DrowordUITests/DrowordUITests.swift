import XCTest

final class DrowordUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if name.contains("WithoutAI") { app.launchArguments.append("-uiTestingNoAI") }
        if name.contains("Alphabet") { app.launchArguments.append("-uiTestingRussian") }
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

    @MainActor
    func testDictionarySearchFindsASeededWord() {
        tap(app.buttons["Dictionary"].firstMatch, timeout: 15)
        let search = app.textFields["Search words, translations, examples..."]
        tap(search)
        search.typeText("pomme")

        XCTAssertTrue(app.staticTexts["la pomme"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["le chat"].exists)
    }

    @MainActor
    func testPracticeStartsWithSeededWords() {
        tap(app.buttons["Practice"].firstMatch, timeout: 15)
        XCTAssertTrue(app.staticTexts["Practice"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Add a word"].exists)
    }

    @MainActor
    func testAddWordOpensWithKeyboardAndCloses() {
        tap(app.buttons["Add"].firstMatch, timeout: 15)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["Close"].firstMatch)
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 5))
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

    private let lessonPairs = [
        ("la plage", "beach"), ("le pain", "bread"), ("la maison", "house"), ("le chat", "cat"),
        ("la pomme", "apple"), ("le livre", "book"), ("la voiture", "car"), ("le jardin", "garden")
    ]

    private func answerCurrentQuestion() -> Bool {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            for (word, translation) in lessonPairs {
                let prompt = app.staticTexts[word.prefix(1).uppercased() + word.dropFirst()]
                let option = app.buttons[translation]
                if prompt.exists, prompt.isHittable, option.exists, option.isEnabled, option.isHittable {
                    option.tap()
                    return true
                }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return false
    }

    @MainActor
    func testFullLessonReachesResults() {
        tap(app.buttons["lesson.start"], timeout: 15)
        for index in 0..<lessonPairs.count {
            XCTAssertTrue(answerCurrentQuestion(), "No question \(index + 1)")
            let next = app.buttons["Continue"].firstMatch
            tap(next)
            _ = next.waitForNonExistence(timeout: 3)
        }

        let results = app.staticTexts["Best streak"]
        if !results.waitForExistence(timeout: 4) {
            app.tap()
        }
        XCTAssertTrue(results.waitForExistence(timeout: 10))
        tap(app.buttons["Close"].firstMatch)
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["lesson.start"].exists)
    }

    @MainActor
    func testAddingAWordWithoutAIStillSavesItAndShowsTheLimit() {
        tap(app.buttons["Add"].firstMatch, timeout: 15)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("la mer")
        tap(app.buttons["addword.submit"])

        XCTAssertTrue(app.buttons["Get PRO"].waitForExistence(timeout: 5))
        tap(app.buttons["Tomorrow then"])
        XCTAssertTrue(app.buttons["addword.submit"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Get PRO"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 5))

        tap(app.buttons["Dictionary"].firstMatch)
        let search = app.textFields["Search words, translations, examples..."]
        tap(search)
        search.typeText("mer")
        XCTAssertTrue(app.staticTexts["la mer"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testWordPackAddAll() {
        tap(app.buttons["home.packs"], timeout: 15)
        tap(button(containing: "Basics"))
        tap(button(containing: "Add all"))
        XCTAssertTrue(app.staticTexts["All done!"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 words added to your dictionary"].exists)
        tap(app.buttons["Continue"].firstMatch)
    }

    @MainActor
    func testAlphabetOpensFromThePath() {
        tap(app.buttons["home.path"], timeout: 15)
        let alphabet = app.buttons["path.alphabet"]
        if !alphabet.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        tap(alphabet)
        XCTAssertTrue(app.staticTexts["Alphabet"].waitForExistence(timeout: 5))
        let letter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Б")).firstMatch
        tap(letter)
        XCTAssertTrue(letter.exists)
    }
}
