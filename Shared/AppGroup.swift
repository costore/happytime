import Foundation

enum AppGroup {
    static func directory() throws -> URL {
        #if targetEnvironment(simulator)
        return try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                           appropriateFor: nil, create: true)
        #else
        guard let group = Bundle.main.object(forInfoDictionaryKey: "HappyTimeAppGroup") as? String,
              let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { throw CocoaError(.fileNoSuchFile) }
        return url
        #endif
    }

    // Only a navigation request. The shield extension never gets credentials
    // and is unable to authorize a parent action.
    static func requestParent() {
        guard let url = try? directory().appendingPathComponent("parent-request") else { return }
        try? Data().write(to: url, options: .atomic)
    }

    static func takeRequest() -> Bool {
        do {
            let url = try directory().appendingPathComponent("parent-request")
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            return false
        }
    }
}
