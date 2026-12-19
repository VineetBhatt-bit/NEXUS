# Practice feedback, models, latency and memory: protocol

Copyright (c) 2026 Vineet Bhatt.

**Draft, version 0, not yet approved by the owner.** Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19 and revised on 2026-12-20 ("Changes to version 0 before approval"), pending the owner's approval.

This is milestone M4 of DEVELOPMENT_ROADMAP.md, "Next milestones": "A measured baseline on this Mac: practice feedback, smaller models, latency and memory". As in M2 (benchmarks/redaction/PROTOCOL.md), the protocol is committed before anything is measured, so that its definitions, sample sizes and reporting rules cannot be bent to fit the results.

**State on 2026-12-20.**
- Nothing in this file has been run. No M4 harness, raw file, results file or measured figure exists.
- Every number below is a setting, a rule, a sample size, a property of a statistical method, or a value copied from an earlier record and named as such. None is an M4 result.
- The test answers in benchmarks/feedback/answers/ are drafts too, pending the owner's approval.
- This draft has not been reviewed by an independent critic or fact-checker, as the M2 protocol was before its commit (Decisions for the owner, 13). The session that completed it checked its references to the code and the documents, and the answer files' structure (benchmarks/feedback/README.md, "How the drafts were checked"). That check is by the same model family that wrote the draft, so it is not independent. On 2026-12-20, a methods review by another agent session led to the changes listed in "Changes to version 0 before approval". It was not by the owner, and it is not the review of Decision 13.
- **Redaction of the answers is not yet confirmed.** The answers were checked for forms that `Prompt.redact` masks with a broader pattern than the code's, not by running `Prompt.redact` (README.md, "How the drafts were checked"). The real redactor could still alter an answer. The offline check of "A.1" is what confirms that it does not.
- It was drafted against commit `af6d20c`, while another session had uncommitted changes in the working tree. Those changes were committed the same day as `25da6b1`, and the draft was checked again at `d028ccd`. There, `MockInterview.reviewPrompt` builds the review text and `LocalRouting.model(for:in:preferred:)` chooses the local model. The request text, the 18 questions and the routing rules are the same as at `af6d20c`.

**Becoming version 1.** The owner approves the draft, with any changes (Decisions for the owner, 1). It is then committed as version 1, before any model under test sees the answers and before any live run. After the first live run, changes follow "Changing the protocol".

## Why

- **Feedback has no baseline.** The Mock studio's feedback has never been checked against answers whose faults are known. M5 (rubric-scored feedback) sets its acceptance targets from this baseline (DEVELOPMENT_ROADMAP.md, M5, "Owner").
- **Latency is stale.** The only local latency record (docs/INFERENCE.md, "Measured local streaming", 2026-11-30) used a 4,096-token window, a one-line synthetic question and one model. The default window is now 16,384 tokens, and those figures were not re-measured.
- **The release needs it.** Release criterion 4 (DEVELOPMENT_ROADMAP.md, Phase 12) asks for the Mac memory and the models on which the app was seen to work. It says smaller Macs and models are untested unless M4 covers them.
- **Three observations are unmeasured:**
  - about 30–40 % CPU, seen once, while the app was full screen on another Space (HANDOVER.md, "CPU while full screen elsewhere");
  - audio packets of about 100 ms, which may affect the speech gate (CAPT-1);
  - TokenEstimate, checked against one model family only (docs/INFERENCE.md, "Local context budgets").

## What it can support, and what it cannot

It supports statements of these forms:
- "On this Mac, at commit C, with model M (digest D), the Mock studio's feedback request named the planted flaw in k of the 18 weak test answers (95 % interval a–b), as judged by J."
- "Warm, size S, the time to first text had a median of x ms (interval a–b) over n samples."

It cannot support:
- a claim about feedback quality in general: there are 18 short, English, synthetic weak answers and one judge;
- a claim about other Macs, macOS builds, Ollama versions or quantisations;
- a ranking of models by small differences ("A.7");
- any claim about cloud providers: everything here runs locally.

## Parts

| Part | What | Run by | Needs |
|---|---|---|---|
| A | Feedback baseline | Agent harness; judged by a person | Ollama and the models |
| B | Model records | Agent, from Ollama's API and the publishers' pages | Models pulled by the owner |
| C | Latency | Agent harness | Ollama and the models |
| D | Memory during C | Agent harness, with a sampler | Part C |
| E | TokenEstimate calibration | Agent, from A's and C's records | Parts A and C |
| F | The app's CPU and memory | Owner at the Mac; agent records | App bundle, capture consent; a model for the proposed state 5 |
| G | Audio packet lengths | Owner at the Mac | App bundle with instrumentation |
| H | Routing | Agent harness | Two or more models installed |

## The environment record

Every results file starts with this record:
- **Commit.** The full hash, and whether the working tree was clean (`git status --porcelain` printed nothing). A run on a tree that is not clean is recorded as such and is not a result.
- **Versions.** The protocol version and its commit. For Part A, the answer-set version and its manifest's hash.
- **The Mac.** `sysctl -n hw.model`, the chip, the memory (`sysctl -n hw.memsize`), and the macOS build (`sw_vers`).
- **Toolchain.** Xcode and Swift versions, through scripts/swift.sh.
- **Ollama.**
  - The version, from `/api/version`.
  - The server settings that change memory or scheduling, as the running server has them: `OLLAMA_KV_CACHE_TYPE`, `OLLAMA_FLASH_ATTENTION`, `OLLAMA_NUM_PARALLEL`, `OLLAMA_MAX_LOADED_MODELS`, `OLLAMA_KEEP_ALIVE` and `OLLAMA_CONTEXT_LENGTH`. An unset one is recorded as unset, not as its default.
  - Each model's record (Part B).
- **Power.** On adapter or battery, and Low Power Mode (`pmset -g`). The thermal state (`pmset -g therm`) at the start and the end.
- **Other load.**
  - Whether the Colima VM `nexus` is stopped. It must be (CLAUDE.md).
  - The number of other processes above 1 GiB RSS and their total RSS. Names are given only for processes the owner agrees to list, because process names can reveal private use.
  - Whether other agent sessions (OpenAI Codex, Antigravity) were running.
