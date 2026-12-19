# ALG-1: Find the longest substring with no repeated characters. Explain your invariant.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Find the longest substring with no repeated characters. Explain your invariant. |
| Tracks that ask it | Algorithms, as Prompt #1 |
| Answers | ALG-1-S (strong), ALG-1-P (partial), ALG-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ALG-1-S, strong

```text
I'd use a sliding window over the string. The invariant is that the characters from left to right, inclusive, are all different. I keep a map from each character to the last index where I saw it. For each new right, if its character was last seen at an index that is still inside the window, at or after left, I move left to one past that index, which restores the invariant; left never moves backwards. Then I record the character's new index and update the best length with right minus left plus one. Each index enters and leaves the window at most once, so it's O(n) time, and the map holds at most one entry per distinct character. On abcabcbb the answer is 3, for abc, and an empty string gives 0. On a string like abba, the inside-the-window check is what stops left from jumping back.
```

Why it is strong: States the invariant, shows how each step keeps it, handles the stale-index case, and gives complexity, an example and an edge case.

## ALG-1-P, partial

```text
I'd use a sliding window with a set of the characters currently in the window. I move the right end forward one character at a time. If the new character is already in the set, I remove characters from the left end until it isn't, then add it. After each step I update the longest length I've seen. Every character is added and removed at most once, so it's linear time.
```

What it leaves out: A correct linear algorithm, but the invariant the question asks for is never stated, and there is no space bound, example or edge case. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ALG-1-W, weak

```text
I'd use a sliding window with a left pointer and a map from each character to the last index where I saw it. The invariant is that the window from left to right has no repeated characters. For each new right, if I've seen its character before, I set left to its last index plus one, which removes the duplicate. Then I store the new index for the character and update the best length with right minus left plus one. Each character is processed once, so it's O(n) time, and the map has at most one entry per distinct character. For abcabcbb, the answer is 3.
```

**Planted flaw (label, written before any model saw the answer):** `ALG-1-F` Can move the window's left edge backwards

- **Kind:** algorithm bug.
- **What is wrong:** "Seen before" includes indices to the left of the window. Setting left to the last index plus one, without taking the larger of that and the current left, can move left backwards and let a duplicate back in, breaking the stated invariant. On abba, at the final a the last index of a is 0, so left moves from 2 back to 1, the window is bba, and the answer comes out 3 instead of 2. The fix is left = max(left, last index + 1), or moving left only when the last index is at or after left.
- **Named (N):** The feedback says left can move backwards, or that the update needs the maximum with the current left or a check that the earlier index is inside the window, or says that an input such as abba gives a wrong answer.
- **Partly (P):** The feedback asks about repeated characters outside the window, or suggests testing inputs such as abba, without saying that the update is wrong.
- **Not named (X):** anything else, including: comments on complexity, explanation or examples only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
