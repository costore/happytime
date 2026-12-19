import Foundation

/// One grant of wall-clock time. An expired grant stays locked until a parent acts.
struct PlaySession: Codable, Equatable {
    static let presets = [30, 60, 90, 120]
    static let allowedMinutes = 1...720

    let id: UUID
    let minutes: Int
    let deadline: Date
    private(set) var isLocked = false

    init?(minutes: Int, now: Date) {
        guard Self.allowedMinutes.contains(minutes) else { return nil }
        id = UUID()
        self.minutes = minutes
        deadline = now.addingTimeInterval(TimeInterval(minutes * 60))
    }

    func remaining(at now: Date) -> Int {
        guard !isLocked else { return 0 }
        return min(minutes * 60, max(0, Int(ceil(deadline.timeIntervalSince(now)))))
    }

    /// DeviceActivity needs a 15-minute interval. Move the start into the past
    /// for short grants, keeping the same end, rounded up to a whole second.
    var monitorWindow: DateInterval {
        let end = Date(timeIntervalSince1970: ceil(deadline.timeIntervalSince1970))
        let length = TimeInterval(max(15, minutes) * 60 + 1)
        return DateInterval(start: end.addingTimeInterval(-length), end: end)
    }

    @discardableResult
    mutating func expireIfDue(at now: Date, from source: UUID? = nil) -> Bool {
        guard source == nil || source == id, !isLocked, now >= deadline else { return false }
        isLocked = true
        return true
    }
}
