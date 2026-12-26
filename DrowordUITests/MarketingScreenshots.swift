import XCTest

final class MarketingScreenshots: XCTestCase {
    private struct Run: Decodable {
        let seed: String
        let out: String
        let continueLabel: String
        let dictionaryLabel: String
    }

    private struct Seed: Decodable {
        struct Entry: Decodable {
            let word: String
            let translation: String
        }

        let due: [Entry]
        let appleLanguage: String
        let appleLocale: String
    }

    private static let runFile = "/tmp/droword-marketing/run.json"

    private var app: XCUIApplication!
    private var run: Run!
    private var seed: Seed!

    override func setUpWithError() throws {
        continueAfterFailure = false
        guard let data = FileManager.default.contents(atPath: Self.runFile) else {
            throw XCTSkip("No marketing run file")
        }
        run = try JSONDecoder().decode(Run.self, from: data)
        seed = try JSONDecoder().decode(Seed.self, from: Data(contentsOf: URL(fileURLWithPath: run.seed)))
        try FileManager.default.createDirectory(atPath: run.out, withIntermediateDirectories: true)
        app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-marketing", run.seed,
            "-AppleLanguages", "(\(seed.appleLanguage))", "-AppleLocale", seed.appleLocale
        ]
    }

    private func relaunch() {
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func shot(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        FileManager.default.createFile(atPath: "\(run.out)/\(name).png", contents: data)
    }

    private func open(_ identifier: String, then name: String, wait: TimeInterval) {
        relaunch()
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        pause(wait)
        shot(name)
    }

    private func answerCurrentQuestion() -> Bool {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            for entry in seed.due {
                let prompts = app.staticTexts.matching(NSPredicate(format: "label == %@", entry.word)).allElementsBoundByIndex
                let option = app.buttons[entry.translation]
                if prompts.contains(where: \.isHittable), option.exists, option.isEnabled, option.isHittable {
                    option.tap()
                    return true
                }
            }
            pause(0.2)
        }
        FileManager.default.createFile(atPath: "\(run.out)/lesson-tree.txt", contents: Data(app.debugDescription.utf8))
        shot("lesson-failed")
        return false
    }

    @MainActor
    func testCaptureScreens() {
        relaunch()
        pause(2)
        shot("home")

        open("home.progress", then: "progress", wait: 3)
        open("home.path", then: "path", wait: 2)
        open("home.reading", then: "story", wait: 3)

        relaunch()
        app.buttons[run.dictionaryLabel].firstMatch.tap()
        pause(2)
        shot("dictionary")

        relaunch()
        pause(1.5)
        let start = app.buttons["lesson.start"]
        start.tap()
        pause(1.5)
        if start.isHittable { start.tap() }
        for index in 0..<3 {
            XCTAssertTrue(answerCurrentQuestion(), "No question \(index + 1)")
            if index < 2 {
                let next = app.buttons[run.continueLabel].firstMatch
                XCTAssertTrue(next.waitForExistence(timeout: 5))
                next.tap()
                _ = next.waitForNonExistence(timeout: 3)
            }
        }
        pause(1.2)
        shot("lesson")
    }
}
