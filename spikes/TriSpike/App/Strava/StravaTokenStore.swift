import Foundation
import Security

/// What the app keeps after a Strava sign in. Lives in the Keychain only, never in UserDefaults, a file or a log.
struct StravaTokens: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    /// First name shown on the Connections screen, if the proxy sent one.
    var athleteName: String?

    /// True when the access token is expired or about to be, with a safety margin.
    func needsRefresh(now: Date, margin: TimeInterval = 120) -> Bool {
        expiresAt.timeIntervalSince(now) < margin
    }
}

/// A place secrets can live. The real one is the Keychain; tests use an in memory one.
protocol SecretStore {
    func read() -> Data?
    @discardableResult func write(_ data: Data) -> Bool
    func delete()
}

/// The four Keychain calls the store makes, as values. The real ones are the Security framework's; tests pass their
/// own to check which call is made with which attributes, because a unit test host may have no Keychain to write to.
struct KeychainCalls {
    var update: (_ query: [String: Any], _ changes: [String: Any]) -> OSStatus
    var add: (_ attributes: [String: Any]) -> OSStatus
    var copy: (_ query: [String: Any]) -> (status: OSStatus, data: Data?)
    var delete: (_ query: [String: Any]) -> OSStatus

    static let system = KeychainCalls(
        update: { SecItemUpdate($0 as CFDictionary, $1 as CFDictionary) },
        add: { SecItemAdd($0 as CFDictionary, nil) },
        copy: { query in
            var out: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &out)
            return (status, out as? Data)
        },
        delete: { SecItemDelete($0 as CFDictionary) })
}

/// The iOS Keychain, one generic password item. Readable after the first unlock, never synced or backed up to other devices.
struct KeychainSecretStore: SecretStore {
    var service: String
    var account: String
    var calls: KeychainCalls = .system

    private var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    func read() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        let found = calls.copy(query)
        return found.status == errSecSuccess ? found.data : nil
    }

    /// Updates the item in place when it exists and adds it when it does not. The old value is never deleted first,
    /// so a write that fails leaves the previous tokens where they were.
    @discardableResult
    func write(_ data: Data) -> Bool {
        let changes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = calls.update(baseQuery, changes)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        return calls.add(baseQuery.merging(changes) { _, new in new }) == errSecSuccess
    }

    func delete() {
        _ = calls.delete(baseQuery)
    }
}

/// Memory only. For tests and previews.
final class MemorySecretStore: SecretStore {
    private(set) var data: Data?
    var failWrites = false
    func read() -> Data? { data }
    @discardableResult func write(_ data: Data) -> Bool {
        if failWrites { return false }
        self.data = data
        return true
    }
    func delete() { data = nil }
}

/// Saves and loads `StravaTokens` through a `SecretStore`.
struct StravaTokenStore {
    var store: SecretStore

    static func keychain() -> StravaTokenStore {
        StravaTokenStore(store: KeychainSecretStore(service: "com.akkikens.trispike.strava", account: "tokens"))
    }

    func load() -> StravaTokens? {
        guard let data = store.read() else { return nil }
        return try? Self.decoder.decode(StravaTokens.self, from: data)
    }

    @discardableResult
    func save(_ tokens: StravaTokens) -> Bool {
        guard let data = try? Self.encoder.encode(tokens) else { return false }
        return store.write(data)
    }

    /// Removes every Strava item from the Keychain.
    func clear() { store.delete() }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }()
}
