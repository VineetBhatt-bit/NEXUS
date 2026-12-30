// Copyright (c) 2026 Vineet Bhatt
//
// Opt-in test against the real login Keychain, for release criterion 12 ("A full reset removes
// everything"). Nothing is mocked: it calls Credentials.deleteAllAPIKeys(service:), the code that the
// app's "Delete everything" runs through deleteAllAPIKeys(), with throwaway service names
// ("dev.vineetbhatt.nexusai.test.<UUID>"), so the app's own items are never read or changed.
//
// Run with:
//   NEXUS_KEYCHAIN_LIVE=1 bash scripts/swift.sh test --filter CredentialsKeychainTests
// Default runs skip it before anything touches the Keychain. tearDown deletes every item it made.
import Foundation
import Security
import XCTest
@testable import NexusStorage

final class CredentialsKeychainTests: XCTestCase {
    /// The throwaway services this test made items in. Empty unless the test runs live, so that
    /// tearDown never touches the Keychain in a default run.
    private var services: [String] = []

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEXUS_KEYCHAIN_LIVE"] == "1",
                          "Opt-in: set NEXUS_KEYCHAIN_LIVE=1 to use the real login Keychain.")
        services = [Self.throwawayService(), Self.throwawayService()]
    }

    override func tearDownWithError() throws {
        for service in services {
            // Each item is deleted by its account name: on the development Mac a delete that named only
            // the service removed one item and left the others (seen 2026-12-30).
            for account in try accounts(in: service) {
                let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                           kSecAttrService as String: service,
                                           kSecAttrAccount as String: account]
                let status = SecItemDelete(item as CFDictionary)
                XCTAssertTrue(status == errSecSuccess || status == errSecItemNotFound,
                              "Could not delete \(account) from \(service): \(status)")
            }
            XCTAssertEqual(try accounts(in: service), [], "Left behind in \(service)")
        }
        services = []
    }

    private static func throwawayService() -> String {
        "dev.vineetbhatt.nexusai.test." + UUID().uuidString
    }

    /// Store a generic password as the app does. The value is a fixed test string, not a key.
    private func add(account: String, service: String, file: StaticString = #filePath, line: UInt = #line) {
        let item: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service,
                                   kSecAttrAccount as String: account,
                                   kSecValueData as String: Data("test value".utf8),
                                   kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemAdd(item as CFDictionary, nil)
        XCTAssertEqual(status, errSecSuccess, "Could not add \(account) to \(service)", file: file, line: line)
    }

    /// The account names stored for `service`. Only attributes are read, never values.
    private func accounts(in service: String) throws -> Set<String> {
        let search: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                     kSecAttrService as String: service,
                                     kSecReturnAttributes as String: true,
                                     kSecMatchLimit as String: kSecMatchLimitAll]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound {
            return []
        }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            throw StorageError.keychain(status)
        }
        return Set(items.compactMap { $0[kSecAttrAccount as String] as? String })
    }

    func testDeletingAllAPIKeysKeepsOnlyTheVaultKey() throws {
        let service = services[0]
        let neighbour = services[1]
        // Unique account names, so that no step can match an item outside this test.
        let first = "cloud-test-" + UUID().uuidString
        let second = "cloud-test-" + UUID().uuidString
        add(account: first, service: service)
        add(account: second, service: service)
        add(account: "vault-key-v1", service: service)
        // An API key under another service: the deletion is limited to the service it is given.
        add(account: first, service: neighbour)
        XCTAssertEqual(try accounts(in: service), [first, second, "vault-key-v1"])

        try Credentials.deleteAllAPIKeys(service: service)

        XCTAssertEqual(try accounts(in: service), ["vault-key-v1"])
        XCTAssertEqual(try accounts(in: neighbour), [first])

        // A second reset, with no API keys left, succeeds and still keeps the vault key.
        try Credentials.deleteAllAPIKeys(service: service)
        XCTAssertEqual(try accounts(in: service), ["vault-key-v1"])
    }

    func testDeletingAllAPIKeysSucceedsWhenTheServiceHasNoItems() throws {
        XCTAssertEqual(try accounts(in: services[0]), [])
        XCTAssertNoThrow(try Credentials.deleteAllAPIKeys(service: services[0]))
    }
}
