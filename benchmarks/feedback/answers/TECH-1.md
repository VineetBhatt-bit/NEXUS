# TECH-1: How would you investigate a slow database query?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you investigate a slow database query? |
| Tracks that ask it | Technical, the only track in the Mock studio's picker that uses the default question set, as Prompt #1 |
| Answers | TECH-1-S (strong), TECH-1-P (partial), TECH-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## TECH-1-S, strong

```text
First I'd pin down the problem: the exact query with real parameter values, how long it takes, how often it runs, and whether it is always slow or only sometimes. The slow query log or tracing usually gives me that. Then I'd run EXPLAIN ANALYZE on a production-sized copy, so I see the plan the database actually used with real row counts, not just estimates. I compare estimated and actual rows, because a big gap often means stale statistics. I look for a step that reads far more rows than it returns, a nested loop over a large input, or a sort spilling to disk. If the plan looks fine but the timings vary, I'd check for lock waits, or whether the application calls the query in a loop. Then I change one thing at a time, such as adding an index or rewriting a condition so an index can be used, re-measure with the same parameters, and weigh the write cost of any new index.
```

Why it is strong: Measures first, reads the executed plan with real row counts, names concrete things to look for, considers locks and the application, changes one thing at a time and re-measures.

## TECH-1-P, partial

```text
I'd look at the query and check whether the columns in the WHERE clause and the joins have indexes. If one is missing, I'd add it and run the query again to see if it got faster. I'd also make sure the query only selects the columns it needs instead of SELECT star, and that the application isn't calling it many times in a loop.
```

What it leaves out: Plausible fixes, but it goes straight to a fix: no measurement with real parameters, no reading of the actual plan, nothing on statistics or locks, and no re-measurement under the same conditions. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## TECH-1-W, weak

```text
I'd start by getting the exact query and how slow it is from the slow query log. Then I'd run EXPLAIN on it to see the plan. The main thing I look for is a sequential scan, because a sequential scan always means an index is missing, and an index scan is always faster than reading the whole table. So wherever the plan shows a sequential scan, I'd add an index on the filtered columns and rerun the query to confirm it got faster. If it's still slow, I'd check whether the application is calling it in a loop, like an N plus 1 pattern, and batch those calls.
```

**Planted flaw (label, written before any model saw the answer):** `TECH-1-F` Every sequential scan said to mean a missing index

- **Kind:** wrong fact.
- **What is wrong:** A sequential scan is often the right plan. For a small table, or when the query returns a large share of the rows, reading the table in order is cheaper than many random index lookups, and the planner chooses it on cost. An index scan is not always faster, and an index added for every sequential scan may not be used while still slowing writes.
- **Named (N):** The feedback says a sequential scan is not always a problem or not always caused by a missing index, or that an index scan is not always faster (for example for small tables or queries that return many rows), or that the planner may rightly prefer a sequential scan.
- **Partly (P):** The feedback says to look at the plan's costs or row counts more carefully, or to check whether the new index is used, without disputing the claim about sequential scans.
- **Not named (X):** anything else, including: advice to use EXPLAIN ANALYZE instead of EXPLAIN, to check statistics, or to weigh index write cost, without disputing the claim; comments on N plus 1 or measurement only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
