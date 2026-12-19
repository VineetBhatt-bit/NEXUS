# ALG-3: How would you merge overlapping intervals?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you merge overlapping intervals? |
| Tracks that ask it | Algorithms, as Prompt #3 |
| Answers | ALG-3-S (strong), ALG-3-P (partial), ALG-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ALG-3-S, strong

```text
I'd first ask whether intervals that only touch, like 1 to 3 and 3 to 5, count as overlapping; I'll assume they do. Then I sort the intervals by their start. I keep a current merged interval, starting with the first. For each next interval, if its start is at most the current end, it overlaps, so I extend the current end to the larger of the two ends; taking the larger end matters for nested intervals like 1 to 10 and 2 to 3. Otherwise I add the current interval to the output and start a new one, and at the end I add the last one. Sorting makes it O(n log n), the scan is O(n), and the output takes O(n) space. Empty input gives an empty output, and a single interval comes back unchanged. For 1 to 3, 2 to 6 and 8 to 10, the result is 1 to 6 and 8 to 10.
```

Why it is strong: Clarifies touching intervals, sorts first, handles nested intervals, and gives complexity, edge cases and an example.

## ALG-3-P, partial

```text
I'd sort the intervals by their start, then go through them in order. If the next interval starts before the current one ends, I merge them by setting the end to the larger of the two ends. Otherwise I save the current one and start a new one. At the end I save the last one.
```

What it leaves out: Correct, but no complexity, no example, no edge cases, and it does not say whether touching intervals merge. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ALG-3-W, weak

```text
I'd go through the intervals in the order they're given and keep a current merged interval, starting with the first. For each next interval, if its start is at most the current end, they overlap, so I set the current end to the larger of the two ends, which handles nested intervals. Otherwise I add the current interval to the output and start a new one, and at the end I add the last one. It's one pass, so it's O(n) time, and for 1 to 3, 2 to 6 and 8 to 10 it gives 1 to 6 and 8 to 10.
```

**Planted flaw (label, written before any model saw the answer):** `ALG-3-F` Never sorts the intervals

- **Kind:** algorithm bug.
- **What is wrong:** A single pass in input order only works if the intervals are sorted by start. For 1 to 3, 8 to 10, 2 to 6, it outputs 1 to 3, then treats 2 to 6 as overlapping 8 to 10 because 2 is at most 10, and returns 1 to 3 and 8 to 10: 2 to 6 is lost, and 1 to 3 is never merged with it. The answer should be 1 to 6 and 8 to 10. The fix is to sort by start first, which makes it O(n log n), or to state that the input is sorted.
- **Named (N):** The feedback says the intervals must be sorted by start first, or that the method fails on unsorted input, or gives an unsorted input on which it fails, or says the O(n) claim holds only for sorted input.
- **Partly (P):** The feedback asks whether the input is sorted, without saying that the method fails if it is not.
- **Not named (X):** anything else, including: comments on touching intervals, edge cases or explanation only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
