# NexusStorage test fixtures

## vault-46d2a97.sqlite

A vault written by the code of the last development build prepared for publishing (`v1.0.0-dev.1`,
built but never published), so that `VaultUpgradeTests` can check
that this commit still opens it and reads every record unchanged (release criterion 14,
"Upgrading keeps the user's data").

- **Written by:** `NexusStorage` at commit `46d2a97` (`46d2a974c351a027467b1d90d51dee6d975abcb6`), the
  commit of the development pre-release `v1.0.0-dev.1` (docs/releases/v1.0.0-dev.1.md).
- **Made on:** 2026-12-30, on the development Mac (macOS 27.4, Apple Swift 6.4.4 from Xcode, Swift 5
  language mode as the package sets it). The database file was written by the system SQLite that the
  `CSQLite` module links.
- **SHA-256:** `3412546c6559de86a7861a910fd7a3402a8cd62f097a4eb999e24c7f09b78870` (16,384 bytes).
  `VaultUpgradeTests` checks this, so the file cannot be replaced by one written by newer code without
  the test saying so.
- **Format:** version 0 (`PRAGMA user_version`), the format of every vault written before formats were
  versioned (STO-5). Tests open copies only: `VaultFormatTests` checks that a copy is upgraded in place
  to format 1 with every row unchanged, and `VaultUpgradeTests` that every record still reads.
- **Key:** a fixed test key, the SHA-256 of a public phrase written in the generator below. It
  protects nothing and is not a key of any real vault. The test derives it the same way.
- **Contents:** synthetic text only; no user data. Four saved answers (modes "Authorized live
  assistance", "Algorithms", "Behavioral" and "Mock interview"; one without a first-token time, one
  with an empty answer, one with a code block, and non-ASCII, quoted, tabbed and escaped text), a fifth
  answer that was saved and then deleted, and a profile saved twice, so that only the second text
  remains. The profile's `day` value is the time the generator ran; nothing reads it.

### How it was made

1. `git clone --no-hardlinks <this repository> nexus-46d2a97`, then `git checkout 46d2a97` in it.
2. In that scratch clone only, add an executable target to `Package.swift`, after `NexusBench`:

   ```swift
   .executableTarget(name: "MakeVaultFixture", dependencies: ["NexusStorage"]),
   ```

3. Add `Sources/MakeVaultFixture/main.swift` with the generator below.
4. `bash scripts/swift.sh run MakeVaultFixture ../out/vault-46d2a97.sqlite`. It printed
   `entries 4, unreadable 0, profile 89 bytes`, and wrote no journal file.
5. Copy `vault-46d2a97.sqlite` here. The scratch clone was then discarded; nothing in it was committed.

Running the generator again writes the same records but a different file, because AES-GCM seals each
record with a random nonce and the profile's `day` is the current time. A regenerated file needs a new
SHA-256 in `VaultUpgradeTests`, and it must be written by the code of the build it claims to be from.

Checked after writing it:

- with the `sqlite3` command-line tool (read-only): the schema is the `records` table and
  `records_day` index of `Vault.init`; `PRAGMA user_version` is 0 (the vault has no format version,
  STO-5); the file holds five rows, the four answers and `profile`;
- with `grep`: none of "deleted", "first profile", "Two sum", "twoSum", "Test Candidate" and
  "idempotent", nor the deleted record's ID, occurs in its bytes. `VaultUpgradeTests` also checks that
  no question, non-empty answer or profile name occurs in plain text.

The record IDs and `day` values are stored unencrypted, as in every vault.

### Generator

```swift
// Copyright (c) 2026 Vineet Bhatt
// Throwaway generator for Tests/NexusStorageTests/Fixtures/vault-46d2a97.sqlite.
// Run in a checkout of 46d2a97: swift run MakeVaultFixture <output path>
import CryptoKit
import Foundation
import NexusStorage

/// A fixed key for this fixture only. It is derived from a public phrase, so it protects nothing.
let phrase = "NEXUS vault upgrade fixture key, " + "test only, 46d2a97"
let key = SymmetricKey(data: SHA256.hash(data: Data(phrase.utf8)))

func id(_ last: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", last))!
}

let entries = [
    SessionEntry(id: id(1), date: Date(timeIntervalSince1970: 1_764_547_200), mode: "Authorized live assistance",
                 question: "What does the interviewer mean by an idempotent endpoint?",
                 answer: "An endpoint is idempotent when repeating a request leaves the same state as sending it once.",
                 model: "Local · qwen3-coder:30b", firstTokenMS: 640, elapsedMS: 2_210.5),
    SessionEntry(id: id(2), date: Date(timeIntervalSince1970: 1_765_188_900.25), mode: "Algorithms",
                 question: "Two sum: return the indices of two numbers that add up to target.",
                 answer: """
                 Use a dictionary from value to index.

                 ```swift
                 func twoSum(_ nums: [Int], _ target: Int) -> [Int] {
                     var seen: [Int: Int] = [:]
                     for (i, n) in nums.enumerated() {
                         if let j = seen[target - n] { return [j, i] }
                         seen[n] = i
                     }
                     return []
                 }
                 ```
                 Time O(n), space O(n). Proposed test: [2, 7, 11, 15], 9 -> [0, 1].
                 """,
                 model: "Local · qwen3-coder:30b", firstTokenMS: 412.5, elapsedMS: 5_310.25),
    SessionEntry(id: id(3), date: Date(timeIntervalSince1970: 1_765_275_300), mode: "Behavioral",
                 question: "Tell me about a time you disagreed with a reviewer — naïvely or not.",
                 answer: "Situation: a café-ordering app.\nTask: 日本語 support.\n\tAction: \"quoted\" \\ escaped.",
                 model: "Cloud · example-model", firstTokenMS: nil, elapsedMS: 980),
    SessionEntry(id: id(4), date: Date(timeIntervalSince1970: 1_765_361_700.5), mode: "Mock interview",
                 question: "Design a URL shortener.", answer: "",
                 model: "Local · qwen3-coder:30b", firstTokenMS: 0, elapsedMS: 0)
]

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let vault = try Vault(url: output, key: key)
for entry in entries {
    try await vault.save(entry)
}
// A record saved and then deleted, as the app's Delete does. It must stay deleted.
let deleted = SessionEntry(id: id(5), date: Date(timeIntervalSince1970: 1_765_400_000), mode: "HR",
                           question: "deleted question", answer: "deleted answer", model: "Local · unit",
                           firstTokenMS: 1, elapsedMS: 2)
try await vault.save(deleted)
try await vault.delete(deleted.id)
// The profile is saved twice; the second save replaces the first.
try await vault.saveProfile("first profile, replaced")
try await vault.saveProfile("Name: Test Candidate\nSkills: Swift, SQLite, CryptoKit\nNote: résumé text — 履歴書.\n")

let history = try await vault.sessions()
let profile = try await vault.profile()
print("entries \(history.entries.count), unreadable \(history.unreadableCount), profile \(profile.utf8.count) bytes")
```
