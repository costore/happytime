import Foundation
import Security

/// Serializing avoids lost retry counts, and keeps the KDF off the main thread.
actor PINStore {
    static let shared = PINStore()

    enum Failure: Error { case unavailable, alreadyConfigured, missing }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "HappyTime",
            kSecAttrAccount as String: "parent-code-v1"
        ]
    }

    func read() throws -> ParentPIN? {
        var search = query
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Failure.unavailable }
        return try JSONDecoder().decode(ParentPIN.self, from: data)
    }

    func set(_ input: String, confirmation: String, replacing: Bool) throws {
        let pin = try ParentPIN(input, confirmation: confirmation)
        try Task.checkCancellation()
        if replacing {
            try save(pin)
        } else {
            var insert = query
            insert[kSecValueData as String] = try JSONEncoder().encode(pin)
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            let status = SecItemAdd(insert as CFDictionary, nil)
            if status == errSecDuplicateItem { throw Failure.alreadyConfigured }
            guard status == errSecSuccess else { throw Failure.unavailable }
        }
    }

    func verify(_ value: String) throws -> ParentPIN.Check {
        guard var pin = try read() else { throw Failure.missing }
        let check = try pin.check(value, at: .now)
        try save(pin)
        return check
    }

    private func save(_ pin: ParentPIN) throws {
        let change = [kSecValueData as String: try JSONEncoder().encode(pin)] as CFDictionary
        guard SecItemUpdate(query as CFDictionary, change) == errSecSuccess else { throw Failure.unavailable }
    }
}
