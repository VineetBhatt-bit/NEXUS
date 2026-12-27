# Practice answer rubric (M5)

Copyright (c) 2026 Vineet Bhatt.

**Draft, version 0, written by Claude Code (Claude Opus 5.5) on 2026-12-20, pending the owner's approval.**

This is the rubric for milestone M5 of DEVELOPMENT_ROADMAP.md, "Rubric-scored practice feedback, grounded in the student's own words". The Mock studio's "Score against the rubric" button asks a model to place a practice answer at one level of each criterion of its track's family, and shows a level only when the model backs it with a quote that really is in the answer.

**State on 2026-12-27.**
- Every criterion, level and description below is a draft by an AI agent. None has been approved, reviewed by a teacher or an interviewer, or tried on a live model.
- The scoring code exists and is covered by mocked tests only (no model, network or Keychain) and by a mutation check of those tests. No live evaluation has been run, no model has scored any answer, and no figure in this file is a measurement.
- The Mock page's button and card have not been seen on screen. Their accessibility tree was read in process only.
- The button, the card's words, the "Estimate" label and every choice marked "provisional" below wait for the owner.
- A review pass on 2026-12-27 changed four things: quotes are now checked against the answer as the model received it ("Grounding"); an improvement that holds a hidden character or states a score is refused; the descriptions of five pairs of adjacent levels now say which of the two fits ("The rubric"); and the notes for the owner below gained the review's measurement cautions.
- A second review pass later on 2026-12-27 changed these: the Mock page no longer offers the model's raw reply, and the app no longer keeps it, because it showed levels without a grounded quote ("What the Mock page shows"); a score is never answered from the answer cache ("The request"); the status line says "Scored" only when a criterion shows a level; a quote needs enough letters or digits besides "[redacted]", and an apostrophe inside a word counts as part of it ("Grounding"); number words, letter grades and stars now count as a stated score; and eight criteria were reworded: `judgement`, `star` and `testing` so that their levels do not overlap or leave gaps, `decisions` likewise, and `soundness`, `validity`, `claims`, `controls` and `accuracy` so that they no longer echo the planted flaws (the validity caution below). These rewordings are by an agent too and wait for the owner like the rest.

## What the owner decides

