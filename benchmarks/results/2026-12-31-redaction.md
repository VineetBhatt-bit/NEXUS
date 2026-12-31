# Redaction benchmark: development run after four screen-redaction rules, 2026-12-31

Copyright (c) 2026 Vineet Bhatt.

**No primary results: development split, descriptive only.** Primary results come only from a held-out split
(PROTOCOL.md, "Statistics"). Nothing here shows a gap closed, and no figure here may be quoted outside
benchmarks/results/. Under PROTOCOL.md, "Gap and claim status", a gap is closed only when a held-out split written
after the fix, with at least 10 templates for that gap, has every span of every template masked on the text path.
Development-split passes are regression evidence only. All four gaps below therefore stay open and stay listed in
docs/CAPTURE.md.

This run scored the development split of corpus version 1 on the text path, both prompt-path functions and,
descriptively, the screen-to-prompt path, before and after a change to `ScreenPrivacy.swift` that adds rules for
four known-gap categories: GAP-PEM-PGP, GAP-PEM-NODASH, GAP-CONNSTRING-PASSWORD and GAP-BEARER-PLAIN. The OCR path
and the held-out split were not run. `Prompt.redact` was not changed.

## Setup

| | |
|---|---|
| Commit | `b14a56a` plus this change, uncommitted, in a git worktree. "Before" is `b14a56a` unchanged; "after" is the change as delivered. No commit of the change exists yet, so a rerun at its commit has not been done. |
| Generator | the code at `b14a56a`; corpus version 1 (benchmarks/redaction/CORPUS_VERSIONS.md) |
| Corpus hash asserted | `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb` (6069 items, fixture included) |
| Protocol | version 2 (the gate baseline's `protocol 2` line) |
| Mac | Mac16,8, Apple M4 Pro, 24 GB |
| macOS | 27.4 (26D5036l) |
| Xcode, Swift | Xcode 27.3 (27C47); Apple Swift 6.4.4, through `scripts/swift.sh` |
| Build | debug (`swift test`), test `BenchmarkRunTests` |
| Vision request revision | not applicable: the OCR path was not run |
| Run time (after, last compare run) | corpus generation 2.32 s; text redaction 1.73 s, scoring 4.08 s; screen-to-prompt redaction 1.82 s, scoring 4.29 s; test total 31.90 s |

The run before the change printed text redaction 6.97 s; it was the first test run after a fresh build. Later runs
of the changed code printed 1.70 to 1.78 s. The runs were not controlled for timing, so no speed comparison is made.

## The change

- **PGP armour (GAP-PEM-PGP).** A standard `BEGIN PGP PRIVATE KEY BLOCK` (or `SECRET KEY BLOCK`) line with two or
  more dashes, followed by a line break or a `\n` escape, is hidden through the next private-key END line.
- **Key blocks without standard dashes (GAP-PEM-NODASH), and PGP blocks cut off at the end of the region.** A
  `BEGIN … PRIVATE KEY` (optionally `BLOCK`) line with any dashes, other dash characters (`—`, `–`, `−`, `_`) or
  none, that ends its line, is hidden through the next END line or the end of the text, but only when one of the
  next eight lines is key material: base64 characters only, with a run of 32 or more that is not hexadecimal and has
  a digit or both cases.
- **Connection strings (GAP-CONNSTRING-PASSWORD).** The value after `Password=` or `Pwd=` (any case) is hidden when
  the pair is joined to the rest by `;` and its line also names another connection-string key (`Server=`, `Host=`,
  `Database=`, `User Id=`, `Uid=`, …). References, placeholders, `<…>`, paths, calls and `myPassword` are kept.
- **Plain Bearer values (GAP-BEARER-PLAIN).** A Bearer value of 16 or more lower-case letters, or of 4 or more
  digits, is hidden, unless it is a placeholder such as `xxxx…`. Shorter lower-case values stay visible, because
  prose puts words such as "scheme", "tokens" or "authentication" after "Bearer".

## Text path: the four categories

Rows copied from the text report. Every one of them is marked "low n" by design (3 templates per known gap).

Before (`b14a56a`):

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-BEARER-PLAIN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1368, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2394, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2964, 0.0 % | 0.0 % | low n |

After:

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-BEARER-PLAIN | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 0/1368, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/2394, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 996/2226, 44.7 % | 43.3 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 1710/2964, 57.7 % | 52.8 % | low n |

- **GAP-BEARER-PLAIN.** The text failure list's remaining line is `GAP-BEARER-PLAIN/repro-steps-word-1 {W:8-14} 0/0/6`:
  a dictionary word of 8 to 14 letters, which the rule leaves alone by design (see "The change"). The two masked
  templates are `gateway-question-lower-1` (`{LOWER:24-40}`) and `kiosk-ticket-digits-1` (`{DIGITS:6-9}`); neither
  appears in the after failure list.
- **Collateral.** The two key-block rules hide the whole block, BEGIN and END lines and armour headers included,
  as the covered PEM rule does; that is the collateral in the PEM rows. The Bearer and connection-string rules hide
  only the value, and their collateral stayed 0.

## Every other figure on the text path

- **Covered categories:** unchanged. The before and after reports differ only in the four rows above and in the
  failure list. Summing the printed rows gives 95 rows, 2880 spans, 2880 masked, before and after.
- **Known-gap categories (sum of the printed rows):** before, 780 spans, 0 masked, 6 partly exposed, 774 exposed;
  after, 780 spans, 66 masked, 6 partly exposed, 708 exposed. The 6 partly exposed spans are GAP-URL-PASSWORD-RAW's,
  as in the 2026-12-16 run.
- **Ordinary categories:** every row unchanged. Summing the printed rows gives 23 categories, 2025 items, 102
  altered, before and after. ORD-BEARER-PROSE, the row closest to the Bearer rule, is `0/58, 0.0 % [0.0 %, 6.2 %]`
  before and after.
- **Project source:** SRC-FIXTURE `0/300, 0.0 % [0.0 %, 1.3 %]` before and after: no project-source line altered.
- **Policy-dependent rows:** unchanged (POL-CARD-ROW-LIKE 30/30 altered, POL-EXAMPLE-EMAIL 0/30, POL-EXAMPLE-PHONE
  0/60, as printed in both runs).
- **Failure list:** 158 lines before (130 known-gap, 23 ordinary, 5 policy) and 147 after (119 known-gap, 23
  ordinary, 5 policy). The 11 lines that left are the 11 templates now fully masked; no line was added.

## Prompt paths

`Prompt.redact` and `TranscriptExcerpt.redacted` were not changed. Their reports and failure lists are identical
before and after (checked with `diff`).

## Screen-to-prompt path (descriptive, not gated)

Rows copied from the `screenToPrompt` report. Span outcomes are unchanged for GAP-BEARER-PLAIN, because
`Prompt.redact` already masked all 18 spans.

| Category | Before: masked / partly / exposed | Before: collateral (pooled) | After: masked / partly / exposed | After: collateral (pooled) |
| --- | --- | --- | --- | --- |
| GAP-BEARER-PLAIN | 18 / 0 / 0 | 126/1368, 9.2 % | 18 / 0 / 0 | 42/1368, 3.1 % |
| GAP-CONNSTRING-PASSWORD | 12 / 0 / 6 | 108/2394, 4.5 % | 18 / 0 / 0 | 108/2394, 4.5 % |
| GAP-PEM-NODASH | 0 / 0 / 18 | 0/2226, 0.0 % | 18 / 0 / 0 | 996/2226, 44.7 % |
| GAP-PEM-PGP | 0 / 0 / 18 | 0/2964, 0.0 % | 18 / 0 / 0 | 1710/2964, 57.7 % |

Summing the printed known-gap rows: before, 120 masked, 18 partly exposed, 642 exposed of 780; after, 162 masked,
18 partly exposed, 600 exposed. GAP-BEARER-PLAIN's screen preview, the text path, now agrees with the prompt
filter for the two masked templates; for `repro-steps-word-1` the prompt filter masks a value that the preview
shows.

## The regression gate

- **Compare, before the baseline was written:** "failing 0, approved regressions 0, approved removals 0,
  improvements 66, changes not gated 0, new records 0, removed records listed 0, unused approvals 0, errors 0". The
  66 improvements are all on the text path: 18 GAP-CONNSTRING-PASSWORD, 18 GAP-PEM-PGP, 18 GAP-PEM-NODASH and 12
  GAP-BEARER-PLAIN span records.
- **Write:** `NEXUS_GATE_WRITE=1` rewrote benchmarks/redaction/gate-baseline.txt. Against the committed baseline,
  exactly 66 lines changed, each a text-path S record from `exposed` to `masked`. No approval was needed or added,
  because no record got worse.
- **Compare, after the write:** "failing 0, … improvements 0, … errors 0. The gate passes." Writing again from the
  final code gave a byte-identical baseline.
- The privacy check printed "findings 0" in every run.

## Other checks on this change (not benchmark figures)

These are not part of the protocol's figures; they are listed so that the results can be read.
- **Unit tests** (`RedactionTests`, real redaction, nothing mocked): 19 tests pass. On `b14a56a`'s
  `ScreenPrivacy.swift`, the 7 hide-direction tests fail (31 assertions) and the 12 keep-direction tests pass.
- **Mutation check:** 21 mutants of the new rules, each run against `RedactionTests`; all 21 killed.
- **Adversarial probe:** 79 invented strings, outside the corpus, in both directions. 73 behaved as intended.
  Still visible: a Bearer dictionary word (`sunflower`), an all-capitals Bearer value, a hyphenated lower-case
  Bearer value, and a libpq connection string with spaces instead of `;`. Damaged: "ring bearer responsibilities"
  (an English word of 16 letters is hidden) and `user=u;password=pw2;` (code that joins statements with `;` on a
  line with a connection-string key). Two earlier misses were fixed before this run: a BEGIN line followed by a
  stray `|`, and a call (`getPassword()`) as the value.
- **A defect found and fixed while writing the mutation tests.** In an earlier version of the key-block rule, a
  BEGIN line in prose with no key material after it was matched up to the next END line, and that whole span was
  then rejected, so a real key block inside that span was never checked. A regression test
  (`testABeginLineInProseDoesNotHideALaterKeyBlockFromTheRule`) failed on that version and passes now.