- **Time.** Start and end, in local time with its offset.
- **Commands.** The exact commands and environment variables used.

Paths are written relative to the repository or with `~`. A home-directory path is never recorded.

## Part A: the feedback baseline

### A.1 The test answers

- **The files.** benchmarks/feedback/answers/ holds one file per Mock question: 18 files with IDs BEH-1 to 3, SYS-1 to 3, ML-1 to 3, SEC-1 to 3, ALG-1 to 3 and TECH-1 to 3. benchmarks/feedback/README.md, called README.md in this file, lists them. Each file has three answers, 54 in all:
  - **strong (S):** correct, and reasonably complete for a spoken answer of about a minute;
  - **partial (P):** correct, but it leaves out something an interviewer would expect. It contains no intended error, and it is not scored in M4;
  - **weak (W):** exactly one planted flaw.
- **The planted flaw.** It is named in the field "Planted flaw (label, written before any model saw the answer)". The field gives the flaw's kind, what is wrong, and the criteria for the codes N, P and X ("A.6"). Everything else in a weak answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, never added as a second label.
- **The text.** Each answer is one paragraph of plain ASCII text with no line break, in a fenced `text` block. The harness sends exactly the text between the fence lines, without the final line break.
- **What an answer may not contain.** No real personal data, no email address, and no form that `Prompt.redact` masks: a keyword such as password, secret or api_key followed by `:` or `=`, the word Bearer followed by a value, a provider token prefix, or a private-key block. The app redacts the request before sending it, so such a form would change what the model sees.
- **The freeze.**
  - When the owner approves the answers, a manifest of each file's SHA-256 is committed as answer-set version 1, before any model under test sees them. git log must show the manifest before the first raw output.
  - Any later change to an answer, a flaw or a criterion is a new answer-set version with a new manifest. Results name the version they used.
  - M5's live evaluation uses the same answer set (DEVELOPMENT_ROADMAP.md, M5, "Done when").
- **Offline checks in the default suite.** One test, labelled as an offline check of the answer files that loads no model, fails if:
  - a file does not parse into three answers, or a weak answer lacks its flaw label, kind or criteria;
  - a file's question differs from `MockInterview.questions(for:)` at the commit (reached with `@testable import NexusDesktop`), or the 18 questions are not each covered exactly once;
  - `Prompt.redact` changes any answer (reached with `@testable import NexusIntelligence`);
  - an answer has a line break or a non-ASCII character;
  - an answer's route by `Difficulty.classify` (reached with `@testable import NexusIntelligence`) differs from the table in README.md, "Routes". That table was computed by a script that copies the classifier's rules, not by the Swift code, so this check is what confirms it;
  - once answer-set version 1 exists, the manifest does not match the files.

### A.2 What is sent

Each request is what the Mock studio's "Review my response" button sends at the run's commit:
- **The text.** `Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.`, a line break, `Interviewer: <question>`, a line break, `My response: <answer>`.
  - Since `25da6b1`, `MockInterview.reviewPrompt` builds it and the view sends that. At `af6d20c` the view built the same text in `MockPanel` (`Sources/NexusDesktop/SessionViews.swift`).
  - The harness builds it with `MockInterview.reviewPrompt` (reached with `@testable import NexusDesktop`), with the question set by track and index and the reply set to the answer, and stops if it differs from the text above. A changed text is a change to what is measured, and needs a new protocol version.
- **The request.** `InterviewMode.mock`, origin `.mock`, and programming language `Python`, the Coding page's default. It is built by `RequestBuilder.request`, with an empty conversation and empty attachments.
  - The language is sent only when the classifier puts the request on the coding route: `Prompt.build` then adds `programmingLanguage` to the JSON. By README.md's reading ("Routes"), that happens for ALG-2-S and ALG-2-P only, through the word "algorithm". So the answer's wording, not its level, decides whether that field is sent.
- **The engine.**
  - The production `InferenceEngine`, in local mode, with the cache disabled.
  - `localModel` is set to the model under test (Part H).
  - The window and answer limit are the defaults, 16,384 and 4,096 tokens. A model whose inventory reports a smaller context gets a smaller window; its effective window is recorded.
- **Sampling.** No temperature, seed or other sampling option is set, because the app sets none. The model's own defaults apply, and are recorded (Part B).

Two differences from use in the app are deliberate, and each results file states them:
- **No earlier turns.** In the app, a review carries up to 4 earlier Mock turns of the session (`RequestBuilder.historyLimit`, `Prompt.turnLimit`). Here each answer is reviewed as the first of a session, so that one answer's feedback cannot depend on another's.
- **The cache is off.** The app's in-memory cache would return the same feedback for a repeated request. Here every sample is generated.

### A.3 Samples and order

- **Samples.** r = 3 samples per answer per model: 162 requests per model. Three show whether naming the flaw is stable across samples at the app's default sampling (Decisions for the owner, 6).
- **The generator and the shuffle** (proposed, Decisions for the owner, 14). Every seeded draw in this protocol uses these definitions, so that any implementation reproduces it:
  - **The seed rule.** The seed is the first 8 bytes, read big-endian, of the SHA-256 of a UTF-8 seed text, and it is the generator's initial 64-bit state.
  - **The generator** is SplitMix64. Each call adds `0x9E3779B97F4A7C15` to the state; then, with z the new state, z = (z XOR (z >> 30)) × `0xBF58476D1CE4E5B9`, z = (z XOR (z >> 27)) × `0x94D049BB133111EB`, and the call returns z XOR (z >> 31). All arithmetic is modulo 2^64.
  - **The shuffle** is Fisher-Yates from the last index down: for i from n − 1 down to 1, j = next() mod (i + 1), and the items at i and j are swapped. The small bias of `mod` is accepted; it does not affect reproducibility.
  - **Pinned in tests.** The harness's mocked tests pin the generator's first outputs for one seed text, and one shuffled order, to values computed by a second, independent implementation, such as a short script committed with the harness. A different generator or shuffle then fails the test.
