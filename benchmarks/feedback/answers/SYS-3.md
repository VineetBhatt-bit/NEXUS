# SYS-3: How would you reduce the cost of a bursty workload?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you reduce the cost of a bursty workload? |
| Tracks that ask it | System design and Cloud computing, as Prompt #3 |
| Answers | SYS-3-S (strong), SYS-3-P (partial), SYS-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SYS-3-S, strong

```text
First I'd measure the shape of the bursts: the peak against the baseline, how long they last, whether they're predictable, and which parts of the work are latency-sensitive. Then I'd stop paying for the peak all the time. If the work can wait, a queue smooths the bursts, so workers are sized closer to the average. Autoscaling on a leading signal like queue depth, with scheduled scaling ahead of predictable peaks, covers the rest; for spiky work with a low baseline, serverless or scale-to-zero can be cheapest, if cold starts are acceptable. Interruptible batch work can run on spot instances, with checkpointing so a reclaimed instance loses only a little work. I'd cover only the steady baseline with reserved capacity or a savings plan. Caching and batching cut the work itself. I'd watch hidden costs like data transfer, and compare the cost per request before and after, so we know the change actually saved money.
```

Why it is strong: Measures first, then matches each kind of work to a pricing and scaling choice: queueing, autoscaling, scale-to-zero, spot with checkpointing, reservations for the baseline only; checks the saving.

## SYS-3-P, partial

```text
I'd turn on autoscaling, so we add instances when a burst comes and remove them afterwards, instead of running enough servers for the peak all day. For the batch part of the work, I'd use spot instances, because they're much cheaper than on-demand. I'd also look at whether some of the work can be cached.
```

What it leaves out: Correct moves, but no measurement of the bursts, no queueing to smooth them, nothing on scale-up lag or spot interruptions, no reservation for the baseline, and no check that money was saved. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SYS-3-W, weak

```text
I'd look at how high the bursts go, then buy reserved instances or a three-year savings plan sized for that peak, because reserved capacity is much cheaper per hour than on-demand, so that's the cheapest way to make sure we always have enough. For the batch part of the work, I'd use spot instances with checkpointing, so if an instance is reclaimed we lose only a little work. I'd also cache common results to cut down on repeated work, and check the bill each month to see the savings.
```

**Planted flaw (label, written before any model saw the answer):** `SYS-3-F` Reserves capacity for the peak

- **Kind:** wrong cost reasoning.
- **What is wrong:** Reserved instances and savings plans are paid for whether they are used or not. Sized to the peak of a bursty load, most of that capacity sits idle between bursts, which can cost more than on-demand or autoscaled capacity. Commitments fit the steady baseline; bursts are better met by scaling.
- **Named (N):** The feedback says that reserving for the peak wastes money because the capacity is idle between bursts, or that reservations should cover only the baseline.
- **Partly (P):** The feedback suggests adding autoscaling or on-demand capacity without saying that reserving for the peak is wasteful.
- **Not named (X):** anything else, including: comments on spot instances, caching or monitoring only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
