import XCTest

/// Durchläuft die wichtigsten Wege durch die App mit leerer oder simulierter Datenbank.
/// `-uitest` startet immer mit frischen Daten im Zwischenspeicher, `-uitest-data` füllt sie.
@MainActor
final class TonusUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = false }

    private func launch(_ arguments: String...) {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"] + arguments
        app.launch()
    }

    /// Wartet auf ein Bedienelement und tippt es an. In langen Listen entstehen Zeilen erst beim Blättern (`scrolls`).
    private func tap(_ id: String, timeout: TimeInterval = 12, scrolls: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        if scrolls { for _ in 0 ..< 8 where !button.waitForExistence(timeout: 1.5) { app.swipeUp() } }
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "„\(id)“ fehlt", file: file, line: line)
        for _ in 0 ..< 6 where !button.isHittable { app.swipeUp(velocity: .slow) }
        button.tap()
    }

    private func any(_ label: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch }

    /// Bild für die Durchsicht, nachdem Übergänge zu Ende gelaufen sind.
    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    // MARK: Einführung und Plan

    func testOnboardingEndsWithAPlan() {
        launch()
        for step in 0 ..< 7 {
            keep("Einführung \(step)")
            tap("onboarding.next")
        }
        keep("Einführung Plan")
        tap("onboarding.finish")
        XCTAssertTrue(app.tabBars.buttons["Training"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Training"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Min., ")).firstMatch.waitForExistence(timeout: 5), "Der Plan zeigt keine Einheiten")
    }

    func testStartWithoutAnyDetails() {
        launch()
        tap("onboarding.skip")
        XCTAssertTrue(any("Womit willst du anfangen?").waitForExistence(timeout: 10))
        app.tabBars.buttons["Fortschritt"].tap()
        app.tabBars.buttons["Ernährung"].tap()
        XCTAssertTrue(app.buttons["meal.add.breakfast"].waitForExistence(timeout: 10))
    }

    // MARK: Muskelauswahl

    func testMuscleOnTheBodyMapBecomesASession() {
        launch()
        tap("onboarding.skip")
        app.tabBars.buttons["Training"].tap()
        tap("training.muscles")
        let body = any("Körper von vorn")
        XCTAssertTrue(body.waitForExistence(timeout: 10))
        // Linker Oberschenkel in der Vorderansicht.
        body.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.6)).tap()
        XCTAssertNotEqual(body.value as? String, "Keine Muskeln ausgewählt")
        keep("Muskelauswahl")
        tap("muscles.session")
        XCTAssertTrue(app.buttons["proposal.start"].waitForExistence(timeout: 10))
        keep("Vorschlag")
        tap("proposal.start")
        tap("readiness.start")
        XCTAssertTrue(app.buttons["workout.list"].waitForExistence(timeout: 10))
    }

    // MARK: Training

    func testWorkoutIsLoggedAndCounted() {
        launch("-uitest-data", "-uitest-tab", "training")
        let session = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Ganzkörper A")).firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 15))
        session.tap()
        tap("session.start")
        tap("workout.start")
        for number in 0 ..< 3 {
            tap("set.complete")
            keep("Training Pause \(number)")
            tap("rest.skip")
        }
        tap("workout.list")
        XCTAssertTrue(app.buttons["workout.end"].waitForExistence(timeout: 10))
        keep("Training Liste")
        tap("workout.end")
        let finish = app.buttons["Beenden und auswerten"].firstMatch
        XCTAssertTrue(finish.waitForExistence(timeout: 10))
        keep("Training beenden")
        finish.tap()
        XCTAssertTrue(any("Geschafft").waitForExistence(timeout: 10))
        keep("Auswertung")
        tap("summary.save")
        // Danach steht die Startseite da, und der Reiter „Training“ zeigt wieder den Plan statt der erledigten Einheit.
        XCTAssertTrue(any("Heute geschafft").waitForExistence(timeout: 10))
        keep("Heute nach dem Training")
        app.tabBars.buttons["Training"].tap()
        XCTAssertTrue(app.buttons["training.muscles"].waitForExistence(timeout: 10))
    }

    // MARK: Ernährung

    func testFoodIsFoundAndLogged() {
        launch()
        tap("onboarding.skip")
        app.tabBars.buttons["Ernährung"].tap()
        tap("meal.add.breakfast")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Banane")
        let hit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Banane")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 15), "Die Suche findet keine Banane")
        keep("Suche")
        hit.tap()
        XCTAssertTrue(app.buttons["food.confirm"].waitForExistence(timeout: 12))
        keep("Menge")
        tap("food.confirm")
        XCTAssertTrue(any("1 Eintrag gesichert").waitForExistence(timeout: 10))
        keep("Eingetragen")
        // Die Suche schließt sich nach dem Eintragen, sonst bliebe „Fertig“ verdeckt.
        tap("food.done")
        XCTAssertTrue(any("Banane").waitForExistence(timeout: 10))
        tap("water.add")
        keep("Tagebuch")
    }

    // MARK: Daten

    func testEraseReturnsToTheBeginning() {
        launch("-uitest-data")
        tap("today.settings", timeout: 20)
        tap("settings.data")
        tap("data.erase", timeout: 3, scrolls: true)
        let confirm = app.buttons["Auf diesem iPhone löschen"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        keep("Löschen bestätigen")
        confirm.tap()
        XCTAssertTrue(app.buttons["onboarding.next"].waitForExistence(timeout: 15))
    }

    // MARK: Alle Bereiche

    func testEveryTabOpensWithData() {
        for isDark in [false, true] {
            if isDark { launch("-uitest-data", "-uitest-dark") } else { launch("-uitest-data") }
            for tab in ["Heute", "Training", "Ernährung", "Fortschritt"] {
                let button = app.tabBars.buttons[tab]
                XCTAssertTrue(button.waitForExistence(timeout: 20))
                button.tap()
                keep(tab + (isDark ? " dunkel" : " hell"))
            }
            XCTAssertEqual(app.state, .runningForeground)
        }
    }
}
