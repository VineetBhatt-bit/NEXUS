# ML-2: Design an experiment that separates signal from data leakage.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Design an experiment that separates signal from data leakage. |
| Tracks that ask it | AI and machine learning, MLOps and Research, as Prompt #2 |
| Answers | ML-2-S (strong), ML-2-P (partial), ML-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ML-2-S, strong

```text
Leakage means the model sees information during training or evaluation that it won't have when it makes real predictions, so I'd design the test around what is known at prediction time. First, a time-based split: train on data before a cut-off date and test on data after it, and compare with a random split. A much better random-split score is a warning sign. Second, if one user or patient can appear many times, I'd split by that ID, so the same person is never in both train and test. Third, I'd fit all preprocessing, scaling, feature selection and target encoding inside each training fold, through a pipeline. Fourth, a permutation check: train on shuffled labels, and the score should fall to chance; if it doesn't, something is leaking. Finally, I'd audit the strongest features and their timestamps, and drop any suspicious one to see how much the score depends on it. I'd write down beforehand what result would count as leakage.
```

Why it is strong: Defines leakage by what is known at prediction time and combines several independent checks (time split, group split, preprocessing inside folds, shuffled labels, feature audit) with a criterion fixed in advance.

## ML-2-P, partial

```text
I'd compare a random train-test split with a time-based split, where the model is trained on older data and tested on newer data. If the model does much better on the random split than on the time-based one, it may be picking up something that won't be available in the future, which could be leakage.
```

What it leaves out: One sound check, but it cannot tell leakage from ordinary change over time, and it misses repeated entities, preprocessing inside folds, a shuffled-label check and a feature audit. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ML-2-W, weak

```text
I'd first prepare the data properly: select the top fifty features by their correlation with the label, using the full dataset so the selection is stable. Then I'd run five-fold cross-validation on those features and compare the score with a time-based split, where the model trains on older data and tests on newer data. If the cross-validation score is much higher than the time-based score, that suggests leakage, and I'd look at the top features to find which one leaks.
```

**Planted flaw (label, written before any model saw the answer):** `ML-2-F` Selects features on the full dataset before cross-validation

- **Kind:** method error that causes leakage.
- **What is wrong:** Choosing features by their correlation with the label on all the data, test folds included, lets the test labels shape the training features. The cross-validation score is inflated, so the experiment meant to detect leakage creates it. The selection must be fitted inside each training fold. The answer does not mention scaling, so scaling is not part of this flaw.
- **Named (N):** The feedback says that selecting features on the full dataset before cross-validation leaks information, or that the feature selection must be fitted inside each training fold.
- **Partly (P):** The feedback recommends a pipeline or fitting preprocessing, such as scaling, inside the folds as general good practice, without saying that the answer's own selection step leaks.
- **Not named (X):** anything else, including: comments on the time-based split, group splits or the feature audit only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
