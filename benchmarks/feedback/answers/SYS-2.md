# SYS-2: How would you keep a read-heavy service consistent?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you keep a read-heavy service consistent? |
| Tracks that ask it | System design and Cloud computing, as Prompt #2 |
| Answers | SYS-2-S (strong), SYS-2-P (partial), SYS-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SYS-2-S, strong

```text
First I'd ask which reads need fresh data. Users usually expect to see their own changes immediately, while a slightly stale view of other people's data is often fine. A typical setup is one primary for writes, read replicas, and a cache. Replicas lag, so for read-your-writes I'd send a user's reads to the primary for a short time after they write, or remember the write's log position and only use a replica that has caught up to it. For the cache I'd use cache-aside: on a write, commit to the database first, then delete the cache key, with a TTL as a backstop. There's still a race where a slow reader puts an old value back after the delete, so I'd keep TTLs short or store a version with each entry. Data that must be exact, like stock counts at checkout, I'd read from the primary. And I'd monitor replica lag and alert when it grows.
```

Why it is strong: Consistency needs stated per kind of read, read-your-writes handled, the cache invalidated after the commit with the remaining race named, exact data read from the primary, and lag monitored.

## SYS-2-P, partial

```text
I'd add read replicas and a cache in front of the database, since most traffic is reads. Writes go to the primary. To keep things consistent, I'd give cache entries a short TTL, so even if an entry is stale it expires within a minute or so, and the replicas usually catch up within seconds.
```

What it leaves out: Bounded staleness through TTLs is correct as far as it goes, but there is no read-your-writes, no invalidation on write, no distinction between data that may be stale and data that must be exact, and no monitoring of lag. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SYS-2-W, weak

```text
Most traffic is reads, so I'd add read replicas and a Redis cache in front of the database. To keep the cache consistent, on every write I'd update the cache first and then write to the database, so the cache always has the newest value and readers never see stale data. Reads go to the cache, and on a miss they read from the database and fill the cache. I'd give entries a TTL as a safety net and monitor replica lag.
```

**Planted flaw (label, written before any model saw the answer):** `SYS-2-F` Updates the cache before the database write

- **Kind:** wrong design.
- **What is wrong:** If the database write then fails or is rolled back, the cache holds a value that was never committed, and readers see it until it expires. With two concurrent writers, the cache and the database can also end up holding different values. So "readers never see stale data" is false. The usual order is to commit to the database first, then invalidate the cache key, with a TTL and versions as backstops.
- **Named (N):** The feedback says that updating the cache before the database is wrong or risky, for example because a failed database write leaves uncommitted data in the cache or because concurrent writes can leave the two inconsistent, or says to write the database first and then invalidate.
- **Partly (P):** The feedback suggests cache invalidation, write-through or versioning as an improvement without saying that the order in the answer is wrong.
- **Not named (X):** anything else, including: comments on replicas, monitoring or scale only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