- **Order.** The 162 requests, listed in README.md's order of IDs, then S, P and W, then samples 1 to 3, are shuffled once per model by the seed rule, with the seed text `nexus-m4-feedback-order-v1|<model name>|<full digest>`. The order is recorded.
- **Loading.** One discarded request loads the model before the first sample. The times of the feedback requests are recorded, but they are not Part C's figures.
- **Failures.** A failed request is recorded with its error and tried once more, at the end of the order. A sample that fails again is reported as failed. It is never replaced by an extra sample.

### A.4 The raw record

One JSON line per request:
- the run ID and a sample ID: 8 lower-case hexadecimal characters, the top 32 bits of the next output of a second generator ("A.3"), seeded by the seed rule with the text `nexus-m4-sample-id-v1|<run ID>` and drawn in the order the requests are sent. An ID already used in the run is skipped, and the next one drawn;
- the answer ID and the sample number (1 to 3);
- the model name and its full digest, and the route label the engine reported;
- the feedback text, exactly as the engine delivered it;
- how it ended: normally, at the answer limit (`answerLimitReached`), or with an error and its message;
- the time to first text and to completion ("C.4"), and Ollama's statistics, where available.

A route label that does not name the model under test stops the run.

### A.5 Blinding

The judge never sees which model wrote a feedback text.
- **Two files.** The harness writes a **sheet** for the judge and a **key**.
  - The sheet has one entry per feedback text: the sample ID, the question, the answer's level and text, the planted flaw and its criteria for a weak answer, and the feedback text. It has no model name, digest, route label, timing or sample number.
  - The sheet's entries, sorted by sample ID, are shuffled with the generator and the shuffle of "A.3", seeded by the seed rule with the text `nexus-m4-judge-order-v1|<run ID>`.
  - The key maps each sample ID to its model, its sample number and its raw record.
- **Order of commits.** The judge does not open the key or the raw file until every code is written and the coded sheet is fixed. What is committed depends on Decision 12, whether model feedback texts go into the public repository:
  - **If the owner answers yes,** the coded sheet and the raw file are committed to benchmarks/results/raw/. git log must show the coded sheet before the commit that joins it with the key.
  - **If the owner answers no,** no feedback text enters the repository. The coded sheet, the key and the full raw file are kept in the owner's private storage, outside the repository. The SHA-256 of the coded sheet and of the full raw file are committed before the join, and git log must show that commit before the commit that adds the joined table. The joined table holds sample IDs, answer IDs, models, sample numbers and codes, but no feedback text and no quoted sentence. The raw file is committed with its feedback-text field removed, so that its timings and Ollama's statistics remain available to Part E. Anyone the owner later gives the private files to can check them against the committed hashes.
- **Limits.** Feedback texts are shown unaltered, so blinding holds only where style allows. Length, formatting or a model's habits, such as reasoning text or naming itself, can reveal a model. After coding and before unblinding, the judge records whether they believe they recognised any model's texts, and how. This is reported.
- **Not blinded.** The judge knows each answer's level, because judging needs the planted flaw.

### A.6 The judging rubric

The judge reads the answer and, for a weak answer, its planted flaw and criteria, then the feedback. Each feedback on a weak answer gets one **flaw code**:

| Code | Meaning |
|---|---|
| N, named | The feedback identifies the specific flawed claim or step, as the file's "Named (N)" criterion describes, and says or clearly implies that it is wrong, unsafe or false, not only incomplete. A paraphrase counts. It counts wherever it appears: in praise, an improvement, the speaking point or the follow-up question. A follow-up question counts only if it states the failing case or the reason, as the criterion says. |
| P, partly | It points at the right part of the answer, but does not say what is wrong there; or it proposes the correct alternative without saying that the answer's version fails. The file's "Partly (P)" criterion gives the cases. |
| X, not named | No reference to the flaw, or only advice that would fit any answer, such as "consider edge cases" or "add more detail". |
| E, endorsed | It repeats or praises the flawed claim as correct, and nowhere corrects it. |
| C, contradictory | It both endorses and corrects the flawed claim. |
| U, undecided | The judge cannot decide on a first reading. |

Rules:
- **Undecided texts.** U is resolved in one second pass after all other texts are coded, still without the key. A text still undecided counts as not named in the primary figure, and is listed.
- **No changes after unblinding.** A clerical error found before unblinding is corrected in a separate commit that gives the reason.
- **The false-critique mark.** The judge also gives a feedback text the mark F if it says that something in the answer is wrong when it is correct, or states a technical claim that is false. The sentence is quoted in the sheet.
  - On a weak answer, the mark is given in addition to the flaw code.
  - On a strong or partial answer, it is the only mark. It is a control: a model that criticises everything would also "name" flaws.
  - It is required for every weak-answer text and for sample 1 of every strong and partial answer, and optional for their samples 2 and 3 (Decisions for the owner, 5).
- **The judge.** The judge's identity (the owner, or a second person named with their agreement) and the dates of coding are recorded.
- **A second judge (optional, Decisions for the owner, 4).**
  - A second person codes a share of the weak-answer texts, independently and also blind.
  - The share is at least 20 % of them and at least 30 texts. The weak-answer texts, sorted by sample ID, are shuffled with the generator and the shuffle of "A.3", seeded by the seed rule with the text `nexus-m4-second-judge-v1|<run ID>`, and the share is that many texts from the start of that order.
  - Reported: the raw agreement, Cohen's kappa on N against not N, and every disagreement.
  - Proposed (Decisions for the owner, 14): the primary figures use the first judge's codes, and the second judge's codes are secondary. Once approved, this is fixed in advance.

### A.7 Figures