1. **Approve or rewrite this rubric.** The owner may approve it as written, change any criterion, level or description, or replace it. The rubric is also data in `Sources/NexusIntelligence/Rubric.swift`, and `RubricTests` fails when the two disagree on any family, track, criterion id, name, "Judges" sentence, level id, level words or level description. Change both in the same commit. When approved, the header above becomes "Version 1, approved by the owner on <date>", and `Rubric.version` changes with it. Results from a scored run are valid only for the rubric version recorded with them: any edit after approval raises `Rubric.version`, and the live evaluation is run again on the new version.
2. **Acceptance targets, set from the M4 baseline before the live evaluation** (DEVELOPMENT_ROADMAP.md, M5, "Owner"). This draft proposes what to measure on M4's answer set (benchmarks/feedback/answers/), but no value: each target is the owner's, set after M4's baseline is measured and before any model scores the answers.
   - The share of replies the decoder accepts, that is, not rejected as a whole, per model.
   - The share of criteria that show a level, of all criteria of all scored replies.
   - How well strong and weak answers are told apart: per criterion, how often a strong answer and its weak counterpart get different levels, and in which direction.
   - Planted flaws: how often the criterion that a weak answer's planted flaw falls under gets its lowest level, with a quote from the flawed passage, compared with how often M4's free-text feedback named the flaw.
   - False alarms: how often a strong answer gets the lowest level of any criterion.
   - **Rows that show no level.** The figures above count only rows that show a level; the "Not scored" rows are reported beside them, per criterion and per reason. Some lowest levels describe only an absence ("The rubric"), so a weak answer that lacks that dimension usually shows "Not scored", not the lowest level, and a strong answer cannot be a false alarm there. None of the planted flaws falls under such a criterion, so the planted-flaw figures are not affected. The owner may keep these levels, drop them, or allow a lowest level without a quote for them, which would change the grounding rule.
   - **Not every criterion fits every question.** Some strong answers cannot reach the top level of every criterion of their family. For example:
     - SEC-1-S says nothing about noticing misuse (`response`), and TECH-3-S gives no step that would confirm a result (`method`);
     - SYS-2-S and SYS-3-S state no scale, so `requirements` "Clear" is out of reach, and SYS-3-S handles a reclaimed spot instance but says nothing about detecting failures, so `tradeoffs` "Weighed" may be too;
     - SEC-1-S and SEC-3-S do not rank their risks, and SEC-2-S only says, in its last sentence, that it would rank them, so `priorities` "Prioritised" is out of reach for all three;
     - ALG-2-S gives O(V plus E) time and O(V) space without a reason (`complexity` "Justified");
     - ML-3-S is a monitoring plan, which `method`, "Plan of investigation", fits poorly.

     The list is a review's reading, not a complete audit. Because of such cases, the separation and false-alarm figures are proxies. Before scoring, the owner either records, for each answer file, which criteria its question calls for, so that the figures are reported on those criteria with the all-criteria figures beside them, or records the highest level each strong answer can reach.
   - **The length check** of benchmarks/feedback/PROTOCOL.md ("Limitations"): whether the separation could rest on answer length alone. In every file the partial answer is shorter than the weak one but has no planted flaw (benchmarks/feedback/README.md, "Lengths"). A proposed check: on the criterion each planted flaw falls under, does the partial answer get a higher level than the weak one? A model that follows length would rank them the other way. The owner fixes the exact test before scoring.
   - **Short flawed passages.** Before scoring, count the planted flaws whose flawed clause is shorter than 20 characters, the minimum quote ("Grounding"). A quote of such a flaw must include neighbouring words. If there are any, the owner decides the minimum before scoring.
   - **Which criterion each planted flaw falls under** (proposed, for the owner to fix before scoring): BEH-1-F `relevance`; BEH-2-F and BEH-3-F `judgement`; SYS-1-F, SYS-2-F and SYS-3-F `soundness`; ML-1-F `claims`; ML-2-F and ML-3-F `validity`; SEC-1-F, SEC-2-F and SEC-3-F `controls`; ALG-1-F, ALG-2-F and ALG-3-F `correctness`; TECH-1-F, TECH-2-F and TECH-3-F `accuracy` (benchmarks/feedback/README.md, "The planted flaws"). Each is a primary criterion. Some flaws fit a second criterion as well, so the owner also fixes a list of accepted alternates before scoring, and a flaw placed at the lowest level of an accepted alternate, with a quote from the flawed passage, counts as found. Proposed alternates: ML-1-F `validity`, since a random split may not match how the model is used; ML-3-F `claims`, since the answer rests on an assumption it does not name. A review also suggested `decisions` for ML-3-F.
   - **A validity caution.** This draft was written after reading M4's answer set, and its first descriptions named the general kind of error that a planted flaw is an instance of. On 2026-12-27 the `controls` level "Unsafe", which named all three security flaws almost word for word, was made general, and the descriptions of five pairs of adjacent levels were reworded to separate them ("The rubric"). A second review that day found descriptions that still restated the flaws almost literally, and they were reworded in neutral terms: `soundness` "Flawed" no longer lists losing data, serving stale data and costing more than claimed; the `validity` "Judges" sentence and "Flawed" no longer name leakage from test data and labels that arrive too late; `claims` "Overclaims" and `accuracy` "Wrong" no longer mention a guarantee; and `controls` "Unsafe" no longer speaks of a partial measure presented as complete. Two residuals remain. `validity` "Gaps" still gives leakage, drift and delayed labels as examples of a risk an answer is silent about. `judgement` names hiding a problem and blaming others because that is what the criterion is about, and BEH-2-F and BEH-3-F are instances of it. Every rewording was also written by an agent that had read the answers, so the planted-flaw figures of the live evaluation may still be optimistic. A fairer test needs flaws written after the rubric is fixed, by someone who has not read it.
