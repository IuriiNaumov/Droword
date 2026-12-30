import XCTest

final class CrashScenarioTests: XCTestCase {
    private var app: XCUIApplication!
    private var log: [String] = []
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private static let skipped = [
        "share", "privacy", "terms", "manage subscription", "subscribe", "free trial", "keep pro",
        "restore", "rate", "contact", "support", "app language", "open settings", "export",
        "instagram", "app store", "send", "copy link", "mail"
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if name.contains("Fresh") { app.launchArguments.append("-uiTestingFresh") }
        app.launch()
    }

    override func tearDown() {
        if !log.isEmpty {
            let attachment = XCTAttachment(string: log.suffix(40).joined(separator: "\n"))
            attachment.name = "last actions"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        super.tearDown()
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func assertAlive(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        pause(0.3)
        if app.state == .notRunning {
            XCTFail("App crashed after: \(step)\n" + log.suffix(15).joined(separator: "\n"), file: file, line: line)
        }
    }

    private func bringBack() {
        let alert = springboard.alerts.firstMatch
        if alert.exists {
            let buttons = alert.buttons.allElementsBoundByIndex
            (buttons.last ?? alert.buttons.firstMatch).tap()
            log.append("dismissed system alert")
        }
        if app.state == .runningBackground || app.state == .runningBackgroundSuspended {
            app.activate()
            log.append("re-activated app")
        }
    }

    private func topmost(_ label: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", label, label)).allElementsBoundByIndex
        return matches.last(where: \.isHittable) ?? app.buttons[label].firstMatch
    }

    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @discardableResult
    private func tapIfPresent(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 4) -> Bool {
        guard element.waitForExistence(timeout: timeout), element.isHittable else { return false }
        element.tap()
        log.append("tap \(label)")
        assertAlive(label)
        return true
    }

    private func answerLessonQuestion(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let dontKnow = button(containing: "Don't know")
            if dontKnow.exists, dontKnow.isHittable {
                dontKnow.tap()
                log.append("tap Don't know")
                assertAlive("Don't know")
                return true
            }
            let window = app.windows.firstMatch.frame
            let skip: Set<String> = ["Close", "Continue", "Show answer", "Hint"]
            let option = app.buttons.allElementsBoundByIndex.first {
                $0.frame.minY > window.height * 0.4 && $0.frame.width > window.width * 0.6
                    && !skip.contains($0.label) && !$0.label.isEmpty && $0.isHittable
            }
            if let option {
                let label = option.label
                option.tap()
                log.append("tap option \(label)")
                assertAlive("option")
                return true
            }
            pause(0.5)
        }
        return false
    }

    private func finishOnboarding() {
        let continueButton = app.buttons["Continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 20), "Onboarding did not appear")
        for _ in 0..<6 {
            if tapIfPresent(app.buttons["Get Started"], "Get Started", timeout: 1) { break }
            if continueButton.exists, !continueButton.isEnabled {
                tapIfPresent(button(containing: "Español"), "pick Español", timeout: 1)
            }
            tapIfPresent(continueButton, "Continue", timeout: 2)
            pause(0.6)
        }
        assertAlive("onboarding finished")
    }

    private func closeCovers() {
        for _ in 0..<4 {
            bringBack()
            let candidates = ["Close", "Later", "Not now", "Maybe later", "Skip", "Tomorrow then", "Keep", "Continue", "Got it", "OK"]
            var closed = false
            for label in candidates {
                let element = app.buttons[label].firstMatch
                if element.exists, element.isHittable, !app.buttons["lesson.start"].isHittable {
                    element.tap()
                    log.append("close cover via \(label)")
                    assertAlive("close \(label)")
                    closed = true
                    break
                }
            }
            if !closed { return }
            pause(0.5)
        }
    }

    private func visitTabs() {
        for tab in ["Practice", "Dictionary", "Home"] {
            tapIfPresent(app.buttons[tab].firstMatch, "tab \(tab)")
            pause(0.6)
        }
    }

    @MainActor
    func testFreshInstallOnboardingReachesHome() {
        finishOnboarding()
        pause(2)
        closeCovers()
        visitTabs()
        assertAlive("fresh tabs")
    }

    @MainActor
    func testFreshInstallFirstWordsAndLesson() {
        finishOnboarding()
        pause(2)
        for label in ["Add all", "Add these", "Add them", "Add"] {
            if tapIfPresent(button(containing: label), label, timeout: 2) { break }
        }
        pause(1)
        closeCovers()
        if tapIfPresent(app.buttons["lesson.start"], "lesson.start", timeout: 5) {
            var answered = 0
            for _ in 0..<12 {
                guard answerLessonQuestion(timeout: answered == 0 ? 12 : 5) else { break }
                answered += 1
                tapIfPresent(app.buttons["Continue"].firstMatch, "Continue", timeout: 6)
            }
            XCTAssertGreaterThan(answered, 2, "Lesson questions were not reached")
            pause(3)
            app.tap()
            pause(2)
            assertAlive("lesson results")
            tapIfPresent(topmost("Close"), "Close lesson", timeout: 4)
        }
        assertAlive("fresh lesson")
    }

    private func backToHome() {
        for _ in 0..<6 {
            bringBack()
            if app.buttons["home.settings"].exists, app.buttons["home.settings"].isHittable { return }
            if tapIfPresent(topmost("Close"), "close", timeout: 0.5) { pause(0.5); continue }
            let backs = app.navigationBars.buttons.allElementsBoundByIndex.filter(\.isHittable)
            if let back = backs.last, tapIfPresent(back, "nav back", timeout: 0.5) { pause(0.5); continue }
            if tapIfPresent(app.buttons["Home"].firstMatch, "tab Home", timeout: 0.5) { pause(0.5); continue }
            app.swipeDown(velocity: .fast)
            log.append("swipe down to dismiss")
            pause(0.6)
        }
        if !app.buttons["home.settings"].isHittable {
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "stuck screen"
            tree.lifetime = .keepAlways
            add(tree)
            add(XCTAttachment(screenshot: app.screenshot()))
        }
    }

    private var reached: [String] = []

    private func open(_ element: XCUIElement, _ name: String, then explore: () -> Void = {}) {
        backToHome()
        if tapIfPresent(element, name, timeout: 5) {
            reached.append(name)
            pause(1.2)
            explore()
            assertAlive(name)
        }
    }

    @MainActor
    func testSeededTourOfEveryScreen() {
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))

        open(app.buttons["home.progress"], "progress") {
            self.app.swipeUp(); self.app.swipeUp()
            self.tapIfPresent(self.app.buttons["progress.path"], "progress path card", timeout: 2)
        }
        open(app.buttons["home.path"], "path") {
            self.tapIfPresent(self.button(containing: "Start"), "path step", timeout: 2)
            self.tapIfPresent(self.button(containing: "Let's practice"), "practice step", timeout: 2)
        }
        open(app.buttons["home.path"], "level check") {
            self.app.swipeUp()
            self.tapIfPresent(self.button(containing: "Level check"), "level check open", timeout: 2)
            self.pause(2)
        }
        open(app.buttons["home.packs"], "packs") {
            self.tapIfPresent(self.button(containing: "Basics"), "basics pack", timeout: 2)
        }
        open(app.buttons["lesson.start"], "lesson") {
            self.tapIfPresent(self.app.buttons["house"], "answer", timeout: 3)
            self.tapIfPresent(self.app.buttons["Continue"].firstMatch, "continue", timeout: 2)
        }
        open(app.buttons["Dictionary"].firstMatch, "dictionary") {
            let card = self.app.staticTexts["la plage"].firstMatch
            if card.waitForExistence(timeout: 4) {
                card.tap()
                self.log.append("expand card")
                self.assertAlive("expand card")
                card.press(forDuration: 1.0)
                self.log.append("long press card")
                self.assertAlive("long press")
                self.tapIfPresent(self.button(containing: "Edit"), "edit", timeout: 2)
            }
        }
        open(app.buttons["Dictionary"].firstMatch, "dictionary select") {
            self.tapIfPresent(self.button(containing: "Select"), "select mode", timeout: 2)
        }
        open(app.buttons["Practice"].firstMatch, "practice") {
            self.tapIfPresent(self.button(containing: "Start"), "practice start", timeout: 3)
        }
        open(app.buttons["Add"].firstMatch, "add word") {
            self.app.typeText("bonjour")
            self.tapIfPresent(self.app.buttons["addword.submit"], "submit word", timeout: 2)
            self.pause(4)
        }
        for row in ["person", "textformat.size", "paintbrush", "bell", "mic", "hand.tap", "trophy", "book.closed", "play.circle", "sparkles"] {
            open(app.buttons["home.settings"], "settings \(row)") {
                let target = self.app.buttons["settings.\(row)"]
                if target.waitForExistence(timeout: 3), !target.isHittable { self.app.swipeUp() }
                if self.tapIfPresent(target, "row \(row)", timeout: 3) {
                    self.reached.append("row \(row)")
                    self.pause(1)
                    self.app.swipeUp()
                }
            }
        }
        open(app.buttons["home.settings"], "paywall") {
            if self.tapIfPresent(self.button(containing: "Get PRO"), "get pro", timeout: 3) {
                self.reached.append("paywall open")
                self.pause(1.5)
                self.app.swipeUp()
            }
        }
        backToHome()
        log.append("reached: " + reached.joined(separator: ", "))
        XCTAssertGreaterThanOrEqual(reached.filter { $0.hasPrefix("row ") }.count, 8, reached.joined(separator: ", "))
        XCTAssertGreaterThanOrEqual(reached.count, 25, reached.joined(separator: ", "))
        assertAlive("tour finished")
    }

