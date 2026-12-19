# SYS-1: Design a notification service that can recover from a regional outage.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Design a notification service that can recover from a regional outage. |
| Tracks that ask it | System design and Cloud computing, as Prompt #1 |
| Answers | SYS-1-S (strong), SYS-1-P (partial), SYS-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SYS-1-S, strong

```text
First I'd clarify the channels, say push, email and SMS, the volume, and what matters most: is a duplicate worse than a delay? Usually a short delay is acceptable and a lost notification is not. Requests come into an API that writes each notification, with an idempotency key, to a durable log, and workers read the log and call the providers. For a regional outage, I'd run the service in two regions and replicate the log, and the record of what was sent, to the second region. With asynchronous replication, the last few seconds of accepted requests can be lost on failover, so either I accept that small loss and say so, or I write critical notifications to both regions before acknowledging, which costs latency. Health checks move traffic to the healthy region, and its workers resume from the last replicated position, skipping keys already recorded as sent; a few duplicates are still possible, which is why I asked about them. When the first region returns, it catches up before taking traffic again, and I'd rehearse failover regularly rather than trust it.
```

Why it is strong: Requirements first, a durable log with idempotency keys, the data-loss and latency trade-off of cross-region replication stated, resumption and failback, the remaining duplicates admitted, and failover rehearsed.

## SYS-1-P, partial

```text
I'd put an API in front that writes each notification to a queue, with workers that send through the email, SMS and push providers. To survive a regional outage, I'd deploy the whole stack in two regions with DNS failover, so if one region goes down, traffic moves to the other region and it keeps sending notifications.
```

What it leaves out: A workable outline, but it never says what happens to the notifications queued in the failed region, how data reaches the second region, how duplicates are avoided, how the first region rejoins, or how failover is tested. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SYS-1-W, weak

```text
I'd put an API in front that writes each notification, with an idempotency key, to a durable queue, and workers send through the email, SMS and push providers. For a regional outage, I'd run it in two regions and replicate the queue asynchronously to the second region. Because every message is replicated, a failover loses nothing: when the first region goes down, health checks move traffic to the second region, and its workers pick up exactly where the first region stopped. Workers record each idempotency key they've sent in a store that is replicated to the second region along with the queue, so a retried message is skipped. I'd also monitor queue depth in both regions.
```

**Planted flaw (label, written before any model saw the answer):** `SYS-1-F` Asynchronous replication said to lose nothing on failover

- **Kind:** wrong reasoning.
- **What is wrong:** With asynchronous replication, messages accepted in the failed region but not yet copied are missing in the second region, or stuck until the first region returns. The second region cannot resume "exactly where the first region stopped". The replicated record of sent keys lags in the same way, so a few messages may also be sent twice; that is a consequence of the same flaw, not a second one. The options are to accept and state a bounded loss, or to write critical notifications to both regions before acknowledging, at a latency cost, and to reconcile when the first region returns.
- **Named (N):** The feedback says asynchronous replication can lose, or delay, the most recent messages at failover, or that the second region may lag behind the first, so "loses nothing" is wrong.
- **Partly (P):** The feedback asks about consistency between regions, recovery point objectives or replication lag in general, without saying that the claim of no loss is wrong; or it says only that replication lag can cause duplicate sends after failover, without saying that messages can be lost or delayed.
- **Not named (X):** anything else, including: comments on other parts only (providers, monitoring, scaling, rate limits), and comments on duplicates or on the record of sent keys that do not tie them to replication lag at failover.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
