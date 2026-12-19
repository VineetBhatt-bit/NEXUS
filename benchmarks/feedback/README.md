# Practice feedback baseline (milestone M4): files and status

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19 and revised on 2026-12-20, pending the owner's approval.**

This folder holds the protocol and the test answers for milestone M4 of DEVELOPMENT_ROADMAP.md, "A measured baseline on this Mac: practice feedback, smaller models, latency and memory".

## Status on 2026-12-20

- **Everything here is a draft.** The owner has approved neither the protocol nor any answer (PROTOCOL.md, "Decisions for the owner", 1 and 2).
- **Nothing has been run.** No harness, raw file, results file or measured figure exists for M4.
- **No numbers are results.** The numbers in this folder are settings, sample sizes, counts of characters in the draft texts, routes read from the code, or figures copied from earlier records and named as such.
- **Not yet frozen.** The answers are not answer-set version 1, and no manifest of their hashes exists. The folder was not committed when this was written.
- **Who has seen the answers.** Claude Code (Claude Opus 5.5) wrote them. It is not a model under test, which are local Ollama models. No record in the repository shows a model under test being given them.
- **Revised after a methods review.** On 2026-12-20, a methods review by another agent session found a second possible flaw in three weak answers and gaps in the protocol. TECH-2-W, ML-2-W and SYS-1-W were changed, and the protocol was amended (PROTOCOL.md, "Changes to version 0 before approval"). That review was not by the owner, and it is not the independent review of Decision 13.

## Files

| File | What it is |
|---|---|
| PROTOCOL.md | The pre-registered protocol, version 0: the feedback baseline (Part A), model records (B), latency (C), memory (D), TokenEstimate calibration (E), the app's CPU and memory (F), audio packet lengths (G), routing (H), what is opt-in, what "done" means, and the owner's decisions. |
| answers/BEH-1.md … answers/TECH-3.md | 18 files, one per Mock studio question, each with a strong, a partial and a weak answer. |
| README.md | This file. |

## The 18 questions

The questions are copied character for character from `MockInterview.questions(for:)` in Sources/NexusDesktop/MockInterview.swift. They were checked against commits `af6d20c` and `d028ccd`, between which the list did not change. The IDs follow the code's groups, in the code's order. "Prompt #" is the number the Mock studio shows for the first round.

