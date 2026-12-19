import Foundation

enum AppLanguage: String {
    case chinese = "zh-Hans"
    case english = "en"

    static let key = "interfaceLanguage"
    static let preferences: UserDefaults = {
        #if !targetEnvironment(simulator)
        if let group = Bundle.main.object(forInfoDictionaryKey: "HappyTimeAppGroup") as? String,
           let shared = UserDefaults(suiteName: group) { return shared }
        #endif
        return .standard
    }()

    static var current: AppLanguage {
        preferences.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .chinese
    }

    var other: AppLanguage { self == .chinese ? .english : .chinese }
    var locale: Locale { Locale(identifier: rawValue) }

    // The Screen Time shield runs outside SwiftUI. Resolve the same explicit
    // language in each process, even when the device language is different.
    private final class Resources {}
    private static let bundles: [AppLanguage: Bundle] = {
        let resources = Bundle(for: Resources.self)
        return [AppLanguage.chinese, .english].reduce(into: [:]) { result, language in
            if let path = resources.path(forResource: language.rawValue, ofType: "lproj") {
                result[language] = Bundle(path: path)
            }
        }
    }()

    func text(_ value: String.LocalizationValue) -> String {
        String(localized: value, bundle: Self.bundles[self] ?? .main, locale: locale)
    }
}

func localized(_ value: String.LocalizationValue) -> String {
    AppLanguage.current.text(value)
}

enum FamilyCopy {
    static var title: String { localized("今日快乐额度已用完。") }
    static var message: String { localized("请自觉上交手机，争取明日宽大处理。") }
    static var summon: String { localized("【召唤家长】") }

    static func endTime(_ deadline: Date, relativeTo now: Date = .now,
                        calendar: Calendar = .autoupdatingCurrent) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: deadline)
        let clock = String(format: "%02d:%02d:%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
        return calendar.isDate(now, inSameDayAs: deadline)
            ? localized("\(clock) 结束")
            : localized("次日 \(clock) 结束")
    }
}
