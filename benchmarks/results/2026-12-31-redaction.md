# Redaction benchmark: development run after four screen-redaction rules and their review fixes, 2026-12-31

Copyright (c) 2026 Vineet Bhatt.

**No primary results: development split, descriptive only.** Primary results come only from a held-out split
(PROTOCOL.md, "Statistics"). Nothing here shows a gap closed, and no figure here may be quoted outside
benchmarks/results/. Under PROTOCOL.md, "Gap and claim status", a gap is closed only when a held-out split written
after the fix, with at least 10 templates for that gap, has every span of every template masked on the text path.
Development-split passes are regression evidence only. All four gaps below therefore stay open and stay listed in
docs/CAPTURE.md.

This run scored the development split of corpus version 1 on the text path, both prompt-path functions and,
descriptively, the screen-to-prompt path, before and after a change to `ScreenPrivacy.swift` that adds rules for
four known-gap categories: GAP-PEM-PGP, GAP-PEM-NODASH, GAP-CONNSTRING-PASSWORD and GAP-BEARER-PLAIN. The rules
were committed as `e956dcf`. Later the same day an adversarial review's findings were fixed in the same file, and
two rules were made to run in linear time ("Review fixes, the same day" below); the run described in "Setup" is
the run of that fix. The OCR path and the held-out split were not run. `Prompt.redact` was not changed.

## Setup

