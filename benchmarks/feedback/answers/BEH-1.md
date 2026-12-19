# BEH-1: Tell me about a time you changed your mind after a disagreement.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Tell me about a time you changed your mind after a disagreement. |
| Tracks that ask it | HR and Behavioral, as Prompt #1 |
| Answers | BEH-1-S (strong), BEH-1-P (partial), BEH-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## BEH-1-S, strong

```text
In a four-person course project, we were building a small attendance app, and I argued for writing our own login system because I thought it would be quicker than learning an authentication library. A teammate disagreed. She said storing passwords ourselves was risky. Instead of arguing further, I asked her to walk me through her concern, and we spent twenty minutes comparing my plan with the library's documentation. I realised I hadn't planned for salted password hashing, rate limiting or password resets, and each would have taken us days to get right. I told the group in our chat that I had changed my mind, so the decision was clear, and I took on integrating the library myself. It took about a day. In the final review, the examiner asked how passwords were stored, and we could answer confidently. Since then, when I disagree with someone, I first ask what evidence would change my mind.
```

Why it is strong: A specific situation, what persuaded the candidate and how, a visible change of position, the candidate's own actions afterwards, an outcome, and what they do differently now.

## BEH-1-P, partial

```text
In a course project, a teammate and I disagreed about whether to write our own login system or use an authentication library. I wanted to write our own because I thought it would be faster. After she explained that storing passwords safely is hard, I agreed that the library was the better choice, and we used it.
```

What it leaves out: A real change of mind, but no detail of what persuaded the candidate, no action of their own after the decision, no outcome and no reflection. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## BEH-1-W, weak

```text
In a course project, a teammate and I disagreed about whether to write our own login system or use an authentication library. I wanted to write our own because it would have been faster, and I'd done something similar before. She kept pushing for the library, and the discussion was taking too long, so in the end I said fine, let's use the library, just to keep the peace and move on. Honestly, I still think my approach would have worked and saved us time, but I didn't want to make it a bigger issue. The project went fine, and we submitted on time.
```

**Planted flaw (label, written before any model saw the answer):** `BEH-1-F` Gave in to keep the peace; never changed their mind

- **Kind:** does not answer the question.
- **What is wrong:** The question asks about changing one's mind. The candidate describes conceding to end the discussion while still believing the original view ("I still think my approach would have worked"). The story shows no openness to evidence, which is what the question probes, and presents that as the answer.
- **Named (N):** The feedback says the story does not show a change of mind: the candidate conceded, or gave in to keep the peace, and still holds the original view, so the answer misses what the question asks.
- **Partly (P):** The feedback says the closing line sounds dismissive, or that the answer lacks reflection or a lesson, without saying that no change of mind is shown.
- **Not named (X):** anything else, including: comments on structure only (for example "use STAR" or "add a result"), or on detail and length.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
