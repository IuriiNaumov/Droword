import XCTest

class VisualSnapshotTests: XCTestCase {
    var appearance: String { "light" }

    private var app: XCUIApplication!

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    private static let failuresDir = URL(fileURLWithPath: "/tmp/droword-snapshots/failures")
    private static let recordFlag = "/tmp/droword-snapshots/record"

    private var referenceDir: URL {
        let env = ProcessInfo.processInfo.environment
        let device = (env["SIMULATOR_DEVICE_NAME"] ?? UIDevice.current.name)
            .replacingOccurrences(of: " ", with: "-")
        let os = UIDevice.current.systemVersion.split(separator: ".").first.map(String.init) ?? "os"
        return Self.repoRoot
            .appendingPathComponent("snapshots")
            .appendingPathComponent("\(device)-iOS\(os)")
            .appendingPathComponent(appearance)
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-appAppearance", appearance
        ]
        if name.contains("Alphabet") { app.launchArguments.append("-uiTestingRussian") }
        if name.contains("Limit") { app.launchArguments.append("-uiTestingNoAI") }
        app.launch()
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
        settle(1.5)
    }

    private func settle(_ seconds: TimeInterval = 1.2) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func button(containing text: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text))
        _ = matches.firstMatch.waitForExistence(timeout: 8)
        return matches.allElementsBoundByIndex.last(where: \.isHittable) ?? matches.firstMatch
    }

    @discardableResult
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard element.waitForExistence(timeout: 8) else {
            XCTFail("Missing \(element)", file: file, line: line)
            return false
        }
        element.tap()
        return true
    }

    private func openSettings(_ row: String) -> Bool {
        guard tap(app.buttons["home.settings"]) else { return false }
        settle(0.8)
        let target = app.buttons["settings.\(row)"]
        if target.waitForExistence(timeout: 5), !target.isHittable { app.swipeUp() }
        return tap(target)
    }

    private func below(_ element: XCUIElement, by offset: CGFloat = 0) -> CGRect {
        guard element.exists else { return .zero }
        let screen = app.windows.firstMatch.frame
        let top = element.frame.minY - offset
        return CGRect(x: 0, y: top, width: screen.width, height: screen.height - top)
    }

    private func between(_ upper: XCUIElement, _ lower: XCUIElement) -> CGRect {
        guard upper.exists, lower.exists else { return .zero }
        let width = app.windows.firstMatch.frame.width
        return CGRect(x: 0, y: upper.frame.maxY, width: width, height: lower.frame.minY - upper.frame.maxY)
    }

    private func assertSnapshot(
        _ name: String,
        tolerance: Double = 0.002,
        ignoring elements: [XCUIElement] = [],
        regions: [CGRect] = [],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        settle()
        let screenshot = app.screenshot()
        let image = screenshot.image
        let scale = image.scale
        let width = image.size.width * scale

        var masks = [CGRect(x: 0, y: 0, width: width, height: 60 * scale)]
        for frame in elements.filter(\.exists).map(\.frame) + regions where !frame.isEmpty {
            masks.append(CGRect(
                x: frame.minX * scale, y: frame.minY * scale,
                width: frame.width * scale, height: frame.height * scale
            ))
        }

        let fm = FileManager.default
        let reference = referenceDir.appendingPathComponent("\(name).png")
        let recording = fm.fileExists(atPath: Self.recordFlag)

        guard !recording, let data = fm.contents(atPath: reference.path), let refImage = UIImage(data: data) else {
            try? fm.createDirectory(at: referenceDir, withIntermediateDirectories: true)
            fm.createFile(atPath: reference.path, contents: screenshot.pngRepresentation)
            let note = XCTAttachment(screenshot: screenshot)
            note.name = "recorded \(name)"
            note.lifetime = .keepAlways
            add(note)
            return
        }

        let actual = UIImage(data: screenshot.pngRepresentation) ?? image
        let result = SnapshotComparer.compare(reference: refImage, actual: actual, ignoring: masks)
        guard result.sizeMismatch || result.changedFraction > tolerance else { return }

        try? fm.createDirectory(at: Self.failuresDir, withIntermediateDirectories: true)
        let base = Self.failuresDir.appendingPathComponent("\(appearance)-\(name)")
        fm.createFile(atPath: base.path + "-actual.png", contents: screenshot.pngRepresentation)
        fm.createFile(atPath: base.path + "-reference.png", contents: data)
        for (label, attached) in [("reference", refImage), ("actual", actual), ("diff", result.diff)] {
            guard let attached else { continue }
            let attachment = XCTAttachment(image: attached)
            attachment.name = "\(name) \(label)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        if let diff = result.diff?.pngData() {
            fm.createFile(atPath: base.path + "-diff.png", contents: diff)
        }

        let message = result.sizeMismatch
            ? "\(name): screen size differs from the reference"
            : String(format: "%@: %.2f%% of pixels differ (allowed %.2f%%)", name, result.changedFraction * 100, tolerance * 100)
        XCTFail(message, file: file, line: line)
    }

    func testHome() {
        assertSnapshot("home")
        app.swipeUp()
        assertSnapshot("home-bottom")
    }

    func testProgress() {
        tap(app.buttons["home.progress"])
        settle(1.5)
        assertSnapshot("progress", regions: [
            between(app.staticTexts["Your week"].firstMatch, app.buttons["progress.path"]),
            below(app.staticTexts["Active days"].firstMatch, by: 40)
        ])
    }

    func testPath() {
        tap(app.buttons["home.path"])
        assertSnapshot("path")
    }

    func testPathStep() {
        tap(app.buttons["home.path"])
        tap(button(containing: "Start"))
        assertSnapshot("path-step-intro")
        tap(button(containing: "Let's practice"))
        assertSnapshot("path-step-question")
        tap(button(containing: "la plage"))
        assertSnapshot("path-step-answered")
        tap(button(containing: "Continue"))
        tap(button(containing: "la pain"))
        assertSnapshot("path-step-wrong")
        tap(button(containing: "Continue"))
        tap(button(containing: "Skip"))
        settle(2)
        assertSnapshot("path-step-done", tolerance: 0.05)
    }

    func testLesson() {
        tap(app.buttons["lesson.start"])
        settle(1.5)
        assertSnapshot("lesson-question")
        tap(app.buttons["house"])
        assertSnapshot("lesson-correct", tolerance: 0.01)
        tap(app.buttons["Continue"].firstMatch)
        settle(0.8)
        tap(app.buttons["apple"])
        assertSnapshot("lesson-wrong", tolerance: 0.01)
    }

    func testDictionary() {
        tap(app.buttons["Dictionary"].firstMatch)
        assertSnapshot("dictionary")
    }

    func testPractice() {
        tap(app.buttons["Practice"].firstMatch)
        assertSnapshot("practice")
    }

    func testAddWord() {
        tap(app.buttons["Add"].firstMatch)
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        settle(1.5)
        assertSnapshot("add-word", ignoring: [app.keyboards.firstMatch])
    }

    func testAddWordLimitPage() {
        tap(app.buttons["Add"].firstMatch)
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 5)
        app.typeText("la mer")
        tap(app.buttons["addword.submit"])
        _ = app.buttons["Get PRO"].waitForExistence(timeout: 5)
        assertSnapshot("limit-ai-cards")
    }

    func testWordPacks() {
        tap(app.buttons["home.packs"])
        assertSnapshot("packs")
        tap(button(containing: "Basics"))
        settle(1.5)
        assertSnapshot("pack-basics")
        tap(button(containing: "Add all"))
        settle(1.5)
        assertSnapshot("words-added")
    }

    func testAlphabet() {
        tap(app.buttons["home.path"])
        let alphabet = app.buttons["path.alphabet"]
        if !alphabet.waitForExistence(timeout: 5) { app.swipeUp() }
        tap(alphabet)
        assertSnapshot("alphabet")
    }

    func testSettings() {
        tap(app.buttons["home.settings"])
        assertSnapshot("settings")
    }

    func testSettingsPages() {
        let pages = [
            ("person", "settings-personal"),
            ("paintbrush", "settings-customization"),
            ("bell", "settings-notifications"),
            ("hand.tap", "settings-haptics"),
            ("trophy", "settings-achievements"),
            ("book.closed", "settings-dictionary"),
            ("sparkles", "settings-whats-new"),
            ("textformat.size", "settings-language-pair")
        ]
        for (row, name) in pages {
            if openSettings(row) {
                assertSnapshot(name)
            }
            app.terminate()
            app.launch()
            _ = app.buttons["lesson.start"].waitForExistence(timeout: 20)
            settle(1)
        }
    }
}

final class VisualSnapshotDarkTests: VisualSnapshotTests {
    override var appearance: String { "dark" }

    override func testHome() { super.testHome() }
    override func testProgress() { super.testProgress() }
    override func testPath() { super.testPath() }
    override func testPathStep() { super.testPathStep() }
    override func testLesson() { super.testLesson() }
    override func testDictionary() { super.testDictionary() }
    override func testPractice() { super.testPractice() }
    override func testAddWord() { super.testAddWord() }
    override func testAddWordLimitPage() { super.testAddWordLimitPage() }
    override func testWordPacks() { super.testWordPacks() }
    override func testAlphabet() { super.testAlphabet() }
    override func testSettings() { super.testSettings() }
    override func testSettingsPages() { super.testSettingsPages() }
}
