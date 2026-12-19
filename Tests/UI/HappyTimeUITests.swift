import XCTest

/// Run on a clean simulator app ID (see README). No test PIN or clock hooks in the app.
@MainActor
final class HappyTimeUITests: XCTestCase {
    private let app = XCUIApplication()

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id]
        XCTAssertTrue(button.exists || button.waitForExistence(timeout: 10), "\(id) not found", file: file, line: line)
        button.tap()
    }

    private func enter(_ code: String) {
        for digit in code { tap("digit.\(digit)") }
    }

    private func toggleRemovalProtection(to enabled: Bool,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let control = app.switches["preventRemoval"]
        XCTAssertTrue(control.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(control.value as? String, enabled ? "0" : "1", file: file, line: line)
        XCTAssertTrue(control.isHittable, file: file, line: line)
        // SwiftUI exposes the labeled row and the underlying switch. The
        // center tap can land on the draggable thumb's edge. Slide it instead.
        let row = control.frame
        let track = app.switches.allElementsBoundByIndex.map(\.frame)
            .filter { $0.intersects(row) }
            .min { $0.width < $1.width } ?? row
        let right = control.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let edge = track.maxX - row.maxX
        let off = right.withOffset(CGVector(dx: edge - 1.5 * track.height, dy: 0))
        let on = right.withOffset(CGVector(dx: edge - 0.5 * track.height, dy: 0))
        (enabled ? off : on).press(forDuration: 0.2, thenDragTo: enabled ? on : off)
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", enabled ? "1" : "0"), object: control
        )
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed, file: file, line: line)
    }

    private func expect(_ title: String, timeout: TimeInterval = 10,
                        file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: timeout),
                      "\(title) not visible", file: file, line: line)
    }

    private func snapshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func launch(in language: String) {
        if app.state != .notRunning { app.terminate() }
        app.launchArguments = ["-AppleLanguages", "(\(language))",
                               "-AppleLocale", language == "en" ? "en_US" : "zh_CN"]
        app.launch()
    }

    private func checkEnglishSetup() {
        // Chinese is the first-run language even on an English iPhone.
        launch(in: "en")
        expect("快乐时光")
        tap("language")
        expect("Happy Time")
        expect("Playtime")
        XCTAssertEqual(app.buttons["start"].label, "Start Timer")
        XCTAssertEqual(app.buttons["settings"].label, "Parent Settings")
        XCTAssertTrue(app.buttons["timedApps"].label.contains("Whole Device"))
        snapshot("EnglishHome")
        tap("custom")
        expect("Custom Time")
        expect("Choose 1 to 720 minutes")
        snapshot("EnglishDuration")
        tap("cancel")
        tap("start")
        expect("Set a Parent PIN")
        snapshot("EnglishPIN")
        tap("cancel")
        launch(in: "zh-Hans")
        expect("Happy Time")
        tap("language")
        expect("快乐时光")
    }

    func testFamilyFlow() throws {
        continueAfterFailure = false
        checkEnglishSetup()
        expect("允许使用时间")
        XCTAssertTrue(app.buttons["timedApps"].exists)
        snapshot("Home")
        for minutes in [60, 90, 120, 30] {
            let key = "duration.\(minutes)"
            tap(key)
            XCTAssertTrue(app.buttons[key].isSelected)
        }
        tap("custom")
        let field = app.textFields["custom.input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        // After reboot the simulator can expose an off-screen numeric keypad
        // while using the hardware keyboard. Only tap visible software keys.
        let keyboard = app.keyboards.firstMatch
        let seven = keyboard.keys["7"]
        if keyboard.waitForExistence(timeout: 4), seven.exists, seven.isHittable,
           app.windows.firstMatch.frame.contains(seven.frame) {
            for digit in ["7", "2", "1"] { keyboard.keys[digit].tap() }
        } else {
            field.typeText("721")
        }
        let invalidValue = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '721'"), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [invalidValue], timeout: 5), .completed)
        XCTAssertFalse(app.buttons["custom.commit"].isEnabled)
        snapshot("CustomDuration")
        tap("quick.1")
        let oneMinute = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [oneMinute], timeout: 5), .completed)
        XCTAssertTrue(app.buttons["custom.commit"].isEnabled)
        tap("custom.commit")
        _ = app.buttons["custom"].waitForExistence(timeout: 5)
        XCTAssertTrue(app.buttons["custom"].isSelected)
        tap("start")
        expect("设置家长密码")
        tap("digit.8")
        tap("delete")
        enter("135790")
        expect("再次输入密码")
        enter("135791")
        expect("两次密码不一致，请重新设置")
        enter("135790")
        expect("再次输入密码")
        enter("135790")
        expect("计时 1 分钟")
        XCTAssertTrue(app.buttons["整机计时"].isSelected)
        XCTAssertTrue(app.buttons["saveApps"].isEnabled)
        XCTAssertEqual(app.switches["preventRemoval"].value as? String, "1")
        snapshot("WholeSetup")
        tap("saveApps")
        expect("剩余时间")
        let end = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(次日 )?[0-9]{2}:[0-9]{2}:[0-9]{2} 结束"))
        XCTAssertTrue(end.firstMatch.exists)
        snapshot("WholeCounting")
        tap("viewApps")
        expect("应用预览")
        expect("防卸载已开启（模拟）")
        tap("try.maps")
        expect("地图可用，整机倒计时仍在继续。")
        tap("try.wechat")
        expect("微信可用，整机倒计时仍在继续。")
        snapshot("WholePlaying")
        tap("cancel")
        XCUIDevice.shared.press(.home)
        app.terminate()
        app.launch()
        expect("剩余时间")
        expect("今日快乐额度已用完。", timeout: 70)
        snapshot("WholeLocked")
        tap("language")
        expect("Time’s up for today!")
        expect("Hand back the phone and we’ll put in a good word for tomorrow.")
        XCTAssertEqual(app.buttons["summon"].label, "Ask a Parent")
        snapshot("EnglishLocked")
        tap("viewApps")
        expect("App Preview")
        tap("try.maps")
        expect("Maps is locked. Ask a parent to unlock it.")
        tap("cancel")
        tap("language")
        expect("今日快乐额度已用完。")
        tap("viewApps")
        expect("防卸载已开启（模拟）")
        tap("try.maps")
        expect("地图已到时，需家长解锁。")
        tap("try.camera")
        expect("相机已到时，需家长解锁。")
        tap("try.douyin")
        expect("抖音已到时，需家长解锁。")
        snapshot("WholeAfter")
        tap("cancel")
        tap("summon")
        enter("135791")
        expect("密码不对，请再试一次")
        XCTAssertFalse(app.buttons["restart"].exists)
        enter("135790")
        expect("家长管理")
        tap("editApps")
        expect("限时范围")
        toggleRemovalProtection(to: false)
        tap("指定应用")
        XCTAssertFalse(app.buttons["saveApps"].isEnabled)
        tap("choose.wechat")
        tap("choose.douyin")
        XCTAssertTrue(app.buttons["saveApps"].isEnabled)
        snapshot("ChooseApps")
        tap("saveApps")
        expect("家长管理")
        tap("restart")
        expect("剩余时间")
        snapshot("Counting")
        tap("viewApps")
        expect("应用预览")
        tap("try.wechat")
        expect("微信可用，与其他限时应用共用倒计时。")
        XCTAssertFalse(app.staticTexts["防卸载已开启（模拟）"].exists)
        tap("try.douyin")
        expect("抖音可用，与其他限时应用共用倒计时。")
        tap("try.maps")
        expect("地图未设限，可正常使用。")
        snapshot("DuringPlay")
        tap("cancel")
        tap("manage")
        expect("输入家长密码")
        enter("135791")
        expect("密码不对，请再试一次")
        tap("cancel")
        expect("剩余时间")
        app.terminate()
        app.launch()
        expect("剩余时间")
        expect("今日快乐额度已用完。", timeout: 70)
        expect("请自觉上交手机，争取明日宽大处理。")
        snapshot("Locked")
        tap("viewApps")
        expect("应用预览")
        tap("try.wechat")
        expect("微信已到时，需家长解锁。")
        tap("try.douyin")
        expect("抖音已到时，需家长解锁。")
        tap("try.maps")
        expect("地图未设限，可正常使用。")
        snapshot("AfterDeadline")
        tap("cancel")
        tap("summon")
        expect("输入家长密码")
        snapshot("ParentPIN")
        enter("135791")
        expect("密码不对，请再试一次")
        tap("cancel")
        app.terminate()
        app.launch()
        expect("今日快乐额度已用完。")
        tap("summon")
        enter("135790")
        expect("家长管理")
        snapshot("Manage")
        tap("editApps")
        XCTAssertTrue(app.buttons["choose.wechat"].isSelected)
        XCTAssertTrue(app.buttons["choose.douyin"].isSelected)
        XCTAssertEqual(app.switches["preventRemoval"].value as? String, "0")
        toggleRemovalProtection(to: true)
        tap("choose.wechat")
        tap("choose.maps")
        tap("saveApps")
        expect("家长管理")
        tap("duration.90")
        tap("restart")
        expect("剩余时间")
        XCTAssertTrue(app.staticTexts["countdown"].label.hasPrefix("1:"))
        tap("viewApps")
        tap("try.wechat")
        expect("微信未设限，可正常使用。")
        tap("try.maps")
        expect("地图可用，与其他限时应用共用倒计时。")
        tap("cancel")
        tap("manage")
        enter("135790")
        expect("家长管理")
        tap("unlock")
        expect("允许使用时间")
        tap("settings")
        enter("135790")
        expect("家长设置")
        tap("changePIN")
        expect("设置新密码")
        enter("013579")
        expect("再次输入密码")
        enter("013579")
        expect("家长设置")
        tap("cancel")
        tap("start")
        expect("输入家长密码")
        enter("135790")
        expect("密码不对，请再试一次")
        enter("013579")
        XCTAssertTrue(app.buttons["saveApps"].waitForExistence(timeout: 6))
        tap("saveApps")
        expect("剩余时间")
        tap("manage")
        enter("013579")
        expect("家长管理")
        XCUIDevice.shared.press(.home)
        app.activate()
        expect("剩余时间")
        XCTAssertTrue(app.buttons["unlock"].waitForNonExistence(timeout: 4),
                      "Do not leave an approved parent panel open")
        XCTAssertTrue(app.buttons["manage"].isHittable)
        checkEnglishManagement()
    }

    // Use the same active grant and the newly changed PIN across a language change.
    private func checkEnglishManagement() {
        let deadline = app.staticTexts.matching(NSPredicate(
            format: "label MATCHES %@", "(次日 )?[0-9]{2}:[0-9]{2}:[0-9]{2} 结束"
        )).firstMatch.label
        let time = deadline.split(separator: " ").dropLast().last
        XCTAssertNotNil(time)
        tap("language")
        expect("Time Left")
        XCTAssertTrue(app.buttons["viewApps"].label.contains("2 selected"))
        let end = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Ends (tomorrow )?at [0-9]{2}:[0-9]{2}:[0-9]{2}"))
        XCTAssertEqual(end.firstMatch.label.split(separator: " ").last, time,
                       "Changing language must preserve the deadline")
        snapshot("EnglishCounting")
        tap("viewApps")
        expect("App Preview")
        tap("try.wechat")
        expect("WeChat has no time limit.")
        tap("try.maps")
        expect("Maps shares the timer with the other selected apps.")
        snapshot("EnglishApps")
        tap("cancel")
        tap("manage")
        expect("Enter Parent PIN")
        enter("135790")
        expect("Incorrect PIN. Try again.")
        enter("013579")
        expect("Parent Controls")
        snapshot("EnglishManage")
        tap("editApps")
        expect("Time Limits")
        XCTAssertTrue(app.buttons["Selected Apps"].isSelected)
        snapshot("EnglishSelected")
        tap("Whole Device")
        snapshot("EnglishWhole")
        tap("cancel")
        tap("unlock")
        expect("Playtime")
        tap("settings")
        enter("013579")
        expect("Parent Settings")
        XCTAssertTrue(app.buttons["changePIN"].label.contains("Change Parent PIN"))
        snapshot("EnglishSettings")
        tap("cancel")
        tap("language")
        expect("快乐时光")
    }
}
