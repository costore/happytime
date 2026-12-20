import XCTest
@testable import HappyTimeCore

final class SessionStoreTests: XCTestCase {
    private var root: URL!
    private var start: Date { Date(timeIntervalSince1970: 10000) }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    func testExtensionAndAppSeeOneGrantAndOneSelection() throws {
        let app = SessionStore<String>(directory: root)
        let monitor = SessionStore<String>(directory: root)
        let session = try XCTUnwrap(PlaySession(minutes: 10, now: start))
        try app.update { $0 = SessionRecord(session: session, selection: "a") }
        let restored = try monitor.read()
        XCTAssertEqual(restored.session, session)
        XCTAssertEqual(restored.selection, "a")
        var newlyLocked = false
        try monitor.refresh(at: session.deadline.addingTimeInterval(1), from: session.id) { record in
            newlyLocked = record.session?.isLocked == true && record.selection == "a"
        }
        XCTAssertTrue(newlyLocked)
        XCTAssertTrue(try app.read().session?.isLocked == true)
        try app.update { $0.session = nil }
        try monitor.refresh(at: session.deadline.addingTimeInterval(60), from: session.id) { _ in
            XCTFail("An old callback must not re-apply any shields after unlocking")
        }
        XCTAssertNil(try app.read().session)
        XCTAssertEqual(try app.read().selection, "a")
    }

    func testCancelledEditAndOutOfDateCallbacksLeaveCurrentSessionAlone() throws {
        let file = SessionStore<String>(directory: root)
        let first = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        let current = try XCTUnwrap(PlaySession(minutes: 60, now: start))
        try file.update { $0.session = current }
        XCTAssertThrowsError(try file.update { state in
            state.session = first
            throw CocoaError(.userCancelled)
        })
        try file.refresh(at: start.addingTimeInterval(61), from: current.id) { _ in
            XCTFail("An early callback must not apply shields")
        }
        try file.refresh(at: start.addingTimeInterval(4000), from: first.id) { _ in
            XCTFail("An obsolete callback must not apply shields")
        }
        XCTAssertEqual(try file.read().session, current)
    }

    func testNewMonitorProcessReappliesALatchedLockUntilParentEndsIt() throws {
        let app = SessionStore<String>(directory: root)
        let grant = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        try app.update { $0 = SessionRecord(session: grant, selection: "game") }
        try app.refresh(at: grant.deadline, from: grant.id) { _ in }

        // A later callback may need to restore settings, even if the clock
        // now reads earlier than the original deadline.
        let restarted = SessionStore<String>(directory: root)
        var applied: [String] = []
        try restarted.refresh(at: start, from: grant.id) { state in
            XCTAssertEqual(state.session?.isLocked, true)
            XCTAssertEqual(state.session?.remaining(at: self.start), 0)
            if let selection = state.selection { applied.append(selection) }
        }
        XCTAssertEqual(applied, ["game"])
        try app.update { $0.session = nil }
        try restarted.refresh(at: grant.deadline.addingTimeInterval(86400), from: grant.id) { _ in
            XCTFail("A repeated check cannot restore a limit that a parent ended")
        }
    }

    func testForegroundRestoresTimedAppsAndAnUnlockedDeviceHasNoRule() throws {
        let file = SessionStore<String>(directory: root)
        let current = try XCTUnwrap(PlaySession(minutes: 10, now: start))
        try file.update { $0 = SessionRecord(session: current, selection: "piano") }
        var rules: [String] = []
        try file.refresh(at: start) { state in
            if state.session?.isLocked == false, let choice = state.selection { rules.append(choice) }
        }
        try file.update { $0.session = nil }
        try file.refresh(at: start) { state in
            if state.session == nil { rules.append("off") }
        }
        XCTAssertEqual(rules, ["piano", "off"])
    }

    func testInvalidArchiveIsNotTreatedAsFirstLaunch() throws {
        let file = SessionStore<String>(directory: root)
        try file.update { $0.selection = "preserved" }
        let incompatible = SessionStore<Int>(directory: root)
        XCTAssertThrowsError(try incompatible.read())
        XCTAssertThrowsError(try incompatible.update { $0.selection = 1 })
        XCTAssertEqual(try file.read().selection, "preserved")
    }
}
