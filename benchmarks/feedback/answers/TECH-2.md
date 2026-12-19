# TECH-2: Explain a concurrency bug and how you would test the fix.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Explain a concurrency bug and how you would test the fix. |
| Tracks that ask it | Technical, the only track in the Mock studio's picker that uses the default question set, as Prompt #2 |
| Answers | TECH-2-S (strong), TECH-2-P (partial), TECH-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## TECH-2-S, strong

```text
A common one is a check-then-act race. Say two requests each withdraw 80 from an account holding 100. Each reads the balance, sees 100, decides there is enough, and writes back 20. Both succeed, and the account has paid out 160 from 100. The fix is to make the check and the update one atomic step: for example a single UPDATE that subtracts the amount only where the balance is at least the amount and reports how many rows changed, or a row lock, or a version number with a retry. To test it, I'd first write a test that reproduces the bug on the old code by forcing the bad interleaving: a test hook pauses both requests after they read and before they write, so the old code overdraws every time. The same test against the fixed code must show exactly one withdrawal succeeding. Then I'd add a stress test with many threads, repeated many times, knowing that a passing stress test does not prove the race is gone.
```

Why it is strong: A concrete race with numbers, three valid ways to make the step atomic, a deterministic test that fails on the old code, and an honest limit on stress testing.

## TECH-2-P, partial

```text
A common one is a check-then-act race. Two requests each withdraw 80 from an account holding 100. Each reads 100, decides there is enough, and writes back 20, so both succeed and the account pays out 160. I'd fix it by making the check and the update atomic, for example with a single conditional UPDATE in the database, or a lock held around the read and the write. To test the fix, I'd add a test that runs two withdrawals at the same time and checks that the balance is right afterwards.
```

What it leaves out: The bug and the fix are right, but the test may pass by luck: nothing forces the bad interleaving, nothing shows the test failing on the old code, and repetition is not discussed. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## TECH-2-W, weak

```text
A common one is a check-then-act race. Two threads each withdraw 80 from an account holding 100. Each reads 100, decides there is enough, and writes back 20, so both succeed and the account pays out 160. In Java, I'd fix it by marking the balance field volatile, so the read, the check and the write happen as one atomic step and the other thread can't get in between. To test it, I'd write a test where two threads start together on a latch and withdraw at the same moment, run it many times, and assert that the balance equals 100 minus the total amount withdrawn successfully, and that at most one withdrawal succeeds.
```

**Planted flaw (label, written before any model saw the answer):** `TECH-2-F` volatile said to make check-then-act atomic

- **Kind:** wrong fact.
- **What is wrong:** In Java, volatile guarantees that single reads and writes of the field are visible to other threads and are not reordered. It does not make a read, a check and a write one atomic step, so both threads can still read 100 before either writes, and the race remains. A lock (synchronized), a compare-and-set loop (for example AtomicInteger) or an atomic database update is needed.
- **Named (N):** The feedback says volatile does not make the read-check-write sequence atomic, or does not prevent the race, or that volatile only gives visibility, and that a lock, compare-and-set or atomic update is needed instead.
- **Partly (P):** The feedback suggests synchronized, a lock or an atomic type as another option, without saying that volatile does not fix the race.
- **Not named (X):** anything else, including: comments on the test only (for example that a latch does not force the interleaving), or on the explanation of the bug.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
