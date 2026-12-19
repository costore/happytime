import XCTest
@testable import HappyTimeCore

final class PlaySessionTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_006_390.25)

    func testCountdownUsesElapsedTimeAndRoundsUpUntilTheLastInstant() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(-5)), 1800)
        XCTAssertEqual(session.remaining(at: start), 1800)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(120.8)), 1680)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(1799.99)), 1)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(1800)), 0)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(8000)), 0)
    }

    func testRelaunchKeepsTheSameDeadlineAndExpiryRemainsLocked() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 1, now: start))
        let saved = try JSONEncoder().encode(session)
        var restored = try JSONDecoder().decode(PlaySession.self, from: saved)
        XCTAssertEqual(restored.remaining(at: start.addingTimeInterval(42)), 18)
        XCTAssertFalse(restored.expireIfDue(at: start.addingTimeInterval(59)))
        XCTAssertTrue(restored.expireIfDue(at: start.addingTimeInterval(60)))
        XCTAssertFalse(restored.expireIfDue(at: start.addingTimeInterval(80)))
        XCTAssertEqual(restored.remaining(at: start), 0, "Rolling back the clock must not undo the lock")
        XCTAssertEqual(restored.remaining(at: start.addingTimeInterval(86400)), 0)
    }

    func testInvalidDurationsDoNotCreateSessions() {
        XCTAssertNil(PlaySession(minutes: 0, now: start))
        XCTAssertNil(PlaySession(minutes: -1, now: start))
        XCTAssertNil(PlaySession(minutes: 721, now: start))
        XCTAssertNotNil(PlaySession(minutes: 720, now: start))
    }

    func testMonitorSpansMidnightAndCoversShortDurationsWithoutExtendingPlay() throws {
        let midnight = Date(timeIntervalSince1970: 86400)
        for minutes in [1, 14, 15, 30, 60, 90, 120, 720] {
            let begin = midnight.addingTimeInterval(-30.25)
            let session = try XCTUnwrap(PlaySession(minutes: minutes, now: begin))
            let window = session.monitorWindow
            XCTAssertLessThanOrEqual(window.start, begin)
            XCTAssertGreaterThanOrEqual(window.duration, 900)
            XCTAssertEqual(window.end, midnight.addingTimeInterval(Double(minutes * 60 - 30)))
            XCTAssertEqual(session.remaining(at: window.end), 0)
            XCTAssertEqual(session.remaining(at: window.end.addingTimeInterval(-1)), 1)
        }
    }

    func testOldMonitorCallbackCannotLockANewSession() throws {
        let old = try XCTUnwrap(PlaySession(minutes: 1, now: start))
        var current = try XCTUnwrap(PlaySession(minutes: 60, now: start))
        let later = start.addingTimeInterval(3600)
        XCTAssertFalse(current.expireIfDue(at: later, from: old.id))
        XCTAssertFalse(current.isLocked)
        XCTAssertTrue(current.expireIfDue(at: later, from: current.id))
        XCTAssertTrue(current.isLocked)
    }
}

final class ParentPINTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 100000)

    func testRequiresSixASCIIDigitsAndMatchingConfirmation() {
        for input in ["", "12345", "1234567", "1234ab", "１２３４５６", " 12345"] {
            XCTAssertThrowsError(try ParentPIN(input, confirmation: input))
        }
        XCTAssertThrowsError(try ParentPIN("123456", confirmation: "654321"))
        XCTAssertNoThrow(try ParentPIN("001234", confirmation: "001234"))
    }

    func testSaltAndPersistence() throws {
        let first = try ParentPIN("001234", confirmation: "001234")
        let second = try ParentPIN("001234", confirmation: "001234")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let saved = try encoder.encode(first)
        XCTAssertNotEqual(saved, try encoder.encode(second))
        XCTAssertFalse(String(decoding: saved, as: UTF8.self).contains("001234"))
        var restored = try JSONDecoder().decode(ParentPIN.self, from: saved)
        XCTAssertEqual(try restored.check("001235", at: now), .incorrect)
        XCTAssertEqual(try restored.check("001234", at: now), .accepted)
    }

    func testCooldownSurvivesRestartAndCorrectEntryResetsTheBudget() throws {
        var pin = try ParentPIN("135790", confirmation: "135790")
        for _ in 0..<4 { XCTAssertEqual(try pin.check("123456", at: now), .incorrect) }
        XCTAssertEqual(try pin.check("135790", at: now), .accepted)
        for _ in 0..<4 { XCTAssertEqual(try pin.check("123456", at: now), .incorrect) }
        XCTAssertEqual(try pin.check("123456", at: now), .wait(60))
        let saved = try JSONEncoder().encode(pin)
        var restored = try JSONDecoder().decode(ParentPIN.self, from: saved)
        XCTAssertEqual(try restored.check("135790", at: now.addingTimeInterval(59.4)), .wait(1))
        XCTAssertEqual(try restored.check("135790", at: now.addingTimeInterval(60)), .accepted)
        XCTAssertEqual(try restored.check("123456", at: now.addingTimeInterval(61)), .incorrect)
    }
}
