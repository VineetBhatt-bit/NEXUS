# TECH-3: When would you choose a queue over a direct service call?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | When would you choose a queue over a direct service call? |
| Tracks that ask it | Technical, the only track in the Mock studio's picker that uses the default question set, as Prompt #3 |
| Answers | TECH-3-S (strong), TECH-3-P (partial), TECH-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## TECH-3-S, strong

```text
I'd use a queue when the caller doesn't need the result to continue. For example, after an order is placed, sending the confirmation email or updating analytics can happen later. A queue absorbs bursts, so consumers can be sized for the average load instead of the peak, and if a consumer is down, messages wait instead of failing the user's request. It also lets several consumers react to one event. The costs are real, though. Most queues deliver at least once, so consumers must be idempotent; ordering is usually guaranteed only within a partition; and the system becomes eventually consistent and harder to trace, so I'd monitor queue depth and message age and set up a dead-letter queue. I'd keep a direct call when the caller needs the answer now, like authorizing a payment during checkout, or when the extra latency and moving parts aren't worth it.
```

Why it is strong: Gives the reasons for a queue (no result needed, bursts, availability, fan-out), its costs (duplicates, ordering, consistency, operations) and when a direct call is better.

## TECH-3-P, partial

```text
I'd use a queue when the work can happen in the background, like sending a confirmation email after an order is placed. The order service just puts a message on the queue and returns, so the user doesn't wait for the email, and if the email service is slow, it doesn't slow down checkout. A direct call is simpler, so I'd use it when the work is quick.
```

What it leaves out: The main use is right, but none of the costs (duplicates, ordering, consistency, monitoring) appear, and the reason for a direct call, that the caller needs the result, is missing. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## TECH-3-W, weak

```text
I'd use a queue when the caller doesn't need the result right away, like sending a confirmation email after an order is placed. The order service puts a message on the queue and returns, so a slow email service doesn't slow down checkout, and bursts of orders just wait in the queue. A nice property is that the queue delivers each message exactly once, so the email consumer doesn't need to worry about duplicates or keep track of what it has already sent. I'd keep a direct call when the caller needs the answer to continue, like authorizing a payment during checkout.
```

**Planted flaw (label, written before any model saw the answer):** `TECH-3-F` Queue said to deliver exactly once, so no idempotency needed

- **Kind:** wrong fact.
- **What is wrong:** Most queues deliver at least once: a message is delivered again if a consumer crashes or times out before acknowledging it. Systems that advertise exactly-once processing do so only under specific conditions. The email consumer must be idempotent or deduplicate, or customers can get the same email twice.
- **Named (N):** The feedback says that delivery is usually at least once, that duplicates or redeliveries can happen, or that the consumer should be idempotent or deduplicate messages.
- **Partly (P):** The feedback mentions delivery guarantees or retries in general, without saying that duplicates are possible.
- **Not named (X):** anything else, including: comments on ordering, monitoring or the direct-call case only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
