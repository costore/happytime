import Foundation

enum FamilyCopy {
    static let title = "今日快乐额度已用完。"
    static let message = "请自觉上交手机，争取明日宽大处理。"
    static let summon = "【召唤家长】"

    static func endTime(_ deadline: Date, relativeTo now: Date = .now,
                        calendar: Calendar = .autoupdatingCurrent) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: deadline)
        let clock = String(format: "%02d:%02d:%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
        let day = calendar.isDate(now, inSameDayAs: deadline) ? "" : "次日 "
        return "\(day)\(clock) 结束"
    }
}