    private struct Random {
        var state: UInt64
        mutating func next(_ upper: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(max(1, upper)))
        }
    }

    private func monkey(steps: Int, seed: UInt64) {
        var random = Random(state: seed)
        log.append("monkey seed \(seed)")
        let window = app.windows.firstMatch.frame
        for step in 0..<steps {
            bringBack()
            guard app.state == .runningForeground else {
                XCTFail("App is not running at step \(step)\n" + log.suffix(15).joined(separator: "\n"))
                return
            }
            let roll = random.next(100)
            if roll < 8 {
                app.swipeUp(); log.append("\(step) swipe up")
            } else if roll < 12 {
                app.swipeDown(); log.append("\(step) swipe down")
            } else if roll < 15 {
                app.swipeRight(); log.append("\(step) swipe right")
            } else if roll < 20, app.textFields.firstMatch.exists, app.textFields.firstMatch.isHittable {
                app.textFields.firstMatch.tap()
                app.typeText("chat")
                log.append("\(step) type chat")
            } else {
                guard let snapshot = try? app.snapshot() else { continue }
                var targets: [(String, CGRect)] = []
                func walk(_ node: XCUIElementSnapshot) {
                    let type = node.elementType
                    if (type == .button || type == .cell || type == .switch || type == .link),
                       node.isEnabled,
                       !node.frame.isEmpty,
                       window.intersects(node.frame) {
                        let label = node.label.lowercased()
                        if !Self.skipped.contains(where: { label.contains($0) }) {
                            targets.append((node.label.isEmpty ? node.identifier : node.label, node.frame))
                        }
                    }
                    node.children.forEach(walk)
                }
                walk(snapshot)
                guard !targets.isEmpty else { continue }
                let (label, frame) = targets[random.next(targets.count)]
                let point = CGPoint(x: frame.midX, y: frame.midY)
                guard window.contains(point) else { continue }
                app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: point.x, dy: point.y))
                    .tap()
                log.append("\(step) tap \(label)")
            }
            pause(0.35)
            if app.state == .notRunning {
                XCTFail("App crashed at monkey step \(step)\n" + log.suffix(15).joined(separator: "\n"))
                return
            }
        }
    }

    private var monkeySteps: Int {
        Int(ProcessInfo.processInfo.environment["MONKEY_STEPS"] ?? "") ?? 150
    }

    private var monkeySeed: UInt64 {
        UInt64(ProcessInfo.processInfo.environment["MONKEY_SEED"] ?? "") ?? 20261228
    }

    @MainActor
    func testFreshInstallMonkey() {
        finishOnboarding()
        pause(1.5)
        monkey(steps: monkeySteps, seed: monkeySeed)
    }

    @MainActor
    func testSeededMonkey() {
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
        monkey(steps: monkeySteps, seed: monkeySeed &+ 7)
    }

    @MainActor
    func testSeededMonkeySecondSeed() {
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
        monkey(steps: monkeySteps, seed: monkeySeed &* 31 &+ 3)
    }

    @MainActor
    func testBackgroundAndRelaunchKeepsRunning() {
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
        tapIfPresent(app.buttons["lesson.start"], "lesson.start")
        XCUIDevice.shared.press(.home)
        log.append("home button")
        pause(1.5)
        app.activate()
        assertAlive("activate after background")
        XCUIDevice.shared.orientation = .landscapeLeft
        log.append("landscape")
        assertAlive("landscape")
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["lesson.start"].waitForExistence(timeout: 20))
        assertAlive("relaunch")
    }
}