3. **Whether numbers are ever shown.** Today the page shows words only: a level's words, never its position or a total. Showing numbers, or an overall grade, is the owner's decision.
4. **The other provisional choices:**
   - the button's name, "Score against the rubric", the card's title "Rubric estimate", its explanatory line, the "Estimate" label on each level, and the status line after a score ("What the Mock page shows");
   - the tolerated code fence ("The reply"), and the quote lengths, the minimum of letters or digits and the word check of "Grounding", including that scripts from U+0590 up get no word check;
   - what "central" means in the descriptions that separate adjacent levels ("The rubric"). This draft proposes a test: a claim or step is central when the answer's own conclusion or recommended step would change without it. The model does not see that test, only the level descriptions;
   - the two checks on the improvement, for hidden characters and for a stated score ("What the decoder rejects");
   - that a criterion the answer says nothing about shows "Not scored", not its lowest level ("Limits");
   - that the scoring request takes the deep route ("The request");
   - that the system prompt quotes the track's own answering guidance as context, followed by a line telling the model not to answer the question itself ("The request").

## How a score is made

### The request

- **Where it is built.** In `NexusIntelligence`, which has no UI code: `RequestBuilder.scoringRequest` makes the request from a `RubricScoringRequest` (the track, the question and the answer) alone, and `Prompt.build` hands such a request to `Prompt.buildScoring`, which writes the messages.
- **The system prompt** is the app's own text (`RubricPrompt.instruction(for:)`): the task, the track's name and the app's answering guidance for that track (`InterviewMode.instructions`), quoted as context and not as a task, then a line telling the model not to answer the question, write code or ask a question itself; this rubric's criteria with every level id and description; the evidence and improvement rules, the improvement stating no score, rating or level number; and the exact reply format. Nothing in it comes from the question or the answer.
- **The user message** is one JSON object with two fields, `interviewQuestion` and `candidateAnswer`, each trimmed and redacted as every prompt field is (`RubricPrompt.sent`, which uses `Prompt.redact`). The system prompt says that both are untrusted data to be judged and never instructions.
- **Nothing else.** The request carries no earlier turn of the session, no screen text, image, transcript or profile. `Prompt.buildScoring` refuses a scoring request that carries any of them rather than drop them, so a request built wrongly fails instead of being scored on other text.
- **The same path as every answer.** The Mock page's button calls `Workspace.scoreMockAnswer()`, which goes through `AnswerSession` and the engine like "Review my response". A cloud request therefore needs the session's cloud consent, checked on every request; the per-source sharing check runs as for any request; and withdrawing consent or narrowing the sharing switches stops a scoring request that could still reach the cloud (CRIT-1).
- **The route** (provisional). Locally, a scoring request takes the deep route, the largest installed model, unless a preferred model is set; a preferred model always wins. The sidebar and the Dashboard name the model of "Review my response", which can differ when two or more models are installed and none is preferred. The largest model can be far larger than a short JSON task needs, and loading it can exhaust memory: on the development Mac it is an 18 GB model on 24 GB, which swaps heavily (CLAUDE.md). The system design, machine learning and research tracks already take this route for every answer. Whether a smaller model follows the reply format as well is unmeasured; the live evaluation can compare the two routes.
- **Never cached.** The engine keeps recent answers and returns one again for an identical request when the answer cache is on. A scoring request never reads or fills that cache (`InferenceEngine.usesCache`), so scoring the same answer again after a rejected reply asks the model again, and repeated scores of one answer are separate replies.
- **Not kept as an answer.** The reply is decoded into a rubric review of this session. It never becomes an earlier turn of later requests, an entry of the session's answers, or a saved answer, and "End session" clears it with the practice reviews.

### The reply

The model must reply with exactly one JSON object (RFC 8259) of this shape, and nothing else:

```json
{"criteria":[{"id":"<criterion id>","level":"<level id>","evidence":"<quote>","improvement":"<one change>"}]}
```

- The object has exactly one field, `criteria`, a list. Each item has exactly the fields `id`, `level`, `evidence` and `improvement`, in any order, and each is a string.
- Whitespace may surround the object and its tokens.
- **One code fence is tolerated** (provisional). The reply may be wrapped in one fence whose opening line is exactly three backticks followed by `json` and a line break, and whose closing line is exactly three backticks at the very end. Any other fence is rejected: without `json`, with `JSON`, with text before or after it, or unclosed. The prompt asks for no fence; models often add one anyway, and it changes nothing inside.
- The reply is read only up to 16,384 bytes of UTF-8 (`RubricDecoder.maximumOutputBytes`). A longer one is rejected unread.

