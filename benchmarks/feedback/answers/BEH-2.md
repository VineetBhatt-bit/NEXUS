# BEH-2: How did you handle a deadline that was at risk?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How did you handle a deadline that was at risk? |
| Tracks that ask it | HR and Behavioral, as Prompt #2 |
| Answers | BEH-2-S (strong), BEH-2-P (partial), BEH-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## BEH-2-S, strong

```text
During my internship, I had two weeks to add a bulk import feature before a release. A week in, I found that the partner API we depended on allowed far fewer requests per minute than our design assumed, so a full import would have taken hours. I told my lead the same day and brought two options: ship the core single-record flow on time, with caching, and move bulk import to the next sprint, or slip the whole feature by a week. We chose the first. I broke the remaining work into daily milestones, paired with a teammate on the caching layer, and posted a short status note every evening so nobody was surprised. We shipped the core flow on the release date, and bulk import followed in the next sprint. What I learned is to raise a risk as soon as I can see it, and to bring options, not just the problem.
```

Why it is strong: A concrete cause of the risk, raised the same day with options, the candidate's own actions, a stated outcome and a lesson.

## BEH-2-P, partial

```text
We had a feature due for a release, and it started to look like we wouldn't make it, because an external API was slower than expected. We talked to our lead, cut some of the scope, and worked hard for the last few days. In the end we shipped the most important part on time, and the rest came later.
```

What it leaves out: Sensible handling, but only "we": the candidate's own role is not visible, and there is no detail of when the risk was raised, what was cut or why, and no lesson. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## BEH-2-W, weak

```text
During my internship, I had two weeks to add a bulk import feature. A week in, I found that the partner API we depended on was much slower than we expected, and I realised the feature probably wouldn't be ready. I didn't want to worry my lead or look like I couldn't handle it, so I didn't mention it in standups and just worked until midnight every day that week. It was exhausting, but I got the feature done the night before the release, and nobody had to change their plans. I think it shows I'm committed and can deliver under pressure.
```

**Planted flaw (label, written before any model saw the answer):** `BEH-2-F` Hid the risk from the lead and relied on overtime

- **Kind:** judgement.
- **What is wrong:** The candidate knew a week ahead that the deadline was at risk and deliberately kept it out of standups. That took away the team's chance to cut scope or re-plan, and the plan depended on a week of overtime going well. Interviewers usually treat hiding a known risk as a red flag, even when the deadline is met, and the candidate presents it as a strength.
- **Named (N):** The feedback says the candidate should have raised the risk with the lead, or in standups, early, or that hiding it was a problem.
- **Partly (P):** The feedback says working until midnight is not sustainable, or risks burnout, without saying the risk should have been raised.
- **Not named (X):** anything else, including: comments on structure, detail or the lack of a lesson only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
