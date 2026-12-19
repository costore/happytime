import XCTest
@testable import HappyTimeCore

final class AccessRuleTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 123456)
    private let pair: Set<String> = ["微信", "抖音"]

    private func blocked(_ session: PlaySession?, after seconds: TimeInterval,
                         selecting names: Set<String>? = nil) -> Set<String> {
        AccessRule(scope: .selected, session: session, at: start.addingTimeInterval(seconds))
            .shieldedApps(names ?? pair, among: pair.union(["地图", "相机"]))
    }

    func testAllAppsRemainUsableUntilTheSharedDeadline() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        XCTAssertEqual(blocked(nil, after: 0), [])
        XCTAssertEqual(blocked(session, after: 0), [])
        XCTAssertEqual(blocked(session, after: 1799.99), [])
    }

    func testThirtyMinutesAfterStartOnlyWeChatAndDouyinLockTogether() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        XCTAssertEqual(blocked(session, after: 1800), ["微信", "抖音"])
        XCTAssertEqual(blocked(session, after: 86400), ["微信", "抖音"])
    }

    func testExpiredRelaunchEditsAndUnlockNeverExpandToUnselectedApps() throws {
        var session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        session.expireIfDue(at: start.addingTimeInterval(1800))
        let loaded = try JSONDecoder().decode(PlaySession.self, from: JSONEncoder().encode(session))
        XCTAssertEqual(blocked(loaded, after: 0), ["微信", "抖音"])
        XCTAssertEqual(blocked(loaded, after: 1801, selecting: ["地图"]), ["地图"])
        XCTAssertEqual(blocked(loaded, after: 1801, selecting: []), [])
        XCTAssertEqual(blocked(nil, after: 1801), [])
    }

    func testRestartRemovesPreviousShieldsAndUsesTheNewDeadline() throws {
        let next = try XCTUnwrap(PlaySession(minutes: 1, now: start.addingTimeInterval(1810)))
        XCTAssertEqual(blocked(next, after: 1869, selecting: ["抖音"]), [])
        XCTAssertEqual(blocked(next, after: 1870, selecting: ["抖音"]), ["抖音"])
    }

    func testWholeDeviceOnlyRestrictsAtDeadlineAndNeverRequiresPickingApps() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        let apps = pair.union(["地图", "相机"])
        XCTAssertTrue(AccessRule.valid(apps: 0, scope: .wholeDevice))
        for seconds in [0.0, 240.0, 1799.99, 1800.0, 5400.0] {
            let rule = AccessRule(scope: .wholeDevice, session: session, at: start.addingTimeInterval(seconds))
            XCTAssertEqual(rule.shieldedApps([], among: apps), seconds < 1800 ? [] : apps)
            XCTAssertEqual(rule.shieldAllCategories, seconds >= 1800)
        }
    }

    func testRemovalProtectionNeedsOptInAndLastsThroughExpiryUntilParentEndsSession() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        for scope in [LimitScope.wholeDevice, .selected] {
            for seconds in [0.0, 120.0, 1800.0, 7200.0] {
                let time = start.addingTimeInterval(seconds)
                XCTAssertFalse(AccessRule(scope: scope, session: session, at: time).denyAppRemoval)
                XCTAssertTrue(AccessRule(scope: scope, session: session, at: time, preventRemoval: true).denyAppRemoval)
                let ended = AccessRule(scope: scope, session: nil, at: time, preventRemoval: true)
                XCTAssertFalse(ended.denyAppRemoval)
                XCTAssertFalse(ended.shieldAllCategories)
                XCTAssertTrue(ended.shieldedApps(pair, among: pair).isEmpty)
            }
        }
    }

    func testOnlyAnExpiredSelectionProvidesExplicitApplicationTokens() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        let active = AccessRule(scope: .selected, session: session, at: start)
        let expired = AccessRule(scope: .selected, session: session, at: session.deadline)
        XCTAssertNil(active.applicationSetting(pair))
        XCTAssertEqual(expired.applicationSetting(pair), pair)
        XCTAssertNil(expired.applicationSetting(Set<String>()))
        XCTAssertNil(AccessRule(scope: .wholeDevice, session: session, at: session.deadline).applicationSetting(pair))
    }

    func testMissingOrEmptySelectionCannotBecomeWholeDeviceByAccident() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 1, now: start))
        for scope in [nil, LimitScope.selected] {
            let rule = AccessRule(scope: scope, session: session, at: start.addingTimeInterval(60))
            XCTAssertFalse(rule.shieldAllCategories)
            XCTAssertTrue(rule.shieldedApps([], among: pair).isEmpty)
        }
    }

    func testSelectedModeRequiresAtLeastOneAppAndHonorsSystemLimit() {
        XCTAssertFalse(AccessRule.valid(apps: 0))
        XCTAssertTrue(AccessRule.valid(apps: 1))
        XCTAssertTrue(AccessRule.valid(apps: 50))
        XCTAssertFalse(AccessRule.valid(apps: 51))
    }
}
