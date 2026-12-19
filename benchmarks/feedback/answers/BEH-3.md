# BEH-3: Describe feedback that changed how you work.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Describe feedback that changed how you work. |
| Tracks that ask it | HR and Behavioral, as Prompt #3 |
| Answers | BEH-3-S (strong), BEH-3-P (partial), BEH-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## BEH-3-S, strong

```text
In my internship, a senior engineer told me my pull requests were too big to review well; one was over eight hundred lines and sat for four days. I thanked her and asked what a good size looked like, and she showed me a few examples from the team. Since then I plan a change as a series of small pull requests, each doing one thing, usually under two hundred lines, with a short description of what to check. I also write a few lines of plan before I start coding, which is what makes the splitting possible. Reviews of my work now usually come back within a day, there are fewer rounds of comments, and once a reviewer caught a design problem early because the first small piece reached them quickly. I still work this way on my own projects.
```

Why it is strong: Specific feedback with evidence, a constructive response, a concrete and lasting change, and a result the candidate can point to.

## BEH-3-P, partial

```text
During my internship, a senior engineer told me my pull requests were too large and hard to review. I agreed, and after that I started breaking my work into smaller pull requests. It made reviews go more smoothly, and the team seemed happier with my work. I still try to keep my changes small.
```

What it leaves out: The right kind of story, but vague: no detail of the feedback or of how the work changed, and no concrete result. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## BEH-3-W, weak

```text
In my internship, my manager told me that too many bugs from my code were reaching testing. To be fair, most of those weren't really my fault: the testers kept changing what they expected, and the requirements in the tickets were vague, so anyone would have had the same problem. Still, after that conversation I started asking for requirements in writing before I begin a ticket, and I keep a short checklist of the acceptance criteria while I code. Since then there have been fewer arguments about whether something is a bug, and I feel more in control of my work.
```

**Planted flaw (label, written before any model saw the answer):** `BEH-3-F` Deflects the feedback onto others

- **Kind:** judgement.
- **What is wrong:** The candidate blames the testers and the tickets for the bugs and takes no ownership of their own code or testing. The change described protects them from disputes rather than answering the feedback, and the result they report is fewer arguments, not fewer bugs.
- **Named (N):** The feedback says the candidate blames others, sounds defensive, or does not take ownership of the bugs, or that the result should be fewer bugs rather than fewer arguments because the feedback was about the bugs.
- **Partly (P):** The feedback says the result is vague or should be measured, without mentioning the blame or the lack of ownership.
- **Not named (X):** anything else, including: comments on structure or detail only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
