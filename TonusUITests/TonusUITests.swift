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
    private func keep(_ name: String, wholeScreen: Bool = false) {
        Thread.sleep(forTimeInterval: 1)
        let picture = XCTAttachment(screenshot: wholeScreen ? XCUIScreen.main.screenshot() : app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func openTab(_ name: String) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: 12))
        button.tap()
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
        openTab("Training")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Min., ")).firstMatch.waitForExistence(timeout: 5), "Der Plan zeigt keine Einheiten")
    }

    func testStartWithoutAnyDetails() {
        launch()
        tap("onboarding.skip")
        XCTAssertTrue(any("Womit willst du anfangen?").waitForExistence(timeout: 10))
        openTab("Fortschritt")
        openTab("Ernährung")
        XCTAssertTrue(app.buttons["meal.add.breakfast"].waitForExistence(timeout: 10))
    }

    func testPlanBuilderMakesAPlan() {
        launch()
        tap("onboarding.skip")
        openTab("Training")
        tap("training.createPlan")
        tap("plan.create")
        XCTAssertTrue(app.buttons["plan.use"].waitForExistence(timeout: 15))
        keep("Plan Vorschlag")
        tap("plan.use")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Min., ")).firstMatch.waitForExistence(timeout: 10), "Der Plan zeigt keine Einheiten")
        keep("Plan übernommen")
    }

    func testWishBecomesASession() {
        launch()
        tap("onboarding.skip")
        openTab("Training")
        tap("training.wish")
        let text = app.descendants(matching: .any)["wish.text"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        text.tap()
        text.typeText("30 Minuten Schulter ohne Geräte")
        keep("Wunsch")
        tap("wish.create")
        XCTAssertTrue(app.buttons["proposal.start"].waitForExistence(timeout: 12), "Aus dem Wunsch wird kein Vorschlag")
        keep("Wunsch Vorschlag")
    }

    // MARK: Muskelauswahl

    func testMuscleOnTheBodyMapBecomesASession() {
        launch()
        tap("onboarding.skip")
        openTab("Training")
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
        openTab("Training")
        XCTAssertTrue(app.buttons["training.muscles"].waitForExistence(timeout: 10))
    }

    /// Zum Ansehen: die Live-Aktivität neben der Kameraaussparung und auf dem Sperrbildschirm.
    func testLiveActivityOutsideTheApp() {
        launch("-uitest-data")
        tap("today.start", timeout: 20)
        tap("workout.start")
        tap("set.complete")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // Den Sperrknopf gibt es für Tests nur unter diesem Namen, und nur im Simulator. Das zweite Drücken weckt den Bildschirm.
        let lock = NSSelectorFromString("pressLockButton")
        if XCUIDevice.shared.responds(to: lock) {
            for _ in 0 ..< 2 { XCUIDevice.shared.perform(lock); Thread.sleep(forTimeInterval: 3) }
            // Beim ersten Mal fragt iOS nach der Erlaubnis. Der Simulator spricht Englisch.
            let allow = system.buttons["Allow"].firstMatch
            if allow.waitForExistence(timeout: 15) { allow.tap() }
            keep("Live-Aktivität Sperrbildschirm", wholeScreen: true)
            XCUIDevice.shared.press(.home)
            Thread.sleep(forTimeInterval: 2)
        }
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 4)
        keep("Live-Aktivität Home-Bildschirm", wholeScreen: true)
        system.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1.2)
        keep("Live-Aktivität geöffnet", wholeScreen: true)
        app.activate()
        XCTAssertTrue(app.buttons["rest.skip"].waitForExistence(timeout: 15) || app.buttons["set.complete"].exists, "Das Training ist nach dem Sperren weg")
    }

    func testMinimizedWorkoutStaysReachable() {
        launch("-uitest-data")
        tap("today.start", timeout: 20)
        tap("Training minimieren")
        XCTAssertTrue(app.buttons["workout.bar"].waitForExistence(timeout: 10))
        openTab("Ernährung")
        keep("Leiste laufendes Training")
        tap("workout.bar")
        tap("workout.list")
        tap("workout.end")
        let discard = app.buttons["Training verwerfen"].firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 10))
        discard.tap()
        XCTAssertTrue(app.tabBars.buttons["Heute"].waitForExistence(timeout: 10))
        // Verworfen wird erst, wenn die Liste ganz geschlossen ist.
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["workout.bar"])
        wait(for: [gone], timeout: 10)
    }

    /// Werte lassen sich auch eintippen: Die erste Ziffer ersetzt die alte Zahl, „Fertig“ schließt den Ziffernblock.
    func testTypedRepetitionsAreLogged() {
        launch("-uitest-data", "-uitest-tab", "training")
        let session = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Ganzkörper A")).firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 15))
        session.tap()
        tap("session.start")
        tap("workout.start")
        let field = app.descendants(matching: .any)["set.reps"].textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("7")
        keep("Training Ziffernblock")
        tap("Fertig")
        XCTAssertEqual(field.value as? String, "7")
        tap("set.complete")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ AND value == %@", "7", "erledigt")).firstMatch.waitForExistence(timeout: 10), "Der Satz mit 7 Wiederholungen fehlt")
        keep("Training Satz eingetippt")
    }

    // MARK: Ernährung

    func testFoodIsFoundAndLogged() {
        launch()
        tap("onboarding.skip")
        openTab("Ernährung")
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

    private func scan(_ code: String) {
        tap("food.source.barcode")
        let field = app.textFields["barcode.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(code)
        tap("barcode.search")
    }

    func testTypedBarcodeAndOwnFood() {
        launch()
        tap("onboarding.skip")
        openTab("Ernährung")
        tap("meal.add.breakfast")
        scan("4008400402222")
        XCTAssertTrue(any("Nutella").waitForExistence(timeout: 15), "Das Produkt aus der mitgelieferten Datenbank fehlt")
        keep("Barcode gefunden")
        tap("food.confirm")
        XCTAssertTrue(any("1 Eintrag gesichert").waitForExistence(timeout: 10))
        scan("2999999999991")
        let own = app.buttons["Selbst anlegen"].firstMatch
        XCTAssertTrue(own.waitForExistence(timeout: 12))
        keep("Barcode unbekannt")
        own.tap()
        // Das Formular folgt erst, wenn der Scanner geschlossen ist.
        let name = app.textFields["custom.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 12), "Nach dem Scanner öffnet sich das Formular nicht")
        name.tap()
        name.typeText("Testriegel")
        // Über die Pfeile der Tastaturleiste: Marke, dann Energie, dann Fett.
        tap("Nächstes Feld")
        tap("Nächstes Feld")
        let energy = app.textFields["custom.kcal"]
        XCTAssertTrue(energy.waitForExistence(timeout: 5))
        energy.typeText("400")
        tap("Nächstes Feld")
        app.textFields["custom.fat"].typeText("12,5")
        keep("Eigenes Lebensmittel Eingabe")
        tap("Fertig")
        XCTAssertEqual(energy.value as? String, "400")
        XCTAssertEqual(app.textFields["custom.fat"].value as? String, "12,5")
        tap("custom.save")
        XCTAssertTrue(app.buttons["food.confirm"].waitForExistence(timeout: 12))
        keep("Eigenes Lebensmittel")
    }

    /// Fragt wirklich bei Open Food Facts an. Ohne Netz oder Antwort bleibt der Test grün und meldet es nur im Protokoll.
    func testOnlineLookupAsksFirst() {
        launch()
        tap("onboarding.skip")
        openTab("Ernährung")
        tap("meal.add.breakfast")
        scan("737628064502")
        tap("Online nachsehen")
        let allow = app.alerts.buttons["Erlauben"]
        XCTAssertTrue(allow.waitForExistence(timeout: 8), "Die Onlinesuche muss vorher fragen")
        keep("Zustimmung Onlinesuche")
        allow.tap()
        let answered = app.buttons["food.confirm"].waitForExistence(timeout: 30)
        keep("Onlinesuche")
        print("INFO Open Food Facts:", answered ? "Produkt gefunden" : "keine Antwort")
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