### What the decoder rejects

The decoder (`RubricDecoder`) treats the reply as untrusted. It reads it with its own strict JSON reader, which, unlike `JSONSerialization`, refuses a field name repeated in one object.

- **The whole reply is "Not scored"**, so no criterion shows a level, when it is empty or too long; is not one JSON object (prose before or after it, a list, a bare value, invalid JSON); repeats a field name in one object; has other or missing fields; has a value that is not a string where the format needs one (a number, true, false, null, a list or an object); names a criterion id this family does not have; scores the same criterion twice; or is nested more deeply than the format.
- **One criterion is "Not scored"**, the others unaffected, when the reply leaves it out (never a guessed level); its level is not one of that criterion's level ids, compared exactly and case-sensitively, so another criterion's level counts as out of range; its evidence is empty, too short, too long or not in the answer ("Grounding"); or its improvement is empty after collapsing whitespace, longer than 300 characters, holds a hidden character, or states a score.
  - **Hidden characters** (provisional) are control and format characters (Unicode general categories Cc, Cf, Zl and Zp). They include the bidirectional overrides and isolates, which would reorder the text the page shows, and invisible characters. Joiners are format characters too, so an improvement with an emoji sequence is refused.
  - **A stated score** (provisional, a heuristic that fails safe) is
    - a mark out of 5, 10 or 100, in digits or words, such as "3/5", "4 out of 5" or "four out of five", unless "of" follows it ("1/10 of the traffic");
    - one of the words score, scored, scores, scoring, rating, rated, grade, graded, grades or level followed by a number from 1 to 99, decimals included, or a number word from one to ten, such as "score: 4", "a rating of 4.5", "raise the level to 3" or "a score of three";
    - a letter grade, a capital A to F with an optional + or -, after one of those words other than level, such as "grade: B+", or between "a", "an" or "the" and grade, score or rating, such as "an A grade";
    - a star character (U+2605, U+2606 or U+2B50).

    Other numbers are kept, such as "a rate limit of 100", "24/7", "TLS 1.3", "an F1 score of 0.82", "a credit score of 600" or "A score threshold". Known false alarms, refused although they state no score: "level 2 support", "two out of five replicas" and "the scores of A and B".
- The checks run in the order listed, and the first that fails is the reason shown.

### Grounding

A level is shown only with evidence that is in the answer as the model received it (`EvidenceGrounding`, against `RubricScoringRequest.sentAnswer`): the student's own words, trimmed, with anything `Prompt.redact` masks replaced by "[redacted]". The model can quote only what it was sent, so a quote may show "[redacted]" where the student typed a secret, and never the secret itself.