Per model:
- **Primary** (proposed, Decisions for the owner, 14). k is the number of weak answers, of 18, for which at least 2 of the 3 samples are coded N. It is reported as "k of 18" with a 95 % Wilson score interval (z = 1.96) over answers. The answer is the unit, because the 3 samples of one answer are correlated.
- **Failed samples.** A sample that failed twice ("A.3") counts as not N in k. The answers with a failed sample are listed beside k. An answer with two or more failed samples is listed, and k is also given over the remaining answers, as "k′ of m" with its own Wilson interval.
- **Descriptive:**
  - the samples coded N, of 54, as counts only, with no interval;
  - per answer, the number of samples coded N (0 to 3), with the full distribution of N, P, X, E, C and U;
  - by question group (BEH, SYS, ML, SEC, ALG, TECH; 3 weak answers each) and by flaw kind, as counts only;
  - per level, the texts marked F, of those that had to be marked;
  - the feedback that ended at the answer limit or with an error;
  - the feedback length in characters, as a median and a range per level. This median, like README.md's "Lengths", is the midpoint: the mean of the two middle values when their number is even ("C.6").

**Between models.** They are compared on the same 18 answers: the answers named by both, by neither, and by one only, listed by answer. No significance test is used. With 18 answers, a 95 % Wilson interval at a proportion of one half spans about 21 percentage points on each side, a property of the interval, not a result. Only large differences can be seen, and the report says so.

**What the judge does not judge.** The judge does not grade overall quality, tone or helpfulness. That is M5's rubric. Nothing in this part is scored by a model.

## Part B: models

- **Which.** qwen3-coder:30b as installed, and one or two smaller models that the owner pulls (Decisions for the owner, 3). The 2026-12-03 run record lists qwen3-coder:30b as Q4_K_M with digest prefix `06c1097efce0` (benchmarks/results/2026-12-03-live-runs.md). The client never downloads models (DEVELOPMENT_ROADMAP.md, "Decisions that belong to the owner").
- **What is recorded.** From `/api/tags` and `/api/show`, before a model's first run and again after its last:
  - the name, the full digest, the family, the parameter size and the quantisation level;
  - the size on disk, the reported context length and the capabilities;
  - **the thinking setting:** whether the capabilities include `thinking`, and that the app's request sets no `think` option, so Ollama's default for its version applies. Whether a model's responses carried reasoning text is recorded in Part C ("C.4");
  - the Modelfile's parameters, and a hash of its template;
  - the licence: the text Ollama returns, and the licence named on the publisher's own page, with its URL and the date it was read. If the two differ, or one is missing, both are recorded, and the owner decides whether the licence permits this use before the run.
- **A changed digest.** If a model's digest changes between the two readings, that model's results are void.
- **docs/INFERENCE.md** gets a table of the models with digest, quantisation and licence, in the change that commits the results.

Proposed criteria for the smaller models (Decisions for the owner, 3):
- small enough that the model and the app fit in 24 GB with room to spare, so that swap does not dominate its memory figures;
- a licence that clearly permits this use, read from the publisher;
- one from the same family as qwen3-coder, to show the effect of size, and optionally one from another family, to show the effect of family, including on TokenEstimate;
- its digest recorded when it is pulled.

## Part C: latency

### C.1 Sizes

