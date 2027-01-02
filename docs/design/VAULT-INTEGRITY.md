# Vault integrity and metadata: design record

Copyright (c) 2026 Vineet Bhatt.

- **Status:** proposal for the owner. Nothing here is implemented. Every "proposal" below needs the owner's decision before code changes. Every security property below is a design goal until the section 5 tests that name it pass on built code.
- **Written:** 2027-01-02, against `f7a5b98`. **Revised** three times the same day after three reviews (F1–F12, N1–N9, P1–P8). "Review history" at the end maps each finding to where it is resolved. The third revision builds Keep this history's result as a new file (P1, P3), removes the default for a duplicated profile (P2), follows SQLite's guidance for untrusted files (P4), judges an answer's age by its entry date (P5), and records a pending `vault_id` in (e) (P6).
- **References** are to `4bf9826`, which includes the VAULT-ID fix `cf988e7`.
- **Answers:** the HANDOVER.md rows VAULT-INTEGRITY (HANDOVER.md:1129, medium), STO-6 (HANDOVER.md:1171, low) and their dependency on STO-5 (HANDOVER.md:1170, the vault format in `user_version`, fixed in code in `8418e17` and `418894a`). Related: VAULT-ID (HANDOVER.md:1130, fixed in `cf988e7`).
- **Paths:** `Vault.swift` and `Credentials.swift` are in `Sources/NexusStorage/`. `SavedData.swift`, `AnswerSession.swift`, `Workspace.swift`, `JobContext.swift`, `LibraryPanel.swift`, `SettingsPanel.swift` and `SpokenQuestionCard.swift` are in `Sources/NexusDesktop/`. `TestDoubles.swift`, `ProfileReplacementTests.swift` and `RetentionOnSaveTests.swift` are in `Tests/NexusDesktopTests/`; the other test files are in `Tests/NexusStorageTests/`.
- **Checks marked "CLI"** were run with `/usr/bin/sqlite3` on scratch copies of the test fixture and scratch tables, not with the app's code, mostly on a connection with triggers and views off, defensive on and trusted schema off (`.dbconfig`). The CLI embeds its own SQLite 3.54.0 (`otool -L` lists no `libsqlite3`); the app links the system library (Package.swift:13; Sources/CSQLite/module.modulemap:3). **Checks marked "swiftc"** were small standalone programs built with Xcode's swiftc and linked against the system `libsqlite3` 3.54.0. Results that come only from a reviewer's probe say so.
- **Where this lives:** the repository had no folder for design records or ADRs (no `docs/adr` or `docs/decisions`), so this record starts `docs/design/`, beside the existing `docs/DESIGN.md`. The owner may move it (decision 14).

## 1. Current design

### Storage and schema

- The vault is one SQLite file, `~/Library/Application Support/dev.vineetbhatt.nexusai/sessions.sqlite` (Vault.swift:78-85), read through the system `libsqlite3` (Package.swift:13-14; THIRD_PARTY_LICENSES.md:9).
- The folder is made owner-only and excluded from Time Machine, best effort (Vault.swift:101-109). The database and journal files are made owner-only after opening (Vault.swift:121-147, 281).
- The connection sets only a busy timeout and `PRAGMA secure_delete=ON` (Vault.swift:282-284). Triggers and views stay enabled. Nothing checks `sqlite_master` except `recordCount(at:)`, which asks only whether a table named `records` exists (Vault.swift:217). The journal mode is SQLite's default; a copy of the fixture reports `delete`.
- The schema is one table and one index (Vault.swift:69-76), a rowid table (no `WITHOUT ROWID`):
  `records (id TEXT PRIMARY KEY, day REAL NOT NULL, body BLOB NOT NULL)` and `records_day ON records(day)`. The primary key adds a third b-tree, `sqlite_autoindex_records_1`.
- Reads go wherever SQLite's query planner sends them. On the fixture (CLI, `EXPLAIN QUERY PLAN`): the profile and job-description lookups search `sqlite_autoindex_records_1`; the history query and retention's delete use `records_day`; `recordCount`'s `COUNT(*)` scans `records_day` as a covering index. Only the delete check VAULT-ID added (`SELECT body FROM records`, Vault.swift:457) scans the table itself.
- The format is SQLite's `user_version`, currently 1 (Vault.swift:60-65). Upgrade steps are SQL strings only (Vault.swift:69, 270). They run in one `BEGIN IMMEDIATE` transaction, and the version is read again inside it (Vault.swift:316-339). A newer or negative format is refused unchanged (Vault.swift:292-304). A write-protected vault that needs an upgrade is refused unchanged, with its reason (Vault.swift:322-323, 342-345).

### Rows

| Row | `id` | `day` | `body` plaintext |
|---|---|---|---|
| Saved answer | the entry's UUID string (Vault.swift:479) | `entry.date` in seconds since 1970, as a double (Vault.swift:363-372, 478-480) | the JSON of `SessionEntry`, which holds the exact date again (Vault.swift:6-17) |
| Profile | `profile` | the time of saving (Vault.swift:509-512) | the UTF-8 text |
| Job description | `jobDescription` | the time of saving (Vault.swift:526-540) | the UTF-8 text |

Nothing reads the `day` of the profile or the job description (Vault.swift:514-522, 542-548, 558-564).

### Encryption and key

- Each body is sealed with CryptoKit AES-GCM and stored in its `combined` form: nonce, ciphertext, tag (Vault.swift:364-365). A body is 28 bytes longer than its plaintext: the fixture's 89-byte profile has a 117-byte body.
- The additional authenticated data (AAD) is the UTF-8 of the `id` (Vault.swift:364). Since `cf988e7` (VAULT-ID), reading uses every stored byte of the id (`sqlite3_column_text` with `sqlite3_column_bytes`). A row whose id is not TEXT, or holds a NUL byte, is refused and counted as unreadable (Vault.swift:404-414).
- One 256-bit key is used directly for every record. There is no key derivation (Vault.swift:57, 364).
- The key is a generic password in the login keychain: service `dev.vineetbhatt.nexusai`, account `vault-key-v1`, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, no `kSecUseDataProtectionKeychain` (Credentials.swift:46-52, 64-71).
- A new key is created only for a vault without records. A lost key is never replaced (STO-1; Vault.swift:170-184, 186-221; Credentials.swift:80-91).
- The key source is injected through `VaultKeySource`, so tests never touch the Keychain (Vault.swift:19-45).

### Reading and deleting

