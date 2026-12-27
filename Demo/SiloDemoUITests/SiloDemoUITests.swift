import XCTest

final class SiloDemoUITests: XCTestCase {
    @MainActor
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func verifyValue(_ value: String, timeout: TimeInterval = 4, on displays: XCUIElement...) {
        for display in displays where display.value as? String != value {
            let predicate = NSPredicate(format: "value == %@", value)
            let match = XCTNSPredicateExpectation(predicate: predicate, object: display)
            XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: timeout), .completed,
                           "\(display.identifier) expected \(value), got \(String(describing: display.value))")
        }
    }

    @MainActor
    func testRecord() {
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Record"].tap()
        app.segmentedControls["record.renderer"].buttons["Canvas"].tap()
        let native = app.descendants(matching: .any)["record.Native"]
        let canvas = app.descendants(matching: .any)["record.Canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 8))
        XCTAssertEqual(native.frame.width, canvas.frame.width, accuracy: 1)
        XCTAssertEqual(native.frame.height, canvas.frame.height, accuracy: 1)
        func verify(_ range: String) {
            verifyValue(range, on: native, canvas)
        }
        verify("01–06 / 20")
        XCTAssertFalse(app.buttons["record.previous"].isEnabled)
        capture("Record start")
        app.buttons["record.next"].tap()
        verify("02–07 / 20")
        app.buttons["record.previous"].tap()
        verify("01–06 / 20")
        app.buttons["record.replay"].tap()
        // Replay spans ten timed updates. Allow for slower simulator presentation on CI.
        verifyValue("11–16 / 20", timeout: 10, on: native, canvas)
        capture("Record replay")
        let rows = app.segmentedControls["rows"]
        rows.buttons["4"].tap()
        verify("11–14 / 20")
        capture("Record spacious")
        rows.buttons["6"].tap()
        verify("11–16 / 20")
        func drag(_ element: XCUIElement, from: CGFloat, to: CGFloat, x: CGFloat = 0.5) {
            let a = element.coordinate(withNormalizedOffset: CGVector(dx: x, dy: from))
            let b = element.coordinate(withNormalizedOffset: CGVector(dx: x, dy: to))
            a.press(forDuration: 0.25, thenDragTo: b, withVelocity: .slow, thenHoldForDuration: 0.35)
        }
        drag(canvas, from: 0.91, to: 0.52)
        verify("15–20 / 20")
        XCTAssertFalse(app.buttons["record.next"].isEnabled)
        drag(native, from: 0.54, to: 0.87)
        verify("11–16 / 20")
        capture("Record drag")
        let scenario = app.segmentedControls["scenario"]
        scenario.buttons["Mail"].tap()
        XCTAssertTrue(app.buttons["preview.Metal"].waitForExistence(timeout: 3))
        scenario.buttons["Record"].tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 3))
        verify("11–16 / 20")
        drag(canvas, from: 0.91, to: 0.52, x: 0.96)
        verify("01–06 / 20")
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(app.sliders["glow"].value as? String, "0%")
        capture("Record no glow")
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 1)
        capture("Record bright")
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0.58)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(canvas.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(canvas.frame.minX, native.frame.maxX)
        app.buttons["record.next"].tap()
        verify("02–07 / 20")
        capture("Record landscape")
    }

    @MainActor
    func testRecordMetal() {
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Record"].tap()
        let native = app.descendants(matching: .any)["record.Native"]
        let metal = app.descendants(matching: .any)["record.Metal"]
        let renderer = app.segmentedControls["record.renderer"]
        XCTAssertTrue(metal.waitForExistence(timeout: 8))
        verifyValue("01–06 / 20", on: native, metal)
        capture("Record Metal start")
        app.buttons["record.next"].tap()
        verifyValue("02–07 / 20", on: native, metal)
        renderer.buttons["Canvas"].tap()
        let canvas = app.descendants(matching: .any)["record.Canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 3))
        verifyValue("02–07 / 20", on: native, canvas)
        capture("Record Canvas")
        renderer.buttons["ZeroKit"].tap()
        XCTAssertTrue(metal.waitForExistence(timeout: 3))
        verifyValue("02–07 / 20", on: native, metal)
        app.segmentedControls["rows"].buttons["4"].tap()
        verifyValue("02–05 / 20", on: native, metal)
        capture("Record Metal four rows")
        let start = metal.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
        let end = metal.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertEqual(native.value as? String, metal.value as? String)
        XCTAssertNotEqual(metal.value as? String, "02–05 / 20")
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0)
        capture("Record Metal no glow")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let sideBySide = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in metal.frame.minX > native.frame.maxX }, object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [sideBySide], timeout: 5), .completed)
        XCTAssertGreaterThan(metal.frame.minX, native.frame.maxX)
        capture("Record Metal landscape")
    }

    @MainActor
    func testMailMetal() {
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Mail"].tap()
        let metal = app.buttons["preview.Metal"]
        XCTAssertTrue(metal.waitForExistence(timeout: 8))
        verifyValue("100%", on: metal)
        capture("Metal Mail open")
        app.segmentedControls["mail.renderer"].buttons["Canvas"].tap()
        XCTAssertTrue(app.buttons["preview.Canvas"].waitForExistence(timeout: 3))
        capture("Canvas Mail open")
        app.segmentedControls["mail.renderer"].buttons["ZeroKit"].tap()
        XCTAssertTrue(metal.waitForExistence(timeout: 3))
        app.buttons["phase.Header"].tap()
        verifyValue("0%", on: metal)
        capture("Metal Mail closed")
        app.buttons["playback"].tap()
        verifyValue("100%", on: metal)
        app.buttons["phase.Panel"].tap()
        verifyValue("55%", on: metal)
        capture("Metal Mail panel")
        app.buttons["phase.Message"].tap()
        verifyValue("100%", on: metal)
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0)
        capture("Metal Mail no glow")
        app.segmentedControls["mail.renderer"].buttons["Canvas"].tap()
        let canvas = app.buttons["preview.Canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 3))
        verifyValue("100%", on: canvas)
        capture("Canvas Mail no glow")
        app.segmentedControls["mail.renderer"].buttons["ZeroKit"].tap()
        XCTAssertTrue(metal.waitForExistence(timeout: 3))
        verifyValue("100%", on: metal)
    }

    // The built-in adjustment can stop partway on busy simulators. Drag from
    // the thumb and hold at the end of the track before checking the value.
    @MainActor
    private func dragToEndpoint(_ slider: XCUIElement, maximum: Bool) {
        let frame = slider.frame
        let inset = frame.height / (2 * frame.width)
        let thumb = inset + CGFloat(slider.normalizedSliderPosition) * (1 - 2 * inset)
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: thumb, dy: 0.5))
        // Drag past the edge to account for the initial travel before the thumb moves.
        let edge = slider.coordinate(withNormalizedOffset: CGVector(dx: maximum ? 1 : 0, dy: 0.5))
        let end = edge.withOffset(CGVector(dx: (maximum ? 1 : -1) * frame.height * 1.5, dy: 0))
        start.press(forDuration: 0.25, thenDragTo: end,
                    withVelocity: XCUIGestureVelocity(rawValue: 130), thenHoldForDuration: 0.35)
    }

    @MainActor
    func testMetalPilot() {
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Pilot"].tap()
        let canvas = app.descendants(matching: .any)["pilot.Canvas"]
        let metal = app.descendants(matching: .any)["pilot.ZeroKit / Metal"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 8))
        XCTAssertTrue(metal.exists)
        XCTAssertTrue(canvas.label.contains("active"))
        XCTAssertTrue(metal.label.contains("active"))
        app.buttons["pilot.toggle"].tap()
        XCTAssertTrue(canvas.label.contains("standby"))
        XCTAssertTrue(metal.label.contains("standby"))
        let effects = app.segmentedControls["pilot.motion"]
        effects.buttons["Instant"].tap()
        app.buttons["pilot.toggle"].tap()
        XCTAssertTrue(metal.label.contains("active"))
        effects.buttons["Persistence"].tap()
        app.buttons["pilot.toggle"].tap()
        effects.buttons["Beam"].tap()
        app.buttons["pilot.toggle"].tap()
        capture("Pilot effects")
        let lines = app.sliders["pilot.lines"]
        XCTAssertTrue(lines.isHittable)
        dragToEndpoint(lines, maximum: false)
        XCTAssertEqual(lines.normalizedSliderPosition, 0, accuracy: 0.02)
        capture("Pilot plain type")
        dragToEndpoint(lines, maximum: true)
        XCTAssertEqual(lines.normalizedSliderPosition, 1, accuracy: 0.02)
        app.segmentedControls["scenario"].buttons["Record"].tap()
        app.segmentedControls["scenario"].buttons["Pilot"].tap()
        XCTAssertEqual(lines.normalizedSliderPosition, 1, accuracy: 0.02)
        capture("Pilot full lines")
        effects.buttons["Instant"].tap()
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 1)
        capture("Pilot active aligned")
        app.buttons["pilot.toggle"].tap()
        XCTAssertTrue(metal.label.contains("standby"))
        capture("Pilot standby aligned")
    }

    @MainActor
    func testComparison() {
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Mail"].tap()
        app.segmentedControls["mail.renderer"].buttons["Canvas"].tap()
        let native = app.buttons["preview.Native"]
        let canvas = app.buttons["preview.Canvas"]
        XCTAssertTrue(native.waitForExistence(timeout: 8))
        XCTAssertTrue(canvas.exists)
        func verify(_ percent: String) {
            verifyValue(percent, on: native, canvas)
        }
        verify("100%")
        capture("Both previews")
        app.buttons["phase.Panel"].tap()
        verify("55%")
        capture("Expanded panel")
        app.buttons["phase.Header"].tap()
        verify("0%")
        app.buttons["playback"].tap()
        verify("100%")
        app.sliders["timeline"].adjust(toNormalizedSliderPosition: 0.8)
        let time = native.value as? String
        XCTAssertEqual(time, canvas.value as? String)
        XCTAssertNotEqual(time, "100%")
        XCTAssertNotEqual(time, "0%")
        capture("Half card")
        app.buttons["phase.Message"].tap()
        verify("100%")
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(app.sliders["glow"].value as? String, "0%")
        capture("Without glow")
        app.switches["instant"].tap()
        XCTAssertFalse(app.buttons["playback"].exists)
        canvas.tap()
        verify("0%")
        native.tap()
        verify("100%")
        app.switches["instant"].tap()
        app.sliders["glow"].adjust(toNormalizedSliderPosition: 0.65)
        XCTAssertTrue(app.buttons["playback"].exists)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(canvas.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(canvas.frame.minX, native.frame.maxX)
        capture("Landscape")
    }
}

