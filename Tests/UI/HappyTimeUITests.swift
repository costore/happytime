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

    // A floating sheet can scale its contents down. Check the actual on-screen
    // frames, including the tap area around icon-only controls.
    private func checkTarget(_ id: String, height: CGFloat,
                             file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5), id, file: file, line: line)
        let frame = button.frame
        XCTAssertGreaterThanOrEqual(frame.width, 44, id, file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.height, height, id, file: file, line: line)
        XCTAssertTrue(button.isHittable, id, file: file, line: line)
    }

    private func checkRemovalLabel() {
        let row = app.switches["preventRemoval"]
        XCTAssertGreaterThanOrEqual(row.frame.height, 48)
        let label = row.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.5))
        for expected in ["0", "1"] {
            label.tap()
            let changed = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "value == %@", expected), object: row
            )
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 3), .completed)
        }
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

    private func enterMinutes(_ input: String) {
        let field = app.textFields["custom.input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        // The simulator can expose an off-screen numeric keypad while using
        // the hardware keyboard. Only tap visible software keys.
        let keyboard = app.keyboards.firstMatch
        let first = keyboard.keys[String(input.prefix(1))]
        if keyboard.waitForExistence(timeout: 4), first.exists, first.isHittable,
           app.windows.firstMatch.frame.contains(first.frame) {
            for digit in input { keyboard.keys[String(digit)].tap() }
        } else {
            field.typeText(input)
        }
        let typed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", input), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [typed], timeout: 5), .completed)
    }

    private func declineNotifications() {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        let deny = alert.buttons.matching(NSPredicate(format: "label IN %@", ["不允许", "Don’t Allow", "Don't Allow"])).firstMatch
        XCTAssertTrue(deny.exists)
        deny.tap()
    }

    private func checkReminderAndExpiry(_ image: String) {
        expect("只有5分钟了。", timeout: 320)
        let clock = app.staticTexts["countdown"].label
        XCTAssertTrue(clock == "05:00" || clock.hasPrefix("04:"), clock)
        snapshot(image)
        tap("dismissReminder")
        app.terminate()
        app.launch()
        expect("剩余时间")
        XCTAssertFalse(app.buttons["dismissReminder"].exists)
        expect("今日快乐额度已用完。", timeout: 320)
        XCTAssertFalse(app.buttons["dismissReminder"].exists)
    }

    private func checkEnglishSetup() {
        // Chinese is the first-run language even on an English iPhone.
        launch(in: "en")
        expect("再玩亿分钟")
        tap("language")
        expect("One More Minute")
        expect("Playtime")
        XCTAssertEqual(app.buttons["start"].label, "Start Timer")
        XCTAssertEqual(app.buttons["settings"].label, "Parent Settings")
        XCTAssertTrue(app.buttons["timedApps"].label.contains("Whole Device"))
        snapshot("EnglishHome")
        tap("custom")
        expect("Custom Time")
        expect("Choose 10 to 720 minutes")
        snapshot("EnglishDuration")
        enterMinutes("9")
        XCTAssertFalse(app.buttons["custom.commit"].isEnabled)
        tap("cancel")
        tap("start")
        expect("Set a Parent PIN")
        snapshot("EnglishPIN")
        tap("cancel")
        launch(in: "zh-Hans")
        expect("One More Minute")
        tap("language")
        expect("再玩亿分钟")
    }

    func testHelpIsAvailableWithoutAPINInBothLanguages() {
        continueAfterFailure = false
        launch(in: "zh-Hans")
        expect("允许使用时间")
        checkTarget("start", height: 60)
        checkTarget("appInfo", height: 44)
        snapshot("HomeWithHelp")
        for english in [false, true] {
            tap("appInfo")
            expect(english ? "Privacy & Support" : "隐私与支持")
            let version = app.staticTexts["appVersion"]
            XCTAssertTrue(version.exists)
            XCTAssertNotNil(version.label.range(of: #"[0-9]+\.[0-9]+.*[0-9]+"#, options: .regularExpression))
            for id in ["privacyPolicy", "support"] {
                let link = app.descendants(matching: .any)[id].firstMatch
                XCTAssertTrue(link.isHittable, id)
                XCTAssertGreaterThanOrEqual(link.frame.height, 48)
                let expected = id == "support" ? (english ? "Support" : "技术支持")
                                               : (english ? "Privacy Policy" : "隐私政策")
                XCTAssertTrue(link.label.contains(expected), link.label)
            }
            snapshot(english ? "EnglishInfo" : "ChineseInfo")
            tap("cancel")
            tap("language")
            expect(english ? "允许使用时间" : "Playtime")
        }
    }

    func testFamilyFlow() throws {
        continueAfterFailure = false
        executionTimeAllowance = 2100
        checkEnglishSetup()
        expect("允许使用时间")
        XCTAssertTrue(app.buttons["timedApps"].exists)
        checkTarget("settings", height: 48)
        checkTarget("start", height: 60)
        snapshot("Home")
        for minutes in [60, 90, 120, 30] {
            let key = "duration.\(minutes)"
            tap(key)
            XCTAssertTrue(app.buttons[key].isSelected)
        }
        tap("custom")
        let field = app.textFields["custom.input"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        checkTarget("quick.10", height: 48)
        checkTarget("cancel", height: 44)
        XCTAssertFalse(app.buttons["quick.1"].exists)
        XCTAssertFalse(app.buttons["quick.5"].exists)
        enterMinutes("720")
        XCTAssertTrue(app.buttons["custom.commit"].isEnabled)
        tap("cancel")
        tap("custom")
        enterMinutes("721")
        XCTAssertFalse(app.buttons["custom.commit"].isEnabled)
        snapshot("CustomDuration")
        tap("quick.10")
        let minimum = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '10'"), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [minimum], timeout: 5), .completed)
        XCTAssertTrue(app.buttons["custom.commit"].isEnabled)
        tap("custom.commit")
        _ = app.buttons["custom"].waitForExistence(timeout: 5)
        XCTAssertTrue(app.buttons["custom"].isSelected)
        tap("start")
        expect("设置家长密码")
        checkTarget("digit.1", height: 56)
        checkTarget("delete", height: 56)
        tap("digit.8")
        tap("delete")
        enter("135790")
        expect("再次输入密码")
        enter("135791")
        expect("两次密码不一致，请重新设置")
        enter("135790")
        expect("再次输入密码")
        enter("135790")
        expect("计时 10 分钟")
        expect("剩余 5 分钟时提醒一次")
        XCTAssertTrue(app.buttons["整机计时"].isSelected)
        XCTAssertTrue(app.buttons["saveApps"].isEnabled)
        XCTAssertEqual(app.switches["preventRemoval"].value as? String, "1")
        checkTarget("整机计时", height: 72)
        checkTarget("指定应用", height: 72)
        checkRemovalLabel()
        snapshot("WholeSetup")
        tap("saveApps")
        declineNotifications()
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
        checkReminderAndExpiry("WholeReminder")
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
        checkReminderAndExpiry("SelectedReminder")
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
        checkTarget("unlock", height: 52)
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
        checkTarget("editApps", height: 76)
        checkTarget("changePIN", height: 76)
        checkTarget("settingsDone", height: 56)
        snapshot("Settings")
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
        expect("再玩亿分钟")
    }
}
