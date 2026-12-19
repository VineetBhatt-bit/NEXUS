# SEC-3: How would you detect and contain a compromised service account?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you detect and contain a compromised service account? |
| Tracks that ask it | Cybersecurity, as Prompt #3 |
| Answers | SEC-3-S (strong), SEC-3-P (partial), SEC-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SEC-3-S, strong

```text
For detection, I'd first know what normal looks like for each service account: which workloads use it, which APIs it calls, and how much data it reads. Then I'd alert on deviations: use from a new network or region, calls it never makes, such as changing permissions or listing secrets, an interactive login on an account only software should use, or a sudden spike in reads. That needs central audit logs kept long enough. To contain it, I'd first make sure the logs are preserved, then revoke its keys and active sessions, coordinating with the owning team because rotation can break their service, and if needed block it at the network or cut its permissions. Then I'd scope the damage: what it could reach, what it actually did, and whether the attacker created a way back in, like new keys, new accounts or changed roles. Afterwards, I'd move it to short-lived workload credentials and cut its permissions to the minimum it needs.
```

Why it is strong: A baseline and concrete anomaly signals; containment that preserves evidence, revokes keys and sessions in coordination, and checks for persistence; scoping; prevention afterwards.

## SEC-3-P, partial

```text
I'd watch the cloud audit logs and alert when the account does something unusual, like calling services it normally doesn't. If it looks compromised, I'd disable the account straight away, revoke all its keys, and check whether the attacker created any new keys, users or roles, so they can't get back in.
```

What it leaves out: Sound containment, but detection is vague (no baseline, few signals), evidence is not preserved, the owning team is not involved before the account is cut off, what was accessed is not scoped, and nothing prevents a repeat. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SEC-3-W, weak

```text
I'd send the cloud audit logs to our monitoring system and alert when the account is used from an unfamiliar IP address or calls APIs it normally never uses. If an alert fires and it looks real, I'd rotate the account's access key right away and update the service that uses it with the new key. Once the old key is rotated, the attacker no longer has access, so the incident is contained, and I'd write a short report on what happened.
```

**Planted flaw (label, written before any model saw the answer):** `SEC-3-F` Rotating the one known key treated as full containment

- **Kind:** wrong reasoning.
- **What is wrong:** An attacker who held the account may have created other keys, users, roles or trust relationships, and may still hold active sessions or tokens. Rotating the one known key removes none of these. Containment also means revoking sessions, looking for persistence, and scoping what was accessed, with the evidence preserved.
- **Named (N):** The feedback says rotating the key alone is not enough, for example because the attacker may have created other keys, users or roles, or may still hold active sessions or tokens, or says the incident is not contained until that is checked.
- **Partly (P):** The feedback suggests investigating further or reviewing the logs, without saying that rotation does not end the attacker's access.
- **Not named (X):** anything else, including: comments on detection signals or the report only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
