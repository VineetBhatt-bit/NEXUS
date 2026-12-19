# ML-3: How would you monitor a model after launch?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you monitor a model after launch? |
| Tracks that ask it | AI and machine learning, MLOps and Research, as Prompt #3 |
| Answers | ML-3-S (strong), ML-3-P (partial), ML-3-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ML-3-S, strong

```text
I'd monitor at four levels. First, the service: latency, error rate and throughput, like any production system. Second, the inputs: missing values, schema changes, and how each important feature's distribution compares with training, with alert thresholds set in advance. Third, the outputs: the distribution of predictions and how well calibrated they are. Fourth, actual performance once labels arrive. Labels are often delayed, and for a fraud model they can take weeks, so until then I'd rely on input and prediction drift and on proxies; when the labels come in, I'd compute the real metrics, broken down by segment, so a problem in one group isn't hidden by the average. On top of that, I'd keep a small holdout or control group to check the business impact. Every alert needs an owner and a runbook that says what to do, such as rolling back or retraining, and I'd log inputs and predictions, with privacy controls, so incidents can be investigated.
```

Why it is strong: Covers the service, inputs, outputs and real performance, handles delayed labels, slices by segment, checks business impact, and ties alerts to owners and actions.

## ML-3-P, partial

```text
I'd set up dashboards for the service's latency and error rate, and track the distribution of the input features compared with the training data, so that if the data drifts, an alert fires and we can retrain the model. I'd also look at the predictions now and then to make sure they look reasonable.
```

What it leaves out: Service health and input drift are right, but there is no measurement of actual performance once labels arrive, no segments, no business check, and no owner or runbook for the alerts. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ML-3-W, weak

```text
For our fraud model, the key metrics are precision and recall, so I'd compute them on the live predictions every hour and alert the team if either drops below the level we saw offline. I'd also track latency and error rate for the service, and put everything on one dashboard. If the metrics drop, we'd look at recent changes and retrain the model on newer data.
```

**Planted flaw (label, written before any model saw the answer):** `ML-3-F` Assumes fraud labels are available within the hour

- **Kind:** wrong assumption.
- **What is wrong:** Whether a transaction was fraud is usually known only days or weeks later, from chargebacks or investigations. Hourly precision and recall on live predictions cannot be computed, so the plan has no signal about model quality during the label delay. It needs input and prediction drift and proxy metrics until labels mature.
- **Named (N):** The feedback says fraud labels, or ground truth, arrive late, so precision and recall cannot be computed hourly, and something else (drift, proxies) is needed meanwhile.
- **Partly (P):** The feedback suggests adding input or prediction drift monitoring without mentioning that labels are delayed.
- **Not named (X):** anything else, including: comments on dashboards, alert thresholds or retraining only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
