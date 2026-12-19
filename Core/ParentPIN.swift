import CommonCrypto
import Foundation
import Security

/// Only this salted verifier and the retry budget go into the app's keychain.
struct ParentPIN: Codable {
    enum Check: Equatable { case accepted, incorrect, wait(Int) }
    enum Failure: Error { case invalid, mismatch, unavailable }

    private let salt: [UInt8]
    private let digest: [UInt8]
    private let rounds: UInt32
    private var failures = 0
    private var lockedUntil: Date?

    init(_ value: String, confirmation: String) throws {
        guard Self.isValid(value) else { throw Failure.invalid }
        guard value == confirmation else { throw Failure.mismatch }
        var bytes = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw Failure.unavailable
        }
        salt = bytes
        rounds = 600_000
        digest = try Self.derive(value, salt: bytes, rounds: rounds)
    }

    func waitTime(at now: Date) -> Int {
        max(0, Int(ceil(lockedUntil?.timeIntervalSince(now) ?? 0)))
    }

    mutating func check(_ value: String, at now: Date) throws -> Check {
        let wait = waitTime(at: now)
        if wait > 0 { return .wait(wait) }
        guard Self.isValid(value) else { return .incorrect }
        let candidate = try Self.derive(value, salt: salt, rounds: rounds)
        let difference = zip(candidate, digest).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) }
        if candidate.count == digest.count && difference == 0 {
            failures = 0
            lockedUntil = nil
            return .accepted
        }
        failures += 1
        if failures >= 5 {
            failures = 0
            lockedUntil = now.addingTimeInterval(60)
            return .wait(60)
        }
        return .incorrect
    }

    private static func isValid(_ code: String) -> Bool {
        code.utf8.count == 6 && code.utf8.allSatisfy { (48...57).contains($0) }
    }

    private static func derive(_ value: String, salt: [UInt8], rounds: UInt32) throws -> [UInt8] {
        var result = [UInt8](repeating: 0, count: 32)
        let length = result.count
        let status = value.withCString { input in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), input, value.utf8.count,
                                  salt, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                                  rounds, &result, length)
        }
        guard status == kCCSuccess else { throw Failure.unavailable }
        return result
    }
}