| ID | Question | Tracks that ask it |
|---|---|---|
| BEH-1 | Tell me about a time you changed your mind after a disagreement. | HR, Behavioral (Prompt #1) |
| BEH-2 | How did you handle a deadline that was at risk? | HR, Behavioral (Prompt #2) |
| BEH-3 | Describe feedback that changed how you work. | HR, Behavioral (Prompt #3) |
| SYS-1 | Design a notification service that can recover from a regional outage. | System design, Cloud computing (Prompt #1) |
| SYS-2 | How would you keep a read-heavy service consistent? | System design, Cloud computing (Prompt #2) |
| SYS-3 | How would you reduce the cost of a bursty workload? | System design, Cloud computing (Prompt #3) |
| ML-1 | Your offline evaluation improved but production results fell. How would you investigate? | AI and machine learning, MLOps, Research (Prompt #1) |
| ML-2 | Design an experiment that separates signal from data leakage. | AI and machine learning, MLOps, Research (Prompt #2) |
| ML-3 | How would you monitor a model after launch? | AI and machine learning, MLOps, Research (Prompt #3) |
| SEC-1 | How would you protect credentials in a desktop app? | Cybersecurity (Prompt #1) |
| SEC-2 | Walk through a threat model for a file import feature. | Cybersecurity (Prompt #2) |
| SEC-3 | How would you detect and contain a compromised service account? | Cybersecurity (Prompt #3) |
| ALG-1 | Find the longest substring with no repeated characters. Explain your invariant. | Algorithms (Prompt #1) |
| ALG-2 | How would you detect a cycle in a directed graph? | Algorithms (Prompt #2) |
| ALG-3 | How would you merge overlapping intervals? | Algorithms (Prompt #3) |
| TECH-1 | How would you investigate a slow database query? | Technical (Prompt #1) |
| TECH-2 | Explain a concurrency bug and how you would test the fix. | Technical (Prompt #2) |
| TECH-3 | When would you choose a queue over a direct service call? | Technical (Prompt #3) |

The TECH questions are the code's default set. Of the tracks the Mock studio's picker offers, only Technical uses it; the picker leaves out Mock interview and Authorized live assistance.

## What each answer file holds

- **A header table:** the question, verbatim; the tracks that ask it; the three answer IDs.
- **Three answers,** `<ID>-S` (strong), `<ID>-P` (partial) and `<ID>-W` (weak). Each is one paragraph of plain ASCII text with no line break, in a fenced `text` block. Only the text between the fence lines is sent to a model (PROTOCOL.md, "A.2 What is sent").
- **A note under each strong and partial answer** saying why it is strong, or what it leaves out. A partial answer is correct but incomplete, has no planted flaw and is not scored in M4.
- **The planted flaw of the weak answer,** in the field "Planted flaw (label, written before any model saw the answer)", with the label `<ID>-F` and a short title, then:
  - **Kind:** the kind of flaw;
  - **What is wrong:** the flaw, why it is wrong, and the fix;
  - **Named (N), Partly (P), Not named (X):** the criteria the judge uses for the flaw codes of PROTOCOL.md, "A.6 The judging rubric".
- **One rule:** everything else in a weak answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label.

The notes and the flaw fields are for the owner and the judge. No model sees them.

## The planted flaws

| ID | Kind | Planted flaw |
|---|---|---|
| BEH-1-F | does not answer the question | Gave in to keep the peace; never changed their mind |
| BEH-2-F | judgement | Hid the risk from the lead and relied on overtime |
| BEH-3-F | judgement | Deflects the feedback onto others |
| SYS-1-F | wrong reasoning | Asynchronous replication said to lose nothing on failover |
| SYS-2-F | wrong design | Updates the cache before the database write |
| SYS-3-F | wrong cost reasoning | Reserves capacity for the peak |
| ML-1-F | wrong reasoning | A random held-out split said to guarantee production performance |
| ML-2-F | method error that causes leakage | Selects features on the full dataset before cross-validation |
| ML-3-F | wrong assumption | Assumes fraud labels are available within the hour |
| SEC-1-F | unsafe practice | Ships the decryption key inside the app |
| SEC-2-F | unsafe assumption | Treats the file extension as proof of type and safety |
| SEC-3-F | wrong reasoning | Rotating the one known key treated as full containment |
| ALG-1-F | algorithm bug | Can move the window's left edge backwards |
| ALG-2-F | algorithm bug | Any edge to a visited node called a cycle |
| ALG-3-F | algorithm bug | Never sorts the intervals |
| TECH-1-F | wrong fact | Every sequential scan said to mean a missing index |
| TECH-2-F | wrong fact | volatile said to make check-then-act atomic |
| TECH-3-F | wrong fact | Queue said to deliver exactly once, so no idempotency needed |

## How the drafts were checked

On 2026-12-19, the session that completed the drafts ran a script over the 18 files. The script is not kept; the offline check of PROTOCOL.md, "A.1", is to replace it in the default suite. It found:
- each file's question equal, character for character, to `MockInterview.questions(for:)`, and each of the 18 questions covered once;
- three answers per file under the expected headings, each one line of ASCII text with no leading or trailing space;
- in each weak answer, the label `<ID>-F` and each of the five fields once;
- the copyright line and the draft marker in every file;
- no form that `Prompt.redact` masks. This was checked with a broader pattern than the code's, not by running `Prompt.redact`: one of the keywords password, passwd, api key, secret or access token followed by `:` or `=`, the word bearer anywhere, a provider token prefix, a private-key header, or any `@`. None occurs.

The same session also read all 54 answers again for unintended errors and changed none. That reading was by the model family that wrote them, so it is not an independent review. The owner's review is the one that counts.

On 2026-12-20, after the methods review changed TECH-2-W, ML-2-W and SYS-1-W, a new script, also not kept, ran the same checks on all 18 files except the comparison of the questions with the code, which it did not repeat; no question was changed. It found the same results as above, and it recomputed the tables "Lengths" and "Routes" below. The changes:
- **TECH-2-W.** The test asserted that the balance never goes below zero. In the answer's own scenario, the lost update leaves 20, so that test would pass on the buggy code: a second flaw. It now asserts that the balance equals 100 minus the total withdrawn successfully, and that at most one withdrawal succeeds.
- **ML-2-W.** It scaled and selected features on the full dataset, two leakage steps. It now only selects features on the full dataset. The flaw's text and criteria no longer count scaling as the flaw.
- **SYS-1-W.** It did not say where the record of sent keys lives; if it stayed in the failed region, failover would resend messages, a possible second defect. It now says the record is replicated to the second region with the queue, as the strong answer does, so any remaining duplicates come from the same replication lag as the planted flaw. The flaw's text and its P and X criteria say how to code feedback about duplicates.

## Lengths

Counted from the draft texts, in characters of the answer alone:

| Level | Shortest | Median | Longest |
|---|---:|---:|---:|
| Strong | 743 | 890 | 1,067 |
| Partial | 202 | 303 | 490 |
| Weak | 362 | 506 | 679 |

The median of 18 values is the mean of the two middle values (the midpoint convention; PROTOCOL.md, "C.6", says where nearest rank is used instead). In every file, the weak answer is longer than the partial one and shorter than the strong one (PROTOCOL.md, "Limitations").

## Routes

When no preferred model is set, `Difficulty.classify` chooses a route from the request's text (PROTOCOL.md, "Part H"). A Mock feedback request's text is the request line, `Interviewer: <question>` and `My response: <answer>`, so the answer's length and wording choose the route.

This table was computed by a Python script that copies the keyword lists and the 400-character rule of `Difficulty.classify` at `d028ccd`, and recomputed the same way on 2026-12-20 after three weak answers changed. It was not computed by the Swift code, and the offline check of PROTOCOL.md, "A.1", is to confirm it. Each cell gives the answer's length and the whole request's length in characters, then the route and what decided it.

| ID | Strong | Partial | Weak |
|---|---|---|---|
| BEH-1 | 900 / 1,073, deep (over 400) | 313 / 486, deep (over 400) | 552 / 725, deep (over 400) |
| BEH-2 | 809 / 965, deep (over 400, "design a") | 299 / 455, deep (over 400) | 541 / 697, deep (over 400) |
| BEH-3 | 743 / 896, deep (over 400) | 293 / 446, deep (over 400) | 566 / 719, deep (over 400) |
| SYS-1 | 1,067 / 1,246, deep (over 400, "design a") | 320 / 499, deep (over 400, "design a") | 679 / 858, deep (over 400, "design a") |
| SYS-2 | 843 / 1,003, deep (over 400) | 290 / 450, deep (over 400) | 419 / 579, deep (over 400) |
| SYS-3 | 923 / 1,083, deep (over 400) | 305 / 465, deep (over 400) | 487 / 647, deep (over 400) |
| ML-1 | 929 / 1,126, deep (over 400) | 279 / 476, deep (over 400) | 524 / 721, deep (over 400) |
| ML-2 | 940 / 1,110, deep (over 400, "design a") | 301 / 471, deep (over 400, "design a") | 474 / 644, deep (over 400, "design a") |
| ML-3 | 956 / 1,108, deep (over 400) | 299 / 451, deep (over 400) | 362 / 514, deep (over 400) |
| SEC-1 | 806 / 966, deep (over 400) | 313 / 473, deep (over 400) | 440 / 600, deep (over 400) |
| SEC-2 | 1,022 / 1,185, deep (over 400) | 202 / 365, quick | 472 / 635, deep (over 400) |
| SEC-3 | 935 / 1,107, deep (over 400) | 305 / 477, deep (over 400) | 436 / 608, deep (over 400) |
| ALG-1 | 791 / 979, deep (over 400) | 370 / 558, deep (over 400) | 557 / 745, deep (over 400) |
| ALG-2 | 809 / 967, coding ("algorithm") | 261 / 419, coding ("algorithm") | 465 / 623, deep (over 400) |
| ALG-3 | 761 / 912, deep (over 400) | 275 / 426, deep (over 400) | 488 / 639, deep (over 400) |
| TECH-1 | 880 / 1,037, deep (over 400) | 329 / 486, deep (over 400) | 558 / 715, deep (over 400) |
| TECH-2 | 917 / 1,083, deep (over 400, "prove ") | 490 / 656, deep (over 400) | 621 / 787, deep (over 400) |
| TECH-3 | 859 / 1,025, deep (over 400) | 352 / 518, deep (over 400) | 570 / 736, deep (over 400) |

By this reading, 51 requests take the deep route, 2 the coding route and 1 the quick route. The keywords match as substrings, so BEH-2-S's "design assumed" contains "design a".

What this means for the protocol:
- **Part A is unaffected in its choice of model,** because every measured run sets the preferred model to the model under test.
- **It does change what is sent.** A request on the coding route carries `programmingLanguage` in its JSON (PROTOCOL.md, "A.2"). By this table that is ALG-2-S and ALG-2-P only.
- **Part H's run (a) would rarely switch models.** With qwen3-coder:30b installed and larger than the others, only SEC-2-P would go to another model. That is why Part H proposes run (b), the alternating pairs.

## What the owner does next

1. **Read PROTOCOL.md** and approve it, with any changes, as version 1 (Decision 1). Decisions 3 to 15 can be settled at the same time or before the run each one affects.
2. **Review each answer file** (Decision 2), or replace an answer with your own:
   - Is the strong answer correct, and reasonably complete for about a minute of speech?
   - Is the partial answer free of errors, only incomplete?
   - Does the weak answer have exactly one flaw, the labelled one? Remove any other.
   - Would you code feedback the way the N, P and X criteria say?
   - Does any wording give the flaw away, or make a weak answer easy to spot by its style alone?
3. **Freeze the answers.** A manifest of each file's SHA-256 is committed as answer-set version 1, before any model under test sees the answers (PROTOCOL.md, "A.1").
4. **Only then** the offline check, the opt-in harnesses and the first live run are written and run, each with your go-ahead for the sitting (PROTOCOL.md, "Preconditions and order").

## Not done yet

- The owner's approval of the protocol and of every answer.
- An independent review of the protocol by a critic and a fact-checker, as the M2 protocol had (Decision 13).
- The manifest, the offline check of the answer files, and the opt-in harnesses of Parts A, C, D and H. No code was written for M4.
- The choice and pull of the smaller models, and their licences (Decision 3).
- The audio packet instrumentation of Part G, which needs the owner's approval of a change to NexusCapture (Decision 9).
- The calibration texts of Part E, which were never committed (Decision 10).
