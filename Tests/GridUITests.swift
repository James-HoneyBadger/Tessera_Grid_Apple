import XCTest

final class GridUITests: XCTestCase {
    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 {
            if element.isHittable { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor private func chooseStop(_ name: String, in app: XCUIApplication) {
        let stop = app.buttons["explorerStop"]
        if !stop.isHittable { app.swipeDown() }
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        app.buttons[name].tap()
    }
    @MainActor func testExplorer() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Step"].tap()
        app.buttons["openExplorer"].tap()
        let blinker = app.buttons["Blinker"]
        XCTAssertTrue(blinker.waitForExistence(timeout: 5))
        if !blinker.isHittable { app.swipeUp() }
        blinker.tap()
        chooseStop("Repeat", in: app)
        app.buttons["explorerRun"].tap()
        XCTAssertTrue(app.staticTexts["Period 2 · matches generation 0"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Collision"].tap()
        app.buttons["explorerRun"].tap()
        XCTAssertTrue(app.staticTexts["Period 1 · matches generation 22"].firstMatch.waitForExistence(timeout: 8))
        app.buttons["Glider"].tap()
        chooseStop("Population", in: app)
        app.buttons["explorerRun"].tap()
        XCTAssertTrue(app.staticTexts["Population unchanged for 5 steps"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Generation: 1 ")).firstMatch.waitForExistence(timeout: 4))
    }

    @MainActor func testMotionAndBookmark() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["openExplorer"].tap()
        reveal(app.buttons["Glider"], in: app)
        app.buttons["Glider"].tap()
        chooseStop("Motion", in: app)
        app.buttons["explorerRun"].tap()
        XCTAssertTrue(app.staticTexts["Translating repeat · period 4 · shift (+1,+1) · matches generation 0"].firstMatch.waitForExistence(timeout: 6))
        let stat = app.staticTexts["explorerStats"]
        XCTAssertTrue(stat.label.contains("Generation 4"))
        let field = app.textFields["explorerBookmarkName"]
        reveal(field, in: app)
        let name = "Glider " + String(UUID().uuidString.prefix(8))
        field.tap()
        field.typeText(String(name))
        app.buttons["explorerBookmarkSave"].tap()
        let entry = app.staticTexts[String(name) + " • gen 4"]
        reveal(entry, in: app)
        XCTAssertTrue(entry.exists)
        let restore = app.buttons["explorerBookmarkRestore-" + String(name)]
        reveal(restore, in: app)
        restore.tap()
        for _ in 0..<6 {
            if stat.isHittable { break }
            app.swipeDown()
        }
        XCTAssertTrue(stat.label.contains("Generation 0"))
        XCTAssertTrue(stat.label.contains("Population 5"))
        app.buttons["Done"].tap()
        app.terminate()
        app.launch()
        app.buttons["openExplorer"].tap()
        reveal(app.staticTexts[String(name) + " • gen 4"], in: app)
        XCTAssertTrue(app.staticTexts[String(name) + " • gen 4"].exists)
    }

    @MainActor func testCheckpoint() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["Step"].tap()
        let save = app.buttons["Save"]
        if !save.isHittable { app.swipeUp() }
        save.tap()
        if app.buttons["Replace"].waitForExistence(timeout: 1) { app.buttons["Replace"].tap() }
        XCTAssertTrue(app.staticTexts["Saved generation 1 on this device."].waitForExistence(timeout: 3))
        app.terminate()
        app.launch()
        let restore = app.buttons["Restore"]
        if !restore.isHittable { app.swipeUp() }
        restore.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Generation: 1 ")).firstMatch.waitForExistence(timeout: 3))
    }

    @MainActor func testRoundTrip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let picker = app.buttons["chooseModel"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        let names = ["Conway’s Game of Life", "High Life", "Hexagonal Life", "Elementary 1D", "Immigration Game", "Rainbow Game", "Langton’s Ant", "Wireworld", "Brian’s Brain", "Generations", "Custom Rules"]
        let run=app.buttons["Run"]
        let pause=app.buttons["Pause"]
        let speed=app.sliders["Speed"]
        if speed.isHittable { speed.adjust(toNormalizedSliderPosition: 1) }
        run.tap()
        picker.tap()
        app.buttons["Cancel"].tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 4))
        pause.tap()
        picker.tap()
        app.buttons["Cancel"].tap()
        XCTAssertTrue(run.waitForExistence(timeout: 4))
        for i in Array(1...10) + Array((0...9).reversed()) {
            run.tap()
            picker.tap()
            let row = app.buttons["model-\(i)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            if !row.isHittable { app.swipeUp() }
            row.tap()
            XCTAssertTrue(run.waitForExistence(timeout: 4))
            XCTAssertTrue(picker.label.contains(names[i]), picker.label)
            print("Selected",picker.label)
            if i == 10 && speed.isHittable { speed.adjust(toNormalizedSliderPosition: 0) }
        }
        app.buttons["Clear"].tap()
        app.buttons["Step"].tap()
        app.buttons["Random"].tap()
        run.tap()
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(run.waitForExistence(timeout: 5))
        app.terminate()
    }
}

extension GridUITests {
    @MainActor func testInterruptions() {
        continueAfterFailure = false
        let app=XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let picker=app.buttons["chooseModel"]
        XCTAssertTrue(picker.waitForExistence(timeout:10))
        let run=app.buttons["Run"]
        let pause=app.buttons["Pause"]
        let speed=app.sliders["Speed"]
        for value in [0.0,0.25,0.5,0.75,1.0] {
            speed.adjust(toNormalizedSliderPosition:CGFloat(value))
        }
        run.doubleTap()
        if pause.exists {pause.tap()}
        app.buttons["Clear"].tap()
        run.tap()
        XCTAssertTrue(pause.waitForExistence(timeout:4))
        let board=app.descendants(matching:.any)["grid"].firstMatch
        XCTAssertTrue(board.exists)
        board.coordinate(withNormalizedOffset:CGVector(dx:0.1,dy:0.1)).press(forDuration:0.12,thenDragTo:board.coordinate(withNormalizedOffset:CGVector(dx:1.02,dy:0.9)))
        XCTAssertTrue(run.waitForExistence(timeout:4))
        app.buttons["Patterns"].tap()
        if !app.buttons["Pulsar"].isHittable { app.swipeUp() }
        app.buttons["Pulsar"].tap()
        app.buttons["Step"].tap()
        picker.tap()
        app.buttons["model-10"].tap()
        let field=app.textFields["ruleInput"]
        field.tap()
        field.typeText("9")
        app.buttons["Apply"].tap()
        XCTAssertTrue(app.staticTexts["Use B/S notation with digits 0–8."].waitForExistence(timeout:3))
        picker.tap()
        app.buttons["model-5"].tap()
        app.buttons["Brush, State 1"].tap()
        app.buttons["brush-6"].tap()
        XCTAssertTrue(app.buttons["Brush, State 6"].exists)
        XCTAssertTrue(run.waitForExistence(timeout:3))
        run.tap()
        picker.tap()
        app.buttons["model-5"].tap()
        XCTAssertTrue(pause.waitForExistence(timeout:4))
        XCUIDevice.shared.orientation = .landscapeLeft
        let rotated = XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            let bounds = app.frame
            return bounds.width > bounds.height
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for:[rotated], timeout:6), .completed)
        defer { XCUIDevice.shared.orientation = .portrait }
        picker.tap()
        app.buttons["model-0"].tap()
        XCTAssertTrue(picker.label.contains("Conway"))
        XCUIDevice.shared.orientation = .portrait
        let privacy=app.buttons["Privacy Policy"]
        if !privacy.isHittable { app.coordinate(withNormalizedOffset:CGVector(dx:0.04,dy:0.85)).press(forDuration:0.05,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.04,dy:0.25))) }
        privacy.tap()
        app.buttons["Done"].tap()
        app.terminate()
    }
}