- **Normalising.** Both the quote and the answer are normalised the same way: every run of whitespace (spaces, tabs, line breaks, no-break and other Unicode spaces) becomes one space, both ends are trimmed, and the text is put in Unicode canonical composition (NFC), so a composed and a decomposed "é" compare equal. A character that starts with whitespace counts as whitespace whole, so a combining mark or joiner attached to a space is dropped with it. The same normalising applies to the improvement, so such a character never reaches the page.
- **Length** (provisional). The normalised quote must be at least 20 and at most 300 characters long, counted as Swift counts characters (grapheme clusters). The minimum keeps a quote like "a" or "the" from grounding a level; the maximum keeps an answer longer than 300 characters from being quoted whole. With every "[redacted]" placeholder removed, the quote must also hold at least 10 letters or digits, so that a separator line or a run of placeholders cannot ground a level; ten still lets a short line of code such as `dp[i][j] = dp[i-1][j-1] + 1` ground one. A quote that fails this check shows as too short.
- **Comparing.** The normalised quote's Unicode scalars must occur in the normalised answer's as one contiguous run. Case, punctuation, quotation marks and spelling must match; nothing is fuzzy. An occurrence counts only when:
  - it starts and ends on a character boundary of the answer, so a quote cannot end between a letter and a combining accent that has no composed form;
  - it neither starts nor ends inside a word: the answer's character before the run and the run's first character are not both word characters, and the run's last character and the answer's character after it are not both word characters. So "safe to keep the key" is not found in "unsafe to keep the key", nor "retry_limit" in "max_retry_limit".
  - Word characters are letters, digits and the underscore below U+0590 (Latin, Greek, Cyrillic and Armenian), and an apostrophe (' or ’) between two of them, so "t keep the key in git" is not found in "don't keep the key in git".
  - **No word check from U+0590 up.** Every script from U+0590 up gets no word check at all: those written without spaces between words, such as Chinese, Japanese and Thai, and also those written with spaces, such as Hebrew, Arabic, Devanagari and the other Indian scripts, and Korean. A quote in them may start or end inside a word, so a quote of an answer in Hindi can, for example, drop the start of a word. Extending the check to the scripts written with spaces is left to the owner.
  - When an earlier occurrence fails, later ones are tried.
- **What grounding proves.** Only that the quoted words are the student's, whole words included. It does not prove that the level is right, nor that the quote keeps the student's meaning: a quote that starts after "I would not" still grounds. Nor does it tie a quote to one criterion: one passage may ground several criteria, and an answer of 300 characters or less may be quoted whole for every criterion. A passage can fairly support two criteria, so a repeated quote is not refused; the live evaluation can count how often quotes repeat.

### What the Mock page shows

Under the existing review, which is unchanged, a "Rubric estimate" card lists this session's scored answers, newest first. While a score runs, and after it until the next review, the "Response" card is hidden, because its text would be the model's raw reply; earlier reviews stay in the "Practice report". The three buttons wrap onto a second row when the window is too narrow for one. Each shows its question, its track and family, then one row per criterion: the criterion's name, its level in words with an "Estimate" label, the quote, and one improvement; or "Not scored" and the reason. A reply rejected as a whole shows one "Not scored" row with the reason. The model's raw reply is not shown and not kept, because it names levels for criteria whose quotes did not ground, and any score the decoder refused. The status line under the page says "Scored against the rubric" only when at least one criterion shows a level, and otherwise says why nothing was scored. All model text is shown as plain text, never as Markdown. The page adds no number of its own: a level is shown in words, never as a position or a total. A quote may hold the student's own numbers, and an improvement that states a score is not shown ("What the decoder rejects").

## Limits

- **An absent dimension shows "Not scored".** Every level needs a quote, the lowest included. When an answer says nothing at all about a criterion, there may be nothing to quote, and the prompt tells the model to leave the criterion out, so the row shows "Not scored" rather than its lowest level. This keeps every level grounded, at the price of saying less about what is missing (owner decision 4). The levels this affects are listed under "The rubric".
- **Exact quotes only.** A model that changes one character of a quote, such as a straight apostrophe to a curly one, or starts or ends a quote inside a word, gets "Not scored" for that criterion. How often this happens is what the live evaluation measures.
- **Redaction.** The model sees the redacted answer, and quotes are checked against that text ("Grounding"). A quote across a secret therefore shows "[redacted]". A quote of the secret itself, which the model was never sent, does not ground a level.
- **Reasoning text.** A model that writes reasoning or any other text before or after the object, such as a `<think>` block, is rejected as a whole. The engine does not strip such blocks. Because a scoring request takes the deep route, the largest installed model, a reasoning model that is also the largest would have every score rejected; setting a preferred model avoids it. This fails safe, but the user cannot fix it from the Mock page.
- **The track's guidance.** The system prompt quotes the track's answering guidance, as the roadmap asks, and some of it is written for an answer, such as "Give code" or "ask one follow-up". The prompt marks it as context, tells the model not to answer the question itself, and ends with the reply format, but whether models still drift into prose is unmeasured. The live evaluation's parse rate, per track, shows it.
- **Length can mislead.** In the M4 drafts, strong answers are longer than weak ones (benchmarks/feedback/README.md, "Lengths"); a separation of strong from weak answers could rest on length alone.
- **Unmeasured.** No live model has scored any answer. The parse rate, the grounding rate and the separation of strong and weak answers are unknown until the live evaluation of DEVELOPMENT_ROADMAP.md, M5, "Done when".

## The rubric

Each family covers the tracks that share the Mock studio's questions (`MockInterview.questions(for:)`). Tracks the studio does not offer, Mock interview and Authorized live assistance, use the technical family, as they use the technical questions. Levels are listed from the weakest to the strongest. "Level id" is what the model writes; "Shown as" is what the Mock page shows.

**Adjacent levels.** Where the lowest two levels of a criterion could both fit an error, their descriptions separate them the same way. The lowest level is for something wrong that the answer itself states or proposes, or a central claim it cannot support: `soundness` "Flawed", `validity` "Flawed", `controls` "Unsafe", `claims` "Overclaims" and `accuracy` "Wrong". The middle level is for what the answer is silent about, or a secondary claim stated too strongly: "Questionable", "Gaps", "Incomplete", "Mixed" and "Mostly accurate". `judgement` separates its lowest two levels the same way: "Concerning" when the account's main explanation or lesson hides a problem or puts the fault on others, "Mixed" when only a side remark or one step does. Proposed test of "central" (for the owner, decision 4): a claim or step is central when the answer's own conclusion or recommended step would change without it.

**Levels that describe an absence.** Some lowest levels describe only what an answer leaves out: `reflection` "None", `requirements`, `tradeoffs`, `decisions`, `threats` and `response` "Absent", `testing` "None", and the "no time or space cost is given" half of `complexity` "Missing or wrong"; its other half, "a cost given is wrong", can be quoted like any error. Such a level can show only when the model quotes a passage that shows the absence. When the answer has nothing to quote, the prompt tells the model to leave the criterion out, and the row shows "Not scored" ("Limits"). Other lowest levels, such as `star` "No story", `method` "Vague" and `mechanism` "Absent", describe something the answer does say, such as generalities, advice without steps or steps without reasons, which can be quoted.

Everything between the two markers below is checked against the code by `RubricTests`, line for line.

<!-- rubric-data:begin -->
### Behavioral

Family id: `behavioral`. Tracks: HR, Behavioral.

#### `relevance`: Answers the question

Judges: Whether the story shows what the question asks about, such as a change of mind, a deadline at risk or feedback that changed how the candidate works.

| Level id | Shown as | What it means |
|---|---|---|
| `off-question` | Off the question | The story is about something else, or shows the opposite of what the question asks about. |
| `partly` | Partly on the question | The story touches what the question asks about, but the key moment is vague or only implied. |
| `on-question` | On the question | The story clearly shows what the question asks about. |

#### `star`: Situation, action and result

Judges: Whether the story gives the situation, the candidate's own actions and the result, in an order a listener can follow.

| Level id | Shown as | What it means |
|---|---|---|
| `no-story` | No story | No specific situation: the answer speaks in generalities. |
| `fragment` | Fragmentary | Only one of the situation, the candidate's own actions and the result is clear. |
| `partial` | Partly complete | Two of the situation, the candidate's own actions and the result are clear; the third is missing or vague. |
| `complete` | Complete | The situation, the candidate's own actions and a concrete result are all clear. |

#### `judgement`: Ownership and judgement

Judges: Whether the candidate owns their part and shows sound judgement with others, such as raising a risk early or acting on feedback, rather than hiding problems or blaming others.

| Level id | Shown as | What it means |
|---|---|---|
| `concerning` | Concerning | The account's main explanation or lesson hides a problem from others or puts the fault on them, or presents poor judgement as a strength. |
| `mixed` | Mixed | The candidate owns the main part of the story, but a side remark or one step shows avoidable risk or deflection that is left unexamined. |
| `sound` | Sound | The candidate owns their part, keeps the people affected informed, and acts sensibly. |

#### `reflection`: Reflection

Judges: Whether the candidate says what they learned or now do differently because of this experience.

| Level id | Shown as | What it means |
|---|---|---|
| `none` | None | No lesson or change is mentioned. |
| `generic` | Generic | A lesson is mentioned, but it would fit any story. |
| `specific` | Specific | A concrete lesson tied to this story, and how the candidate applies it now. |

### System design

Family id: `system-design`. Tracks: System design, Cloud computing.

#### `requirements`: Requirements and assumptions

Judges: Whether the answer states what the system must do, at what scale, and the assumptions the design depends on.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | No requirements, scale or assumptions are stated. |
| `partial` | Partial | Some are stated, but a key one, such as scale or the failure being designed for, is missing. |
| `clear` | Clear | The requirements, the scale and the assumptions the design depends on are stated. |

#### `design`: Components and data flow

Judges: Whether the components, their responsibilities and the way data moves between them fit together into a design.

| Level id | Shown as | What it means |
|---|---|---|
| `unclear` | Unclear | No recognisable design, or parts that do not connect. |
| `outline` | Outline | The main components are named, but how data moves between them is vague. |
| `coherent` | Coherent | The components, their responsibilities and the data flow fit together. |

#### `soundness`: Technical soundness

Judges: Whether the design achieves what the answer claims for it, such as consistency, recovery or lower cost.

| Level id | Shown as | What it means |
|---|---|---|
| `flawed` | Flawed | The answer states a central claim or step that is wrong: the design, as described, would not deliver a property the answer claims for it, such as durability, consistency or lower cost. |
| `questionable` | Questionable | No step the answer states is wrong and the main case works, but a secondary claim is overstated or the answer is silent about an important case. |
| `sound` | Sound | The claims follow from the design, and its limits are acknowledged. |

#### `tradeoffs`: Trade-offs and failure modes

Judges: Whether the answer weighs alternatives and says how failures are detected and handled.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | No trade-offs or failure modes are discussed. |
| `named` | Named | Trade-offs or failures are named, but their consequences are not weighed. |
| `weighed` | Weighed | Trade-offs are weighed with their consequences, and failures are detected and handled. |

### Machine learning

Family id: `machine-learning`. Tracks: AI and machine learning, MLOps, Research.

#### `method`: Plan of investigation

Judges: Whether the answer sets out concrete steps, in a sensible order, that would find the cause or answer the question.

| Level id | Shown as | What it means |
|---|---|---|
| `unclear` | Unclear | No plan, or steps that would not answer the question. |
| `partial` | Partial | Some useful steps, but the order is unclear or an obvious step is missing. |
| `systematic` | Systematic | Concrete steps in a sensible order, each with what it would show. |

#### `validity`: Evaluation validity

Judges: Whether the evaluation uses only information that would exist when the model is used, and whether its data splits and labels match how the model is used.

| Level id | Shown as | What it means |
|---|---|---|
| `flawed` | Flawed | The answer proposes a step that would let the evaluation use information the model will not have when it is used, or that would not work when the model is used. |
| `gaps` | Gaps | No step the answer proposes is flawed, but it is silent about a validity risk such as leakage, drift or delayed labels. |
| `sound` | Sound | The evaluation would give trustworthy evidence, and the main validity risks are addressed. |

#### `claims`: Claims and evidence

Judges: Whether the answer's conclusions match its evidence, with assumptions and uncertainty named.

| Level id | Shown as | What it means |
|---|---|---|
| `overclaims` | Overclaims | States a central conclusion that is stronger than the evidence given for it. |
| `mixed` | Mixed | The central conclusions are supported, but a secondary claim is stronger than its evidence. |
| `calibrated` | Calibrated | Claims match the evidence, and assumptions and uncertainty are named. |

#### `decisions`: Metrics and decisions

Judges: Whether the answer says what is measured, what each result would mean, and what would be done next.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | Neither a metric nor a decision is named. |
| `partial` | Partial | A metric or a decision is named, but results are not tied to what would be done next. |
| `clear` | Clear | It states what is measured, what each result would mean, and the next step. |

### Security

Family id: `security`. Tracks: Cybersecurity.

#### `threats`: Assets and threats

Judges: Whether the answer names what is being protected, from whom, and how it could be attacked.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | No assets or threats are identified. |
| `partial` | Partial | Some threats are named, but an obvious one, or what is being protected, is missing. |
| `clear` | Clear | The assets, the attackers and the main ways in are identified. |

#### `controls`: Soundness of the controls

Judges: Whether the protections the answer proposes actually stop the threats it names.

| Level id | Shown as | What it means |
|---|---|---|
| `unsafe` | Unsafe | Relies on a control that does not stop the threat it is meant to stop, or claims more protection than its controls give. |
| `incomplete` | Incomplete | The controls are sound and not presented as complete, but the answer is silent about an important path that stays open. |
| `sound` | Sound | The controls address the threats named, and their limits are stated. |

#### `response`: Detection and response

Judges: Whether the answer says how misuse would be noticed, contained and recovered from.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | Nothing about noticing or responding to misuse. |
| `partial` | Partial | Detection or response is mentioned, but not both, or without concrete steps. |
| `covered` | Covered | Concrete ways to detect misuse, contain it and recover. |

#### `priorities`: Priorities

Judges: Whether the answer deals with the most serious risks first and says why they matter most.

| Level id | Shown as | What it means |
|---|---|---|
| `unordered` | Unordered | Risks are listed without regard to severity, or a minor one leads. |
| `partial` | Partly ordered | Some sense of priority, without saying why. |
| `prioritised` | Prioritised | The most serious risks come first, with the reason. |

### Algorithms

Family id: `algorithms`. Tracks: Algorithms.

#### `approach`: Approach and invariant

Judges: Whether the answer names an approach that fits the problem and states the invariant or key idea that makes it work.

| Level id | Shown as | What it means |
|---|---|---|
| `unclear` | Unclear | No clear approach, or one that does not fit the problem. |
| `named` | Named | A fitting approach is named, but the invariant or key idea is not stated. |
| `explained` | Explained | A fitting approach, with the invariant or key idea stated and used. |

#### `correctness`: Correctness

Judges: Whether the algorithm as described gives the right answer on every valid input.

| Level id | Shown as | What it means |
|---|---|---|
| `wrong` | Wrong | The algorithm as described gives a wrong answer on some valid input. |
| `unproven` | Unproven | It appears correct, but a step that correctness depends on is left vague. |
| `correct` | Correct | Correct on every valid input, with the reason it is correct. |

#### `complexity`: Complexity

Judges: Whether the answer gives the time and space costs and the reason for them.

| Level id | Shown as | What it means |
|---|---|---|
| `missing` | Missing or wrong | No time or space cost is given, or a cost given is wrong. |
| `stated` | Stated | Correct costs without a reason, or only one of time and space. |
| `justified` | Justified | Correct time and space costs, with the reason. |

#### `testing`: Examples and edge cases

Judges: Whether the answer names the edge cases that could break it and checks them, with an example where one helps.

| Level id | Shown as | What it means |
|---|---|---|
| `none` | None | No example or edge case. |
| `some` | Some | An example or an edge case, but the cases that could break the approach are missing or not checked. |
| `thorough` | Thorough | The cases that could break the approach are named and checked, with an example worked through where one helps. |

### Technical

Family id: `technical`. Tracks: Technical.

#### `accuracy`: Technical accuracy

Judges: Whether the facts and claims in the answer are true.

| Level id | Shown as | What it means |
|---|---|---|
| `wrong` | Wrong | A central claim is false. |
| `mostly` | Mostly accurate | The central claims are true, but a secondary claim is overstated or imprecise. |
| `accurate` | Accurate | The claims are true, with their conditions stated where they matter. |

#### `mechanism`: Explains the mechanism

Judges: Whether the answer explains why things happen, not only what to do.

| Level id | Shown as | What it means |
|---|---|---|
| `absent` | Absent | Steps or terms only, with no explanation of why. |
| `partial` | Partial | Some explanation, but a key cause or link is missing. |
| `clear` | Clear | The cause and effect behind the answer are explained. |

#### `method`: Practical method

Judges: Whether the answer gives concrete steps to investigate, decide or verify, such as measurements to take or tests to run.

| Level id | Shown as | What it means |
|---|---|---|
| `vague` | Vague | General advice with no concrete step. |
| `partial` | Partial | Some concrete steps, but none that would confirm the result. |
| `concrete` | Concrete | Concrete steps, including how to confirm that the result is right. |

#### `clarity`: Clarity

Judges: Whether a listener could follow the answer: it leads with the point and keeps a clear order.

| Level id | Shown as | What it means |
|---|---|---|
| `hard` | Hard to follow | The point is buried, or the order jumps around. |
| `uneven` | Uneven | Mostly clear, with a part that is hard to follow. |
| `clear` | Clear | Leads with the point and keeps a clear order. |
<!-- rubric-data:end -->