extension SiloDemoUITests {
    /// The portrait iPad can display the entire demo data set without scrolling.
    @MainActor
    private func prepareScrollableRegistry() {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { await MainActor.run { XCUIDevice.shared.orientation = .portrait } }
    }

    @MainActor
    func testJudicialReflowsOnRotation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--judicial"]
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        let field = app.textFields["judicial.query"]
        let find = app.buttons["judicial.find"]
        XCTAssertTrue(find.waitForExistence(timeout: 6))
        let original = find.frame
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        if isPad {
            let row = app.buttons["judicial.file.42-061"]
            let rowFrame = row.frame
            capture("Judicial portrait")
            row.tap()
            let first = app.buttons["judicial.key.1"]
            XCTAssertTrue(first.waitForExistence(timeout: 3))
            if app.frame.width >= 798 {
                XCTAssertGreaterThan(first.frame.minX, rowFrame.maxX)
                XCTAssertFalse(row.exists)
            }
            for digit in "142061" { app.buttons["judicial.key." + String(digit)].tap() }
            let close = app.buttons["judicial.close"]
            XCTAssertTrue(close.waitForExistence(timeout: 3))
            capture("Judicial portrait dossier")
            close.tap()
            XCTAssertTrue(row.wait(for: \.frame, toEqual: rowFrame, timeout: 3))
        }
        let initialWidth = field.frame.width
        let wide = NSPredicate { object, _ in
            guard let field = object as? XCUIElement else { return false }
            return isPad ? field.frame.width > initialWidth : abs(field.frame.width - 530) < 1
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        let expanded = XCTNSPredicateExpectation(predicate: wide, object: field)
        let result = XCTWaiter.wait(for: [expanded], timeout: 6)
        capture("Judicial wide")
        XCTAssertEqual(result, .completed)
        let scale = isPad ? find.frame.width / 48 : 1
        XCTAssertGreaterThanOrEqual(scale, 1)
        if !isPad { XCTAssertEqual(find.frame.width, 48, accuracy: 1) }
        XCTAssertEqual(field.frame.maxX + 6 * scale, find.frame.minX, accuracy: 1)
        app.buttons["judicial.order"].tap()
        XCTAssertTrue(app.buttons["judicial.option.1"].waitForExistence(timeout: 3))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(find.wait(for: \.frame, toEqual: original, timeout: 6))
        app.buttons["judicial.option.1"].tap()
        XCTAssertFalse(app.buttons["judicial.option.1"].exists)
    }