- A row that fails to decrypt is skipped and counted, so it cannot hide the others (DESK-8; Vault.swift:373-414).
- History is read in `day` order, newest first, at most 500 readable answers (Vault.swift:482-507). Every row is read and decrypted on each history load (Vault.swift:490-491). Since `cf988e7`, a row with a NULL id counts as an answer, so it is counted as unreadable and expires (Vault.swift:473-476).
- The date shown for an answer comes from the encrypted entry, not from `day` (LibraryPanel.swift:223).
- A single delete (History's Delete, or clearing the job description) deletes by id. Since `cf988e7` it checks `sqlite3_changes()`. When nothing was removed and some row's body still opens under that id, it throws `StorageError.recordNotDeleted` (Vault.swift:432-471, 528-540, 550-556; Credentials.swift:16-18, 37-40).
- Retention deletes answers by SQL on the plaintext `day` and does not check counts (Vault.swift:558-564). `clear()` deletes every row (Vault.swift:565-567); no app code calls it. Saves use `INSERT OR REPLACE` and check only for `SQLITE_DONE` (Vault.swift:360-372).
- Retention runs before the history is read on every reload (SavedData.swift:196-197) and after each save (SavedData.swift:304, 312). The cutoff is now less the setting's days (SavedData.swift:269-270). The choices are 1, 7, 30 and 90 days (SettingsPanel.swift:340).
- The app's paths chain vault calls. A reload runs expire, sessions, profile, then job description (SavedData.swift:196-197, 210, 219, 420). A saved answer runs save, expire, then sessions (SavedData.swift:304, 312, 318). Saving the profile reads it first (SavedData.swift:247, 255).

### What is and is not authenticated

| Item | Hidden | Authenticated |
|---|---|---|
| Record body | yes | yes, by the GCM tag |
| `id` | no | yes, as AAD: every stored byte since `cf988e7`, and an id that is not TEXT or holds a NUL byte makes its record unreadable (VAULT-ID) |
| `day` | no, to the microsecond (the fixture's profile has `1798609845.659014`) | no |
| Storage class | no | `id`: checked since `cf988e7`; `day` and `body`: no |
| Record length | no: plaintext length plus 28 | no |
| Which rows exist, how many; rowid order | no | no |
| The schema: tables, indexes, triggers, views | no | no |
| The contents of index b-trees | no | no: they can disagree with the table while `sqlite_master` is unchanged (section 2) |
| `user_version` | no | no |
| The whole file | no | no |

## 2. Threat model for this problem

The project's threat model trusts code running as the user (the last sentence of docs/THREAT_MODEL.md:3; also DEVELOPMENT_ROADMAP.md:152). This record keeps that scope. It is about parties who can change the database file but do not hold the key:

- a restore of an older copy: Time Machine backups made before the folder's exclusion (STO-2, HANDOVER.md:1118), Migration Assistant, or a manual copy;
- a backup or sync tool, if the user moved the vault behind a symlink (the code follows symlinks for the file and its journals: Vault.swift:121-132, 230-259);
- another administrator of the Mac, or someone holding the disk or a backup volume but not the login password;
- an older build. The development build `46d2a97` has no format check; it was built but never published (Tests/NexusStorageTests/Fixtures/README.md).

Such a party controls every byte of the file: rows, values and their storage classes, the schema, and the pages of every b-tree. Malware running as the user is trusted by the threat model. It can usually do more than edit the file. This design at most detects edits made without the key.

### What each edit gains today

| Edit | Effect at `4bf9826` | Detected? |
|---|---|---|
| Delete a row | An answer, the profile or the job description disappears. The user cannot tell it from their own deletion. | No |
| Restore an older copy of a record | An older profile or job description returns. It is loaded as the session's context (SavedData.swift:212-213, 425) and sent with later Live requests when its switch is on (Workspace.swift:600; JobContext.swift:21-23; the review card lists the profile, SpokenQuestionCard.swift:327-328; docs/THREAT_MODEL.md:34, :45). | No |
| Restore a deleted or expired answer | An answer the user deleted, or one retention deleted, returns. | No |
| Move `day` into the future | The answer escapes retention for good: a retention bypass, against PRIVACY.md:14. | No |
| Make an answer's `day` TEXT or a BLOB, for example by appending a letter | The same lasting bypass: SQLite orders TEXT and BLOB after every number, so `day < ?` (Vault.swift:560) never matches it (CLI). It also sorts first in the list. Part of STO-6; left open by VAULT-ID (HANDOVER.md:1130). | No |
| Move `day` into the past | The app's own retention deletes the answer at the next reload, before anything decrypts it (SavedData.swift:196). | No |
| Swap `day` between rows | The list order changes, and retention follows the swapped days. | No |
| Swap bodies between rows, or rename an `id` to another valid id | Both records fail to open and are counted as unreadable (Vault.swift:383-387). A History Delete of a renamed answer is reported, because its body still opens under the old id (Vault.swift:440-452). | Yes, but reported as damage, not tampering |
| Store an `id` as a BLOB, append a NUL byte and more, or set it to NULL | Since `cf988e7`: the record is unreadable and counted, and expires by its `day` (Vault.swift:404-414, 473-476). A History Delete of it removes nothing and reports that the file was changed outside NEXUS AI (Vault.swift:440-452; Credentials.swift:37-40). A changed `profile` or `jobDescription` id reads as none saved and is counted with the unreadable answers (Vault.swift:514-522). | Partly: counted as unreadable, not named as tampering |
| Edit an index b-tree | A row disappears from some reads while the table still holds it. See "Index b-trees" below. | Partly: since VAULT-ID a single delete the primary-key index hides is reported. The delete by id finds no row, and `holdsRecord`'s scan of the table then finds the body (Vault.swift:440-471) |
| Plant a trigger | It runs inside the app's own statements. A `BEFORE DELETE` trigger with `RAISE(ABORT)` makes deletes fail, as RetentionOnSaveTests.swift:93-105 does on purpose. One with `RAISE(IGNORE)` that skips a single delete is reported since VAULT-ID (VaultRecordIDTests.swift:224-235); skipped retention deletes are not (Vault.swift:558-564). An `AFTER DELETE` trigger that re-inserts the row, or an `AFTER INSERT` one that deletes the profile and resurrects a stashed answer during the next save, is not reported: `sqlite3_changes()` counts only the app's own row, while `total_changes()` rose by 3 (CLI). | No, partly since VAULT-ID |
| Rename `records` and put a view in its place | The view can hide rows, and an `INSTEAD OF` trigger can swallow writes: the app's insert changed nothing, with 0 changes reported (CLI). `recordCount` asks for a *table* named `records` (Vault.swift:217), so it returns 0 without reading the view (CLI), and with the key missing a new key would be created (Vault.swift:179-183). | No |
| Lower `user_version` | Today the 0 → 1 step finds its table and changes nothing. With a table-level check it becomes a downgrade attack (section 4). | No |
| Roll back the whole file | Everything is internally consistent, because the key does not change. | No, and no check inside the file can detect it |
| Read metadata (STO-6) | Exact save times, the number of answers, each record's exact length, whether a profile or job description is saved, the insertion order and deletion gaps in the rowids (the fixture's are 1–4 and 6: a deleted answer, then the profile saved last), the file's modification time. | Not applicable |

### Index b-trees

An index is a separate b-tree. `sqlite_master` holds only its name, table, SQL and root page, so an index can disagree with its table while every schema row stays the same. On a copy of the fixture (CLI), a partial index without the profile, and another without one answer, were created. Their root pages were swapped into `sqlite_autoindex_records_1` and `records_day` with `PRAGMA writable_schema`, and their own schema rows were deleted. `sqlite_master`'s `type`, `name`, `tbl_name` and `sql` then equalled the fixture's. Then, on a connection with triggers and views off:

- `SELECT rowid, id, day, body FROM records NOT INDEXED` (plan: `SCAN records`) returned all 5 rows. A MAC over that scan would pass.
- The profile lookup (`SEARCH … USING INDEX sqlite_autoindex_records_1`) returned no row, so the profile reads as none saved. The second review also pointed an index entry at another row; the profile lookup then returned an answer's body, which reads as an unreadable profile.
- The history query (`SCAN … USING INDEX records_day`) left out the hidden answer. Retention's delete (`SEARCH … USING INDEX records_day (day<?)`) deleted 3 of 4 answers and skipped it. It leaves History and escapes retention.
- `COUNT(*)` returned 4; with `records_day` swapped for an empty index, 0. `COUNT(*) FROM records NOT INDEXED` returned 5. So with the key missing, `Vault.open` would create a new key for a vault that holds records (Vault.swift:179-183, 220), against STO-1.
- `INSERT OR REPLACE` of the profile through an index that hides it added a second `profile` row, with `changes()` = 1 and `total_changes()` + 1. A real replace gives the same counts.
- `UPDATE … WHERE rowid = 6` of the hidden profile, leaving `id` alone, succeeded. `DELETE … WHERE rowid = ?` of a row missing from an index failed with "database disk image is malformed".
- `PRAGMA quick_check` and `PRAGMA integrity_check` both reported the wrong entry counts, and `integrity_check` also named the missing rows ("row 3 missing from index records_day").

### Out of scope

- An attacker with the Keychain key. They can read and forge every record and every check below.
- Malware as the user (docs/THREAT_MODEL.md:3).
- Availability. Anyone who can write the file can delete it, or make a statement fail as corrupt. A complete wipe (every row and the integrity data deleted) looks like a new vault, as a deleted file does. The goal is detection, not prevention.
- STO-2 itself: backups that hold both the database and its key.

## 3. Options

Every "detects" below holds only with the requirements in section 4, "Requirements of format 2". There are four: the app's connection ignores triggers and views; the schema matches an exact list; every value has the storage class and bytes the app writes; and every value the app reads or acts on comes from the one `NOT INDEXED` table scan the check verified, in the same transaction. The schema list and any MAC cover the table b-tree, not index b-trees, so a read through an index can see rows the check never saw. Without these requirements, a planted trigger, a retyped value or an edited index defeats (a), (b) and (c) alike (section 2). "Detects" states what an option is designed to detect. No option is built, so each is a goal that the named attack tests in section 5 must show.

### (0) Baseline: change nothing

Keep per-record authentication and state the limit, as docs/THREAT_MODEL.md:101 does now. No cost, no risk. It detects none of the edits above.

### (a) Bind `id` and `day` into each record's AAD

AAD becomes a fixed label naming the format, the raw bytes of the `id` and the 8-byte bit pattern of the stored `day` (encoding in section 4).

- **Detects:** a changed `day`, and swapped days. The record then fails to open.
- **Does not detect:** a deleted row, a restored older record, a resurrected answer, a whole-file rollback.
- **Gap:** retention deletes by the plaintext `day` before any record is decrypted (SavedData.swift:196-197; Vault.swift:558-564). A `day` moved into the past is still deleted early, unless retention moves into Swift and authenticates each row first.
- **Performance:** one decrypt and one seal per record, once, in the migration. Nothing changes per write.
- **Failure:** a tampered record shows as "could not be read", like a damaged one.
- **Fit:** no new table. The migration must re-wrap every record. Because it re-wraps anyway, it can also move records to keys derived with HKDF, so the Keychain key is no longer used directly for both encryption and a MAC.

### (b) A table MAC and a generation counter in a `meta` table

A new table `meta (name TEXT PRIMARY KEY, value BLOB NOT NULL)` holds `vault_id` (16 random bytes), `generation` (8 bytes) and `mac` (32 bytes). `mac` is HMAC-SHA256 under a key derived with HKDF-SHA256 from the vault key, over a label, `vault_id`, `generation`, the row count, and for each row in byte-wise order of its id: the id, the bit pattern of `day` and SHA-256 of `body` (encoding in section 4).

- **Detects,** in the table as the `NOT INDEXED` scan reads it: a deleted row, an inserted or resurrected row, a restored older record, a changed `day` or `id`, swapped rows, a duplicate id, a deleted or edited `meta` row.
- **Does not detect:** a rollback of the whole file, which carries its own valid MAC. A complete wipe, which looks like a new vault. An edited index b-tree: no read uses one, so the goal is that it changes nothing the app shows or does; a write that trips it fails with `SQLITE_CORRUPT` and enters the warning state (section 4). `PRAGMA quick_check` or `integrity_check` would report it (section 2), at the cost of another pass over the file (decision 17). A lowered `user_version` with `meta` dropped would let an upgrade seal the tampered table as new, unless the upgrade refuses it (section 4).
- **When it is checked:** once per app path, inside the transaction that serves the path, before anything is shown or changed (section 4, "One check per path"). Checking only on open would let the next write seal any change made while the app runs.
- **Performance:** each check reads every row and hashes every body. A history load already reads and decrypts every row (Vault.swift:490-491). A check in each of today's vault calls would verify the table four times per reload and three times per saved answer (section 1), so section 4 serves each path in one transaction. An estimate, not a measurement: 500 answers of a few KB is a few MB hashed per check. The composite paths must be measured before adoption (section 5).
- **Failure:** see "Failure behaviour" in section 4. Records stay readable one by one, because each still has its own GCM tag.
- **Fit:** the vault is one actor with one connection (Vault.swift:55-57), so each path can become one transaction. Two catches:
  - A new key for an empty vault (Vault.swift:179-183) must reset `meta`, or the old MAC reads as tampering.
  - Tests that plant "foreign" records by opening a second `Vault` with another key would trip the check (list in section 5).

### (c) A manifest record

One more encrypted row, for example `id = 'manifest'`, holds the expected `id`, `day` and tag of every other row, and a counter.

- **Detects:** the same as (b). It can also say which rows are missing or extra, which (b) cannot.
- **Does not detect:** a whole-file rollback, or an edited index (as (b)).
- **Performance:** the manifest grows with the table (tens of bytes per row) and is re-sealed on every write.
- **Fit:** worse than (b). A row in `records` is counted by `recordCount(at:)` (Vault.swift:217-220), so a vault holding only a manifest would no longer count as empty, and STO-1's key creation (Vault.swift:179-183) would refuse it. It must also be left out of `sessions()` and `expire(before:)`, which pick answers by a fixed-id filter today (Vault.swift:476, 490, 560), and `clear()` deletes it (Vault.swift:567).

### (d) Whole-file encryption (SQLCipher)

Per SQLCipher's design page (zetetic.net/sqlcipher/design, read 2027-01-02): pages are encrypted with 256-bit AES in CBC mode, each page carries an HMAC-SHA512 of its ciphertext and IV, and a raw binary key can be supplied. Its licence matches BSD 3-Clause (sqlcipher/sqlcipher, LICENSE.md), a permissive licence generally treated as compatible with the GPL family; the owner's licence review decides.

- **Detects:** a changed page, table or index, and so also a planted trigger or view, except by replaying an older page.
- **Does not detect:** the design page says nothing about replay of an older page or rollback of the whole file. Whether the page number is in the HMAC was not checked.
- **Hides:** ids, days, record lengths, the row count and the schema. Only the file size and modification time stay visible. This is the only option that closes STO-6 fully.
- **Cost:** a bundled SQLite build replaces the system library (Package.swift:13). It is a dependency to track for security fixes, with THIRD_PARTY_LICENSES.md and SBOM entries. The migration exports the whole database into a new file and renames it, a different path from the STO-5 in-place step.
- **Proposal:** reject for now. Reconsider only if hiding metadata becomes a requirement. SQLite's own encryption extension (SEE) needs a paid licence and was not considered.

### (e) A counter outside the file (add-on to b or c)

Only a value kept outside the file can detect a whole-file rollback. Its rule: the file's generation must not be lower than the last one seen for the same `vault_id`. A file that is ahead is fine: the app may crash between the commit and the outside write. To also report a wiped, deleted or replaced vault (section 2, "Out of scope"), it keeps the last `vault_id` and reports a missing vault or another `vault_id`, unless the app recorded that it erased or created the vault itself, or gave it a new `vault_id` in Keep this history (section 4).

**A new `vault_id` and the crash window (proposal).** Every commit that writes a new `vault_id` (creating a vault, the migration, a new key for an empty vault, Keep this history) first records it in (e) as *pending*, then commits, then makes it the last one and clears the pending value. An open accepts the last or the pending `vault_id`, and a pending one that it finds becomes the last. A crash after the commit then finds the pending id. A crash before it finds the last id. Neither raises a false report. The generation rule already tolerates a file that is ahead.

| Where | Protects against | Its own rollback | Cost |
|---|---|---|---|
| UserDefaults (the app already keeps `hasVault` and `eraseIncomplete` there: SavedData.swift:90-94, 113-121) | A vault restored or synced without the preferences. This is the likely accident. | Any process running as the user can edit it. Preferences are backed up even though the vault folder is excluded (Vault.swift:101-109), so restoring both from one backup rolls both back. | One preference write per save, which leaves one more timestamp |
| A second login-keychain item | The same | The login keychain is backed up too (STO-2). Restoring it with the vault rolls both back. | A Keychain write per save; more prompts after ad-hoc rebuilds (STO-3, HANDOVER.md:1169) |

Neither is a security boundary. This design found no macOS facility that gives an ad-hoc-signed app a monotonic counter outside the user's own files. That was not researched in depth.

### Summary

All "yes" entries are design goals and assume the requirements of format 2 (section 4). A schema edit (a trigger, a view, another table) is meant to be caught by the schema list of those requirements, whichever of (a), (b) or (c) is chosen, and by (d)'s page MACs; (0) catches none. An edited index is detected only by (d), or by decision 17's `quick_check`. Under the requirements, the goal for (a), (b) and (c) is that it changes nothing the app shows, because no read uses an index. A write that meets it still fails and enters the warning state. Section 5's index tests must show both.

| | Row deleted | Record rolled back | `day` changed or retyped | Rows swapped | Whole file rolled back | Metadata hidden | Records rewritten | New dependency |
|---|---|---|---|---|---|---|---|---|
| (0) | no | no | no | bodies only | no | no | no | no |
| (a) | no | no | yes | yes | no | no | yes | no |
| (b) | yes | yes | yes | yes | no | no | no | no |
| (a) + (b) | yes | yes | yes, also per record | yes | no | times rounded | yes | no |
| (c) | yes | yes | yes | yes | no | no | no | no |
| (d) | unknown (page replay) | unknown (page replay) | yes | unknown | no | yes | whole file | yes |
| + (e) | | | | | accidental only | | | |

## 4. Recommendation (proposal for the owner)

Format 2: (a) and (b) together, with `day` rounded, and (e) in UserDefaults as an option. Reasons:

- (b), with the requirements below, is designed to detect every edit in section 2 that changes the table without the key, except a whole-file rollback, a complete wipe (it looks like a new vault) and reading metadata. The section 5 attack tests, one per edit, must show it. It does not detect an edited index. The requirements aim to make one change nothing the app shows instead (section 5, "An index that hides a row").
- (a) binds `day` to each record, so a changed `day` shows in the warning view as a record that does not open. Retention does not need it for an answer that decodes: the entry's own date, which its tag already authenticates (Vault.swift:6-17), is the better clock (section 4, "Retention"). (a)'s binding matters to retention only for an answer that opens but does not decode. An unreadable row's `day` is covered by the table MAC alone.
- The re-wrap also rounds `day` (STO-6) and separates the keys, at no extra risk once records are rewritten. This is (a)'s main value.
- No published binary has written format 1 (HANDOVER.md:10: "nothing published"). But the source repository is public, so anyone who built it since `8418e17` holds a format-1 vault, earlier source builds hold format 0, and the owner's own vault holds real data. The 0/1 → 2 path must therefore be as safe as a user-facing migration. Shipping format 2 before the first public release only keeps binary users off it.

### Requirements of format 2

**The connection.** SQLite's own guidance (sqlite.org/security.html, read 2027-01-02) says that any database file another security domain may ever have written "should be treated as suspect" (section 1.2). The in-scope attacker is such a party. A crafted file can reach SQLite's parser before any check of this design runs, so a parser bug would let a file writer run code as the user. The requirements follow that page. Immediately after `sqlite3_open_v2`, before any other statement, on the app's connection, on `recordCount(at:)`'s read-only one and on Keep's new-file connection:

- `SQLITE_DBCONFIG_ENABLE_TRIGGER` and `SQLITE_DBCONFIG_ENABLE_VIEW` off (section 1.2);
- `SQLITE_DBCONFIG_DEFENSIVE` on (an extra layer: section 1.1 recommends it for untrusted SQL, not for untrusted files) and `SQLITE_DBCONFIG_TRUSTED_SCHEMA` off (section 1.2; the same as `PRAGMA trusted_schema=OFF`);
- each setting is read back through the function's `int *` argument, and the open is refused if one did not take;
- `PRAGMA cell_size_check=ON` and `PRAGMA mmap_size=0`, two of the page's extra layers for security-sensitive applications, each read back with its query form (CLI: `cell_size_check` reads back 1 after `ON`, `mmap_size` 0), and the open is refused if one did not take. The third review's probe found both at their defaults on the system library: `cell_size_check` 0, `mmap_size` 0. Neither writes to the file.

**The journal mode.** A file writer can select WAL in the file header, and several claims here hold only in the rollback-journal mode: Keep's `BEGIN EXCLUSIVE` blocking readers (sqlite.org/lang_transaction.html, section 2.2, says EXCLUSIVE and IMMEDIATE are the same in WAL mode), that opening a format-2 vault only reads, and the section 5 test that the file is byte for byte unchanged after an open. Vault.swift sets no journal mode today. Requirement: read `PRAGMA journal_mode` on open, before the check, and treat anything but `delete` as tampering (the warning state); Keep's new file is created in `delete` mode. Section 5 adds a test with a planted WAL header. Not reproduced yet (the fourth review's reading).

The page's other extra layer, `quick_check` or `integrity_check` as the first statement, is decision 17, because it reads the whole file on every open. Its section 1.1 also suggests lower limits through `sqlite3_limit()`. Not proposed yet: `SQLITE_LIMIT_LENGTH`, to bound one value. It needs a bound above the largest record the app can write, which the builder must establish first. A planted value above it would then make the whole scan fail (CLI: "string or blob too big"), which is an availability effect (section 2, "Out of scope").

Swift cannot call `sqlite3_db_config`, because it is variadic ("'sqlite3_db_config' is unavailable: Variadic function is unavailable", swiftc). Proposal: a `static inline` wrapper in the CSQLite shim, after its one `#include <sqlite3.h>` (Sources/CSQLite/shim.h:1):

```c
static inline int nexus_db_config_int(sqlite3 *db, int option, int value, int *out) {
    return sqlite3_db_config(db, option, value, out);
}
```

A swiftc program with this header in a `[system]` module map, like the app's, read back `enable_trigger` 0, `enable_view` 0, `defensive` 1 and `trusted_schema` 0 from the system library 3.54.0. All four options are in the SDK's `sqlite3.h` (3.54.0 in both the Xcode and the Command Line Tools SDKs on the development Mac). The read-back test in section 5 covers the wrapper and the library loaded at run time. TEMP triggers and views stay allowed (sqlite3.h: since 3.35.0), but they belong to the connection, not the file, and the app creates none. `PRAGMA user_version = 2`, `CREATE TABLE`, `DROP` of triggers, views, indexes and `sqlite_stat1`, `ALTER TABLE … RENAME` and `VACUUM` still work with these settings (CLI). With views off, reading a view fails ("access to view "records" prohibited", CLI). Foreign keys stay off, as SQLite's default.

**The schema.** `sqlite_master` must equal, row for row in `type`, `name`, `tbl_name` and `sql`, the list of the vault's format. For format 2: `records`, `sqlite_autoindex_records_1`, `meta` and `sqlite_autoindex_meta_1`, with the app's exact SQL, and no `records_day`. For format 1, and format 0 with tables: the three of the fixture's schema (VaultFormatTests.swift:163-175). For a new, empty file: nothing. Anything else is tampering: a trigger, a view, another table or index, `sqlite_stat1`, or a `records` whose SQL differs (another affinity for `day`, a collation on `id`). A `sqlite_sequence`, which a planted `AUTOINCREMENT` table leaves behind and SQLite refuses to drop ("table sqlite_sequence may not be dropped", CLI), is tampering too. The previous revision accepted an empty one, because its in-place Keep could not remove it. Keep now builds a new file (below), so the list has no exception. The header's text encoding must be UTF-8. The list is checked on open, in the migration and in every transaction, before any statement reads `records`. The list covers the schema rows, not what the index b-trees they name contain; hence the next requirement.

**One verified scan.** In each transaction, after the schema list, the app reads `SELECT rowid, id, day, body FROM records NOT INDEXED` and `SELECT rowid, name, value FROM meta NOT INDEXED` (both plan as `SCAN`, CLI). It checks the rows, verifies the MAC, and keeps the result as the verified list.

- Every value the app reads or acts on comes from that list, in Swift: the history (sorted by the decrypted entry's date, newest first, then by id bytes), the profile and the job description (found by id bytes), the answers retention deletes, the `meta` values, `recordCount`'s count, and the rows Keep this history and the migration copy. No statement filters on `id` or `day`, sorts, or counts in a way an index could answer.
- The scan must return strictly ascending rowids, as a well-formed table b-tree does. A repeated or out-of-order rowid fails the check, so a write by rowid reaches exactly the verified row.
- Each id occurs once, by its bytes. A duplicate id fails the check. In a rowid table only the primary-key index enforces uniqueness, and an edited index lets a second row in (section 2).
- `records_day` goes: sorting and retention run in Swift, so nothing would read it. The two autoindexes stay, because removing them needs a table rebuild. Nothing reads them, but SQLite still updates them on writes.
- **Option, WITHOUT ROWID (decision 10).** `records` and `meta` declared `WITHOUT ROWID`. Integrity benefit: each table is then a single b-tree keyed on its primary key, with no separate index that can disagree with it, and NOT NULL is enforced on the key (sqlite.org/withoutrowid.html, read 2027-01-02; CLI). The scan returns rows in key order (CLI), so the check can require strictly ascending id bytes, which also catches a duplicate. It also hides insertion order and deletion gaps (STO-6). Costs: writes name the row by its exact stored id instead of a rowid; the migration must rebuild the table rather than update it in place; and SQLite's page advises WITHOUT ROWID for rows under about a twentieth of a page, while answers of a few KB are larger. The result stays correct, but the speed must be measured.

**Canonical rows.** A row is canonical when:

- `typeof(id) = 'text'` and its raw bytes (`sqlite3_column_text` with `sqlite3_column_bytes`, as the read path has done since `cf988e7`: Vault.swift:404-414) are either 36 bytes in the form `UUID.uuidString` writes (uppercase hex, hyphens at offsets 8, 13, 18 and 23) or exactly `profile` or `jobDescription`, so no NUL byte and no byte above 0x7F;
- `typeof(day) = 'real'` and it is finite. SQLite reports `real` for whole numbers in a REAL column too (CLI), so `integer` never occurs;
- `typeof(body) = 'blob'`, at least 28 bytes.

A row that is not canonical never opens as it is, and makes the table check fail. The storage classes are therefore fixed and are not encoded below.

**Writing from the verified state.**

- The new MAC is computed from the verified list plus the app's own change, never by reading the table again.
- A changed record is `UPDATE records SET day = ?, body = ? WHERE rowid = ?` (the profile, the job description). It leaves `id` alone, so it does not touch the id index (CLI: it succeeded through an index that hid the row). A new record is a plain `INSERT`. `INSERT OR REPLACE` goes: REPLACE finds its conflict through the primary-key index, and its delete is not counted, so through an edited index it adds a duplicate with the counts of a real replace (section 2). A removed record is `DELETE FROM records WHERE rowid = ?`. `meta` values are `UPDATE meta SET value = ? WHERE rowid = ?`.
- Each statement must report `sqlite3_changes()` = 1 and raise `sqlite3_total_changes()` by exactly 1, which would also show a trigger if one ever ran.
- `SQLITE_CORRUPT` from any vault statement, as a delete by rowid of a row missing from an index gives (section 2), means an index disagrees with its table. So does a UNIQUE failure on an `INSERT` whose id the verified list does not hold. Both: `ROLLBACK`, warning state.
- **Re-scan before commit (proposal: required).** Before `COMMIT`, the app reads the schema list again and scans `records` and `meta` again, `NOT INDEXED`. It compares the schema rows with the format's list, each record's rowid, id, `day` and body with the new list, and the three `meta` values with those it wrote, without decrypting. On any difference: `ROLLBACK`, warning state. The alternative, leaving this to the next check, lets a write commit a table that differs from its new MAC, and warns only at the next path. Reading `meta` and the schema too means the guarantee does not depend on statement order. The third review's probe (swiftc, system library; not re-run for this record) crafted a freelist that listed `meta`'s root page as free. An app-style `UPDATE` of a record then reported one change, and a re-scan of `records` alone still matched, but `meta` no longer read. `quick_check` had flagged that file beforehand ("2nd reference to page 4").

**Counting without the key (`recordCount`).** On its configured read-only connection, in one read transaction, after the format check (Vault.swift:207):

- no schema objects: 0;
- exactly the list of the format in `user_version` (formats 0 and 1 share format 1's list): the number of rows in a `NOT INDEXED` scan, canonical or not, since any row might hold a record;
- anything else, a view named `records` included: throw, so no key is created.

### Encoding

`‖` is concatenation. `u32(n)` and `u64(n)` are 4- and 8-byte big-endian unsigned integers. Labels are ASCII, with no terminator.

- **Keys.** `K` is the Keychain key, unchanged and never replaced (STO-1). `K_rec = HKDF-SHA256(IKM = K, salt = empty, info = "NEXUS AI vault v2 record key", length = 32)` and `K_mac = HKDF-SHA256(IKM = K, salt = empty, info = "NEXUS AI vault v2 table MAC key", length = 32)`, through CryptoKit's `HKDF<SHA256>.deriveKey(inputKeyMaterial:salt:info:outputByteCount:)`. An empty salt gives the same result as RFC 5869's default of 32 zero bytes, because HMAC pads its key with zeros.
- **Row values.** `I` is the id's raw bytes. `D` is `u64` of the IEEE 754 bit pattern of `sqlite3_column_double(day)`. `B` is the body's raw bytes. Only canonical rows are encoded. Rowids are not encoded: they only address rows within one transaction.
- **AAD.** `"NEXUS AI vault v2 record" ‖ u32(len(I)) ‖ I ‖ D`.
- **Sealing.** `AES.GCM.seal(plaintext, using: K_rec, authenticating: AAD)` with no nonce argument, so CryptoKit draws a random 96-bit nonce. The body is the `combined` form, as now (Vault.swift:364-365). The usual limit for random nonces, 2^32 seals per key (NIST SP 800-38D), is far beyond any vault's writes.
- **Table MAC.** `HMAC-SHA256(K_mac, "NEXUS AI vault v2 table" ‖ vault_id ‖ u64(generation) ‖ u32(row count) ‖ row_1 ‖ … ‖ row_n)`, where `row_i = u32(len(I)) ‖ I ‖ D ‖ SHA-256(B)`. Rows are in ascending byte-wise order of `I` (memcmp, a shorter prefix first), computed on bytes, never with Swift's `String <`, which compares Unicode canonical forms. Ids are unique (a duplicate fails the check), so the order has no ties. For canonical ids it is also SQLite's BINARY order.
- **`meta`.** Exactly three rows, each with `typeof(name) = 'text'` and `typeof(value) = 'blob'`: `vault_id` (16 bytes), `generation` (8 bytes, `u64`, below 2^62; anything else fails the check, so `generation + 1` cannot overflow) and `mac` (32 bytes). Anything else fails the check.
- **Verifying.** `HMAC<SHA256>.isValidAuthenticationCode(_:authenticating:using:)`, a constant-time comparison, never `==` on `Data`. GCM tags are checked by CryptoKit's `open`.
- **Test vector (placeholder).** At implementation time, compute and record here and in a test: `K_rec`, `K_mac`, one AAD and the table MAC for a fixed `K` (bytes 0x00 to 0x1f), a fixed `vault_id`, `generation` 1, one answer and one profile row. Check the values with a second, independent implementation before recording them. This record gives no values, because no code has computed any.

### Format 2

- **`day`.** An answer's `day` is its save time rounded up to the next whole hour. The profile's and the job description's `day` is 0, because nothing reads it. The exact time stays inside the encrypted entry (Vault.swift:8), and retention uses it for every answer that decodes ("Retention" below). Only a row that does not decode is judged by the rounded `day`, so it can be deleted up to one hour late, never early. The hour is a proposal; a day would hide more.
- **One check per path (proposal).** The vault serves each app path in one transaction with one check, instead of today's chains of calls (section 1). `SessionStore` (SavedData.swift:8-18) and its test wrappers change with it.
  - *Load* (a reload, and the first load after open): `BEGIN DEFERRED`, check, and return the history, the profile, the job description and the unreadable count from the verified list. If the list holds answers past the retention cutoff, that transaction ends and retention runs as one write (below), which checks again; the load returns the list that write leaves. So a reload checks once, or twice when retention has work.
  - *Save an answer*: one write that inserts the answer and returns the new history from the new list, without a reload. When that list holds answers past the cutoff, retention follows as its own write, so a retention failure never takes the saved answer with it, as today (RetentionOnSaveTests.swift:109; decision 7). So a saved answer checks once, or twice when retention has work.
  - *Save the profile*: one write. Its check also says whether the stored profile opens, the DESK-22 question asked today by a separate read (SavedData.swift:247).
  - *Save or clear the job description, single delete*: one write each.
- **Open.** Configure the connection, then check and upgrade the format as now. Opening a vault already at format 2 only reads, as a vault at the current format is only read today (VaultFormatTests.swift:211-244). The app's first load follows. Reads in one transaction cannot interleave with another connection's commit (STO-17), which would raise a false warning. A reader does not wait for another connection's write lock in the rollback-journal mode, so `testAVaultAtTheCurrentFormatOpensWhileAnotherConnectionWrites` (VaultFormatTests.swift:230-244) still holds.
- **Write.** `BEGIN IMMEDIATE`; the schema list, the verified scan and the MAC (on failure: `ROLLBACK`, warning state); apply the change to the list in memory; run the statements and check their counts; write `generation + 1` and the MAC of the new list; re-scan and compare; `COMMIT`; then update (e), if used. A write that also gives the vault a new `vault_id` records it in (e) as pending before `COMMIT` (section 3 (e)).
- **Retention (proposal).** It runs in Swift, on the verified list, with the SQL `day < ?` of Vault.swift:560 gone. An answer expires when its authenticated date is before the cutoff. For an answer that opens and decodes, that is the date inside its entry (Vault.swift:8), under whichever rules open it. For any other answer row, it is its `day`, which the table MAC covers in the normal state. Expired answers are deleted by rowid in one write as above. If that write fails as corrupt (an index that disagrees with the table, section 2), it rolls back and the vault enters the warning state, whose retention rule is in "Failure behaviour".
- **No `data_version` shortcut.** Skipping the check when `PRAGMA data_version` shows no other commit would rest on the header change counter, which the in-scope attacker controls. Proposal: drop it.

### Failure behaviour

When the schema list, a check on the scan, or the table MAC fails, or a statement reports `SQLITE_CORRUPT` or the UNIQUE failure above:

- Nothing is deleted or rewritten automatically, except retention's deletes of answers whose own authenticated date has passed the cutoff (below).
- **The warning view** shows every record that opens by itself, with whichever rules open it:
  - format-2 rules;
  - format-1 rules, in every warning state. A format-2 vault holds no such row after its migration, so one there came from an older copy, and the view marks it so;
  - after repair. A row that is not canonical is "repairable" when its id (cut at its first NUL byte, read as text), its `day` (read as a number) and its body (read as bytes) form a canonical row that opens. Its tag proves it.
  - Where several rows share an id, every version that opens is shown, grouped. A preselected version is marked only where the rule below allows one.
- **The profile and job description** that open are shown for review, but are not used as context until the user confirms them or chooses Keep this history. Until then they are not put into the session profile or the job-description editor (SavedData.swift:212-213, 425), so no Live request or question bank attaches them (Workspace.swift:600; JobContext.swift:21-23, 58). No per-record check can tell an older version from the current one: both have `day` 0, so the same AAD.
- A notice says the saved data was changed outside NEXUS AI, or an older copy was restored, and that nothing was deleted beyond the usual retention. Its wording is the owner's.
- Saving is paused until the user chooses one of two actions. An answer finished meanwhile is shown with a notice that it was not saved and why; so is a profile or job description the user tries to save.
  - **Keep this history:** below.
  - **Delete saved data:** the existing erase (SavedData.swift:355).
- Single deletes stay allowed (proposal). A delete of an answer, the profile or the job description removes the row shown, by rowid, in a write whose scan finds that row unchanged, without resealing. Deleting only reduces what is kept, so a user who finds a resurrected answer can delete it without sealing the rest.
- Retention in the warning state (proposal). An answer expires when it opens, under format-2 or format-1 rules or after repair, and decodes, and the date inside its entry is past the cutoff. An answer that opens with format-2 rules, directly or after repair, but does not decode, expires by its `day`, which its AAD binds. Every other row stays until the user chooses: its `day` is not authenticated.
  - Each expired answer is deleted by rowid in its own write, whose scan finds that row unchanged, without resealing. A write that fails as corrupt (the row is missing from the primary-key index, section 2) rolls back, and that answer is skipped and left for the user's choice. One damaged index entry therefore cannot keep every other expired answer past PRIVACY.md:14's promise.
  - The cost is one scan per expired answer, in the warning state only.
  - The alternative, pausing retention completely, keeps data longer than PRIVACY.md:14 promises.
- If the schema cannot be parsed (a planted object with malformed SQL), no statement runs. If `records` is missing or is not a table, no record can be read (views are off). In both cases the notice offers only Delete saved data.
- If no record opens at all, a different key is a likelier cause than an edit, and the notice should say so. STO-1 never replaces the key, but a Keychain item restored from elsewhere could differ.
- A write-protected vault in the warning state stays readable, and neither choice can be applied until it is writable.

### Keep this history

Keep this history seals exactly the records the warning view showed it would keep, no more and no less. After a single delete the view is rebuilt from a new scan.

- **Same rows.** The view is built from one scan. Keep's transaction scans again and goes on only if rowid, id bytes, `day` bits and body bytes equal the scan the view showed. Otherwise it rolls back and the view is refreshed.
- **One row per id.** A row that opens with format-2 rules wins over one that opens with format-1 rules, which wins over a repaired row.
  - *Answers.* Each answer is saved once, under a new UUID (Vault.swift:12; AnswerSession.swift:213-214, 256), so every copy of an answer id that opens holds the same entry. The best rule class is preselected. If two copies decode to different entries, which the app never writes, there is no default.
  - *The profile and the job description: no default.* Their rows carry no authenticated time. Format 2 updates them in place, so a replayed older version inserted beside the real one gets the higher rowid, and the attacker can also choose any rowid (section 2). The previous revision's default, the highest rowid, would therefore have picked the attacker's version and ended the hold on attaching it. The user must pick a version of each, or drop it, before Keep can go on.
  - *One exception (proposal).* The app tries each combination of one row per duplicated id against the stored `meta` MAC, over the table as it stands with the other versions left out. If exactly one combination verifies, it is preselected and marked as matching a table NEXUS AI sealed. That proves only that the app sealed that combination once, not that it was the last: an older `meta` with all its older rows would verify too. That would be a whole-table rollback, which the attacker could make without a duplicate and without a warning, so the mark gives nothing a rollback does not. The app tries at most 64 combinations (proposal); beyond that, no default.
- **Counts.** Before the user confirms, the notice says how many records Keep will keep from an older copy (format-1 rows) and after repair, and how many rows it will drop: those no version of NEXUS AI can read, and the extra versions of a record. Nothing is dropped before the user confirms.
- **A fresh `vault_id` and generation.** In the warning state the stored `vault_id` and `generation` are unauthenticated, so Keep ignores both. It writes a new random `vault_id` and `generation` 1 (or decision 10's random start), so nothing stored feeds the new state and nothing can overflow. (e), if used, records the new `vault_id` as pending before the rename (step 5), so it is not reported as a replaced vault, even after a crash. The alternative, (e)'s counter + 1 under the old `vault_id`, would need a `vault_id` the warning state cannot trust (decision 16).
- **Order (proposal): build a new file.** The previous revision rebuilt the table in place. That cannot work in general. SQLite refuses to drop some planted objects under the required settings: a virtual table with an unknown module gives "no such module" (CLI), and the third review also found an FTS5 table with an unknown option, and FTS5 shadow tables, that cannot be dropped directly. An in-place rebuild also keeps the old file's unreferenced pages, which still hold old ids and days (CLI: after an in-place rebuild of an index-swapped copy, `integrity_check` reported "Page 3: never used"), its header settings and any `sqlite_sequence`. A new file is meant to hold only what Keep writes, so that it needs no `VACUUM`; the section 5 Keep test must show this.
  1. On the vault's connection, `BEGIN EXCLUSIVE`, which in the rollback-journal mode keeps other connections from reading the file as well as writing it (sqlite.org/lang_transaction.html, section 2.2). Scan and compare, as above. A read under this lock creates no journal (CLI).
  2. Create the staging file beside the vault path resolved as `restrictStoreToOwner` and `removeStore` resolve it (Vault.swift:123, 232), so the rename stays on one volume. It is named `<file name>.keep-<random>` and created with `O_CREAT | O_EXCL | O_NOFOLLOW` and mode 0600.
  3. Open it with its own connection, configured as "The connection" requires. In one transaction:
     - `CREATE TABLE records` and `CREATE TABLE meta` with the exact format-2 SQL;
     - `INSERT` each kept row from the view's list in memory, with counts checked. One row per id avoids a UNIQUE failure (CLI: copying a duplicate id into a table with a primary key fails). A row that opened with format-1 rules is re-wrapped with format-2 rules (as in the migration), a repaired row is written in canonical form, and every other row byte for byte. Nothing is attached: rows come from memory;
     - insert `vault_id`, `generation` and the MAC of the list as inserted;
     - `PRAGMA user_version = 2`, before the self-check, so the migration never runs on the result (P1);
     - the full check (schema list, scan, MAC) and `quick_check` as a self-check, then `COMMIT`.
  4. Close that connection. In the default rollback-journal mode its journal is gone after `COMMIT`. Flush the file with `F_FULLFSYNC`. The fsync(2) manual page says `fsync` moves data to the drive, which may write it later and out of order, and names `F_FULLFSYNC` for databases.
  5. With (e), record the new `vault_id` as pending (section 3 (e)).
  6. Still under the old file's exclusive lock, with nothing written to it, delete any `-journal`, `-wal` or `-shm` beside the vault path and the resolved path, found as `removeStore` finds them (Vault.swift:230-252). SQLite lists overwriting a database file without deleting the original's hot journal as a cause of corruption (sqlite.org/howtocorrupt.html, section 1.4).
  7. `rename(2)` the staging file over the resolved path, then sync the folder. A symlinked vault keeps its link, which now names the new file (CLI, on scratch files: through the link, the new file opened at `user_version` 2 with format 2's exact list, and `integrity_check` returned `ok`).
  8. Close the old connection, whose lock is on a file no name points to now. Open the new file through the normal open path: its checks run as on any open, and (e) makes the pending `vault_id` the last one.

  Any failure before step 7 deletes the staging file and leaves the vault unchanged. A crash can leave a staging file, and it holds kept records. Open and erase therefore delete any `*.keep-*` file and its journals beside the resolved path. Today erase deletes only the database and its journals (Vault.swift:230-259), so without this a copy would escape retention and erase. The rename frees the old file's blocks without overwriting them, as erase does today. SQLite says renaming a database file while another connection has it open is undefined (howtocorrupt.html, section 2.5). So Keep, like erase, assumes no other process has the vault open, and STO-17 (no file lock, HANDOVER.md:1176) stays a limit.
- **Afterwards.** The goal is that the next open finds format 2, the exact list, a verifying MAC, a generation within the cap and a `vault_id` that (e) knows, shows no warning, and does not run the migration again. Section 5's Keep tests must show this, including for format-0 and format-1 vaults that the migration's stop signs sent to the warning state.

### Migration from format 1 (format 0 runs 0 → 1, then 1 → 2)

1. **Upgrade steps that use the key.** Upgrade steps are SQL strings today (Vault.swift:69, 270). The 1 → 2 step needs the key, which `init` already holds (Vault.swift:270-285), so a step becomes either SQL or a Swift closure given the connection and the key. Existing steps stay byte for byte as they are.
2. **Preconditions, as in STO-5.**
   - A newer or negative format is refused unchanged (Vault.swift:292-304).
   - A write-protected vault that needs the upgrade is refused unchanged, with its reason (Vault.swift:322-323).
   - The key must exist. `Vault.open` still refuses a missing key when records exist and never creates a key for them (Vault.swift:175-184).
3. **One `BEGIN IMMEDIATE` transaction,** on a connection configured as above. Every row comes from one `NOT INDEXED` scan, so an edited `records_day` or primary-key index cannot hide a row from the migration.
   - Read the version again.
   - **Stop signs, before any change.** The vault was changed outside NEXUS AI if its schema is not exactly format 1's (a `meta` table included), if any row is not canonical, if an id or rowid repeats, or if any row opens with format-2 rules (a lowered `user_version`). Then `ROLLBACK`: the file stays unchanged at its format (a format-0 vault stays at 0, because the upgrade runs every missing step in one transaction, as today: Vault.swift:325-334), and it opens in the warning state. Its Keep this history performs the migration by building a new format-2 file. Without this, lowering `user_version` and dropping `meta` would let the upgrade seal a tampered table as new. An emptied table with `meta` dropped passes, and becomes a new vault: that is a complete wipe (section 2). The stop signs catch only structural changes and format-2 rows. A row deleted, an older record restored or an answer resurrected in a format-1 table passes them and is sealed as it is ("What this design does not fix").
   - `DROP INDEX records_day`; create `meta`.
   - For each row, open it with format-1 rules: `K`, AAD = the raw id bytes.
   - If it opens, seal it again with format-2 rules and write it with `UPDATE … WHERE rowid = ?`, count checked. An answer's new `day` is the date inside its decrypted entry, rounded up, not the old `day` column, which format 1 does not authenticate. An answer that opens but does not decode as `SessionEntry` takes the old `day`, rounded up; it stays counted as unreadable, as it is today (Vault.swift:492-506). The profile and job description take 0.
   - Read each new row back through the normal format-2 read path (the stored id bytes, the stored `day` after its REAL round trip, the stored body, `K_rec`) and compare the plaintext with the old one before going on.
   - If it does not open: keep the row byte for byte. It stays unreadable and counted, as it is today. Its exact `day` stays visible, because nothing can prove what it should be; the MAC covers it from now on.
   - Write `vault_id`, `generation` and the MAC, computed from the list of rows as written, not by re-reading. Set `user_version = 2`. Run the full check inside the transaction as a self-check. With (e), record the new `vault_id` as pending. `COMMIT`.
   - Any error: `ROLLBACK`. The file is as it was.
4. **An interrupted migration** (crash or power loss before `COMMIT`) is rolled back by SQLite's rollback journal at the next open. After `COMMIT`, `secure_delete` overwrites the old bodies in the database file. Copies the file system or the SSD kept elsewhere are not covered.
5. **Tests and the fixture.** `vault-46d2a97.sqlite` (format 0) stays unchanged. A format-1 fixture written at the last format-1 commit should be added, made the same way (Tests/NexusStorageTests/Fixtures/README.md).

### Downgrade

- Every build from `8418e17` on refuses a format-2 vault, unchanged, with the message that it reads formats 0 to 1 (Vault.swift:292-304; Credentials.swift:33-36). Section 5 proposes a test that simulates this with the format-1 chain. No older build is run.
- The unpublished build `46d2a97` has no format check. It would report every re-wrapped record as unreadable, and its writes would not update the MAC, so the next format-2 open would show the warning. It would not delete records on its own, only by retention on `day`, a user delete, `clear()` or erase, as today.
- Proposal: no reverse migration and no automatic copy of the format-1 file. Such a copy would escape retention and erase, which delete only the database and its journals (Vault.swift:230-259). Going back means installing the newer build again.

### Backups made before the migration

- They stay format 1 and readable with the same key, because the key does not change (STO-2).
- If one is restored, the new build upgrades it again. The migration trusts the format-1 row set it finds: a row deleted, an older profile restored or an answer resurrected in that copy before the migration becomes authenticated format-2 state, and no later check can tell. Format 1 has no table check, and the stop signs catch only structural changes and format-2 rows.
- Without (e), the old history returns silently. With (e), its `vault_id` is unknown: if (e) keeps only generations, it looks like a new vault and still opens; if (e) also keeps the last `vault_id`, it is reported. (e) can also keep the highest format this Mac has opened and report a format-1 file found after a format-2 one.
- Rows copied from such a backup into a format-2 vault open with format-1 rules. They fail the check and are shown in the warning view as from an older copy (above).
- The owner decides whether a restored copy should ever be refused, or only reported (decision 13).

## 5. Test plan

All of these are real tests: system SQLite, CryptoKit and temporary folders. The key source is an in-memory test double. They follow the existing pattern:

- `HeldKeys` (VaultFormatTests.swift:10-32) and `MemoryKeys` (VaultTests.swift:8-35; TestDoubles.swift:25-48) implement `VaultKeySource`, so no test reads or writes the Keychain.
- A test that uses (e) gets a `UserDefaults(suiteName:)` of its own, or an injected in-memory store, and never `.standard`.
- If the owner picks a Keychain counter instead, its live test follows `CredentialsKeychainTests`: opt-in, a throwaway service name, and it deletes what it made.
- Attacks edit the file through a separate raw SQLite connection, as `writeFormatVersion` does (VaultFormatTests.swift:126-135). Index edits use `PRAGMA writable_schema` on that connection, as in section 2.
- The desktop tests below use the injected `VaultService` with a real vault in a temporary folder and a fake engine; they are labelled as mocked for the engine.

### Attacks on a format-2 vault

Unless a line says otherwise, each test checks three things: the warning is raised; every untouched record still reads; the file is byte for byte unchanged after the open. No test answer is past the retention cutoff unless the line says so, because warning-state retention may delete one.

- A row deleted: an answer, the profile, the job description.
- A record rolled back: a row's `day` and `body` copied from a copy of the file taken before a later save.
- A deleted answer resurrected from an earlier copy.
- The journal mode set to WAL in the file header ("The journal mode", section 4): the open treats it as tampering and does not write to the file.
- `day` moved into the future, and into the past. Retention in the warning state deletes neither.
- An answer's `day` made TEXT with the same numeric prefix, and made a BLOB: the warning is raised; the record is shown after repair; retention in the warning state deletes it when the date inside its entry is past the cutoff, so it does not escape retention.
- An id with a NUL byte and more appended, and an id stored as a BLOB: the warning is raised; the record is shown after repair; a delete removes the row by rowid (one change); the answer does not return. A NULL id: the warning is raised; the row is not shown; Keep's notice counts it as dropped.
- `day` swapped between two rows; bodies swapped; an `id` renamed.
- **An index that hides a row while the MAC passes.** The root page of `sqlite_autoindex_records_1` is swapped for that of a partial index without the profile, and the helper's schema row deleted, so `sqlite_master` is unchanged and the MAC verifies. Checks: the open raises no warning, because the table matches its MAC; the history, profile and job description equal those of the same vault without the edit; a profile save updates the existing row, and a `NOT INDEXED` count shows one `profile` row, not two; a delete of the hidden row fails as corrupt, enters the warning state, and leaves the file unchanged. The same with an index entry pointing at another row, and with an empty primary-key index.
- **A duplicate id:** a second, older `profile` row, inserted at a higher rowid through an index that hides the first.
  - With `meta` intact: the warning is raised; exactly one combination verifies the stored MAC, and the view preselects the real profile, marked as matching a sealed table.
  - With `meta` broken as well: no version is preselected, the higher rowid included, and Keep cannot go on until the user picks one or drops the record. Until then neither version is attached to a request.
  - In both: Keep keeps the chosen one, counts the other as dropped, succeeds with no UNIQUE failure, and the next open shows no warning.
  - Two copies of one answer id, one format-1 and one format-2: the format-2 copy is preselected.
- A planted trigger (`AFTER INSERT ON records` that deletes the profile and copies a stashed answer back): the open raises the warning; a write is refused; the trigger never runs, so the profile stays and the stash never appears. Also with the app's connection configured but the list check removed (a test seam), to show that disabling triggers alone stops it.
- `records` renamed and a view with an `INSTEAD OF INSERT` trigger put in its place: the warning is raised; only erase is offered; no statement reads the view.
- An extra table or index, `sqlite_stat1`, `records_day` re-created, and a `records` re-created with other SQL (`day TEXT`, `id` with `COLLATE NOCASE`): the warning is raised.
- `meta` deleted; a `mac` byte changed; `generation` lowered, and set to 2^62 and above; `vault_id` changed; a fourth `meta` row.
- `user_version` lowered to 1 or 0 while `meta` exists, or after dropping `meta` with a format-2 row left: the warning state, file unchanged.
- Every row and `meta` deleted and `user_version` lowered: it opens as a new, empty vault with no warning. The test asserts this, so the limit stays visible. With (e) keeping the `vault_id`: reported.
- A write while the table does not match: refused, nothing changed. A single delete in the warning state: that row only. A row changed between the view's scan and the delete: refused.
- **Keep this history:**
  - After Keep on vaults with a planted trigger, view, extra index, `sqlite_stat1`, a `sqlite_sequence` with rows, a virtual table with an unknown module (which cannot be dropped), and `records` re-created with other SQL: `sqlite_master` equals format 2's list exactly (`type`, `name`, `tbl_name`, `sql`), `user_version` is 2, and the next open shows no warning. After Keep on an index-swapped vault, `quick_check` and `integrity_check` return `ok` with no `VACUUM`.
  - **Format 0 and 1 (P1).** Keep on a format-1 vault stopped by each migration stop sign (a planted trigger, a non-canonical row, a duplicate id, a format-2 row under `user_version = 1`), on the format-0 fixture with a planted trigger, and on a format-2 vault whose `user_version` was lowered: after reopening, `user_version` is 2, no warning shows, and the migration does not run again (the file is unchanged by the second open).
  - **The new file.** Through a symlinked vault path, the link remains and names the new file, and no `-journal`, `-wal` or `-shm` is left beside either path. A failure injected after the staging file is written and before the rename leaves the vault byte for byte unchanged and no staging file. A staging file left as after a crash is deleted by the next open, and by erase.
  - Keep seals exactly the rows the view showed. A format-1 row copied in from an older copy is listed as such, and counted before confirming. A row added to the file between showing and Keep makes Keep roll back and refresh the view.
  - The stored `generation` at 2^62 and at the 8-byte maximum, with the MAC broken: Keep writes a new `vault_id` and `generation` 1 without a trap, and the next open shows no warning. With (e), the new `vault_id` is not reported.
- **The profile and job description in the warning state** (desktop test): a restored older profile and job description are shown for review; with both switches on, the next Live request carries neither until the user confirms them or chooses Keep; after confirming, they are attached.
- Erase works in the warning state.
- A new key for an empty vault resets `meta`, with no false warning.
- Whole-file rollback without (e): the test asserts that it opens with no warning, so the limit stays visible in the suite. With (e): a lower generation for a known `vault_id` raises the warning.
- **(e) and a new `vault_id` (P6).** A failure injected between the commit (or Keep's rename) and (e)'s update: the next open accepts the pending `vault_id`, with no warning. A failure injected after the pending write and before the commit: the next open accepts the last `vault_id`, with no warning. A third `vault_id`: reported. Each for vault creation, the migration, a new key for an empty vault and Keep.
- Retention: answers older than the cutoff are deleted, newer ones kept, and an answer is never deleted before the exact date inside its entry passes the cutoff.
- **Retention in the warning state (P5).** A format-1 answer copied into a format-2 vault, whose entry date is past the cutoff, is deleted; one within it stays. Of two expired answers, one missing from the primary-key index: the other is deleted, the hidden one fails as corrupt, is skipped, and stays for the user's choice. A normal-state retention write that meets the same index edit rolls back and enters the warning state, and the warning-state rule then deletes the rest.
- **Connection settings:** the real wrapper reads back all four values on the system library, and `cell_size_check` reads back 1 and `mmap_size` 0; a test seam that makes any of the six read back wrong refuses the open.
- **Re-scan before commit (P4).** A test seam that, after the app's statements and before the re-scan, changes a `meta` value, adds a schema object, or changes a record on the vault's connection: each makes the write roll back and enter the warning state, whatever the order of the statements.
- **`recordCount` without a key:** a file with no schema objects gives 0. A format-1 vault whose `records_day` is swapped for an empty index gives its real row count. So does a format-2 vault with an empty primary-key index. `records` renamed with a view in its place throws. A schema that fits no format throws. In each case no key is created (`HeldKeys.created == 0`).

### Encoding

- The test vector above, once computed: `K_rec`, `K_mac`, the AAD and the MAC.
- Row order: ids that sort differently by bytes and by Swift's `String <` give one MAC, whatever order the rows are read in.

### Migration

- The format-0 fixture to format 2. Checks: every plaintext equals `VaultUpgradeTests.savedEntries` and `savedProfile`; ids unchanged; `day` rounded as specified; `user_version = 2`; the format-2 schema list, without `records_day`; no journal left; no key created or deleted (`HeldKeys.created == 0`; `deleteKey` fails the test).
- A format-1 vault, and the new format-1 fixture, to format 2, with the same checks.
- A format-1 vault whose `records_day` hides an answer: every row is migrated.
- A legacy row that does not open (planted by raw SQL with a body sealed under another key) is kept byte for byte and still counted as unreadable.
- A legacy answer that opens but does not decode: re-wrapped with its old `day` rounded up, still counted as unreadable, and readable with format-2 rules as the same bytes.
- Stop signs, each leaving the file unchanged and opening in the warning state: a planted trigger; a non-canonical row; a duplicate id; a row sealed with format-2 rules under `user_version = 1`.
- Interrupted: a failure injected after the first re-wrapped record leaves the file byte for byte unchanged, as `testAFailedUpgradeLeavesTheVaultAsItWas` does (VaultFormatTests.swift:371-390). A failed read-back comparison does the same. A test that kills a child process during the migration is optional.
- A write-protected format-1 vault is refused with its reason and unchanged (like VaultFormatTests.swift:262-277).
- Another connection's upgrade is not run twice (like VaultFormatTests.swift:282-315).
- Opening a format-2 vault twice writes nothing (like VaultFormatTests.swift:211-226).
- Downgrade: a format-2 file opened with the format-1 chain (`Vault(url:key:upgrades:)` with the first step only) throws `unsupportedVaultFormat(found: 2, supported: 1)`, and the file is unchanged.

### Performance

An opt-in measure of the composite paths as the app calls them: a reload (the load path, with and without retention work) and a saved answer (the save path, with its check, statements and re-scan), at 500 and 2,000 answers, and a growth guard. If the owner considers WITHOUT ROWID, both table forms are measured. For decision 17, the same measure runs `PRAGMA quick_check` and `integrity_check` on open at both sizes. The tests go in `NexusStorageTests`, because `HotPathPerformanceTests`, `HotPathGrowthTests` and their `GrowthGuard` helper are in `NexusIntelligenceTests`, which does not depend on `NexusStorage` (Package.swift:23-24; Tests/NexusIntelligenceTests/HotPathSupport.swift:18, 102). They copy that pattern (the `NEXUS_PERF` opt-in; fail only when 4 times the input takes more than 8 times as long) or move the helper to a shared place. No figure goes into a document until it has been measured.

### Existing tests that must change

- **A second `Vault` with another key.** VaultTests.swift:142, 156, 222, VaultJobDescriptionTests.swift:118 and ProfileReplacementTests.swift:20 plant "foreign" records this way. With (b), that vault enters the warning state and its save is refused. They need a helper that plants a foreign body by raw SQL and reseals `meta` with the right key, so they keep testing DESK-8 and DESK-22 and not the warning. VaultTests.swift:73 reads with the wrong key, and VaultTests.swift:253 and VaultJobDescriptionTests.swift:144 open a pre-erase backup with the new key: all three should expect the warning, with the "different key" notice, since no record opens.
- **VaultRecordIDTests** (added in `cf988e7`). Its plants (BLOB, NUL-suffixed, NULL and renamed ids; the `RAISE(IGNORE)` trigger at :228) are made after the vault sealed its table, so in format 2 each opens in the warning state. The "unreadable and counted" tests (:140-174) become "warning raised; shown after repair, or not shown". The delete tests that expect `StorageError.recordNotDeleted` (:180-235, :286-300) become tests that a delete in the warning state removes the row by rowid. `testRetentionDeletesARecordWithNoID` (:324-340) becomes a test that retention in the warning state leaves a NULL-id row for the user's choice. `recordNotDeleted` (Credentials.swift:16-18) can stay as the message for a single delete whose count check fails, which also enters the warning state.
- **A planted trigger.** `refuseDeletes()` (RetentionOnSaveTests.swift:93-105), used at :111, :123 and :136, injects a retention failure with a trigger. Triggers no longer run and the schema list rejects it, so these tests need another failure injection: a test seam in `Vault` that fails retention, or the injected `VaultService`, labelled as mocked. With retention as its own write after the save (section 4, "One check per path"), what they assert, that the answer is saved when retention fails, still holds.
- **VaultFormatTests,** which asserts format 1 throughout:
  - `testANewVaultIsCreatedAtFormat1WithTheSchemaOfEarlierVaults` (:163-186): format 1 and the format-0 schema, with `records_day`.
  - `testAVaultFromTheDevelopmentBuildIsUpgradedInPlaceWithEveryRecordUnchanged` (:188-209): byte-identical records, which a re-wrap breaks, and `integer 1`.
  - `testTheUpgradeIsIdempotent` (:211-226): `integer 1` at :224.
  - `testAWriteProtectedVaultThatNeedsAnUpgradeIsRefusedWithItsReasonAndNotChanged` (:262-277): `writeProtectedMessage(found: 0, target: 1)`.
  - `testAnUpgradeAnotherConnectionFinishedFirstIsNotRunAgain` (:282-315), `testAFailedUpgradeLeavesTheVaultAsItWas` (:371-390) and `testALaterUpgradeRunsOnlyTheStepsTheVaultHasNotHad` (:392-416): they pass `upgrades: [String]` (:298, :376, :403), whose type changes; they assert `integer 1` (:313, :386), tables (:314, :387, :405) and unchanged records (:406); and their hypothetical tables `step0`, `step1`, `step2` and `added` fall outside the schema list.
  - `assertUnsupported`'s default `supported: 1` (:149), used by the refusals at :317-340 and :356-368, becomes 2.
  - `testANewerVaultWithoutRecordsThisCodeKnowsGetsNoNewKey` (:344-354) writes format 2 as "newer"; it must write 3.
  - Unchanged, and must still pass: :230-244 and :246-257.
- **VaultUpgradeTests.** The tests still pass by their assertions (the fixture's oldest answer, at 1,764,547,200, is on the hour, so the retention case at :176-191 is unchanged), but the class's description (:30-37), the name at :163 and the comment at :182 speak of unchanged records and of the `day` column the old build wrote. They, and Fixtures/README.md:7 (release criterion 14), need rewording.
- **`SessionStore` wrappers** in the desktop tests, if the one-check-per-path API is adopted: the gates in `TestDoubles.swift` hold a vault call at a chosen point, and the calls they hold change.
- **`Sources/NexusBench/main.swift:18`** opens a `Vault` directly. It only needs to compile.

## 6. Open for the owner

1. Scope: (a) + (b) as recommended, or (b) alone with records unchanged. (b) alone is a smaller migration, but it loses per-record `day` checks in the warning state and the key separation. Retention judges decodable answers by their entry's date either way. The requirements of format 2 apply to either.
2. Whether to fix now, in format 1 and without a format change, the current defects this review found: triggers and views run on the app's connection; the TEXT or BLOB `day` retention bypass (for example, retention that also deletes answers whose `day` is not REAL); reads that go through an index, so an edited index hides a profile or an answer from History and retention; and `recordCount`, which an emptied index or a view in place of `records` brings to 0, so a missing key would be replaced (STO-1). The id defect was fixed in `cf988e7` (VAULT-ID).
3. The rounding of `day`: an hour, a day, or exact. Retention uses the entry's exact date for every answer that decodes, so this choice is about metadata, and about how late a row that does not decode is deleted.
4. Retention in the warning state: only answers whose date is authenticated (the entry's date under whichever rules open the row, or a format-2 `day`), each in its own write, skipping one that fails as corrupt (proposal); or paused.
5. The warning's wording and its two choices. The counts shown before Keep this history: kept from an older copy, kept after repair, dropped. The notice for an answer that was not saved. For an id with several versions (proposal): for an answer, the best rule class, since its copies hold one entry; for the profile and job description, no default, except the one combination under which the stored MAC verifies, marked as such. Never the highest rowid. The alternative is an authenticated save time inside the profile and job-description plaintext, so the latest wins as for answers; it changes format 2's plaintext for those two records.
6. Whether single deletes stay allowed in the warning state. Proposal: yes.
7. One check per path: each app path served in one transaction with one check, which changes `SessionStore`, with retention as a second write only when it has work, so a retention failure never loses a saved answer (proposal: yes); and the re-scan before commit required, reading the schema list, `records` and `meta` (proposal: yes). The alternative keeps today's calls and measures the repeated checks.
8. A tampered format-0 or format-1 vault opens in the warning state instead of being migrated, and Keep this history migrates it by building a new format-2 file at `user_version` 2. Proposal: yes.
9. Whether to add (e): none, UserDefaults, or a Keychain item; and whether it also keeps the last `vault_id`, to report a wiped or replaced vault. If it does, a new `vault_id` is recorded as pending before its commit (proposal).
10. Metadata and table form:
    - Pad record lengths, for example to multiples of 1 KB, inside the re-wrap.
    - Make `records` and `meta` `WITHOUT ROWID`. It removes the separate primary-key index, so no index can disagree with the table, and it hides insertion order and deletion gaps. It costs a table rebuild in the migration and, by SQLite's guidance, speed for rows of a few KB.
    - Start `generation` at a random value below 2^32, so one copy of the file does not show how many writes were made.

    Proposal: no padding for now; WITHOUT ROWID decided after the performance measure; the random start at the owner's choice.
11. The fixed ids `profile` and `jobDescription`, which show whether either is saved. Proposal: keep them.
12. When to ship format 2. Proposal: before the first public release.
13. Whether a restored older copy is refused, or reported and opened.
14. Whether `docs/design/` is the home for design records, beside `docs/DESIGN.md`, or whether this record belongs in `docs/DESIGN.md`.
15. In the warning state, the saved profile and job description are shown for review but not attached to any request until the user confirms them or chooses Keep this history. Proposal: yes. The alternative, using them as now, would send a restored older profile with Live requests while the warning shows.
16. Keep this history starts a new `vault_id` at `generation` 1, ignoring the stored values (proposal), or continues the old `vault_id` at (e)'s counter + 1, which needs a `vault_id` the warning state cannot trust.
17. Whether each open first runs `PRAGMA quick_check` (or `integrity_check`), as SQLite's guidance suggests for security-sensitive applications, at the cost of reading the whole file. It would report an edited index and a crafted freelist (section 4) instead of only keeping them out of reads. Keep's new file is meant to pass it with no `VACUUM`, which the section 5 Keep test must show. On a failure, the choice is the warning state, which still reads the table to show what opens, or refusing to read further and offering only erase, as the guidance advises. Also whether to lower `SQLITE_LIMIT_LENGTH` (section 4, "The connection"). Proposal: decide after the performance measure, which includes both checks.
18. Keep this history builds a new file and renames it over the vault, and open and erase delete a staging file a crash left (proposal: yes). The alternative, an in-place rebuild, is blocked by planted objects SQLite refuses to drop, and keeps the old file's unreferenced pages.

## What this design does not fix

- **STO-2:** backups hold both the key and the database. Restoring both from one backup rolls back history, and no check here can see it. Keeping the key out of backups needs the data-protection keychain, which needs Developer ID signing (HANDOVER.md:1118).
- **Whole-file rollback** when (e) is absent, its record is missing, or it was rolled back too.
- **A complete wipe,** which looks like a new vault, unless (e) keeps the last `vault_id`.
- **An edited index b-tree** is not detected, unless decision 17 adds `quick_check`. The goal is that it changes nothing the app shows, because no read uses an index; section 5's index tests must show it. A write that trips one fails and enters the warning state.
- **The migration trusts the format-1 row set.** Format 1 has no table check, and the stop signs catch only structural changes and format-2 rows. A row deleted, an older profile restored or an answer resurrected before the migration, in the live vault or in a restored backup, becomes authenticated format-2 state, and no later check can tell.
- **An attacker with the key, and malware as the user** (docs/THREAT_MODEL.md:3).
- **Metadata that stays visible:** the number of rows; record lengths, unless padded; the rounded time; whether a profile or job description is saved; the file size; the file's modification time, which is the exact time of the last write; the rowid order, which shows insertion order and deletion gaps, unless the tables become `WITHOUT ROWID`; the `generation` counter, which counts writes; with (e) in UserDefaults, one more timestamp per save. Only (d) hides most of these, and not the file's size or time.
- **STO-17:** no file lock against a second process (HANDOVER.md:1176). Each path's transaction keeps the MAC consistent between connections, but it is not a lock. Keep's rename, like erase, assumes no other process has the vault open.
- **Old bytes on disk.** Keep's rename frees the old file's blocks without overwriting them, as erase does today.
- **STO-3:** Keychain prompts after ad-hoc rebuilds (HANDOVER.md:1169).
- **Docs to update when this is built:** docs/THREAT_MODEL.md:94 and :100-101; PRIVACY.md:14; the HANDOVER.md rows VAULT-INTEGRITY, VAULT-ID, STO-5 and STO-6; Tests/NexusStorageTests/Fixtures/README.md:7.

## Review history

Three independent reviews ran on 2027-01-02, with a Sonnet fact-check of the first version and of the last. The review workflow requested the Fable model for the three reviews, but the agent transcripts show each ran on `claude-opus-5-5`: they are independent Opus reviews, not Fable reviews. They found F1–F12, N1–N9 and P1–P8. Each line below names where a finding is resolved. This record is a proposal. Each resolution is a change to the design, not built code, and every security property it claims must be shown by the section 5 tests when it is built.

**First review** (of the version written against `f7a5b98`):

- F1 (high), planted triggers and views defeat the MAC, which must not be computed by re-reading the table: section 4, "The connection", "The schema" and "Writing from the verified state"; the trigger and view rows of section 2; section 5's trigger and view tests.
- F2 (high), `day`'s storage class is not bound, so a TEXT `day` escapes retention: "Canonical rows"; "Retention" in Swift; the section 2 row; the TEXT and BLOB `day` tests.
- F3 (medium), an id's storage class and NUL bytes are not bound: fixed in code by VAULT-ID (`cf988e7`); sections 1 and 2; "Canonical rows"; raw id bytes in "Encoding".
- F4 (low), a complete wipe is not reported: section 2, "Out of scope"; (e) keeps the last `vault_id`; the wipe test asserts the limit.
- F5 (low), the encodings are unspecified: section 4, "Encoding".
- F6 (low), the open check is not in one read transaction, and the `data_version` shortcut trusts the attacker: "One check per path", "Open" and "No `data_version` shortcut".
- F7 (low), no migration rule for an answer that opens but does not decode, and no read-back: migration step 3; the migration tests.
- F8 (low), the list of visible metadata is incomplete: "What this design does not fix"; decision 10.
- F9 (low), the list of tests that must change is incomplete: section 5, "Existing tests that must change".
- F10 (low), "no user needs the 1 → 2 path" overclaims: the last reason in section 4's recommendation.
- F11 (low), warning-state gaps (the generation, single deletes, unsaved answers): "Failure behaviour"; Keep's fresh `vault_id`, which replaced the first fix after N4; decisions 5, 6 and 16.
- F12 (low), citations (the request carries the profile at Workspace.swift:600) and the (e) backup wording: the section 2 table; the (e) table.
- Sonnet's fact-check (its own F1–F5): the full VaultFormatTests list and the performance tests' target, in section 5; source builds and the owner's vault hold format 0 or 1, in section 4's reasons; the wording of `46d2a97`'s deletions, in "Downgrade"; `docs/design/` beside `docs/DESIGN.md`, decision 14.

**Second review** (against `4bf9826`):

- N1 (high), index b-trees are attacker-controlled: section 2, "Index b-trees"; "One verified scan" and "Writing from the verified state"; section 5's index tests; decisions 2, 10 and 17.
- N2 (medium), the in-place rebuild stored `CREATE TABLE "records"`: superseded by P3, because Keep's new file stores its SQL as written ("Order").
- N3 (medium), duplicate ids: a failed check and a migration stop sign; Keep's "One row per id", revised for P2; the duplicate-id tests; decision 5.
- N4 (low), Keep's generation came from an unauthenticated value: "A fresh `vault_id` and generation"; the `meta` cap; decision 16.
- N5 (low), Keep sealed rows the view did not show: "Same rows"; format-1 rows shown and counted in every warning state.
- N6 (low), the profile and job description were used in the warning state: "Failure behaviour"; the desktop test; decision 15.
- N7 (low), the `recordCount` sentence was wrong: the section 2 table; "Counting without the key"; its tests.
- N8 (low), `sqlite3_db_config` is variadic: "The connection", the C wrapper (swiftc) and its read-back test.
- N9 (low), checks per composite path: section 1; section 3 (b), "Performance"; "One check per path"; section 5, "Performance"; decision 7.

**Third review** (against `4bf9826`):

- P1 (medium), Keep never set `user_version = 2`: "Order" step 3 sets it before the self-check; the Keep tests for format-0, format-1 and lowered format-2 vaults; decision 8.
- P2 (medium), the highest-rowid default picked the attacker's profile: "One row per id" (no default, or the one combination the stored MAC verifies, marked); the duplicate-id tests; decision 5.
- P3 (low), planted objects that cannot be dropped block the in-place rebuild: "Order" builds a new file and renames it over the resolved path, handling journals, symlinks and staging files; the schema list loses its `sqlite_sequence` exception; the new-file and virtual-table tests; decision 18.
- P4 (low), SQLite's guidance for untrusted files was followed only in part: "The connection" cites sqlite.org/security.html and adds `cell_size_check` and `mmap_size` with read-back; the re-scan before commit also reads `meta` and the schema list; decision 17 measures `quick_check`; the read-back and re-scan tests.
- P5 (low), warning-state retention skipped format-1 answers and could fail as a whole: "Retention" and "Failure behaviour" judge an answer by its entry's date and delete each in its own write; section 4's reasons for (a); the retention tests; decision 4.
- P6 (low), a crash after committing a new `vault_id` gave a false report: section 3 (e), the pending `vault_id`; "Write"; migration step 3; Keep step 5; the crash-window tests; decision 9.
- P7 (low), citations and wording: the index row of section 2 now says "Partly"; the VaultRecordIDTests ranges are now :140-174, :180-235, :286-300 and :324-340. One claim did not hold: at `4bf9826` the last sentence of docs/THREAT_MODEL.md:3 does say that code running as the user is trusted. DEVELOPMENT_ROADMAP.md:152 is now cited beside it.
- P8 (low), unbuilt outcomes were stated as facts, and the migration's trust in the format-1 rows was not listed: the Status line, section 3's preamble and summary, section 4's reasons and Keep's "Afterwards" now state goals that named section 5 tests must show; "What this design does not fix" and "Backups made before the migration" state the trust.

**Fact-check of this version** (Sonnet, 2027-01-02): R1 (medium), the journal mode was not pinned: "The journal mode" in section 4. R2, the reviews' model: this section's first paragraph. R3, two unbuilt outcomes stated as facts: reworded as goals. R4, a test range: corrected. R5, DEFENSIVE's source: qualified in "The connection".