| | |
|---|---|
| Commit | `f809e0a` plus the review fixes, uncommitted, in a git worktree. This run's reports, failure lists, privacy line and gate output are byte-identical, run times left out, to a run on `f809e0a` unchanged, so every "after" figure below is both `e956dcf`'s and this change's. "Before" is `b14a56a`, from the first builder's run of the same day, which was not repeated. No commit of the review fixes exists yet, so a rerun at their commit has not been done. Added after the commit: later on 2026-12-31 the review fixes were committed unchanged as `ad828cf`. Its diff of the four files they change is identical, index lines stripped, to the saved patch of the tested worktree (git-ignored `.claude/worktrees/batch4/patches/fix-redaction.patch`), and the committed code of `f809e0a`..`2c7386a` equals the tested combined fix tree (checked with `cmp`). In the full suite on that combined tree, `BenchmarkRunTests` printed "The gate passes." (git-ignored `.claude/worktrees/batch4/logs/full-fixes.log`); this file's reports were not regenerated from that run. |
| Generator | the code at `f809e0a`; corpus version 1 (benchmarks/redaction/CORPUS_VERSIONS.md) |
| Corpus hash asserted | `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb` (6069 items, fixture included) |
| Protocol | version 2 (the gate baseline's `protocol 2` line) |
| Mac | Mac16,8, Apple M4 Pro, 24 GB |
| macOS | 27.4 (26D5036l) |
| Xcode, Swift | Xcode 27.3 (27C47); Apple Swift 6.4.4, through `scripts/swift.sh` |
| Build | debug (`swift test`), test `BenchmarkRunTests` |
| Vision request revision | not applicable: the OCR path was not run |
| Run time (`f809e0a` plus the review fixes, last compare run) | corpus generation 2.18 s; text redaction 1.36 s, scoring 4.02 s; screen-to-prompt redaction 1.48 s, scoring 3.96 s; test total 29.63 s |

The run before the change printed text redaction 6.97 s; it was the first test run after a fresh build. Later runs
of the changed code printed 1.70 to 1.78 s. For the review fixes, a run on `f809e0a` unchanged printed 1.74 s, one
with only the linear-time part 1.43 s, and the last compare run 1.36 s. The runs were not controlled for timing, so
no speed comparison is made.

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

## Review fixes, the same day

An adversarial review of the four rules (findings F1 to F5) found leaks, damaged code and coverage stated too
broadly. The fixes change only `ScreenPrivacy.swift`. What they hide now:

- **Connection strings (F1, F2).**
  - A password pair with spaces around `=` (`Password = value`) is hidden when two other connection-string keys
    are on its line and the pair starts the line or follows a `;` or a quote.
  - A string split over lines, written without spaces around `=`, counts an unspaced key pair up to three lines
    above or below the password, but not past a blank line. The password pair must start its line or follow a
    `;`, and be joined by a `;` on its line or, as the last pair, by the `;` that ends the line above. A
    neighbour's key pair must start its line or follow a `;`, and end with one.
  - The value runs to `;` or a space, quotes and brackets included, so it is never cut in the middle. A quote or
    bracket that closes the surrounding string, and a comma after it, stay visible.
  - Dotted names (`config.password`, `settings.DbPassword`), calls and subscripts (`os.environ["X"]`,
    `cfg["pw"]`) stay visible, whole.
- **Key lines broken by OCR (F3).** A line after a dashless BEGIN line also counts as key material when OCR broke
  it with spaces into at most four pieces. The pieces must hold 40 or more characters in all, with a digit, at
  least a quarter of the letters in each case, and both cases in every piece of 12 or more.
- **CRLF key blocks (found while probing the fixes).** Swift reads `\r\n` as one character, so the key-body check,
  which split the text at `\n`, found no key line in CRLF text: every dashless key block with CRLF line breaks
  leaked. Lines now end at any line break.
- **Bearer (F4).** Both Bearer rules also read a value after `Bearer:`. The plain rule also hides a run of 16 or
  more lower-case letters followed by `.xxx` parts, whole. A hyphenated value stays visible: in the probe, hiding
  it also hid prose ("bearer: telecommunications-grade").
- **Linear time.** The PEM rule (`-{2,}\s*BEGIN…`, and its END search inside a block) and the `email:password`
  rule tried a run of dashes, or of address characters, from every character and rescanned the rest of the run
  each time. In an optimized build of `ScreenPrivacy.redact`, 12,000 hyphens took 5.26 s on `f809e0a` and
  12,000 underscores or letters about 1.46 s; with the fix each takes about 0.01 s. Both rules now start only at a
  run's first character. The leftmost match always started there, so they match exactly what they matched before:
  300,000 random strings per rule gave the same match ranges from the old and new patterns, and the gate's reports
  were byte-identical before and after this part on its own.

What is still not covered, or still damaged:

- **Leaks.**
  - libpq connection strings, which separate pairs with spaces instead of `;`;
  - a connection-string password with no other key on its line or, split over lines, none within three lines (a
    blank line ends the search); a split string written with spaces around `=`; a spaced password with fewer than
    two other keys on its line (`Server=h;Password = x;`);
  - a password that contains a space (only its first word is hidden), and one shaped like a dotted name
    (`Password=hunter.two;`), which is kept as a reference;
  - Bearer dictionary words of fewer than 16 letters (the development template
    `GAP-BEARER-PLAIN/repro-steps-word-1` stays exposed), hyphenated lower-case values and all-capitals values;
  - a dashless key block whose key lines OCR broke into five or more pieces, or into pieces of fewer than 40
    characters in all, when no line has an unbroken run of 32.
- **Over-redactions.** An English word of 16 or more letters after "bearer" or "bearer:" ("ring bearer
  responsibilities"), and code that looks like a connection string's password pair: `user=u;password=pw;` on one
  line, `host=h;` then `password=pw;` on the next, or `host = h; user = u; password = pw;`.
- **Time that still grows with the square of the length** (on `f809e0a` too; not changed here). The assignment,
  spaced-assignment and URL-password rules start again inside a run of name characters joined by `.` or `-`, and
  the assignment loop does work in proportion to the whole line for every pair on it. In an optimized build,
  12,000 characters of `a-a-a-…` take about 4.5 s and 12,000 characters of `pwd=pwd=…` about 11.4 s. A start
  inside such a run can be a real match (`1.y-z=`), so a lookbehind would change what the rules match; this was left
  for a separate change.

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
- **Review fixes, compare on the final code:** "failing 0, approved regressions 0, approved removals 0, improvements
  0, changes not gated 0, new records 0, removed records listed 0, unused approvals 0, errors 0. The gate passes."
  Every report, failure list, the privacy line and the gate output are byte-identical, run times left out, to the
  run on `f809e0a` unchanged. No development item changed outcome: its connection strings are on one line without
  spaces, its key lines are unbroken, and its Bearer values follow `Bearer` and a space. The baseline was not
  rewritten.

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
- **Review fixes, unit tests** (`RedactionTests`, real redaction, nothing mocked): 29 tests pass, 10 of them new.
  On `f809e0a`'s `ScreenPrivacy.swift`, 7 of the 10 new tests fail (29 assertions): the five that must hide text,
  the one that keeps references whole, and the growth test, with 4x-input ratios of 15.6 to 17.2 against a limit
  of 8 (about 4 on the fixed code). The other 3, which keep ordinary text unchanged, pass, as guards should.
- **Review fixes, mutation check:** 23 mutants, each run against `RedactionTests`; all 23 killed. They include one
  revert of each fix (the linear-time anchors, the split-string path, spaces around `=`, the dotted-name check, the
  call and subscript check, the value cut at a quote, the broken key lines, the CRLF split, the colon in either
  Bearer rule, the dotted Bearer parts) and changes to each threshold and guard.
- **Review fixes, adversarial probe:** 98 invented strings, outside the corpus and the unit tests. Round 1, 70
  strings (35 hide, 35 keep), ran against an earlier version of the fixes and found two over-redactions, both fixed
  before round 2: a hyphenated Bearer part ("bearer: telecommunications-grade") and an upper-case line after a
  dashless BEGIN line (`AWS4HMACSHA256 Credential AKIDEXAMPLE20150830`). Round 2, 28 strings (10 hide, 18 keep),
  was written after the final change. On the final code, 8 of the 98 behave otherwise than intended, all of them
  hide-direction strings listed above as not covered: a connection-string key five lines above the password, a
  libpq string,
  hyphenated, all-capitals and dictionary-word Bearer values, a key line in five pieces, and two key lines of fewer
  than 40 characters. No keep-direction string is altered. On `f809e0a`, 42 of the 98 behave otherwise, 7 of them
  keep-direction strings whose references were hidden or cut (`Password=os.environ['DB_PW']` became
  `Password=[redacted]'DB_PW'];`).