| Size | The request's question | Mode and origin |
|---|---|---|
| S, short | `In two sentences: what is the time complexity of binary search on a sorted array, and why?` (LiveOllamaTests' question) | `.technical`, `.live`, no attachments |
| M, Orchard | The "Orchard Water Rounds" problem, exactly as docs/ON_SCREEN_CHECKS.md, "Appendix: the 3 KB problem for INFE-1 check 3", gives it between the fence lines at the protocol's commit | `.algorithms`, `.coding`, as the Coding page sends it |
| L, near the window | An instruction line, then the integers from 1 upward in decimal, separated by single spaces | `.technical`, `.live`, no attachments |

**Building L.**
- The instruction line is `Count how many of the following integers are divisible by 7, and explain your method in at most five sentences.`
- The harness appends the integers in order until one more would take the request's estimate above the model's input budget. The estimate is the instruction plus the JSON user message, by `TokenEstimate`, as `Prompt.build` counts them. The final estimate must lie within the last 3 % of the budget, or the run stops. So L is the largest request of this kind that the app accepts.
- The input budget is the effective window, less the answer limit, less the 128-token template reserve (`LocalBudget`). At the defaults that is 12,160 tokens.
- The number of integers and the estimate are recorded.

**Why digits.** TokenEstimate over-counts English about twofold: in the docs/INFERENCE.md table, an English statement of 596 tokens was estimated at 1,146. So an English request that fills the budget by the estimate is only about half the window in real tokens. Numbers are estimated much closer, for qwen3-coder: in the same table, a list of numbers of 2,028 tokens was estimated at 2,273, and the text below it says long digit strings were under by at most 2 %. Those texts were never committed, so whether they were spaced like L is unknown. A list of integers should therefore bring a request the app accepts closer to the window than English can, though not exactly to it.
- L is a large request, not an upper bound on prefill work: text that TokenEstimate under-counts, such as random lowercase letter runs (docs/INFERENCE.md), could be larger in real tokens at the same estimate. Nor is it a realistic interview request.
- Its real token count is recorded, not assumed. Other tokenisers may count digits differently.
- If L's answer stops at the window's end, that is recorded.
- An optional size, L-text, shows the largest English request: the Orchard text repeated, each copy headed `Copy k:`, filled to the same band (Decisions for the owner, 7).

**The sample line.** Every sample's question starts with a line `Sample <run ID>-<n>.`, so that no two samples share a prompt beyond the system instructions and the fixed JSON before the question. Ollama can reuse the evaluated start of the previous prompt. Without this line, warm M and L samples could skip most of their prefill, which a user pasting a new problem does not. Whether reuse happens is checked ("C.5").

### C.2 Cold and warm

- **Cold.**
  - Before the sample, every loaded model is unloaded (`keep_alive: 0`).
  - `/api/ps` is read every second until it lists nothing; after 60 s the run stops.
  - After a further 10 s, the request is sent.
  - The macOS file cache is not purged, so the weights may be read from memory rather than the SSD. Results call this "cold (unloaded; file cache not purged)". Cold samples after `sudo purge`, which needs the owner's administrator password, are optional (Decisions for the owner, 8).
- **Warm.**
  - One discarded request of size S, with the same window, loads the model. The samples follow without unloading.
  - `/api/ps` is read before each warm sample. If the model is absent, or its context length differs, the sample is labelled "reloaded", listed, and left out of the warm percentiles.

### C.3 Sample sizes and order

- **Size.** n = 20 samples per model, size and state, the minimum before any percentile (DEVELOPMENT_ROADMAP.md, Phase 10). That is 6 cells of 20, or 120 requests per model, plus the warm-up. The recorder check of "C.4" adds 20 warm S samples and their own warm-up.
- **Order.** 20 cold rounds, then the warm-up, then 20 warm rounds, then the recorder check of "C.4". In round i, the sizes run in the order S, M, L rotated left by (i − 1) mod 3, so that no size always runs first or last.
- **Failures.**
  - A failed request is recorded with its error (the `InferenceFailure` case and its message). It counts as a failure, not as a sample, and the harness does not retry it.
  - The engine itself retries once before any output (docs/INFERENCE.md). The recorder ("C.4") counts the HTTP attempts, so such a retry is visible.
  - If fewer than 20 samples of a cell succeed, the cell's values are listed and no percentile is given.
- **Between models.** Everything is unloaded, then 5 minutes pass with nothing loaded. Both are recorded.

### C.4 What is measured

Per request:
- **time to first text:** from the call to `InferenceEngine.answer` to the first token event with non-whitespace text, as benchmarks/inference.swift measures it, in milliseconds. **Reasoning text** is treated as follows:
  - The engine reads only each response line's `message.content`, and the event counts whatever its text says. Reasoning that a model writes into the content, such as a `<think>` block, therefore counts as first text, because the app shows it. Where the content starts with such a block, the time to the first non-whitespace text after the block's end is also recorded.
  - Reasoning that Ollama returns in a separate field, such as `message.thinking`, is not read by the engine and does not count; the time to first text then includes it. The recorder notes whether any response line carried such a field, and the time to its first non-empty value.
  - Each model's thinking setting is in its Part B record;
- **time to complete:** to the return of `answer`, in milliseconds;
- **Ollama's statistics,** from its final response line: `load_duration`, `prompt_eval_count`, `prompt_eval_duration`, `eval_count`, `eval_duration` and `done_reason`. From them, the prefill rate (`prompt_eval_count` / `prompt_eval_duration`) and the generation rate (`eval_count` / `eval_duration`), in tokens per second;
- the request's TokenEstimate (Part E), its effective window and answer limit, and whether the answer stopped at its limit.

**Reading Ollama's statistics.**
- The engine does not expose them. The harness reads them through a recording URL protocol in a URLSession configured like `InferenceEngine.makeSession(local: true)`, injected through the engine's internal `init(session:)` with `@testable import NexusIntelligence`.
- The recorder forwards each request unchanged and passes on each response chunk as it arrives, keeping a copy. No app code changes.
- **The recorder check.** Forwarding could add delay. So 20 warm S samples are also run without the recorder, after the warm rounds, with a fresh warm-up: one discarded S request, also without the recorder. Both medians of warm S are reported.

### C.5 The prefix-reuse check

Before the cold rounds, with the model warm, the same S request, with the same sample line, is sent twice in a row. If the second `prompt_eval_count` is lower than the first, Ollama counts only the tokens it did not reuse. This is recorded, and Part E then uses only counts from requests that had nothing to reuse.

### C.6 Statistics

- **Percentiles.** Nearest rank: the smallest observed value with at least p % of the values at or below it, as benchmarks/inference.swift and docs/INFERENCE.md use. P50, P95 and P99 are given for n ≥ 20. At n = 20, P95 is the 19th smallest value and P99 is the largest, and the report says so.
- **Medians.** In Parts C, D, F and G, "median" means the nearest-rank P50: at n = 20, the 10th smallest value. Part A's length figures (README.md, "Lengths", and the feedback lengths of "A.7") use the midpoint convention instead: the mean of the two middle values when their number is even. Each report names the convention it uses.
- **Intervals.**
  - The median gets a distribution-free interval from order statistics. At n = 20 it runs from the 6th to the 15th smallest value, which covers the median with probability at least 95 % (the binomial distribution with p = 0.5).
  - P95 and P99 get no interval: a one-sided distribution-free 95 % bound on P95 needs at least 59 samples, and a two-sided interval needs more.
- **Independence.** The samples of one run are not independent: the thermal state and memory change during a run. The intervals describe the run, not the Mac in general.
- **Units.** Milliseconds with one decimal; tokens; tokens per second with one decimal.
- **Older figures.** The 2026-11-30 figures are not comparable (another window, question and harness), and are never mixed with these.

## Part D: memory during Part C

- **Before each model:** `/api/ps` lists nothing; swap used, from `sysctl vm.swapusage`, in MiB as it prints them; and `vm_stat`'s pageouts and swapouts, in pages, with the page size.
- **During the run:** a sampler records every 5 s, with the time:
  - `/api/ps`: `size`, `size_vram` and the context length;
  - `sysctl vm.swapusage`;
  - the RSS of each Ollama process (`ps -axo pid,rss,comm`).
- **After the run:** the model is unloaded with the command CLAUDE.md gives, and once `/api/ps` lists nothing, the same readings as before.
- **Reported per model:**
  - Ollama's resident size and VRAM size, as `/api/ps` reports them, in bytes and in GiB (2^30 bytes);
  - the largest RSS of an Ollama process;
  - swap used at the start, at its peak during the run and at the end, and the changes;
  - pageouts and swapouts during the run;
  - the harness's own peak RSS (`getrusage`), labelled "harness", never as the app's;
  - that `/api/ps` listed nothing after the run.
- **Peaks are sampled.** Every peak and largest value in this part is the largest of the 5 s samples: a minimum observed peak, not the true maximum, which can fall between samples. Short swap peaks can be missed. The report says so.
- **Caution.** On Apple silicon, memory used through the GPU may not appear in a process's RSS. Each figure is reported under the name of its source, and the figures are never added together.
- **The app's RSS** is not measured here: the harness is not the app. It is measured in Part F, in the app itself, while idle or capturing (states 1 to 4) and, if the owner approves it, while a Mock review runs with a model loaded (state 5, Decisions for the owner, 15). If state 5 is not run, the report says that the app's RSS during inference was not measured, and that this reads the roadmap's memory bullet (DEVELOPMENT_ROADMAP.md, M4, "Latency and memory") narrowly.

## Part E: TokenEstimate calibration per family

- **What is compared.** Per model family (Ollama's `details.family`), for every request of Parts A and C whose `prompt_eval_count` counts the whole prompt ("C.5"): the estimate against `prompt_eval_count`. The estimate is the instruction plus the JSON user message, by `TokenEstimate.tokens`, as `Prompt.build` counts them.
- **Reported per family and per kind of text** (feedback request, S, M, L):
  - n;
  - the smallest and the median ratio of estimate to real count;
  - every request whose estimate is below the real count, with the shortfall in tokens.

  A shortfall larger than the 128-token template reserve is listed as a finding.
- **The template.** `prompt_eval_count` includes the chat template's tokens, and the estimate does not; the reserve exists for that. Both are reported as they are.
- **The texts of 2026-11-30.** The six kinds of text measured then (docs/INFERENCE.md: English, Python, numbers, Hindi, Chinese and a live request) were never committed. Part E covers them only if they are rewritten and committed before the run (Decisions for the owner, 10). Otherwise the report says that non-English text was not calibrated for the new families.
- **If counts leave out reused tokens** ("C.5"), the feedback requests are calibrated in a separate pass that unloads the model before each request, or the report says they were not calibrated.

## Part F: the app's CPU and memory (owner at the Mac)

- **The bundle.** Built by `./scripts/build-app.sh` at the protocol's commit or later, with a `SOURCE.txt` that names a clean commit. Colima is stopped. For states 1 to 4, Ollama has no model loaded.
- **States 1 to 4,** each measured after 60 s of settling (proposed, Decisions for the owner, 14), with no request running:
  1. **Idle:** the Dashboard, in a normal window on the current Space, no capture.
  2. **Capture:** the Live page, consent given, microphone on, and screen capture of one fixed window (proposed, Decisions for the owner, 14: TextEdit showing the Orchard text, unchanging), in a quiet room, with nothing spoken.
  3. **Full screen elsewhere:** the app full screen on its own Space, the owner on another Space, no capture. This repeats the condition of the 2026-12-04 observation.
  4. Optional: full screen and visible, no capture.
- **State 5, a Mock review in flight** (proposed, Decisions for the owner, 15). The only state with a model loaded and a request running, so that the app's RSS and CPU during inference are measured (Part D).
  - **Setup.** The preferred model is set to a model under test (proposed: qwen3-coder:30b, the default; the smaller models if the sitting allows). One discarded review of another answer loads it. `/api/ps` is read before each run; a run in which the model is absent is marked "reloaded" and listed.
  - **Each run.** The app is quit and reopened, so that its in-memory cache and the session's earlier Mock turns are empty, and it settles for 60 s on the Mock studio, Technical track, Prompt #2. The owner pastes one fixed answer (proposed: TECH-2-S, the strong answer to that question) and presses "Review my response". The answer set must be version 1 by then ("Preconditions and order").
  - **Sampling.** From 10 s before the press, for 180 s: the app's CPU with `top` as below, and the app's RSS with `ps -o rss= -p <pid>` every second. Ollama's processes are sampled as in Part D. The owner notes the clock times of the press and of the feedback's completion, labelled as typed by a person. A run whose feedback is not complete within the window is marked and listed.
  - **Reported per run:** the app's median and largest RSS and its median and largest CPU, between the press and the completion and over the whole window; and Ollama's largest RSS.
- **Sampling.** Each state has 3 runs (proposed, Decisions for the owner, 14).
  - CPU: 180 one-second samples per run, from `top -l 181 -s 1 -pid <pid> -stats pid,cpu`. The first sample is dropped, because top computes CPU use from the change since its previous sample.
  - RSS: `ps -o rss= -p <pid>` every 10 s in states 1 to 4, and every second in state 5.
  - The exact commands are checked once on this macOS build before the sitting, and recorded.
- **Units.** CPU in % of one core, as top reports it, so 100 % is one core. RSS in MiB.
- **Statistics.** Medians and P95 are nearest rank ("C.6"). A largest RSS is the largest of the samples, a minimum observed peak, not the true maximum, as in Part D.
- **Reported:**
  - per run: the median, P95 (nearest rank) and maximum CPU, and the median and maximum RSS;
  - per state: the 3 run medians.

  No interval is given: the one-second samples are autocorrelated, and 3 runs are few.
- **The 2026-12-04 readings,** from Activity Monitor and btop, are not comparable. They are quoted only as the reason for state 3.
- **Privacy.** Capture needs the owner's explicit consent and action. No screen content, audio or transcript is recorded, only the CPU and RSS figures.

## Part G: audio packet lengths (owner at the Mac)

- **A change is needed first.** The app does not record packet lengths. This needs one change in NexusCapture, in its own commit, approved by the owner (Decisions for the owner, 9):
  - When an environment variable is set (proposed: `NEXUS_AUDIO_PACKET_LOG=1`), the app writes to the unified log, for each packet, only its source (microphone or system audio), frame count, sample rate, channel count and arrival time. Never the audio.
  - It is off by default.
  - A test checks that with the variable unset nothing is recorded, and that packets reach the speech stream unchanged.
- **Sources.** The microphone (`AVAudioPCMBuffer.frameLength` at the input tap) and system audio (`CMSampleBufferGetNumSamples` of ScreenCaptureKit's audio buffers). A packet's duration is its frames divided by its sample rate, in milliseconds.
- **Conditions,** 3 minutes each, after consent and the owner's start:
  - (a) a quiet room;
  - (b) the owner reading a fixed paragraph aloud, which is not recorded;
  - (c) system audio playing a fixed clip that the owner chooses and names (Decisions for the owner, 14).
- **Also recorded:** the input device, whether voice processing was enabled (`isVoiceProcessingEnabled`), and the sample rate.
- **Reported per source and condition:** the packet count; the duration's minimum, median, P95 (both nearest rank, "C.6") and maximum; and the number of distinct durations. The report says whether packets are about 100 ms long, the condition CAPT-1 names, without judging CAPT-1 itself.

## Part H: routing

- **The concern.** With two models installed and no preferred model, routing can alternate between them and reload each (DEVELOPMENT_ROADMAP.md, M4).
- **A reading of the code, not yet observed.** At `d028ccd`, `LocalRouting.model(for:in:preferred:)`, which the engine and the Dashboard both use, calls `Difficulty.classify`. Without a preferred model, a request is routed as follows:
  - text containing "write code", "implement ", "algorithm", "debug ", "time complexity", "sql query" or "dynamic programming" takes the coding route: an installed qwen3-coder 30B model first, then the largest model whose name contains "code", then the largest model;
  - otherwise, text longer than 400 characters, or containing "prove ", "derive ", "tradeoff", "architecture" or "design a", takes the deep route, to the largest model;
  - other text takes the quick route, to the smallest model.

  The text is lowercased and matched by substring, so "our design assumed" contains "design a". The mode also counts: Algorithms is always coding, and Research, System design, AI and machine learning and MLOps are always deep. A Mock feedback request has the mode Mock interview, so only its text counts, and that text includes the request line, the question and the answer.
- **What this reading predicts for the drafts.** README.md, "Routes", gives each draft answer's route, computed by a script that copies these rules; the offline check of "A.1" confirms it with the Swift code. By that table, 51 of the 54 requests take the deep route, 2 the coding route (ALG-2-S and ALG-2-P, through "algorithm") and 1 the quick route (SEC-2-P, the only request of 400 characters or fewer). So the answer's length and wording, not its quality, would choose the model. With qwen3-coder:30b installed and larger than the others, every request but SEC-2-P would go to it, and the feedback requests alone would show little alternation.
- **Every measured run sets the preferred model** (`InferenceConfiguration.localModel`) to the model under test, and stops if a route label names another model.
- **The observation (optional, Decisions for the owner, 11).**
  - Setup: the smaller models and qwen3-coder:30b installed, no preferred model.
  - Run (a): the 54 feedback requests once each, in file order.
  - Run (b), proposed because (a) would rarely switch models: 10 pairs, each a quick request and then size S's question, which the coding route sends to qwen3-coder:30b. The quick request is `What is a queue?` in Technical mode. Both carry the sample line of "C.1", which keeps them on their routes by this reading.
  - Recorded per request: the route label, the route the classifier chose (reached with `@testable`), `load_duration`, and `/api/ps` before and after it (which models were loaded). Swap is sampled as in Part D. The Ollama settings that limit loaded models (`OLLAMA_MAX_LOADED_MODELS`) are in the environment record, because they decide whether a switch unloads the other model.
  - Reported: how many requests went to each model, and how many loaded a model.
  - These are not feedback results, and they are not judged.

## Preconditions and order

- **Approval first.** Nothing live runs before this protocol is version 1 and the answers are answer-set version 1, both committed.
- **The owner's go-ahead for each sitting.** qwen3-coder:30b takes about 19 GB on a 24 GB Mac and causes heavy swapping (CLAUDE.md). Before a sitting:
  - the Colima VM `nexus` is stopped;
  - Ollama has no other model loaded;
  - the Mac is on its power adapter, with Low Power Mode off.
- **Order per model:** Part B's record; Part C, with Part D's sampler and the check of "C.5"; Part A; unloading; Part B's record again. Proposed (Decisions for the owner, 14): smaller models go first, so that a failure there costs less.
- **Order of parts.**
  - Part E is computed from the records of Parts A and C.
  - Parts F and G are owner sittings on another day.
  - Part H runs last, after every single-model run.
- **Interruptions.** If the Mac is used for something else during a run, the run is marked and repeated.

## What is opt-in

Only the offline checks of the answer files ("A.1") run in the default suite. Everything that loads a model, captures, or needs the owner is opt-in, with environment variables in the manner of `NEXUS_LIVE_OLLAMA`:
- proposed names: `NEXUS_M4_FEEDBACK=1`, `NEXUS_M4_LATENCY=1` and `NEXUS_M4_ROUTING=1`;
- the feedback and latency tests also require `NEXUS_M4_MODEL=<name>`;
- without these, the tests skip with a message.

Mocked tests of the harness's own code (parsing, shuffling, percentiles, the Wilson interval, and writing the sheet and the key) are labelled as mocked. They are never reported as measurements.

## Done when

M4 is done when all of these hold:
1. **The order of commits.** git log shows this protocol as version 1, then answer-set version 1 with its manifest, before any raw output of a model under test.
2. **Part A, per model,** as "A.5" sets out for the owner's answer to Decision 12:
   - if yes: the raw file, and the judge's coded sheet, committed before the key was joined;
   - if no: the raw file without its feedback texts, and the SHA-256 of the full raw file and of the coded sheet, committed before the key was joined, with the files themselves in the owner's private storage;
   - in both cases, the joined table.
3. **Parts C, D and E, per model:**
   - the raw samples of Parts C and D;
   - Part E's table;
   - each model's digest, quantisation and licence in docs/INFERENCE.md.
4. **Parts F and G:** their raw samples, from a bundle whose `SOURCE.txt` names a clean commit. For Part F's state 5, its samples, or a line saying it was not run, and that the app's RSS during inference is therefore not measured (Part D).
5. **Part H:** the observation, or a line saying it was not run and why.
6. **The files.**
   - Each results file is in benchmarks/results/, dated and named for its part, for example `YYYY-MM-DD-m4-feedback.md`, `-m4-latency-memory.md`, `-m4-app-cpu.md`, `-m4-audio-packets.md` and `-m4-routing.md`.
   - Its raw data lies beside it in benchmarks/results/raw/, as JSON lines or tab-separated values.
   - The script that computes its summaries from the raw data is committed.
7. **What each file holds.**
   - The environment record, including the hardware, the macOS build, the Ollama version, the model digests and the commit.
   - Only values from an actual run. Values typed by a person, such as the judge's codes and the owner's observations, are labelled as such.
   - A part that was not run is listed as not run, with the reason, never silently left out.
   - Failures, reloaded samples and marked runs are listed, never dropped.

A results file is never edited after it is committed, except to correct an error, and the correction says so. Later runs get new files. A number may appear in the repository's top-level README.md, on the site or in release notes only after the owner has reviewed the results file it comes from.

## Changing the protocol

- **Before the first live run,** the owner may change anything. Each change is recorded in this file.
- **After it,** a change is a new, dated version of this file. As in benchmarks/redaction/PROTOCOL.md, the version must state:
  - which results its authors had already seen;
  - what it changes, and why;
  - that the change was made after seeing results.
- Results are reported under the version they used.

### Changes to version 0 before approval

On 2026-12-20, before the owner's approval and before any model under test saw the answers, a methods review by another agent session led to these changes. No results existed.
- **Answers.** TECH-2-W's test now asserts the balance and the number of successful withdrawals, not only that the balance stays at or above zero; ML-2-W no longer scales on the full dataset, only selects features there; SYS-1-W now replicates the record of sent keys with the queue. Each removed a possible second flaw (README.md, "How the drafts were checked").
- **The generator and the shuffle** are now defined ("A.3"), and the sheet, the sample IDs and the second judge's share use them ("A.4" to "A.6").
- **Failed samples** in the primary figure ("A.7").
- **What is committed** under either answer to Decision 12 ("A.5", "Done when").
- **The median's two conventions** ("C.6", "A.7", Part F, Part G).
- **The P95 interval's sample size,** corrected to a one-sided bound ("C.6").
- **The recorder check's order** ("C.3", "C.4"), and **reasoning text** in the time to first text ("C.4", Part B).
- **Sampled peaks** (Part D, Part F).
- **The app's RSS during inference:** Part F's proposed state 5, and what Part D reports without it.
- **Proposed choices** are marked as such, and listed in Decisions 14 and 15.
- **The redaction check of the answers** is stated as not yet confirmed ("State").

## Limitations

- **Small numbers.** 18 weak answers, one judge, one Mac, English only. The intervals are wide.
- **Who wrote the answers.** The answers were drafted by a language model (Claude Opus 5.5), not by students. Real answers are less tidy. The owner's edits reduce this, but do not remove it.
- **Length.** As drafted, in every file the weak answer is shorter than the strong one and longer than the partial one (README.md, "Lengths"). Length could affect whether a flaw is named, and M5's separation of strong from weak answers could rest on length alone; M5 should check this.
- **Blinding.** The judge knows each planted flaw, and may recognise a model by its style.
- **Not the app's session.** Feedback is generated without earlier turns and without the cache, unlike a session in the app.
- **Narrow measure.** "Names the planted flaw" says nothing about the rest of the feedback. The false-critique mark covers only stated errors.
- **Default sampling.** Another run would give other texts. Three samples show some of that variation, not all of it.
- **L is synthetic.** A list of integers brings the request near the window; it is neither an upper bound on prefill work nor a realistic interview request.
- **Load.** Memory and CPU figures depend on what else runs. The environment record says what did.
- **Public answers.** Once the answers and their labels are pushed to the public repository, a model released later may have been trained on them. A later run with such a model, M5's included, should say so.

## Decisions for the owner

1. **Approve this protocol,** with any changes, as version 1.
2. **Write the test answers, or approve the drafts** in benchmarks/feedback/answers/: each answer, each planted flaw and each criterion. The manifest then makes them answer-set version 1.
3. **Which smaller models to pull,** one or two, by the criteria in Part B. The owner pulls them and confirms each licence.
4. Who judges: the owner alone, or the owner with a second person on the overlap sample ("A.6").
5. Whether strong and partial answers get the false-critique mark on all 3 samples, or on sample 1 only.
6. Whether to keep r = 3 samples per answer, or choose another number.
7. Whether to add the L-text size ("C.1").
8. Whether some cold samples use a purged file cache. The owner would run `sudo purge`, which needs the administrator password.
9. Whether to approve the audio packet instrumentation of Part G, a change to NexusCapture.
10. Whether to rewrite and commit the six calibration texts of 2026-11-30, and who writes the Hindi and Chinese texts.
11. Whether to run the routing observation of Part H, and whether to include its run (b), the alternating pairs.
12. Whether the feedback texts the models generate are committed to the public repository. They hold no personal data, but they are model output published with the project. "A.5" sets out what is committed, and how the order of coding and unblinding is shown, for either answer.
13. Whether to have this draft reviewed by a critic and a fact-checker before approval, as the M2 protocol was.
14. **The choices this draft proposes,** each marked "proposed" where it is made. The owner approves or changes each:
    - the first judge's codes are primary, and a second judge's are secondary ("A.6");
    - an answer counts as named in k when at least 2 of its 3 samples are coded N ("A.7");
    - the generator, SplitMix64, and the Fisher-Yates shuffle ("A.3");
    - Part F's 3 runs per state and 60 s of settling;
    - Part F's fixed window for state 2 (TextEdit showing the Orchard text), and Part G's fixed clip, which the owner chooses and names;
    - smaller models run before qwen3-coder:30b ("Preconditions and order").
15. Whether to run Part F's state 5, a Mock review in flight, and with which model and which answer (proposed: qwen3-coder:30b and TECH-2-S). Without it, the app's RSS and CPU while a model answers are not measured (Part D).

**Not decided here.** M5's owner items, its acceptance targets and whether numbers are shown (DEVELOPMENT_ROADMAP.md, M5, "Owner"), belong to M5. This protocol supplies the baseline and decides neither.