    /// On iPad the first Tab can enter the window before focus reaches its first field.
    @MainActor
    private func tabIntoRegistry(_ app: XCUIApplication) {
        let clear = app.buttons["judicial.clear"]
        app.typeKey(.tab, modifierFlags: [])
        if UIDevice.current.userInterfaceIdiom == .pad, !clear.waitForExistence(timeout: 1.5) {
            app.typeKey(.tab, modifierFlags: [])
        }
        XCTAssertTrue(clear.waitForExistence(timeout: 3))
    }

    @MainActor
    func testJudicialKeyboard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--judicial"]
        app.launch()
        func button(_ id: String) -> XCUIElement { app.buttons["judicial." + id] }
        let field = app.textFields["judicial.query"]
        XCTAssertTrue(button("find").waitForExistence(timeout: 6))
        tabIntoRegistry(app)
        capture("Keyboard entry")
        app.typeKey(.tab, modifierFlags: [])
        capture("Keyboard clear")
        XCTAssertTrue(button("clear").exists)
        app.typeKey(.tab, modifierFlags: .shift)
        field.typeText("mara")
        XCTAssertFalse(button("file.42-062").exists)
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.space, modifierFlags: []) // Clear and return to the editor.
        XCTAssertTrue(button("file.42-062").waitForExistence(timeout: 3))
        field.typeText("ellis")
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [])
        capture("Keyboard levels")
        XCTAssertEqual(field.value as? String, "ellis")
        app.typeKey(.space, modifierFlags: [])
        capture("Keyboard menu")
        XCTAssertTrue(button("option.1").waitForExistence(timeout: 3))
        app.typeKey(.tab, modifierFlags: [])
        capture("Keyboard option")
        // A newline synthesizes the hardware Return key on iOS.
        app.typeKey("\n", modifierFlags: [])
        capture("Keyboard chosen")
        XCTAssertFalse(button("option.1").exists)
        XCTAssertTrue(button("reset").exists)
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(button("option.1").exists)
        // From the selected second band, pass the two remaining choices to CLOSE.
        for _ in 0..<3 { app.typeKey(.tab, modifierFlags: []) }
        app.typeKey(.space, modifierFlags: [])
        XCTAssertFalse(button("option.1").exists)
    }

    @MainActor
    func testJudicialKeyboardDossier() {
        continueAfterFailure = false
        prepareScrollableRegistry()
        let app = XCUIApplication()
        app.launchArguments = ["--judicial"]
        app.launch()
        func button(_ id: String) -> XCUIElement { app.buttons["judicial." + id] }
        XCTAssertTrue(button("find").waitForExistence(timeout: 6))
        tabIntoRegistry(app)
        // Clear, level, order, first visible record.
        for _ in 0..<4 { app.typeKey(.tab, modifierFlags: []) }
        capture("Keyboard record")
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(button("key.1").waitForExistence(timeout: 3))
        capture("Keyboard keypad")
        for digit in "142061" { app.typeKey(String(digit), modifierFlags: []) }
        XCTAssertTrue(button("close").waitForExistence(timeout: 3))
        let log = app.descendants(matching: .any)["judicial.log"]
        app.typeKey(.downArrow, modifierFlags: [])
        verifyValue("02–07 / 20", on: log)
        capture("Keyboard log")
        app.typeKey(.upArrow, modifierFlags: [])
        verifyValue("01–06 / 20", on: log)
        app.typeKey(.tab, modifierFlags: []) // CLOSE FILE
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(button("file.42-061").waitForExistence(timeout: 3))
        capture("Keyboard restored")
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(button("key.1").waitForExistence(timeout: 3))
        app.typeKey(.tab, modifierFlags: .shift) // RESULTS
        app.typeKey(.space, modifierFlags: [])
        XCTAssertTrue(button("file.42-061").waitForExistence(timeout: 3))
    }

    @MainActor
    func testJudicialSearchFocus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--judicial"]
        app.launch()
        func button(_ id: String) -> XCUIElement { app.buttons["judicial." + id] }
        let field = app.textFields["judicial.query"]
        XCTAssertTrue(button("find").waitForExistence(timeout: 6))
        button("levels").tap()
        XCTAssertTrue(button("option.1").exists)
        button("find").tap()
        XCTAssertTrue(button("clear").waitForExistence(timeout: 3))
        XCTAssertFalse(button("option.1").exists)
        // Do not tap the field. Search must transfer keyboard focus itself.
        field.typeText("ellis\n")
        XCTAssertEqual(field.value as? String, "ellis")
        XCTAssertTrue(button("file.42-061").exists)
        XCTAssertFalse(button("file.42-062").exists)
        button("clear").tap()
        XCTAssertTrue(button("find").waitForExistence(timeout: 3))
        XCTAssertTrue(button("file.42-062").exists)
    }

    @MainActor
    func testJudicialGestures() {
        continueAfterFailure = false
        prepareScrollableRegistry()
        let app = XCUIApplication()
        app.launchArguments = ["--judicial"]
        app.launch()
        func button(_ id: String) -> XCUIElement { app.buttons["judicial." + id] }
        let list = app.descendants(matching: .any)["judicial.records"]
        XCTAssertTrue(list.waitForExistence(timeout: 8))
        verifyValue("1–8 / 18", on: list)

        // XCTest controls the drag speed, but not SwiftUI's release velocity.
        // Every valid landing after this drag includes record 11 and excludes record 3.
        let start = button("file.42-067").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = button("file.42-064").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.15, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(button("file.42-071").waitForExistence(timeout: 4), "Visible range: \(String(describing: list.value))")
        XCTAssertTrue(button("file.42-063").waitForNonExistence(timeout: 3))
        XCTAssertFalse(button("key.1").exists)
        capture("Gesture flick")

        // The gutter uses track units. Moving up 70% of the track must return
        // to the first row even if the flick reached the end of the list.
        let bottom = list.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.85))
        let top = list.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.15))
        bottom.press(forDuration: 0.1, thenDragTo: top, withVelocity: .fast, thenHoldForDuration: 0)
        verifyValue("1–8 / 18", on: list)
        XCTAssertFalse(button("key.1").exists)
        button("file.42-066").tap()
        XCTAssertTrue(button("key.1").waitForExistence(timeout: 3))
    }

    @MainActor
    func testJudicial() {
        continueAfterFailure = false
        prepareScrollableRegistry()
        let app = XCUIApplication()
        app.launch()
        app.segmentedControls["scenario"].buttons["Judicial"].tap()
        func button(_ id: String) -> XCUIElement { app.buttons["judicial." + id] }
        let mara = button("file.42-061")
        XCTAssertTrue(mara.waitForExistence(timeout: 6))
        capture("Judicial directory")
        button("levels").tap()
        XCTAssertTrue(button("option.3").exists)
        capture("Judicial menu")
        button("option.3").tap()
        XCTAssertFalse(button("file.42-062").exists)
        button("order").tap()
        button("option.1").tap()
        XCTAssertTrue(mara.exists)
        let field = app.textFields["judicial.query"]
        field.tap()
        field.typeText("ellis\n")
        XCTAssertFalse(button("file.42-063").exists)
        XCTAssertTrue(mara.exists)
        capture("Judicial search")
        mara.tap()
        XCTAssertTrue(button("key.1").waitForExistence(timeout: 3))
        button("key.9").tap()
        button("erase").tap()
        for _ in 0..<6 { button("key.0").tap() }
        XCTAssertTrue(button("key.1").exists)
        capture("Judicial rejected")
        for digit in "1420" { button("key." + String(digit)).tap() }
        capture("Judicial keypad")
        button("key.6").tap()
        button("key.1").tap()
        XCTAssertTrue(button("logDown").waitForExistence(timeout: 2))
        let log = app.descendants(matching: .any)["judicial.log"]
        verifyValue("01–06 / 20", on: log)
        button("logDown").tap()
        verifyValue("02–07 / 20", on: log)
        let start = log.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let end = log.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertNotEqual(log.value as? String, "02–07 / 20")
        capture("Judicial detail")
        button("close").tap()
        XCTAssertTrue(mara.exists)
        XCTAssertEqual(field.value as? String, "ellis")
        button("clear").tap()
        button("levels").tap()
        button("option.0").tap()
        button("order").tap()
        button("option.0").tap()
        let row = button("file.42-067")
        row.press(forDuration: 0.08, thenDragTo: button("file.42-063"),
                  withVelocity: .slow, thenHoldForDuration: 0.35)
        XCTAssertFalse(mara.exists)
        XCTAssertTrue(button("file.42-071").exists)
        capture("Judicial scrolled")
        button("next").tap()
        XCTAssertTrue(button("file.42-078").exists)
        button("file.42-078").tap()
        button("back").tap()
        XCTAssertTrue(button("file.42-078").exists)
    }
}
