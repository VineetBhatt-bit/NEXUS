// Copyright (c) 2026 Vineet Bhatt
import Foundation
import CryptoKit
import Security

public enum StorageError: LocalizedError {
    case keychain(OSStatus), database(String), invalidRecord
    public var errorDescription: String? {
        switch self {
        case .keychain(let status): return "Keychain access failed (\(status))."
        case .database(let message): return "Local database: \(message)"
        case .invalidRecord: return "The encrypted record could not be read."
        }
    }
}

public enum Credentials {
    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "dev.vineetbhatt.nexusai",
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

    public static func encryptionKey() throws -> SymmetricKey {
        let account = "vault-key-v1"
        if let key = try read(account) {
            guard key.count == 32 else { throw StorageError.invalidRecord }
            return SymmetricKey(data: key)
        }
        let key = SymmetricKey(size: .bits256)
        let status = insert(key.withUnsafeBytes { Data($0) }, account: account)
        if status == errSecDuplicateItem, let existing = try read(account), existing.count == 32 {
            return SymmetricKey(data: existing)
        }
        guard status == errSecSuccess else { throw StorageError.keychain(status) }
        return key
    }

    // Destination-specific account names prevent forwarding a saved key after an endpoint change.
    private static func account(_ endpoint: String) -> String {
        "cloud-" + SHA256.hash(data: Data(endpoint.utf8)).map { String(format: "%02x", $0) }.joined()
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
