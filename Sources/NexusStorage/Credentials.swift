// Copyright (c) 2026 Vineet Bhatt
import Foundation
import CryptoKit
import Security

public enum StorageError: LocalizedError {
    case keychain(OSStatus), database(String), invalidRecord
    /// The vault holds encrypted records, but its key is missing from the Keychain.
    case vaultKeyMissing(records: Int)
    /// Erasing destroyed the key, but some files could not be deleted. They can no longer
    /// be decrypted on this Mac.
    case eraseIncomplete(String)
    /// The vault's format version is one this code cannot read, usually because a newer version
    /// of NEXUS AI wrote it. The vault was not changed (STO-5).
    case unsupportedVaultFormat(found: Int, supported: Int)
    /// A delete of one record removed nothing, though the record is still in the vault file: the file was changed
    /// outside NEXUS AI so that the delete did not reach it (VAULT-ID). The value names the record, as "saved answer".
    case recordNotDeleted(String)
    public var errorDescription: String? {
        switch self {
        case .keychain(let status): return "Keychain access failed (\(status))."
        case .database(let message): return "Local database: \(message)"
        case .invalidRecord: return "The encrypted record could not be read."
        case .vaultKeyMissing(let records):
            let noun = records == 1 ? "item" : "items"
            return "Saved history cannot be read because its encryption key is missing from the login keychain "
                + "(item “dev.vineetbhatt.nexusai”, account “vault-key-v1”). No new key was created, so the "
                + "\(records) encrypted \(noun) on disk, including any saved profile, are unchanged. Restore the "
                + "Keychain item and choose Check again in Privacy settings, or delete the unreadable history there."
        case .eraseIncomplete(let reason):
            return "The encryption key was destroyed, so saved data can no longer be read on this Mac, but some "
                + "of its files could not be deleted (\(reason)). Choose Delete saved data again to retry."
        case .unsupportedVaultFormat(let found, let supported):
            return "Saved history was not opened because it uses vault format \(found), and this version of "
                + "NEXUS AI reads formats 0 to \(supported). A newer version of NEXUS AI may have saved it. "
                + "Nothing was changed. Open it with the version that saved it, or a later one."
        case .recordNotDeleted(let record):
            return "The \(record) was not deleted, because the vault file was changed outside NEXUS AI and the "
                + "delete could not reach it. It is still stored, encrypted. To remove it, delete all saved data "
                + "in Privacy settings."
        }
    }
}

public enum Credentials {
    private static let service = "dev.vineetbhatt.nexusai"

    private static func query(_ account: String, service: String = Credentials.service) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }
    private static func read(_ account: String) throws -> Data? {
        var q = query(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw StorageError.keychain(status) }
        return data
    }

    private static func insert(_ value: Data, account: String) -> OSStatus {
        var q = query(account)
        q[kSecValueData as String] = value
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil)
    }

    private static let vaultKeyAccount = "vault-key-v1"

    /// The stored vault key, or nil when the Keychain has none.
    public static func existingEncryptionKey() throws -> SymmetricKey? {
        guard let key = try read(vaultKeyAccount) else { return nil }
        guard key.count == 32 else { throw StorageError.invalidRecord }
        return SymmetricKey(data: key)
    }

    /// Generate and store a new vault key. If another caller stored one first, that key is
    /// returned instead. Only `Vault.open(at:keys:)` calls this, and only for a vault
    /// without records: a new key cannot read records sealed with an old one.
    public static func createEncryptionKey() throws -> SymmetricKey {
        let key = SymmetricKey(size: .bits256)
        let status = insert(key.withUnsafeBytes { Data($0) }, account: vaultKeyAccount)
        if status == errSecDuplicateItem, let existing = try existingEncryptionKey() {
            return existing
        }
        guard status == errSecSuccess else { throw StorageError.keychain(status) }
        return key
    }

    /// Delete the vault key. Succeeds when there is no key to delete.
    public static func deleteEncryptionKey() throws {
        let status = SecItemDelete(query(vaultKeyAccount) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw StorageError.keychain(status)
        }
    }

    /// Every API key's account name starts with this. The vault key's does not.
    private static let apiKeyAccountPrefix = "cloud-"

    // Destination-specific account names prevent forwarding a saved key after an endpoint change.
    private static func account(_ endpoint: String) -> String {
        apiKeyAccountPrefix + SHA256.hash(data: Data(endpoint.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// Delete every stored API key, for every endpoint it was saved for, not only the current one
    /// (STO-8). The vault key is kept. Succeeds when there is none.
    ///
    /// Only the items' attributes are read, never their secrets. Every key is tried even when
    /// deleting one fails; the first failure is then thrown.
    public static func deleteAllAPIKeys() throws {
        try deleteAllAPIKeys(service: service)
    }

    /// `deleteAllAPIKeys()` for the items of `service`. Only tests pass another service, a throwaway
    /// one, so that they never read or change the app's own items (CredentialsKeychainTests).
    static func deleteAllAPIKeys(service: String) throws {
        let search: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                     kSecAttrService as String: service,
                                     kSecReturnAttributes as String: true,
                                     kSecMatchLimit as String: kSecMatchLimitAll]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound {
            return
        }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            throw StorageError.keychain(status)
        }
        let accounts = Set(items.compactMap { $0[kSecAttrAccount as String] as? String })
        var firstFailure: OSStatus?
        for account in accounts.sorted() where account.hasPrefix(apiKeyAccountPrefix) {
            let deleted = SecItemDelete(query(account, service: service) as CFDictionary)
            if deleted != errSecSuccess && deleted != errSecItemNotFound && firstFailure == nil {
                firstFailure = deleted
            }
        }
        if let firstFailure {
            throw StorageError.keychain(firstFailure)
        }
    }
    public static func apiKey(endpoint: String) throws -> String {
        guard let value = try read(account(endpoint)) else { return "" }
        guard let key = String(data: value, encoding: .utf8) else { throw StorageError.invalidRecord }
        return key
    }
    public static func saveAPIKey(_ key: String, endpoint: String) throws {
        let name = account(endpoint)
        let base = query(name) as CFDictionary
        if key.isEmpty {
            let status = SecItemDelete(base)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw StorageError.keychain(status) }
            return
        }
        let data = Data(key.utf8)
        let status = SecItemUpdate(base, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            let result = insert(data, account: name)
            guard result == errSecSuccess else { throw StorageError.keychain(result) }
        } else if status != errSecSuccess { throw StorageError.keychain(status) }
    }
}
