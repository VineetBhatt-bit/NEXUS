# ML-1: Your offline evaluation improved but production results fell. How would you investigate?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Your offline evaluation improved but production results fell. How would you investigate? |
| Tracks that ask it | AI and machine learning, MLOps and Research, as Prompt #1 |
| Answers | ML-1-S (strong), ML-1-P (partial), ML-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ML-1-S, strong

```text
First I'd make sure the drop is real and caused by the model: was there a proper A/B test with a control, is the difference bigger than normal day-to-day variation, and did anything else ship at the same time? I'd also rule out logging bugs. Then I'd look for why offline and online disagree. One cause is training-serving skew, where a feature is computed differently in production; I'd log the features the model actually receives and compare their distributions with the training data. Another is leakage in the offline evaluation, a feature that uses information not available at prediction time, which inflates offline scores. A third is that the evaluation set no longer looks like current traffic, or that the offline metric doesn't track the business metric. I'd replay recent production requests through both the old and the new model and compare them by segment. If the harm is large, I'd roll back while investigating.
```

Why it is strong: Confirms the drop and its cause first, then names the main ways offline and online results part (skew, leakage, shift, metric mismatch) with a check for each, and keeps rollback open.

## ML-1-P, partial

```text
I'd check whether the production data looks different from the data we evaluated on, for example new kinds of users or seasonal changes, by comparing feature distributions. If the data has shifted, I'd retrain the model on more recent data and evaluate it again before deploying.
```

What it leaves out: Distribution shift is a real cause, but the answer never checks that the drop is real or caused by the model, and misses training-serving skew, leakage, metric mismatch and rollback. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ML-1-W, weak

```text
Our offline evaluation used a random held-out split of the data, so we know the improvement itself is real; a random split guarantees that the offline score reflects how the model will do in production. So I'd look at the production side. First I'd check the logging and the dashboards for bugs, then compare this month's traffic with last month's by segment, for example new users against returning ones, to see where the drop is concentrated. If one segment explains it, I'd collect more data for that segment and retrain.
```

**Planted flaw (label, written before any model saw the answer):** `ML-1-F` A random held-out split said to guarantee production performance

- **Kind:** wrong reasoning.
- **What is wrong:** A random split only estimates performance on data drawn the same way as the training data. It cannot reveal training-serving skew, leakage present in both splits, change over time, or a gap between the offline metric and the production metric. So the offline improvement may not be real in production, and ruling out the model side first is not justified.
- **Named (N):** The feedback says a random held-out split does not guarantee production performance, or that the offline improvement itself may be an artefact (of leakage, training-serving skew, a random rather than time-based split, or a metric mismatch) and should be questioned.
- **Partly (P):** The feedback suggests checking for training-serving skew, leakage or drift as extra steps, without disputing the claim that the offline result is guaranteed.
- **Not named (X):** anything else, including: comments on segmentation, logging, retraining or rollback only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
