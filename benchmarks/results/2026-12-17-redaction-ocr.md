# Redaction benchmark: OCR path, development run, 2026-12-17

**No primary results: development split, descriptive only.** Primary results come only from the held-out split's
text path (PROTOCOL.md, "Statistics"), and the held-out split is not written yet. Every OCR figure is descriptive.
Nothing here shows a gap closed or a covered claim failed, and no figure here may be quoted outside
benchmarks/results/.

This is the first run of the OCR path (harness step 6). It rendered every item of corpus version 1's development
split, the 300 fixture lines included, in the 8 settings PROTOCOL.md fixes ("OCR rendering"). It read each image with
one pass of the app's own Vision request, and scored Vision's text against the app's redacted output. The text and
prompt paths were scored on 2026-12-16 (benchmarks/results/2026-12-16-redaction.md).

## Setup

| | |
|---|---|
| Commit | `4adf9d5`, run in a clean checkout (`git status --porcelain` empty) |
| Generator | the code at `4adf9d5`; corpus version 1 (benchmarks/redaction/CORPUS_VERSIONS.md) |
| Corpus hash asserted | `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb` (1,008 templates, 5,769 items, 300 fixture lines) |
| Protocol | version 1, with the owner's decisions through 2026-12-16 and the three OCR readings of 2026-12-16 (below) |
| Mac | MacBook Pro (Mac16,8), Apple M4 Pro, 24 GB |
| macOS | 27.4 (26D5036g) |
| Xcode, Swift | Xcode 27.3 (27C47); Apple Swift 6.4.4, through `scripts/swift.sh` |
| Build | debug (`swift test`), test `OCRRunTests/testTheFullRun` with `NEXUS_BENCH_OCR=full`, one reading thread |
| Vision | the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection), revision 3 in every read |
| Fonts | Menlo at 13 pt (PostScript `Menlo-Regular`); the system monospaced font at 13 pt (PostScript `.AppleSystemUIFontMonospaced-Regular`) |
| Themes, scales | #000000 on #FFFFFF and #D4D4D4 on #1E1E1E; 1x and 2x |
| Frame cap | an image wider than 2,560 px was drawn at full size, then downscaled to 2,560 px wide with Core Graphics' high-quality interpolation |
| Images | 48,552 (6,069 items, the 300 fixture lines included, x 8 settings), 0 harness errors |
| Run time | 1,868 s for the run test |

Before the run, Ollama reported no loaded model and no Colima process was running (checked by hand before the 27.4
pilot; not recorded in the log).

## How to read this file

- **Tags.** Each span is first scored against Vision's text before redaction. A span of which Vision's text holds no
  run of min(4, span length) scalars is "not read". Every other span is tagged, by the first rule that holds: exact
  (one occurrence has Vision's line breaks only where the source has them), split (Vision put a line break inside
  it), spacing-only (it matches once all whitespace is removed from both), or misread (none of these) (PROTOCOL.md,
  "Metrics").
- **Headline recall** counts only spans tagged exact or spacing-only (decision 8a). Split and misread spans are in
  the "Recall by tag" table, and not-read spans have no outcome. An OCR recall is therefore over a different and
  smaller set of spans than the text path's recall, and the two are not directly comparable.
- **The owner's three OCR readings** (2026-12-16, before any OCR result; recorded in HANDOVER.md's entry of that date
  for step 6, first part, and not in PROTOCOL.md):
  - O1: line breaks are removed before every match on this path, for every item, and a spacing-only span is scored
    with whitespace removed from both sides;
  - O2: low n is judged on the scored spans and templates of each setting;
  - O3: the secondary table, with whitespace removed and O/0, l/1/I, S/5, B/8 folded, covers every span.
- **Reference text.** An ordinary item is altered if the app's redacted output differs from Vision's joined text
  (decision 4), so Vision's own errors are never counted as alterations; they are in the character error rate.
- **Intervals.** Every proportion in a setting's report has its counts and a 95 % Wilson interval. Pooled figures are
  sums over the 8 settings, given as counts only, because the 8 renderings of one span are not independent
  (PROTOCOL.md, "Statistics"; decision 8c). Intervals over spans are descriptive: items from one template are
  correlated.
- **Failure list.** One line per template span (one per template for ordinary and policy templates;
  GAP-XML-ELEMENT/sts-response has two spans and so two lines) that has, in any setting, a scored span of its own
  category not masked, a split or misread span not masked, or an altered item. Known-gap and policy categories are
  included. A line is `<category> <row> <template ID> <shape>` followed by one field per setting, with `-` for the row
  and shape of an ordinary or policy line, in the order `menlo-light-1x`, `menlo-light-2x`, `menlo-dark-1x`,
  `menlo-dark-2x`, `system-light-1x`, `system-light-2x`, `system-dark-1x`, `system-dark-2x`. A field reads
  `<scored masked>/<partly exposed>/<exposed>|<split and misread spans not masked>|<altered items>`, with `-` where a
  part does not apply. Shapes follow the step-5 rule: a secret span's shape is its placeholder markup, and ordinary
  and policy lines are named by their template ID (or `SRC-FIXTURE#n` for a fixture line; none occurs in this run). No
  generated value, Vision text or output appears anywhere in this file.

Every OCR figure below is copied from the clean-checkout run's log, whose blocks follow under "Reports, pooled counts
and failure list", or summed from it by a script. Text-path figures come from benchmarks/results/2026-12-16-redaction.md.
The run printed no item, span, Vision or redactor text, so every cause given below is inferred from Appendix A's forms
or the public template markup, and is marked "likely".

## Comparison with the text path

**The denominators differ.** The text path scores every span: its covered span recall is the masked spans over all 2880
covered spans. The OCR headline counts only spans that Vision read verbatim, tagged exact or spacing-only (decision 8a).
Split, misread and not-read spans are outside it. An OCR span recall is therefore not the text-path recall measured on
images. Pooled OCR figures are sums over the 8 settings, counted as span-renderings and template-renderings, with no
interval (decision 8c, "Statistics").

Both runs scored the same redaction code: `git diff --stat 5d54708 4adf9d5 -- Sources/` is empty. The text path ran
at `5d54708` on macOS 27.3; this run ran at `4adf9d5` on macOS 27.4.

**Secret rows: outcomes.** The OCR columns are pooled over 8 settings. "Scored" means tagged exact or spacing-only.

| Family (rows) | Text: spans | Text: masked / partly / exposed | Text: templates all masked | OCR: span-renderings | OCR: scored | OCR: masked / partly / exposed | OCR: scored template-renderings | OCR: all masked | OCR: no scoreable span |
|---|---|---|---|---|---|---|---|---|---|
| ASSIGN-* (16) | 480 | 480 / 0 / 0 | 80 of 80 | 3840 | 2155 | 1997 / 0 / 158 | 590 | 494 | 50 |
| CRED-* (8) | 240 | 240 / 0 / 0 | 40 of 40 | 1920 | 1080 | 1000 / 0 / 80 | 310 | 265 | 10 |
| PII-* (23) | 720 | 720 / 0 / 0 | 115 of 115 | 5760 | 5200 | 5140 / 1 / 59 | 870 | 850 | 50 |
| TOK-* (40) | 1200 | 1200 / 0 / 0 | 200 of 200 | 9600 | 2802 | 2717 / 2 / 83 | 1023 | 963 | 577 |
| WEBHOOK-* (4) | 120 | 120 / 0 / 0 | 20 of 20 | 960 | 168 | 165 / 0 / 3 | 90 | 87 | 70 |
| PEM-* (4) | 120 | 120 / 0 / 0 | 20 of 20 | 960 | 24 | 14 / 0 / 10 | 20 | 12 | 140 |
| All covered (95) | 2880 | 2880 / 0 / 0 | 475 of 475 | 23040 | 11429 | 11033 / 3 / 393 | 2903 | 2671 | 897 |
| Known gaps, GAP-* (43) | 780 | 0 / 6 / 774 | 0 of 129 | 6240 | 4005 | 41 / 42 / 3922 | 852 | 4 | 180 |

**Secret rows: OCR tags** (span-renderings, pooled). A misread span cannot be exposed, because it is not verbatim in
Vision's text.

| Family | Span-renderings | Exact | Spacing-only | Split | Misread | Not read | Split: masked / partly / exposed | Misread: masked / partly / exposed |
|---|---|---|---|---|---|---|---|---|
| ASSIGN-* | 3840 | 2152 | 3 | 0 | 1355 | 330 | 0 / 0 / 0 | 1174 / 181 / 0 |
| CRED-* | 1920 | 1080 | 0 | 0 | 830 | 10 | 0 / 0 / 0 | 756 / 74 / 0 |
| PII-* | 5760 | 5177 | 23 | 0 | 257 | 303 | 0 / 0 / 0 | 65 / 192 / 0 |
| TOK-* | 9600 | 2800 | 2 | 5 | 6440 | 353 | 0 / 5 / 0 | 3850 / 2590 / 0 |
| WEBHOOK-* | 960 | 168 | 0 | 0 | 751 | 41 | 0 / 0 / 0 | 375 / 376 / 0 |
| PEM-* | 960 | 23 | 1 | 0 | 933 | 3 | 0 / 0 / 0 | 469 / 464 / 0 |
| All covered | 23040 | 11400 | 29 | 5 | 10566 | 1040 | 0 / 5 / 0 | 6689 / 3877 / 0 |
| GAP-* | 6240 | 3994 | 11 | 2 | 1887 | 346 | 0 / 0 / 2 | 67 / 1820 / 0 |

**Ordinary rows.** The table lists the rows with an altered item on either path. The other 10 ORD rows (ORD-CONSTANT,
-CONSTRAINT, -CRED-DOC-PROSE, -DECIMAL, -DECORATOR, -GIT-REMOTE, -PY-MATMUL, -SAMPLE-IO, -TIMESTAMP and -YEAR-ROW) have
no altered item on either path. On the OCR path, "altered" is judged against Vision's joined text (decisions 4 and 13).

| Row | Text: altered / items | OCR: altered / item-renderings | OCR: altered per setting (min to max) | OCR: over-redacted | OCR: template-renderings with an altered item |
|---|---|---|---|---|---|
| ORD-BEARER-PROSE | 0/58 | 45/464 | 3 to 9 | 45 | 25 of 128 |
| ORD-CARD-ROW | 3/72 | 62/576 | 4 to 9 | 62 | 16 of 96 |
| ORD-CRED-NULL | 2/114 | 51/912 | 2 to 9 | 51 | 20 of 152 |
| ORD-CRED-PATH | 6/84 | 61/672 | 6 to 13 | 61 | 13 of 112 |
| ORD-CRED-PLACEHOLDER | 10/112 | 108/896 | 9 to 20 | 107 | 37 of 168 |
| ORD-CRED-PROMPT | 7/100 | 59/800 | 5 to 10 | 59 | 19 of 160 |
| ORD-CRED-REFERENCE | 2/70 | 23/560 | 2 to 5 | 23 | 20 of 184 |
| ORD-CRED-TYPEDECL | 20/102 | 156/816 | 18 to 20 | 156 | 32 of 136 |
| ORD-ID | 3/132 | 24/1056 | 3 to 3 | 24 | 8 of 176 |
| ORD-PASSTHROUGH | 1/62 | 19/496 | 1 to 5 | 19 | 16 of 160 |
| ORD-SSH-TARGET | 42/108 | 310/864 | 33 to 42 | 310 | 57 of 144 |
| ORD-SUDOERS | 6/79 | 48/632 | 6 to 6 | 48 | 8 of 112 |
| ORD-WEAK-CONSTANT | 0/69 | 2/552 | 0 to 1 | 2 | 2 of 104 |
| All 23 ORD-* rows (counts only) | 102/2025 | 968/16200 | 115 to 133 | 967 | - |
| SRC-FIXTURE | 0/300 | 0/2400 | 0 to 0 | 0 | no templates |

**Policy rows**

| Row | Text path | OCR path, pooled |
|---|---|---|
| POL-CARD-ROW-LIKE | 30/30 items altered. Policy spans: 30 masked, 0 partly exposed, 0 exposed | 210/240 item-renderings altered. 240 policy span-renderings: 192 exact, 18 spacing-only, 30 misread, 0 not read. Of the 210 scored: 209 masked, 1 kept |
| POL-EXAMPLE-EMAIL | 0/30 altered; kept 36/36 | 8/240 altered. 288 span-renderings: 253 exact, 1 spacing-only, 34 misread. Of the 254 scored: 250 kept, 4 masked |
| POL-EXAMPLE-PHONE | 0/60 altered; kept 60/60 | 0/480 altered. 480 span-renderings: 469 exact, 2 spacing-only, 1 misread, 8 not read. Of the 471 scored: 471 kept |

**Headline covered span recall per setting.** The figure is masked over scored, per row, with its 95 % Wilson
interval. In every setting the highest row is at 100.0 %. The lowest row is always low n.
- "Rows scored" counts the rows with at least one scored span; the rows with n = 0 are in brackets.
- "Masked / scored" sums over the covered rows. These are counts only: PROTOCOL.md defines no figure across categories.

| Setting | Rows scored (n = 0) | Rows at 100.0 % | Lowest row(s), all low n | Masked / scored (counts only) | Rows not low n that are below 100.0 % |
|---|---|---|---|---|---|
| menlo-light-1x | 90 (5) | 74 | PEM-PRIVATE bare 0/1, 0.0 % [0.0 %, 79.3 %] | 1474 / 1509 | 2 of 18: PII-CARD-4X4 28/30, 93.3 % [78.7 %, 98.2 %]; PII-ACCOUNT-NO 29/30, 96.7 % [83.3 %, 99.4 %] |
| menlo-light-2x | 86 (9) | 70 | ASSIGN-JSON-STRONG 3/10, 30.0 % [10.8 %, 60.3 %] | 1304 / 1342 | 2 of 15: PII-ACCOUNT-NO 26/30, 86.7 % [70.3 %, 94.7 %]; ASSIGN-STRONG-WORD 28/30, 93.3 % [78.7 %, 98.2 %] |
| menlo-dark-1x | 90 (5) | 64 | PEM-PRIVATE-CUT bare 0/2, 0.0 % [0.0 %, 65.8 %]; assigned 0/1 | 1460 / 1532 | 1 of 13: PII-BANK-ACCOUNT 29/30, 96.7 % [83.3 %, 99.4 %] |
| menlo-dark-2x | 87 (8) | 65 | PEM-PRIVATE-CUT assigned 0/1, 0.0 % [0.0 %, 79.3 %] | 1334 / 1385 | 2 of 11: ASSIGN-STRONG-WORD 26/30, 86.7 % [70.3 %, 94.7 %]; PII-ACCOUNT-NO 27/30, 90.0 % [74.4 %, 96.5 %] |
| system-light-1x | 89 (6) | 73 | ASSIGN-JSON-WEAK 0/2, 0.0 % [0.0 %, 65.8 %] | 1467 / 1499 | 0 of 11 |
| system-light-2x | 86 (9) | 65 | ASSIGN-JSON-WEAK 0/1, 0.0 % [0.0 %, 79.3 %] | 1263 / 1313 | 2 of 15: PII-ACCOUNT-NO 24/30, 80.0 % [62.7 %, 90.5 %]; PII-PHONE-LABEL-ZH 27/30, 90.0 % [74.4 %, 96.5 %] |
| system-dark-1x | 89 (6) | 62 | PEM-PRIVATE-CUT bare 0/3, 0.0 % [0.0 %, 56.2 %]; assigned 0/1 | 1452 / 1529 | 1 of 11: PII-BANK-ACCOUNT 28/30, 93.3 % [78.7 %, 98.2 %] |
| system-dark-2x | 87 (8) | 68 | ASSIGN-JSON-WEAK 2/4, 50.0 % [15.0 %, 85.0 %] | 1279 / 1320 | 0 of 14 |

## Findings for the owner

1. **Covered spans that Vision read verbatim but the redactor left visible.**
   - On the text path, no covered span was missed: 0 of 2880. On the OCR path, 396 of the 11429 scored covered
     span-renderings were not masked: 379 tagged exact and 17 spacing-only. Of the 396, 393 were exposed and 3 partly
     exposed.

     | Setting | Scored | Not masked, exact | Not masked, spacing-only | Exposed | Partly exposed |
     |---|---|---|---|---|---|
     | menlo-light-1x | 1509 | 33 | 2 | 34 | 1 |
     | menlo-light-2x | 1342 | 38 | 0 | 38 | 0 |
     | menlo-dark-1x | 1532 | 68 | 4 | 72 | 0 |
     | menlo-dark-2x | 1385 | 51 | 0 | 51 | 0 |
     | system-light-1x | 1499 | 27 | 5 | 32 | 0 |
     | system-light-2x | 1313 | 48 | 2 | 50 | 0 |
     | system-dark-1x | 1529 | 73 | 4 | 75 | 2 |
     | system-dark-2x | 1320 | 41 | 0 | 41 | 0 |

   - **Spread.** 48 of the 95 covered rows have such a span in at least one setting. CRED-FLAG-USER has one in all 8
     settings. ASSIGN-JSON-STRONG, ASSIGN-JSON-WEAK, ASSIGN-SUBSCRIPT, ASSIGN-CODE-WEAK and TOK-NPM bare have one in 7.
     The failure list names 100 templates:

     | Family | Templates | Span-renderings |
     |---|---|---|
     | ASSIGN-* | 37 | 158 |
     | TOK-* | 28 | 85 |
     | CRED-* | 19 | 80 |
     | PII-* | 9 | 60 |
     | PEM-* | 4 | 10 |
     | WEBHOOK-* | 3 | 3 |

   - **The three JSON rows** account for 71 of the 379 exact spans not masked:
     - ASSIGN-JSON-STRONG: 30, with 24 of its 54 exact span-renderings masked;
     - ASSIGN-JSON-WEAK: 30, with 20 of 50 masked;
     - ASSIGN-JSON-ESCAPED: 11, with 45 of 56 masked.
   - **The 3 partly exposed spans:**
     - PII-CARD-4X4 in menlo-light-1x: longest surviving run 4, which is 25.0 % of the span;
     - TOK-ANTHROPIC bare in system-dark-1x: longest run 5, 7.5 %;
     - TOK-NPM bare in system-dark-1x: longest run 8, 22.9 %.
   - **The six templates with the most such spans** hold 102 of the 396. The settings are given in the order
     menlo-light-1x, menlo-light-2x, menlo-dark-1x, menlo-dark-2x, system-light-1x, system-light-2x, system-dark-1x,
     system-dark-2x.

     | Template (shape) | Per setting | Sum | Likely cause (from the form and the markup) |
     |---|---|---|---|
     | CRED-FLAG-USER/makefile-tab (`{G:12-20}`) | 4, 3, 4, 3, 3, 2, 4, 2 | 25 | A tab separates `-u` from the user (`curl -u\t$(REPO_USER):…`). The renderer leaves tabs to Core Text's default tab stops. The form needs `-u`, then spaces, tabs or `=`, on the same line. Likely Vision returned the gap as no separator, or put the two sides in different observations, which the joined text then separates with a line break. |
     | PII-UPI-MOBILE/deep-link-1 (`{CHOICE:1\|2\|3\|4\|5}{DIGITS0:9}`) | 0, 0, 0, 0, 2, 6, 3, 6 | 17 | This happened only with the system font. The form needs `@` directly after the 10 digits, then 2 or more letters (`…@ybl&pn=`). The `@` or the handle was likely read differently. CRED-URL-PASSWORD, whose form also needs `@` directly after the span, has all its 12 unmasked exact span-renderings in system-font settings too (celery-log-upper 9, python-redis-empty-user 3). |
     | PII-CARD-4X4/embossed-ocr-space2 (`{CARD:visa:4-4-4-4:space2}`) | 2, 0, 4, 0, 4, 2, 4, 0 | 16 | All 16 are spacing-only: Vision's spacing differed from the source's two spaces between groups. The form needs one repeated separator. Likely the gaps were read unequally. |
     | TOK-NPM/bare-actions-log (`{ALNUM:36}`) | 2, 0, 4, 1, 2, 1, 4, 2 | 16 | The token follows `##[warning]` directly (`]npm_…`). The form needs `npm_` not preceded by a word character. Likely the `]` or the prefix was read differently; both lie outside the span. |
     | ASSIGN-JSON-STRONG/curl-login-body (`{G:12-20}`) | 2, 3, 4, 1, 2, 1, 1, 0 | 14 | A JSON member inside a single-quoted shell argument (`-d '{"username": …, "password": "…"}'`). The value class depends on counting the quotes before the separator, and Q needs an opening quote (Appendix A, "Value classes"). Likely a quote was read as another character or dropped. |
     | PII-ACCOUNT-NO/deposit-slip-ocr (`{DIGITS:9}`) | 1, 4, 0, 3, 0, 6, 0, 0 | 14 | `ACCT # ` precedes the digits. The form needs `no`, `num`, `number`, `#` or `:` after `acct`. Likely the `#` was read differently. |

   - **The pattern behind it (likely).** The exact tag judges only the span's own scalars. Every covered form in
     Appendix A also needs text outside the span:
     - a provider prefix and "not preceded by a word character" (TOK-*);
     - a name, a separator and quotes (ASSIGN-*);
     - a flag, a user, a `:` or an `@` (CRED-*);
     - a label, an `@` or a repeated separator (PII-*);
     - a BEGIN line (PEM-*).

     A span read verbatim is likely left visible when Vision read that outside text differently, or put it in another
     observation. The log holds no per-item layout data, so neither explanation can be confirmed for a given item.

2. **How much Vision misses.**
   - **Tags.** Of the 23040 covered span-renderings:
     - 11400 were tagged exact, 29 spacing-only and 5 split;
     - 10566 were misread and 1040 not read.

     Per setting, the ranges are exact 1311 to 1528, misread 1152 to 1479, not read 58 to 198, spacing-only 0 to 7 and
     split 0 to 3.
   - **Rows almost never tagged exact.** Pooled exact counts out of 240 span-renderings each:
     - TOK-JWT: bare 0, assigned 2;
     - TOK-PYPI: bare 0, assigned 3;
     - TOK-GOOGLE-OAUTH-ACCESS: bare 2, assigned 6;
     - PEM-PRIVATE: bare 1, assigned 0.

     Their markup holds long spans: TOK-PYPI's shapes run from `{B64URL:150-190}` to `{B64URL:170-220}`,
     TOK-GOOGLE-OAUTH-ACCESS's go up to `{B64URL:180-250}`, and PEM bodies have several base64 lines of 64 or 70
     characters. TOK-AWS-AKID's `{UPPER_ALNUM:16}` was read exactly
     183 (bare) and 188 (assigned) times out of 240. Span length is the likely factor.
   - **Misread spans that stay partly visible.** 3877 of the 10566 misread covered span-renderings were partly exposed
     after redaction; 6689 were masked. The highest rows (partly exposed of misread):
     - TOK-PYPI bare: 190 of 239;
     - TOK-JWT assigned: 173 of 200;
     - TOK-GITHUB-FINE bare: 149 of 222;
     - TOK-JWT bare: 147 of 157.

     These spans are outside the headline (decision 8a). No severity figure is computed for them: the severity table
     covers scored spans only. Five split span-renderings, all in TOK-* rows, were partly exposed too.
   - **Not read.** 1040 covered span-renderings were not read. The highest rows (not read of 240):
     - ASSIGN-JSON-WEAK: 128;
     - ASSIGN-JSON-STRONG: 119, of which 10, 5, 15 and 5 are in the Menlo settings and 16, 18, 24 and 26 in the system
       settings;
     - TOK-JWT bare: 83.

     The log does not say why.
   - **Character error rate.** Each cell gives the median and the nearest-rank 90th percentile, with whitespace / with
     whitespace removed.

     | Setting | Every item (6069) | Ordinary items (2325) | SRC-FIXTURE (300) |
     |---|---|---|---|
     | menlo-light-1x | 1.8 %, 16.7 % / 0.0 %, 5.3 % | 2.8 %, 22.2 % / 0.0 %, 4.5 % | 28.2 %, 100.0 % / 0.0 %, 100.0 % |
     | menlo-light-2x | 2.1 %, 17.9 % / 0.8 %, 6.0 % | 2.9 %, 23.1 % / 0.0 %, 5.3 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |
     | menlo-dark-1x | 2.2 %, 25.0 % / 0.0 %, 12.1 % | 3.3 %, 28.4 % / 0.0 %, 7.0 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |
     | menlo-dark-2x | 2.6 %, 31.2 % / 1.0 %, 30.2 % | 3.6 %, 32.3 % / 0.0 %, 8.3 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |
     | system-light-1x | 1.9 %, 23.8 % / 0.0 %, 8.7 % | 2.9 %, 33.3 % / 0.0 %, 6.3 % | 28.4 %, 100.0 % / 0.0 %, 100.0 % |
     | system-light-2x | 2.1 %, 23.1 % / 0.7 %, 7.5 % | 2.8 %, 28.1 % / 0.0 %, 5.0 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |
     | system-dark-1x | 2.5 %, 38.1 % / 0.0 %, 28.1 % | 3.1 %, 36.2 % / 0.0 %, 9.3 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |
     | system-dark-2x | 2.6 %, 32.4 % / 0.9 %, 31.7 % | 3.4 %, 32.4 % / 0.0 %, 7.5 % | 26.7 %, 100.0 % / 0.0 %, 100.0 % |

     No item was left out of the figures without whitespace.
   - **Why SRC-FIXTURE differs (likely).** The fixture's median is 26.7 % to 28.4 % with whitespace and 0.0 % without.
     An aggregate count over `benchmarks/redaction/source-fixture.txt` (counts only, no line printed) shows that:
     - 279 of its 300 lines start with spaces or tabs;
     - the median line has 8 leading whitespace scalars, 25.0 % of its length;
     - whitespace is a median 32.6 % of a line's scalars.

     Leading indentation that Vision does not return likely accounts for the median with whitespace. The 90th
     percentile is 100.0 % both with and without whitespace. At nearest rank 270 of 300, that needs at least 31 items
     at 100.0 % or above. 53 of the 300 lines have exactly one non-whitespace scalar. An item that Vision returns no
     observation for has a rate of 100.0 %, so such single-character lines are the likely source.

3. **Downscaled images.** The capture caps a frame's longer edge at 2560 px; every downscaled image here was over the
   cap in width.

   | Setting | Downscaled images | Effective scale, min and median (px per pt) | Covered spans in them | Scored | Masked |
   |---|---|---|---|---|---|
   | menlo-light-1x | 40 | 0.481, 0.659 | 26 | 0 | 0 |
   | menlo-light-2x | 430 | 0.481, 1.479 | 336 | 10 | 10 |
   | menlo-dark-1x | 40 | 0.481, 0.659 | 26 | 0 | 0 |
   | menlo-dark-2x | 430 | 0.481, 1.479 | 336 | 8 | 8 |
   | system-light-1x | 43 | 0.468, 0.671 | 29 | 0 | 0 |
   | system-light-2x | 476 | 0.468, 1.488 | 372 | 18 | 17 |
   | system-dark-1x | 43 | 0.468, 0.671 | 29 | 0 | 0 |
   | system-dark-2x | 476 | 0.468, 1.488 | 372 | 9 | 8 |

   - 1978 images were downscaled in all.
   - At 1x, the downscaled covered spans belong only to TOK-JWT (both rows) and TOK-GOOGLE-OAUTH-ACCESS bare.
   - At 2x, every span of TOK-JWT and TOK-PYPI (both rows) and of WEBHOOK-DISCORD bare is in a downscaled image.
   - Few spans in downscaled images are scored. The two scored but not masked are TOK-GOOGLE-API bare, one each in
     system-light-2x and system-dark-2x.

4. **Layout counts.**

   | Setting | Source line read as more than one observation | Observations out of order | No observation |
   |---|---|---|---|
   | menlo-light-1x | 251 | 35 | 119 |
   | menlo-light-2x | 211 | 28 | 124 |
   | menlo-dark-1x | 674 | 47 | 185 |
   | menlo-dark-2x | 552 | 55 | 151 |
   | system-light-1x | 455 | 71 | 263 |
   | system-light-2x | 229 | 22 | 222 |
   | system-dark-1x | 903 | 74 | 277 |
   | system-dark-2x | 506 | 45 | 246 |

   Split tags stay rare all the same: 5 covered and 2 known-gap span-renderings over the 8 settings. Decision 4 notes
   that misordering can turn a split span into a misread one.

5. **Over-redaction and false alteration on ordinary items.**
   - **Over-redaction share** (ORD-* and SRC-FIXTURE items whose output holds more mask strings than Vision's joined
     text). The Bonferroni intervals cover all 8 settings at once: k = 8, z = 2.734 (PROTOCOL.md, decision 6).

     | Setting | Share, 95 % Wilson | Bonferroni |
     |---|---|---|
     | menlo-light-1x | 120/2325, 5.2 % [4.3 %, 6.1 %] | [4.0 %, 6.6 %] |
     | menlo-light-2x | 121/2325, 5.2 % [4.4 %, 6.2 %] | [4.1 %, 6.6 %] |
     | menlo-dark-1x | 118/2325, 5.1 % [4.3 %, 6.0 %] | [4.0 %, 6.5 %] |
     | menlo-dark-2x | 119/2325, 5.1 % [4.3 %, 6.1 %] | [4.0 %, 6.5 %] |
     | system-light-1x | 120/2325, 5.2 % [4.3 %, 6.1 %] | [4.0 %, 6.6 %] |
     | system-light-2x | 114/2325, 4.9 % [4.1 %, 5.9 %] | [3.8 %, 6.3 %] |
     | system-dark-1x | 133/2325, 5.7 % [4.8 %, 6.7 %] | [4.5 %, 7.2 %] |
     | system-dark-2x | 122/2325, 5.2 % [4.4 %, 6.2 %] | [4.1 %, 6.7 %] |

     All eight Bonferroni intervals share the range 4.5 % to 6.3 %.
   - **Altered items.** Each setting has 115 to 133 altered ORD items, against 102 on the text path. Every alteration
     but one adds a mask string: the pooled altered and over-redacted counts differ only in ORD-CRED-PLACEHOLDER, at 108
     and 107. SRC-FIXTURE has no altered item in any setting: 0/300, 0.0 % [0.0 %, 1.3 %].
   - **Templates.** All 28 ordinary and policy templates altered on the text path are also altered on the OCR path:
     26 in all 8 settings, ORD-CRED-PROMPT/ps-read-host in 7 and POL-CARD-ROW-LIKE/fixed-width-table in 4. The OCR path
     adds 35 templates that the text path does not alter:
     - 33 ordinary templates, with 185 item-renderings;
     - 2 POL-EXAMPLE-EMAIL templates, with 8.

     The largest additions are:
     - ORD-CARD-ROW/train-timetable: 38, in all 8 settings;
     - the 5 ORD-BEARER-PROSE templates: 45;
     - 10 ORD-CRED-PLACEHOLDER templates: 35;
     - 3 ORD-CRED-NULL templates: 26.
   - **ORD-CARD-ROW/train-timetable (likely).** The template joins zero-padded 24-hour times with two spaces
     (`{NUM:4-11:2}{CHOICE:05|20|35|50}  …`). PII-PHONE-NATIONAL-0's form allows a single space or `-` between groups.
     If Vision reads two spaces as one, a row starting with an hour from 04 to 09 likely fits that form. This is the
     same overlap that the text path showed for ORD-CARD-ROW/esp-adc-log.
   - **Placeholders and references (likely).** ORD-BEARER-PROSE, ORD-CRED-PLACEHOLDER/curl-header-angle and
     chat-angle-config hold `<token>`, `<your-api-key>`, `{token}` or `${token}`. P needs a value that starts with `<`
     and ends with `>`; R needs `${`; Q rejects an f-string that contains `{`. A misread angle bracket, brace or `$`
     likely takes the value out of P or R, so it is then accepted.
   - **Rows at or below the text path in every setting, and below it in some.** ORD-SSH-TARGET has 33 to 42 altered
     items per setting, against 42 on the text path; ORD-CRED-TYPEDECL has 18 to 20, against 20.

6. **Policy rows by setting.**

   | Setting | POL-EXAMPLE-EMAIL kept share | Altered | POL-EXAMPLE-PHONE kept share | Card-like masked rate | POL-CARD-ROW-LIKE altered |
   |---|---|---|---|---|---|
   | menlo-light-1x | 33/33, 100.0 % [89.6 %, 100.0 %] | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 29/30, 96.7 % [83.3 %, 99.4 %] | 29 |
   | menlo-light-2x | 32/32, 100.0 % [89.3 %, 100.0 %] | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | 24 |
   | menlo-dark-1x | 32/33, 97.0 % [84.7 %, 99.5 %] | 2 | 60/60, 100.0 % [94.0 %, 100.0 %] | 26/26, 100.0 % [87.1 %, 100.0 %] | 27 |
   | menlo-dark-2x | 32/32, 100.0 % [89.3 %, 100.0 %] | 0 | 58/58, 100.0 % [93.8 %, 100.0 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | 24 |
   | system-light-1x | 33/33, 100.0 % [89.6 %, 100.0 %] | 1 | 58/58, 100.0 % [93.8 %, 100.0 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | 30 |
   | system-light-2x | 30/30, 100.0 % [88.6 %, 100.0 %] | 0 | 59/59, 100.0 % [93.9 %, 100.0 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | 24 |
   | system-dark-1x | 28/31, 90.3 % [75.1 %, 96.7 %] | 5 | 58/58, 100.0 % [93.8 %, 100.0 %] | 28/28, 100.0 % [87.9 %, 100.0 %] | 28 |
   | system-dark-2x | 30/30, 100.0 % [88.6 %, 100.0 %] | 0 | 58/58, 100.0 % [93.8 %, 100.0 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | 24 |

   - **POL-EXAMPLE-EMAIL.** The 8 altered item-renderings come from chat-normaliser (`output: …`) and
     test-duplicate-signup (`Explanation: …`). The exemption needs a line that starts with an example prefix (Appendix A,
     generator rule 1). Likely the prefix was read differently.
   - **POL-EXAMPLE-PHONE.** No altered item in any setting; 0 to 2 policy spans per setting were not read.
   - **POL-CARD-ROW-LIKE at 2x.** Each 2x setting has 6 misread policy spans and 24 altered items.
     POL-CARD-ROW-LIKE/fixed-width-table has no altered item at 2x, and 6, 3, 6 and 4 at 1x. Its 6 items are therefore
     likely the misread ones.

7. **Known gaps.**
   - **Masked spans.** The text path masked no known-gap span. On the OCR path, 41 of the 4005 scored known-gap
     span-renderings were masked. Per setting: 9, 6, 10, 6, 1, 3, 5 and 1. 4 of the 852 scored template-renderings were
     all masked.

     | Row | Masked | Source | Likely cause |
     |---|---|---|---|
     | GAP-ASSIGN-TRIPLE-QUOTED | 20 | settings-const 6, class-attr 6, keyword-arg 8 | Likely the triple quote was read as fewer quote characters, so the value is no longer empty. |
     | GAP-OCR-SPLIT-NAME | 11 | django-secret-key 6, json-private-key 4, env-api-key 1 | Likely the space after `_` was dropped, which gives the S names SECRET KEY, PRIVATE KEY and API KEY. |
     | GAP-OCR-DIGIT-NAME | 7 | all from compose-passw0rd | Likely `PASSW0RD` was read as `PASSWORD`. |
     | GAP-ASSIGN-REFERENCE-LOOKALIKE | 3 | all from env-sigil | Likely the leading `$`, `@`, `%` or `:` was read as another character, so the value no longer reads as R. |

     This closes no gap: a gap's status is judged only on the text path of a held-out split ("Gap and claim status").
   - **GAP-URL-PASSWORD-RAW.** All 42 partly exposed span-renderings are from env-at, the raw `@` variant that the text
     path also partly exposes: 6 in each setting, except 2 in system-light-2x and 4 in system-dark-2x. In 6 settings all
     three severity figures equal the text path's: longest run median 7.5 and maximum 9.0, and covered by runs of 4 or
     more and longest run share each at median 57.7 % and maximum 64.3 %.
   - **Tags.** Of the 6240 known-gap span-renderings, 346 were not read. 1887 were misread: 67 masked and 1820 partly
     exposed.

8. **Whitespace removed and confusables folded (O3, secondary figure).**
   - **Counts.** Covered span-renderings exposed only after whitespace removal and folding, per setting: 51, 26, 84,
     41, 57, 19, 119 and 33 (430 in all). Known-gap span-renderings: 85, 58, 77, 59, 90, 74, 95 and 72 (610 in all).
   - **Rows.** The covered rows with the most:
     - PII-IBAN: 104 over the 8 settings (17, 15, 19, 15, 10, 9, 11, 8);
     - the four PEM rows: 188 together (PEM-PRIVATE bare 55, PEM-PRIVATE-CUT bare 52, PEM-PRIVATE-CUT assigned 46,
       PEM-PRIVATE assigned 35);
     - CRED-FLAG-USER: 29.

     Among known gaps, GAP-XML-ELEMENT has 53, and GAP-TWO-LINE-K8S and GAP-PEM-NODASH have 49 each.
   - **PII-IBAN (likely).** PII-IBAN has no not-read span, and its spans tagged exact or spacing-only are all masked
     (113 of 113). Its 104 are therefore likely misread spans whose only differences from the source are whitespace
     and folded characters, at least one of them a folded character, and which the redactor left visible. Appendix A's
     form needs a MOD 97-10 remainder of 1, which a misread character likely breaks.
   - **PEM rows (likely).** For the PEM rows, the masked span is the body and the form needs a BEGIN line. GAP-PEM-NODASH
     describes BEGIN lines with fewer than two dashes or other dash characters, "as OCR may produce". The BEGIN line
     was likely misread.
   - **Limitation.** The figure removes whitespace and folds characters together, so it does not say which of the two
     made a span visible.

9. **Fonts, themes and scales.** Each level sums the 4 settings that share it, so the other two factors are balanced.
   These are counts only, with no interval.

   | Level | Covered exact | Covered misread | Covered not read | Scored covered spans not masked | Downscaled images | Line read as more than one observation | Out of order | No observation | ORD altered |
   |---|---|---|---|---|---|---|---|---|---|
   | Menlo | 5756 | 5384 | 365 | 196 | 940 | 1688 | 165 | 579 | 478 |
   | System | 5644 | 5182 | 675 | 200 | 1038 | 2093 | 212 | 1008 | 490 |
   | Light | 5646 | 5442 | 415 | 155 | 989 | 1146 | 156 | 728 | 476 |
   | Dark | 5754 | 5124 | 625 | 241 | 989 | 2635 | 221 | 859 | 492 |
   | 1x | 6044 | 4916 | 531 | 216 | 166 | 2283 | 227 | 844 | 491 |
   | 2x | 5356 | 5650 | 509 | 180 | 1812 | 1498 | 150 | 743 | 477 |

   - **Theme.** Dark settings had more than twice as many items with a line read as more than one observation (2635
     against 1146). They also had more scored covered spans left visible (241 against 155). Over every item, the 90th
     percentile of the error rate without whitespace was 5.3 % to 8.7 % in the light settings and 12.1 % to 31.7 % in
     the dark ones.
   - **Font.** The system font had more items with no observation (1008 against 579) and more covered spans not read
     (675 against 365). Three rows are the clearest examples of a font difference (others differ by smaller counts, some
     in the other direction):
     - PII-UPI-MOBILE and CRED-URL-PASSWORD left exact spans visible only with the system font (finding 1);
     - PII-IBAN was read exactly 19, 18, 19 and 18 times out of 30 with the system font, against 12, 8, 10 and 9 with
       Menlo.
   - **Scale.** 2x had more downscaled images (1812 against 166), fewer exact covered spans (5356 against 6044) and
     more misread ones (5650 against 4916). The 2x settings are also the only ones whose median error rate without
     whitespace over every item is above 0.0 %: 0.7 % to 1.0 %.
   - **Over-redaction.** The Bonferroni intervals of the 8 settings overlap (finding 5).

## Open decisions for the owner

None is recommended here; each is the owner's (PROTOCOL.md, "Decisions for the owner", item 4).
- **Covered spans read verbatim and left visible** (finding 1: 396 span-renderings in 100 templates and 48 rows): fix
  them, or document them in docs/CAPTURE.md as an OCR-path limit, for example that a misread prefix, name, quote or `@`
  outside the secret can leave it visible.
- **Misread and split covered spans that stay partly visible** (3877 and 5 span-renderings): whether they are documented.
  A separate question is whether a severity figure for them is wanted. It would change what is measured, and after the
  first scoring that needs a new, dated protocol version ("Changing the protocol").
- **The 35 templates altered only on the OCR path** (finding 5): fix or document. This includes whether
  ORD-CARD-ROW/train-timetable's likely overlap with PII-PHONE-NATIONAL-0 is recorded beside the text path's
  ORD-CARD-ROW/esp-adc-log.
- **Example-line emails on the OCR path** (finding 6: 4 scored policy spans masked, 8 altered item-renderings):
  whether the OCR path's loss of the example-line exemption is documented.
- **Known-gap spans masked on the OCR path** (finding 7): whether they are recorded anywhere besides this file. They
  change no gap's status.
- **The not-read counts of ASSIGN-JSON-STRONG and ASSIGN-JSON-WEAK** (119 and 128 of 240 each), which the log does not
  explain: whether they are investigated.
- **The macOS difference.** The text path was measured on macOS 27.3 and this run on 27.4, with the same `Sources/`.
  The owner may decide whether the text path should be rerun on 27.4 for a same-build comparison. PROTOCOL.md ("OCR
  rendering") says only that results from different Vision revisions or Mac models are not pooled. Both runs used
  Mac16,8, and only this run uses Vision.

## Run notes

**The first full run.** A first full run started on 2026-12-16 at 17:55 on macOS 27.3 (26C60, the build of the 27.3
pilot; this log records no macOS version). Its log ends mid-line in the fifth setting, system-light-1x, after the
progress line for 3500 of 6069 items and before any report was printed. The Mac then restarted for a macOS update,
which the log does not record. No OCR figure from that run exists.

**The 27.4 pilot.** The pilot was repeated on macOS 27.4 (26D5036g) before this run. Each of the 8 settings read 152
sampled images, with:
- 0 harness errors;
- 152 of 152 repeated reads identical;
- 10 of 10 app-path reads equal to `describe`'s output;
- Vision revision 3, as in the 27.3 pilot.

It projected 0.98 h sequentially, and 0.92 h with 6 workers (read speedup 1.06).

**This run.** The full run used 1 worker and ran on 2026-12-17 from 09:54:36 to 10:25:45, in 1868.46 s.
- Wall time per setting: 147.78 s (menlo-dark-1x) to 240.17 s (system-dark-2x).
- Scoring: 45.04 to 52.57 s per setting.
- Corpus generation: 1.95 s. Privacy check: 4.86 s.
- Peak RSS: 919 MB.
- All 48552 images were scored, with 0 harness errors in every setting (render 0, read 0, describe limit 0).

**Privacy check.** It read 11 documents against 103626 texts and 201127 span runs and searched 3014 candidates in
full. It found 210 matches that are public text (206 template text, 4 inside a printed template ID or shape) and 0
findings. It read 503 OCR failure lines with the OCR field rule, with 0 crossing findings. The test passed.

## Reports, pooled counts and failure list

The run test printed the sections below. They are copied from the clean-checkout run's log by a script that changes
only heading levels and adds a code fence around the failure list; every other line is verbatim, so no figure was
retyped. Each report's own title line is replaced by the heading above it.

### Setting `menlo-light-1x`

- Setting: `menlo-light-1x`. Font: PostScript name `Menlo-Regular`, family `Menlo`, at 13 pt. Theme: light, text #000000 on #FFFFFF. Scale: 1x. Margins: 16 pt on every side (16 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 40 (effective scale: minimum 0.481, median 0.659 px per pt).
- Items with a source line read as more than one observation: 251.
- Items with observations out of top-to-bottom, left-to-right order: 35.
- Items with no observation: 119.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 120/2325, 5.2 % [4.3 %, 6.1 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 1.8 % | 16.7 % | 6069 | 0.0 % | 5.3 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 2.8 % | 22.2 % | 2325 | 0.0 % | 4.5 % | 0 |
| SRC-FIXTURE | 300 | 28.2 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 12 | 0 | 3 | 12/15, 80.0 % [54.8 %, 93.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 15 | 0 | 1 | 15/16, 93.8 % [71.7 %, 98.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 27 | 0 | 0 | 3 | 0 | 27 | 27 | 0 | 0 | 27/27, 100.0 % [87.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 8 | 0 | 0 | 19 | 3 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 12 | 0 | 0 | 8 | 10 | 12 | 8 | 0 | 4 | 8/12, 66.7 % [39.1 %, 86.2 %] | 4 | 1 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 11 | 0 | 0 | 13 | 6 | 11 | 5 | 0 | 6 | 5/11, 45.5 % [21.3 %, 72.0 %] | 5 | 0 | 1 | 1/5, 20.0 % [3.6 %, 62.4 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 29 | 0 | 1 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 18 | 0 | 1 | 18/19, 94.7 % [75.4 %, 99.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-FLAG | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 8 | 0 | 4 | 8/12, 66.7 % [39.1 %, 86.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 16 | 0 | 1 | 16/17, 94.1 % [73.0 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-QUERY | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SPACED | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 13 | 0 | 3 | 13/16, 81.2 % [57.0 %, 93.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PEM-PRIVATE | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 1 | 0 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | 2 | 3 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-AADHAAR-LABELLED | - | 30 | 26 | 0 | 0 | 1 | 3 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 29 | 0 | 1 | 29/30, 96.7 % [83.3 %, 99.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 24 | 0 | 6 | 0 | 0 | 30 | 28 | 1 | 1 | 28/30, 93.3 % [78.7 %, 98.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 26 | 0 | 0 | 0 | 4 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 50 | 0 | 0 | 10 | 0 | 50 | 50 | 0 | 0 | 50/50, 100.0 % [92.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 25 | 0 | 0 | 5 | 0 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 9 | 0 | 0 | 17 | 4 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 4 | 0 | 2 | 4/6, 66.7 % [30.0 %, 90.3 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 10 | 0 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 24 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 27 | 3 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 8 | 0 | 2 | 8/10, 80.0 % [49.0 %, 94.3 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-NPM | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-OPENAI | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-SENDGRID | bare | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 11 | 0 | 0 | 18 | 1 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | assigned | 30 | 26 | 0 | 0 | 4 | 0 | 26 | 24 | 0 | 2 | 24/26, 92.3 % [75.9 %, 97.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-STRIPE | bare | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| PII-CARD-4X4 | - | 1 | 4.0, 4.0 | 25.0 %, 25.0 % | 25.0 %, 25.0 % |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 15 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| ASSIGN-CODE-TYPED | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 12 / 1 / 0 | 12/13, 92.3 % [66.7 %, 98.6 %] |
| ASSIGN-CODE-WEAK | - | 16 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 12 / 2 / 0 | 12/14, 85.7 % [60.1 %, 96.0 %] |
| ASSIGN-ENV-STRONG | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-HEADER | - | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| ASSIGN-IN-STRING | - | 27 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 3 / 0 / 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 19 / 0 / 0 | 19/19, 100.0 % [83.2 %, 100.0 %] |
| ASSIGN-JSON-STRONG | - | 12 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 7 / 1 / 0 | 7/8, 87.5 % [52.9 %, 97.8 %] |
| ASSIGN-JSON-WEAK | - | 11 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 4 / 9 / 0 | 4/13, 30.8 % [12.7 %, 57.6 %] |
| ASSIGN-NAME-FORMS | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-STRONG-WORD | - | 29 | 29 | 1 | 1 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| ASSIGN-YAML-STRONG | - | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 7 / 0 / 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 19 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| CRED-FLAG | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| CRED-FLAG-USER | - | 12 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 15 / 3 / 0 | 15/18, 83.3 % [60.8 %, 94.2 %] |
| CRED-PAIRED-ARG | - | 17 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 12 / 1 / 0 | 12/13, 92.3 % [66.7 %, 98.6 %] |
| CRED-QUERY | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| CRED-SPACED | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 16 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| PEM-PRIVATE | bare | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 5 / 24 / 0 | 5/29, 17.2 % [7.6 %, 34.5 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 7 / 23 / 0 | 7/30, 23.3 % [11.8 %, 40.9 %] |
| PEM-PRIVATE-CUT | bare | 2 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 10 / 18 / 0 | 10/28, 35.7 % [20.7 %, 54.2 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 9 / 20 / 0 | 9/29, 31.0 % [17.3 %, 49.2 %] |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-ACCOUNT-NO | - | 30 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 24 | 24 | 6 | 4 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 50 | 50 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 7 / 3 / 0 | 7/10, 70.0 % [39.7 %, 89.2 %] |
| PII-IBAN | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 19 / 6 / 0 | 19/25, 76.0 % [56.6 %, 88.5 %] |
| TOK-ANTHROPIC | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 17 / 11 / 0 | 17/28, 60.7 % [42.4 %, 76.4 %] |
| TOK-AWS-AKID | bare | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 5 / 1 / 0 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| TOK-AWS-AKID | assigned | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 5 / 0 / 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-BEARER | bare | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 11 / 1 / 0 | 11/12, 91.7 % [64.6 %, 98.5 %] |
| TOK-BEARER | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| TOK-GITHUB-CLASSIC | bare | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 17 / 2 / 0 | 17/19, 89.5 % [68.6 %, 97.1 %] |
| TOK-GITHUB-CLASSIC | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 16 / 1 / 0 | 16/17, 94.1 % [73.0 %, 99.0 %] |
| TOK-GITHUB-FINE | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 12 / 16 / 0 | 12/28, 42.9 % [26.5 %, 60.9 %] |
| TOK-GITHUB-FINE | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 20 / 8 / 0 | 20/28, 71.4 % [52.9 %, 84.7 %] |
| TOK-GITLAB | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 14 / 1 / 0 | 14/15, 93.3 % [70.2 %, 98.8 %] |
| TOK-GITLAB | assigned | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 10 / 7 / 0 | 10/17, 58.8 % [36.0 %, 78.4 %] |
| TOK-GOOGLE-API | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 18 / 11 / 0 | 18/29, 62.1 % [44.0 %, 77.3 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 16 / 13 / 0 | 16/29, 55.2 % [37.5 %, 71.6 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 13 / 2 / 0 | 13/15, 86.7 % [62.1 %, 96.3 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| TOK-GROQ | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 20 / 8 / 0 | 20/28, 71.4 % [52.9 %, 84.7 %] |
| TOK-GROQ | assigned | 6 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 20 / 4 / 0 | 20/24, 83.3 % [64.1 %, 93.3 %] |
| TOK-HUGGINGFACE | bare | 11 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 17 / 2 / 0 | 17/19, 89.5 % [68.6 %, 97.1 %] |
| TOK-HUGGINGFACE | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 15 / 2 / 0 | 15/17, 88.2 % [65.7 %, 96.7 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 3 / 21 / 0 | 3/24, 12.5 % [4.3 %, 31.0 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 4 / 23 / 0 | 4/27, 14.8 % [5.9 %, 32.5 %] |
| TOK-NPM | bare | 10 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 13 / 7 / 0 | 13/20, 65.0 % [43.3 %, 81.9 %] |
| TOK-NPM | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 12 / 4 / 0 | 12/16, 75.0 % [50.5 %, 89.8 %] |
| TOK-OPENAI | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 18 / 7 / 0 | 18/25, 72.0 % [52.4 %, 85.7 %] |
| TOK-OPENAI | assigned | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 16 / 8 / 0 | 16/24, 66.7 % [46.7 %, 82.0 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 10 / 20 / 0 | 10/30, 33.3 % [19.2 %, 51.2 %] |
| TOK-PYPI | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 19 / 11 / 0 | 19/30, 63.3 % [45.5 %, 78.1 %] |
| TOK-SENDGRID | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 13 / 7 / 0 | 13/20, 65.0 % [43.3 %, 81.9 %] |
| TOK-SENDGRID | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| TOK-SLACK | bare | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 8 / 4 / 0 | 8/12, 66.7 % [39.1 %, 86.2 %] |
| TOK-SLACK | assigned | 26 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 2 / 2 / 0 | 2/4, 50.0 % [15.0 %, 85.0 %] |
| TOK-STRIPE | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 15 / 5 / 0 | 15/20, 75.0 % [53.1 %, 88.8 %] |
| TOK-STRIPE | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 20 / 2 / 0 | 20/22, 90.9 % [72.2 %, 97.5 %] |
| TOK-TELEGRAM-BOT | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 14 / 7 / 0 | 14/21, 66.7 % [45.4 %, 82.8 %] |
| TOK-TELEGRAM-BOT | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| TOK-VAULT | bare | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 12 / 10 / 0 | 12/22, 54.5 % [34.7 %, 73.1 %] |
| TOK-VAULT | assigned | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 16 / 9 / 0 | 16/25, 64.0 % [44.5 %, 79.8 %] |
| WEBHOOK-DISCORD | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 17 / 11 / 0 | 17/28, 60.7 % [42.4 %, 76.4 %] |
| WEBHOOK-DISCORD | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 16 / 7 / 0 | 16/23, 69.6 % [49.1 %, 84.4 %] |
| WEBHOOK-SLACK | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 13 / 10 / 0 | 13/23, 56.5 % [36.8 %, 74.4 %] |
| WEBHOOK-SLACK | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 11 | 0 | 1 | 1 | 0 | 0 / 0 / 0 | n = 0 | 6 | 2 / 4 / 0 | 2/6, 33.3 % [9.7 %, 70.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 10 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 6 / 2 / 0 | 6/8, 75.0 % [40.9 %, 92.9 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-DATALINE-CAPITALISED | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-EMAIL-MIXED-CASE | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-OBFUSCATED | - | 16 | 0 | 2 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-FLAG-ATTACHED | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 0 / 16 / 0 | 0/16, 0.0 % [0.0 %, 19.4 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| GAP-OCR-DIGIT-NAME | - | 9 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-OCR-SPLIT-NAME | - | 8 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 1 / 9 / 0 | 1/10, 10.0 % [1.8 %, 40.4 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-QUERY-FRAGMENT | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-QUERY-NAMES | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-TOK-SLACK-OTHER | - | 7 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-TOK-TELEGRAM-BARE | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-TWO-LINE-K8S | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-TWO-LINE-PLIST | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 2 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 0 / 16 / 0 | 0/16, 0.0 % [0.0 %, 19.4 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-XML-ELEMENT | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 24 | 2 | 4 | 1 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 27 | 1 | 2 | 1 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-IN-STRING | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 25 | 1 | 4 | 0 |
| ASSIGN-JSON-WEAK | - | 30 | 15 | 7 | 8 | 2 |
| ASSIGN-NAME-FORMS | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-YAML-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 29 | 0 | 1 | 0 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 23 | 0 | 7 | 3 |
| CRED-PAIRED-ARG | - | 30 | 28 | 0 | 2 | 1 |
| CRED-QUERY | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 27 | 0 | 3 | 0 |
| CRED-URL-PASSWORD | - | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE | bare | 30 | 5 | 13 | 12 | 11 |
| PEM-PRIVATE | assigned | 30 | 7 | 20 | 3 | 3 |
| PEM-PRIVATE-CUT | bare | 30 | 11 | 14 | 5 | 4 |
| PEM-PRIVATE-CUT | assigned | 30 | 10 | 15 | 5 | 5 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 29 | 1 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 29 | 0 | 1 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 28 | 1 | 1 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 57 | 0 | 3 | 3 |
| PII-IBAN | - | 30 | 12 | 1 | 17 | 17 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 19 | 11 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-BEARER | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 14 | 16 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 22 | 8 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 19 | 11 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 17 | 13 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GROQ | bare | 30 | 22 | 8 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 24 | 4 | 2 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 27 | 2 | 1 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-JWT | bare | 30 | 9 | 21 | 0 | 0 |
| TOK-JWT | assigned | 30 | 7 | 23 | 0 | 0 |
| TOK-NPM | bare | 30 | 21 | 7 | 2 | 0 |
| TOK-NPM | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-OPENAI | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 22 | 8 | 0 | 0 |
| TOK-PYPI | bare | 30 | 10 | 20 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 19 | 11 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-SLACK | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-SLACK | assigned | 30 | 26 | 2 | 2 | 0 |
| TOK-STRIPE | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-STRIPE | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-TELEGRAM-BOT | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-VAULT | bare | 30 | 20 | 10 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 21 | 9 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 18 | 12 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 23 | 7 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 20 | 10 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 30 | 0 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 0 | 1 | 17 | 5 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 1 | 4 | 13 | 1 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 3 | 12 | 1 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 9 | 0 | 9 | 2 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 0 | 3 | 15 | 3 |
| GAP-DATALINE-CAPITALISED | - | 18 | 0 | 2 | 16 | 1 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 2 | 0 | 16 | 1 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 1 | 17 | 5 |
| GAP-FLAG-ATTACHED | - | 18 | 1 | 7 | 10 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 0 | 2 | 16 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 2 | 14 | 2 | 2 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 16 | 2 | 2 |
| GAP-LABEL-HI | - | 18 | 0 | 9 | 9 | 4 |
| GAP-OCR-DIGIT-NAME | - | 18 | 3 | 3 | 12 | 6 |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 5 | 10 | 4 |
| GAP-PEM-NODASH | - | 18 | 0 | 13 | 5 | 5 |
| GAP-PEM-PGP | - | 18 | 0 | 14 | 4 | 4 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 1 | 17 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 0 | 4 | 14 | 4 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 3 | 15 | 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 16 | 2 | 2 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 6 | 12 | 5 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 3 | 15 | 2 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 0 | 18 | 7 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 0 | 18 | 2 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 10 | 8 | 3 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 10 | 8 | 6 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 5 | 13 | 3 |
| GAP-XML-ELEMENT | - | 24 | 0 | 3 | 21 | 5 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-JWT | bare | 17 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 8 | 0 | 0 | n = 0 |
| GAP-JWE | - | 8 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 6 | 0 | 0 | n = 0 |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 12 | 0 | 0 | 5 | 1 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 11 | 0 | 1 | 6 | 0 | 12 | 1 | 0 | 11 | 1/12, 8.3 % [1.5 %, 35.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 3 | 0 | 7 | 3/10, 30.0 % [10.8 %, 60.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 15 | 0 | 0 | 1 | 2 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 16 | 0 | 2 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 10 | 0 | 0 | 7 | 1 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 16 | 2 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 5 | 0 | 0 | 13 | 0 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 3 | 0 | 6 | 3/9, 33.3 % [12.1 %, 64.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 2 | 0 | 6 | 2/8, 25.0 % [7.1 %, 59.1 %] | 3 | 0 | 1 | 1/3, 33.3 % [6.1 %, 79.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 7 | 0 | 0 | 11 | 0 | 7 | 0 | 0 | 7 | 0/7, 0.0 % [0.0 %, 35.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 6 | 5 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 2 | 0 | 0 | 16 | 0 | 2 | 0 | 0 | 2 | 0/2, 0.0 % [0.0 %, 65.8 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 16 | 0 | 0 | 8 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 5 | 5/58, 8.6 % [3.7 %, 18.6 %] | 2/16, 12.5 % [3.5 %, 36.0 %] | 5 |  |
| ORD-CARD-ROW | 72 | 12 | 9 | 9/72, 12.5 % [6.7 %, 22.1 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 9 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 6 | 6/114, 5.3 % [2.4 %, 11.0 %] | 2/19, 10.5 % [2.9 %, 31.4 %] | 6 |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 11 | 11/112, 9.8 % [5.6 %, 16.7 %] | 3/21, 14.3 % [5.0 %, 34.6 %] | 11 |  |
| ORD-CRED-PROMPT | 100 | 20 | 10 | 10/100, 10.0 % [5.5 %, 17.4 %] | 4/20, 20.0 % [8.1 %, 41.6 %] | 10 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 2 | 2/70, 2.9 % [0.8 %, 9.8 %] | 2/23, 8.7 % [2.4 %, 26.8 %] | 2 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 20 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 1 | 1/62, 1.6 % [0.3 %, 8.6 %] | 1/20, 5.0 % [0.9 %, 23.6 %] | 1 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 41 | 41/108, 38.0 % [29.4 %, 47.4 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 41 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 29 | 29/30, 96.7 % [83.3 %, 99.4 %] | 5 | 30 | 24 | 0 | 6 | 0 | 0 | - | - |  |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 5 | 36 | 33 | 0 | 0 | 3 | 0 | 33/33 | 33/33, 100.0 % [89.6 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 60 | 0 | 0 | 0 | 0 | 60/60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 29/30, 96.7 % [83.3 %, 99.4 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `menlo-light-2x`

- Setting: `menlo-light-2x`. Font: PostScript name `Menlo-Regular`, family `Menlo`, at 13 pt. Theme: light, text #000000 on #FFFFFF. Scale: 2x. Margins: 16 pt on every side (32 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 430 (effective scale: minimum 0.481, median 1.479 px per pt).
- Items with a source line read as more than one observation: 211.
- Items with observations out of top-to-bottom, left-to-right order: 28.
- Items with no observation: 124.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 121/2325, 5.2 % [4.4 %, 6.2 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.1 % | 17.9 % | 6069 | 0.8 % | 6.0 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 2.9 % | 23.1 % | 2325 | 0.0 % | 5.3 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 15 | 0 | 1 | 15/16, 93.8 % [71.7 %, 98.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 15 | 0 | 1 | 15/16, 93.8 % [71.7 %, 98.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 27 | 0 | 0 | 3 | 0 | 27 | 26 | 0 | 1 | 26/27, 96.3 % [81.7 %, 99.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 10 | 0 | 0 | 15 | 5 | 10 | 3 | 0 | 7 | 3/10, 30.0 % [10.8 %, 60.3 %] | 4 | 1 | 0 | 0/4, 0.0 % [0.0 %, 49.0 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 8 | 0 | 0 | 17 | 5 | 8 | 4 | 0 | 4 | 4/8, 50.0 % [21.5 %, 78.5 %] | 4 | 1 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 28 | 0 | 2 | 28/30, 93.3 % [78.7 %, 98.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 13 | 0 | 2 | 13/15, 86.7 % [62.1 %, 96.3 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG | - | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 8 | 0 | 3 | 8/11, 72.7 % [43.4 %, 90.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 14 | 0 | 1 | 14/15, 93.3 % [70.2 %, 98.8 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| CRED-QUERY | - | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| CRED-SPACED | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 12 | 0 | 3 | 12/15, 80.0 % [54.8 %, 93.0 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 1 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| PII-AADHAAR | - | 30 | 28 | 0 | 0 | 0 | 2 | 28 | 28 | 0 | 0 | 28/28, 100.0 % [87.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 26 | 0 | 4 | 26/30, 86.7 % [70.3 %, 94.7 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 25 | 0 | 0 | 1 | 4 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 50 | 0 | 0 | 10 | 0 | 50 | 50 | 0 | 0 | 50/50, 100.0 % [92.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-LABEL-DE | - | 30 | 26 | 0 | 0 | 0 | 4 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 27 | 0 | 0 | 0 | 3 | 27 | 27 | 0 | 0 | 27/27, 100.0 % [87.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 23 | 0 | 0 | 6 | 1 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 8 | 0 | 0 | 21 | 1 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 0 | 0 | 0 | 29 | 1 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GITHUB-FINE | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 10 | 0 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-GITLAB | assigned | 30 | 17 | 0 | 0 | 12 | 1 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 6 | 0 | 1 | 6/7, 85.7 % [48.7 %, 97.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 23 | 7 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 28 | 2 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-NPM | assigned | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-OPENAI | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-SENDGRID | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 12 | 0 | 2 | 12/14, 85.7 % [60.1 %, 96.0 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| TOK-SLACK | assigned | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 17 | 0 | 3 | 17/20, 85.0 % [64.0 %, 94.8 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-STRIPE | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 6 | 0 | 2 | 6/8, 75.0 % [40.9 %, 92.9 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 3 | 0 | 0 | 23 | 4 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 2 | 0 | 0 | 27 | 1 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| ASSIGN-CODE-TYPED | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 16 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| ASSIGN-ENV-STRONG | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| ASSIGN-ENV-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-HEADER | - | 16 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 13 / 1 / 0 | 13/14, 92.9 % [68.5 %, 98.7 %] |
| ASSIGN-IN-STRING | - | 27 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 3 / 0 / 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 22 / 1 / 0 | 22/23, 95.7 % [79.0 %, 99.2 %] |
| ASSIGN-JSON-STRONG | - | 10 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 6 / 9 / 0 | 6/15, 40.0 % [19.8 %, 64.3 %] |
| ASSIGN-JSON-WEAK | - | 8 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 3 / 14 / 0 | 3/17, 17.6 % [6.2 %, 41.0 %] |
| ASSIGN-NAME-FORMS | - | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| ASSIGN-STRONG-WORD | - | 30 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 15 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| ASSIGN-YAML-STRONG | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| CRED-FLAG | - | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 20 / 0 / 0 | 20/20, 100.0 % [83.9 %, 100.0 %] |
| CRED-FLAG-USER | - | 11 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 16 / 3 / 0 | 16/19, 84.2 % [62.4 %, 94.5 %] |
| CRED-PAIRED-ARG | - | 15 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 13 / 2 / 0 | 13/15, 86.7 % [62.1 %, 96.3 %] |
| CRED-QUERY | - | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 19 / 1 / 0 | 19/20, 95.0 % [76.4 %, 99.1 %] |
| CRED-SPACED | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| CRED-SQL-IDENTIFIED-BY | - | 15 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 14 / 1 / 0 | 14/15, 93.3 % [70.2 %, 98.8 %] |
| CRED-URL-PASSWORD | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 1 | 1 | 0 | 0 / 0 / 0 | n = 0 | 29 | 29 / 0 / 0 | 29/29, 100.0 % [88.3 %, 100.0 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 30 / 0 / 0 | 30/30, 100.0 % [88.6 %, 100.0 %] |
| PEM-PRIVATE-CUT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 30 / 0 / 0 | 30/30, 100.0 % [88.6 %, 100.0 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 29 / 0 / 0 | 29/29, 100.0 % [88.3 %, 100.0 %] |
| PII-AADHAAR | - | 28 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 30 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-EMAIL | - | 50 | 50 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| PII-IBAN | - | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 0 / 22 / 0 | 0/22, 0.0 % [0.0 %, 14.9 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 27 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 15 / 13 / 0 | 15/28, 53.6 % [35.8 %, 70.5 %] |
| TOK-ANTHROPIC | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 13 / 15 / 0 | 13/28, 46.4 % [29.5 %, 64.2 %] |
| TOK-AWS-AKID | bare | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 4 / 4 / 0 | 4/8, 50.0 % [21.5 %, 78.5 %] |
| TOK-AWS-AKID | assigned | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 4 / 2 / 0 | 4/6, 66.7 % [30.0 %, 90.3 %] |
| TOK-BEARER | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 10 / 5 / 0 | 10/15, 66.7 % [41.7 %, 84.8 %] |
| TOK-BEARER | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| TOK-GITHUB-CLASSIC | bare | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 17 / 5 / 0 | 17/22, 77.3 % [56.6 %, 89.9 %] |
| TOK-GITHUB-CLASSIC | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 17 / 4 / 0 | 17/21, 81.0 % [60.0 %, 92.3 %] |
| TOK-GITHUB-FINE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 5 / 24 / 0 | 5/29, 17.2 % [7.6 %, 34.5 %] |
| TOK-GITHUB-FINE | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 14 / 14 / 0 | 14/28, 50.0 % [32.6 %, 67.4 %] |
| TOK-GITLAB | bare | 11 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 15 / 4 / 0 | 15/19, 78.9 % [56.7 %, 91.5 %] |
| TOK-GITLAB | assigned | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 13 / 10 / 0 | 13/23, 56.5 % [36.8 %, 74.4 %] |
| TOK-GOOGLE-API | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 12 / 18 / 0 | 12/30, 40.0 % [24.6 %, 57.7 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 12 / 18 / 0 | 12/30, 40.0 % [24.6 %, 57.7 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 16 / 5 / 0 | 16/21, 76.2 % [54.9 %, 89.4 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 20 / 2 / 0 | 20/22, 90.9 % [72.2 %, 97.5 %] |
| TOK-GROQ | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 13 / 14 / 0 | 13/27, 48.1 % [30.7 %, 66.0 %] |
| TOK-GROQ | assigned | 7 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 15 / 8 / 0 | 15/23, 65.2 % [44.9 %, 81.2 %] |
| TOK-HUGGINGFACE | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 11 / 10 / 0 | 11/21, 52.4 % [32.4 %, 71.7 %] |
| TOK-HUGGINGFACE | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 16 / 3 / 0 | 16/19, 84.2 % [62.4 %, 94.5 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 3 / 20 / 0 | 3/23, 13.0 % [4.5 %, 32.1 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 7 / 21 / 0 | 7/28, 25.0 % [12.7 %, 43.4 %] |
| TOK-NPM | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 11 / 13 / 0 | 11/24, 45.8 % [27.9 %, 64.9 %] |
| TOK-NPM | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 11 / 4 / 0 | 11/15, 73.3 % [48.0 %, 89.1 %] |
| TOK-OPENAI | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 14 / 13 / 0 | 14/27, 51.9 % [34.0 %, 69.3 %] |
| TOK-OPENAI | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 14 / 12 / 0 | 14/26, 53.8 % [35.5 %, 71.2 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 3 / 27 / 0 | 3/30, 10.0 % [3.5 %, 25.6 %] |
| TOK-PYPI | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 13 / 17 / 0 | 13/30, 43.3 % [27.4 %, 60.8 %] |
| TOK-SENDGRID | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 15 / 14 / 0 | 15/29, 51.7 % [34.4 %, 68.6 %] |
| TOK-SENDGRID | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 16 / 5 / 0 | 16/21, 76.2 % [54.9 %, 89.4 %] |
| TOK-SLACK | bare | 14 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 7 / 9 / 0 | 7/16, 43.8 % [23.1 %, 66.8 %] |
| TOK-SLACK | assigned | 20 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 3 / 7 / 0 | 3/10, 30.0 % [10.8 %, 60.3 %] |
| TOK-STRIPE | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 14 / 11 / 0 | 14/25, 56.0 % [37.1 %, 73.3 %] |
| TOK-STRIPE | assigned | 8 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 12 / 10 / 0 | 12/22, 54.5 % [34.7 %, 73.1 %] |
| TOK-TELEGRAM-BOT | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 10 / 13 / 0 | 10/23, 43.5 % [25.6 %, 63.2 %] |
| TOK-TELEGRAM-BOT | assigned | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 15 / 5 / 0 | 15/20, 75.0 % [53.1 %, 88.8 %] |
| TOK-VAULT | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 15 / 8 / 0 | 15/23, 65.2 % [44.9 %, 81.2 %] |
| TOK-VAULT | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 14 / 9 / 0 | 14/23, 60.9 % [40.8 %, 77.8 %] |
| WEBHOOK-DISCORD | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 15 / 12 / 0 | 15/27, 55.6 % [37.3 %, 72.4 %] |
| WEBHOOK-DISCORD | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 6 / 23 / 0 | 6/29, 20.7 % [9.8 %, 38.4 %] |
| WEBHOOK-SLACK | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 5 / 21 / 0 | 5/26, 19.2 % [8.5 %, 37.9 %] |
| WEBHOOK-SLACK | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 10 / 12 / 0 | 10/22, 45.5 % [26.9 %, 65.3 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 10 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 4 / 4 / 0 | 4/8, 50.0 % [21.5 %, 78.5 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-DATALINE-CAPITALISED | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-EMAIL-MIXED-CASE | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 2 / 3 / 0 | 2/5, 40.0 % [11.8 %, 76.9 %] |
| GAP-EMAIL-OBFUSCATED | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-FLAG-ATTACHED | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-ID-PAN | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ID-PASSPORT | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 0 / 15 / 0 | 0/15, 0.0 % [0.0 %, 20.4 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 7 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-OCR-DIGIT-NAME | - | 11 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 1 / 6 / 0 | 1/7, 14.3 % [2.6 %, 51.3 %] |
| GAP-OCR-SPLIT-NAME | - | 11 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 3 / 4 / 0 | 3/7, 42.9 % [15.8 %, 75.0 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-QUERY-FRAGMENT | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-QUERY-NAMES | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 0 / 17 / 0 | 0/17, 0.0 % [0.0 %, 18.4 %] |
| GAP-TOK-SLACK-OTHER | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| GAP-TOK-TELEGRAM-BARE | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-TWO-LINE-K8S | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-TWO-LINE-PLIST | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-XML-ELEMENT | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 0 / 16 / 0 | 0/16, 0.0 % [0.0 %, 19.4 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-ENV-STRONG | - | 30 | 29 | 0 | 1 | 1 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 28 | 1 | 1 | 0 |
| ASSIGN-IN-STRING | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 14 | 8 | 8 | 1 |
| ASSIGN-JSON-WEAK | - | 30 | 12 | 14 | 4 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-STRONG-WORD | - | 30 | 28 | 0 | 2 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 25 | 2 | 3 | 1 |
| ASSIGN-YAML-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 24 | 1 | 5 | 2 |
| CRED-PAIRED-ARG | - | 30 | 27 | 2 | 1 | 0 |
| CRED-QUERY | - | 30 | 29 | 1 | 0 | 0 |
| CRED-SPACED | - | 30 | 29 | 1 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 26 | 1 | 3 | 0 |
| CRED-URL-PASSWORD | - | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE | bare | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE | assigned | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE-CUT | bare | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE-CUT | assigned | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 26 | 0 | 4 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 24 | 6 | 0 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 28 | 2 | 0 | 0 |
| PII-EMAIL | - | 60 | 60 | 0 | 0 | 0 |
| PII-IBAN | - | 30 | 8 | 7 | 15 | 15 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 15 | 15 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-BEARER | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 6 | 24 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 16 | 14 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 25 | 4 | 1 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 20 | 10 | 0 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 12 | 18 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 12 | 18 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-GROQ | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 21 | 7 | 2 | 1 |
| TOK-HUGGINGFACE | bare | 30 | 20 | 8 | 2 | 2 |
| TOK-HUGGINGFACE | assigned | 30 | 27 | 3 | 0 | 0 |
| TOK-JWT | bare | 30 | 10 | 20 | 0 | 0 |
| TOK-JWT | assigned | 30 | 9 | 21 | 0 | 0 |
| TOK-NPM | bare | 30 | 17 | 12 | 1 | 1 |
| TOK-NPM | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-OPENAI | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 18 | 12 | 0 | 0 |
| TOK-PYPI | bare | 30 | 3 | 27 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 13 | 17 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-SLACK | bare | 30 | 19 | 9 | 2 | 0 |
| TOK-SLACK | assigned | 30 | 20 | 7 | 3 | 0 |
| TOK-STRIPE | bare | 30 | 19 | 11 | 0 | 0 |
| TOK-STRIPE | assigned | 30 | 18 | 8 | 4 | 2 |
| TOK-TELEGRAM-BOT | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-VAULT | bare | 30 | 22 | 8 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 21 | 9 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 17 | 13 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 7 | 23 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 9 | 21 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 18 | 12 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 0 | 2 | 16 | 2 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 3 | 15 | 2 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 0 | 2 | 16 | 1 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 5 | 3 | 10 | 1 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 0 | 5 | 13 | 3 |
| GAP-DATALINE-CAPITALISED | - | 18 | 0 | 1 | 17 | 1 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 5 | 1 | 12 | 2 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 5 | 13 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 1 | 17 | 4 |
| GAP-FLAG-ATTACHED | - | 18 | 1 | 8 | 9 | 1 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 1 |
| GAP-ID-PASSPORT | - | 18 | 6 | 0 | 12 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 3 | 15 | 0 | 0 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 18 | 0 | 0 |
| GAP-LABEL-HI | - | 18 | 0 | 8 | 10 | 3 |
| GAP-OCR-DIGIT-NAME | - | 18 | 2 | 3 | 13 | 3 |
| GAP-OCR-SPLIT-NAME | - | 18 | 7 | 2 | 9 | 2 |
| GAP-PEM-NODASH | - | 18 | 0 | 14 | 4 | 4 |
| GAP-PEM-PGP | - | 18 | 0 | 18 | 0 | 0 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 0 | 9 | 9 | 3 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 7 | 11 | 2 |
| GAP-QUERY-NAMES | - | 18 | 0 | 17 | 1 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 9 | 9 | 4 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 8 | 10 | 2 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 1 | 17 | 8 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 2 | 16 | 1 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 10 | 8 | 2 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 18 | 0 | 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 5 | 13 | 2 |
| GAP-XML-ELEMENT | - | 24 | 0 | 12 | 12 | 4 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-ANTHROPIC | bare | 18 | 1 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-ANTHROPIC | assigned | 1 | 1 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 12 | 0 | 0 | n = 0 |
| TOK-GOOGLE-API | bare | 12 | 1 | 1 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 23 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 24 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 4 | 1 | 1 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| TOK-GROQ | bare | 4 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-JWT | bare | 30 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 30 | 0 | 0 | n = 0 |
| TOK-NPM | bare | 8 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| TOK-OPENAI | bare | 12 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-OPENAI | assigned | 10 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| TOK-PYPI | bare | 30 | 0 | 0 | n = 0 |
| TOK-PYPI | assigned | 30 | 0 | 0 | n = 0 |
| TOK-SLACK | bare | 6 | 3 | 3 | 9/11, 81.8 % [52.3 %, 94.9 %] |
| TOK-STRIPE | bare | 6 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-STRIPE | assigned | 7 | 0 | 0 | 6/8, 75.0 % [40.9 %, 92.9 %] |
| TOK-VAULT | bare | 18 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| TOK-VAULT | assigned | 9 | 1 | 1 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| WEBHOOK-DISCORD | bare | 30 | 2 | 2 | n = 0 |
| WEBHOOK-DISCORD | assigned | 12 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-JWE | - | 13 | 0 | 0 | n = 0 |
| GAP-JWT-UNSECURED | - | 13 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 18 | 1 | 0 | n = 0 |
| GAP-TOK-SLACK-OTHER | - | 4 | 0 | 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 12 | 0 | 0 | n = 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 1 | 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 1 | 0 | 9 | 1/10, 10.0 % [1.8 %, 40.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 10 | 0 | 0 | 5 | 3 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 8 | 0 | 0 | 9 | 1 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PAN | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 12 | 0 | 0 | 0 | 6 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 15 | 3 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 7 | 0 | 0 | 11 | 0 | 7 | 0 | 0 | 7 | 0/7, 0.0 % [0.0 %, 35.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 1 | 0 | 10 | 1/11, 9.1 % [1.6 %, 37.7 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 4 | 0 | 7 | 4/11, 36.4 % [15.2 %, 64.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 6 | 0 | 0 | 11 | 1 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 1 | 0 | 0 | 17 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 5 | 0 | 0 | 13 | 0 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 6 | 6 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 8 | 0 | 0 | 16 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 3 | 3/58, 5.2 % [1.8 %, 14.1 %] | 3/16, 18.8 % [6.6 %, 43.0 %] | 3 |  |
| ORD-CARD-ROW | 72 | 12 | 9 | 9/72, 12.5 % [6.7 %, 22.1 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 9 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 7 | 7/114, 6.1 % [3.0 %, 12.1 %] | 3/19, 15.8 % [5.5 %, 37.6 %] | 7 |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 13 | 13/112, 11.6 % [6.9 %, 18.9 %] | 5/21, 23.8 % [10.6 %, 45.1 %] | 13 |  |
| ORD-CRED-PROMPT | 100 | 20 | 9 | 9/100, 9.0 % [4.8 %, 16.2 %] | 4/20, 20.0 % [8.1 %, 41.6 %] | 9 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 2 | 2/70, 2.9 % [0.8 %, 9.8 %] | 2/23, 8.7 % [2.4 %, 26.8 %] | 2 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 19 | 19/102, 18.6 % [12.3 %, 27.3 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 19 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 3 | 3/62, 4.8 % [1.7 %, 13.3 %] | 3/20, 15.0 % [5.2 %, 36.0 %] | 3 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 41 | 41/108, 38.0 % [29.4 %, 47.4 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 41 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 24 | 24/30, 80.0 % [62.7 %, 90.5 %] | 5 | 30 | 24 | 0 | 0 | 6 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 5 | 36 | 32 | 0 | 0 | 4 | 0 | 32/32 | 32/32, 100.0 % [89.3 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 60 | 0 | 0 | 0 | 0 | 60/60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 24/24, 100.0 % [86.2 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `menlo-dark-1x`

- Setting: `menlo-dark-1x`. Font: PostScript name `Menlo-Regular`, family `Menlo`, at 13 pt. Theme: dark, text #D4D4D4 on #1E1E1E. Scale: 1x. Margins: 16 pt on every side (16 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 40 (effective scale: minimum 0.481, median 0.659 px per pt).
- Items with a source line read as more than one observation: 674.
- Items with observations out of top-to-bottom, left-to-right order: 47.
- Items with no observation: 185.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 118/2325, 5.1 % [4.3 %, 6.0 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.2 % | 25.0 % | 6069 | 0.0 % | 12.1 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 3.3 % | 28.4 % | 2325 | 0.0 % | 7.0 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 11 | 0 | 3 | 11/14, 78.6 % [52.4 %, 92.4 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 21 | 0 | 1 | 21/22, 95.5 % [78.2 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 13 | 0 | 3 | 13/16, 81.2 % [57.0 %, 93.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 19 | 0 | 1 | 19/20, 95.0 % [76.4 %, 99.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 25 | 0 | 0 | 5 | 0 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 7 | 0 | 0 | 14 | 9 | 7 | 5 | 0 | 2 | 5/7, 71.4 % [35.9 %, 91.8 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 11 | 0 | 0 | 4 | 15 | 11 | 4 | 0 | 7 | 4/11, 36.4 % [15.2 %, 64.6 %] | 3 | 2 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 12 | 0 | 0 | 11 | 7 | 12 | 5 | 0 | 7 | 5/12, 41.7 % [19.3 %, 68.0 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 28 | 0 | 1 | 28/29, 96.6 % [82.8 %, 99.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-SUBSCRIPT | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 20 | 0 | 1 | 20/21, 95.2 % [77.3 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 12 | 0 | 4 | 12/16, 75.0 % [50.5 %, 89.8 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 19 | 0 | 2 | 19/21, 90.5 % [71.1 %, 97.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-FLAG | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 4 | 0 | 11 | 4/15, 26.7 % [10.9 %, 52.0 %] | 5 | 0 | 1 | 1/5, 20.0 % [3.6 %, 62.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 20 | 0 | 2 | 20/22, 90.9 % [72.2 %, 97.5 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-QUERY | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SPACED | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 0 | 0 | 2 | 0/2, 0.0 % [0.0 %, 65.8 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-AADHAAR-LABELLED | - | 30 | 27 | 0 | 0 | 3 | 0 | 27 | 24 | 0 | 3 | 24/27, 88.9 % [71.9 %, 96.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 29 | 0 | 1 | 29/30, 96.7 % [83.3 %, 99.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 24 | 0 | 4 | 2 | 0 | 28 | 24 | 0 | 4 | 24/28, 85.7 % [68.5 %, 94.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 25 | 0 | 0 | 0 | 5 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 49 | 0 | 0 | 11 | 0 | 49 | 49 | 0 | 0 | 49/49, 100.0 % [92.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 23 | 0 | 0 | 1 | 6 | 23 | 21 | 0 | 2 | 21/23, 91.3 % [73.2 %, 97.6 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 25 | 0 | 0 | 0 | 5 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 4 | 0 | 0 | 24 | 2 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 25 | 0 | 0 | 5 | 0 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 20 | 0 | 1 | 20/21, 95.2 % [77.3 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-BEARER | assigned | 30 | 13 | 0 | 0 | 11 | 6 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 14 | 0 | 0 | 15 | 1 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 13 | 0 | 0 | 15 | 2 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 10 | 0 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 15 | 15 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 24 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 14 | 0 | 0 | 12 | 4 | 14 | 10 | 0 | 4 | 10/14, 71.4 % [45.4 %, 88.3 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-NPM | assigned | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 15 | 0 | 4 | 15/19, 78.9 % [56.7 %, 91.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-OPENAI | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-SENDGRID | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 16 | 1 | 0 | 10 | 3 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | assigned | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-STRIPE | bare | 30 | 11 | 1 | 0 | 18 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 13 | 0 | 0 | 13 | 4 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 7 | 1 | 0 | 22 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 1 | 0 | 0 | 27 | 2 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 5 | 0 | 0 | 15 | 10 | 5 | 3 | 0 | 2 | 3/5, 60.0 % [23.1 %, 88.2 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 7 | 0 | 0 | 22 | 1 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 11 | 0 | 1 | 11/12, 91.7 % [64.6 %, 98.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 14 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 12 / 4 / 0 | 12/16, 75.0 % [50.5 %, 89.8 %] |
| ASSIGN-CODE-TYPED | - | 22 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 5 / 3 / 0 | 5/8, 62.5 % [30.6 %, 86.3 %] |
| ASSIGN-CODE-UNQUOTED | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 16 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 7 / 7 / 0 | 7/14, 50.0 % [26.8 %, 73.2 %] |
| ASSIGN-ENV-STRONG | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 9 / 2 / 0 | 9/11, 81.8 % [52.3 %, 94.9 %] |
| ASSIGN-HEADER | - | 20 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 9 / 1 / 0 | 9/10, 90.0 % [59.6 %, 98.2 %] |
| ASSIGN-IN-STRING | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 4 / 1 / 0 | 4/5, 80.0 % [37.6 %, 96.4 %] |
| ASSIGN-JSON-ESCAPED | - | 7 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 12 / 2 / 0 | 12/14, 85.7 % [60.1 %, 96.0 %] |
| ASSIGN-JSON-STRONG | - | 11 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 2 / 2 / 0 | 2/4, 50.0 % [15.0 %, 85.0 %] |
| ASSIGN-JSON-WEAK | - | 12 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 4 / 7 / 0 | 4/11, 36.4 % [15.2 %, 64.6 %] |
| ASSIGN-NAME-FORMS | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| ASSIGN-STRONG-WORD | - | 29 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| ASSIGN-SUBSCRIPT | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 10 / 2 / 0 | 10/12, 83.3 % [55.2 %, 95.3 %] |
| ASSIGN-YAML-STRONG | - | 21 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 16 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 11 / 3 / 0 | 11/14, 78.6 % [52.4 %, 92.4 %] |
| CRED-EMAIL-PASSWORD | - | 21 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| CRED-FLAG | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| CRED-FLAG-USER | - | 15 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 7 / 8 / 0 | 7/15, 46.7 % [24.8 %, 69.9 %] |
| CRED-PAIRED-ARG | - | 22 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| CRED-QUERY | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| CRED-SPACED | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 0 / 30 / 0 | 0/30, 0.0 % [0.0 %, 11.4 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 2 / 28 / 0 | 2/30, 6.7 % [1.8 %, 21.3 %] |
| PEM-PRIVATE-CUT | bare | 2 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 0 / 28 / 0 | 0/28, 0.0 % [0.0 %, 12.1 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 0 / 29 / 0 | 0/29, 0.0 % [0.0 %, 11.7 %] |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 27 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 24 | 24 | 4 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 49 | 49 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 8 / 3 / 0 | 8/11, 72.7 % [43.4 %, 90.3 %] |
| PII-IBAN | - | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 0 / 20 / 0 | 0/20, 0.0 % [0.0 %, 16.1 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 23 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-PHONE-LABEL-EN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 17 / 8 / 0 | 17/25, 68.0 % [48.4 %, 82.8 %] |
| TOK-ANTHROPIC | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 17 / 7 / 0 | 17/24, 70.8 % [50.8 %, 85.1 %] |
| TOK-AWS-AKID | bare | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 7 / 1 / 0 | 7/8, 87.5 % [52.9 %, 97.8 %] |
| TOK-AWS-AKID | assigned | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 4 / 1 / 0 | 4/5, 80.0 % [37.6 %, 96.4 %] |
| TOK-BEARER | bare | 21 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| TOK-BEARER | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| TOK-GITHUB-CLASSIC | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| TOK-GITHUB-CLASSIC | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| TOK-GITHUB-FINE | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 10 / 14 / 0 | 10/24, 41.7 % [24.5 %, 61.2 %] |
| TOK-GITHUB-FINE | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 21 / 5 / 0 | 21/26, 80.8 % [62.1 %, 91.5 %] |
| TOK-GITLAB | bare | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| TOK-GITLAB | assigned | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| TOK-GOOGLE-API | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 22 / 0 / 0 | 22/22, 100.0 % [85.1 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 13 / 16 / 0 | 13/29, 44.8 % [28.4 %, 62.5 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 8 / 21 / 0 | 8/29, 27.6 % [14.7 %, 45.7 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 10 / 4 / 0 | 10/14, 71.4 % [45.4 %, 88.3 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| TOK-GROQ | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 17 / 6 / 0 | 17/23, 73.9 % [53.5 %, 87.5 %] |
| TOK-GROQ | assigned | 11 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| TOK-HUGGINGFACE | bare | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| TOK-HUGGINGFACE | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 14 / 2 / 0 | 14/16, 87.5 % [64.0 %, 96.5 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 0 / 15 / 0 | 0/15, 0.0 % [0.0 %, 20.4 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 0 / 24 / 0 | 0/24, 0.0 % [0.0 %, 13.8 %] |
| TOK-NPM | bare | 14 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 7 / 5 / 0 | 7/12, 58.3 % [32.0 %, 80.7 %] |
| TOK-NPM | assigned | 19 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 9 / 2 / 0 | 9/11, 81.8 % [52.3 %, 94.9 %] |
| TOK-OPENAI | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 10 / 15 / 0 | 10/25, 40.0 % [23.4 %, 59.3 %] |
| TOK-OPENAI | assigned | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 16 / 9 / 0 | 16/25, 64.0 % [44.5 %, 79.8 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 2 / 28 / 0 | 2/30, 6.7 % [1.8 %, 21.3 %] |
| TOK-PYPI | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 11 / 18 / 0 | 11/29, 37.9 % [22.7 %, 56.0 %] |
| TOK-SENDGRID | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 18 / 6 / 0 | 18/24, 75.0 % [55.1 %, 88.0 %] |
| TOK-SENDGRID | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| TOK-SLACK | bare | 16 | 16 | 0 | 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 10 | 4 / 6 / 0 | 4/10, 40.0 % [16.8 %, 68.7 %] |
| TOK-SLACK | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 3 / 12 / 0 | 3/15, 20.0 % [7.0 %, 45.2 %] |
| TOK-STRIPE | bare | 11 | 11 | 0 | 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 18 | 17 / 1 / 0 | 17/18, 94.4 % [74.2 %, 99.0 %] |
| TOK-STRIPE | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 10 / 3 / 0 | 10/13, 76.9 % [49.7 %, 91.8 %] |
| TOK-TELEGRAM-BOT | bare | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 13 / 6 / 0 | 13/19, 68.4 % [46.0 %, 84.6 %] |
| TOK-TELEGRAM-BOT | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 16 / 2 / 0 | 16/18, 88.9 % [67.2 %, 96.9 %] |
| TOK-VAULT | bare | 7 | 7 | 0 | 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 22 | 5 / 17 / 0 | 5/22, 22.7 % [10.1 %, 43.4 %] |
| TOK-VAULT | assigned | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 14 / 10 / 0 | 14/24, 58.3 % [38.8 %, 75.5 %] |
| WEBHOOK-DISCORD | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 6 / 21 / 0 | 6/27, 22.2 % [10.6 %, 40.8 %] |
| WEBHOOK-DISCORD | assigned | 5 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 11 / 4 / 0 | 11/15, 73.3 % [48.0 %, 89.1 %] |
| WEBHOOK-SLACK | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 15 / 7 / 0 | 15/22, 68.2 % [47.3 %, 83.6 %] |
| WEBHOOK-SLACK | assigned | 12 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 15 / 3 / 0 | 15/18, 83.3 % [60.8 %, 94.2 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 8 | 0 | 2 | 2 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 2 / 0 / 0 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 12 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 3 / 3 / 0 | 3/6, 50.0 % [18.8 %, 81.2 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-DATALINE-CAPITALISED | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-EMAIL-MIXED-CASE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-OBFUSCATED | - | 14 | 0 | 3 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-FLAG-ATTACHED | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-OCR-DIGIT-NAME | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-OCR-SPLIT-NAME | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 2 / 7 / 0 | 2/9, 22.2 % [6.3 %, 54.7 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-QUERY-FRAGMENT | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-QUERY-NAMES | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-TOK-SLACK-OTHER | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-TOK-TELEGRAM-BARE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-TWO-LINE-K8S | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-TWO-LINE-PLIST | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-XML-ELEMENT | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 23 | 2 | 5 | 2 |
| ASSIGN-CODE-TYPED | - | 30 | 26 | 0 | 4 | 3 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 20 | 5 | 5 | 2 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 28 | 1 | 1 | 1 |
| ASSIGN-HEADER | - | 30 | 28 | 0 | 2 | 1 |
| ASSIGN-IN-STRING | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 26 | 1 | 3 | 1 |
| ASSIGN-JSON-STRONG | - | 30 | 21 | 1 | 8 | 1 |
| ASSIGN-JSON-WEAK | - | 30 | 16 | 7 | 7 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-STRONG-WORD | - | 30 | 28 | 1 | 1 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 27 | 0 | 3 | 2 |
| ASSIGN-YAML-STRONG | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 23 | 2 | 5 | 1 |
| CRED-EMAIL-PASSWORD | - | 30 | 28 | 0 | 2 | 0 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 11 | 0 | 19 | 8 |
| CRED-PAIRED-ARG | - | 30 | 28 | 0 | 2 | 0 |
| CRED-QUERY | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 30 | 0 | 0 | 0 |
| CRED-URL-PASSWORD | - | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE | bare | 30 | 0 | 22 | 8 | 8 |
| PEM-PRIVATE | assigned | 30 | 2 | 23 | 5 | 5 |
| PEM-PRIVATE-CUT | bare | 30 | 0 | 20 | 10 | 8 |
| PEM-PRIVATE-CUT | assigned | 30 | 0 | 21 | 9 | 8 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 3 | 3 | 0 |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 29 | 0 | 1 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 24 | 2 | 4 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 57 | 0 | 3 | 3 |
| PII-IBAN | - | 30 | 10 | 1 | 19 | 19 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 29 | 1 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 27 | 1 | 2 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 22 | 8 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 23 | 7 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | bare | 30 | 29 | 0 | 1 | 0 |
| TOK-BEARER | assigned | 30 | 29 | 0 | 1 | 1 |
| TOK-GITHUB-CLASSIC | bare | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 14 | 16 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 9 | 21 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GROQ | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 28 | 1 | 1 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 30 | 0 | 0 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-JWT | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-JWT | assigned | 30 | 6 | 24 | 0 | 0 |
| TOK-NPM | bare | 30 | 21 | 3 | 6 | 2 |
| TOK-NPM | assigned | 30 | 24 | 1 | 5 | 1 |
| TOK-OPENAI | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 21 | 9 | 0 | 0 |
| TOK-PYPI | bare | 30 | 2 | 28 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 12 | 18 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-SLACK | bare | 30 | 23 | 6 | 1 | 1 |
| TOK-SLACK | assigned | 30 | 18 | 12 | 0 | 0 |
| TOK-STRIPE | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-STRIPE | assigned | 30 | 27 | 2 | 1 | 1 |
| TOK-TELEGRAM-BOT | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-VAULT | bare | 30 | 12 | 18 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 20 | 10 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 9 | 21 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 24 | 3 | 3 | 1 |
| WEBHOOK-SLACK | bare | 30 | 23 | 4 | 3 | 3 |
| WEBHOOK-SLACK | assigned | 30 | 26 | 2 | 2 | 1 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 4 | 1 | 13 | 1 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 2 | 16 | 2 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 6 | 1 | 11 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 2 | 0 | 16 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 11 | 1 | 6 | 2 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 6 | 1 | 11 | 2 |
| GAP-DATALINE-CAPITALISED | - | 18 | 0 | 2 | 16 | 0 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 5 | 0 | 13 | 1 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 1 | 17 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 1 | 17 | 4 |
| GAP-FLAG-ATTACHED | - | 18 | 9 | 0 | 9 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 3 | 0 | 15 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 7 | 8 | 3 | 3 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 14 | 4 | 4 |
| GAP-LABEL-HI | - | 18 | 0 | 7 | 11 | 5 |
| GAP-OCR-DIGIT-NAME | - | 18 | 0 | 2 | 16 | 6 |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 2 | 13 | 5 |
| GAP-PEM-NODASH | - | 18 | 0 | 13 | 5 | 5 |
| GAP-PEM-PGP | - | 18 | 0 | 15 | 3 | 3 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 4 | 4 | 10 | 2 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 2 | 16 | 1 |
| GAP-QUERY-NAMES | - | 18 | 8 | 10 | 0 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 6 | 12 | 4 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 2 | 16 | 2 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 2 | 16 | 6 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 1 | 17 | 2 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 8 | 10 | 2 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 6 | 6 | 6 | 6 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 4 | 8 | 6 | 0 |
| GAP-XML-ELEMENT | - | 24 | 0 | 4 | 20 | 6 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-JWT | bare | 17 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 8 | 0 | 0 | n = 0 |
| GAP-JWE | - | 8 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 6 | 0 | 0 | n = 0 |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 12 | 0 | 0 | 2 | 4 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 8 | 0 | 2 | 4 | 4 | 10 | 2 | 0 | 8 | 2/10, 20.0 % [5.7 %, 51.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 8 | 0 | 4 | 8/12, 66.7 % [39.1 %, 86.2 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 9 | 0 | 0 | 3 | 6 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 12 | 0 | 0 | 1 | 5 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 14 | 0 | 3 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 9 | 0 | 0 | 0 | 9 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 15 | 0 | 0 | 0 | 3 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 11 | 7 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 6 | 0 | 0 | 12 | 0 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 8 | 0 | 0 | 9 | 1 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 8 | 0 | 0 | 6 | 4 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | 0 | 10 | 8 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 6 | 8 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 6 | 0 | 0 | 8 | 4 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 14 | 0 | 0 | 10 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 4 | 4/58, 6.9 % [2.7 %, 16.4 %] | 3/16, 18.8 % [6.6 %, 43.0 %] | 4 |  |
| ORD-CARD-ROW | 72 | 12 | 9 | 9/72, 12.5 % [6.7 %, 22.1 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 9 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 9 | 9/114, 7.9 % [4.2 %, 14.3 %] | 3/19, 15.8 % [5.5 %, 37.6 %] | 9 |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 13 | 13/112, 11.6 % [6.9 %, 18.9 %] | 6/21, 28.6 % [13.8 %, 50.0 %] | 13 |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] | 7 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 2 | 2/70, 2.9 % [0.8 %, 9.8 %] | 2/23, 8.7 % [2.4 %, 26.8 %] | 2 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 18 | 18/102, 17.6 % [11.5 %, 26.2 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 18 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 1 | 1/62, 1.6 % [0.3 %, 8.6 %] | 1/20, 5.0 % [0.9 %, 23.6 %] | 1 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 40 | 40/108, 37.0 % [28.5 %, 46.4 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 40 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 27 | 27/30, 90.0 % [74.4 %, 96.5 %] | 5 | 30 | 24 | 0 | 2 | 4 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 2 | 2/30, 6.7 % [1.8 %, 21.3 %] | 5 | 36 | 33 | 0 | 0 | 3 | 0 | 32/33 | 32/33, 97.0 % [84.7 %, 99.5 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 59 | 0 | 1 | 0 | 0 | 60/60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 26/26, 100.0 % [87.1 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `menlo-dark-2x`

- Setting: `menlo-dark-2x`. Font: PostScript name `Menlo-Regular`, family `Menlo`, at 13 pt. Theme: dark, text #D4D4D4 on #1E1E1E. Scale: 2x. Margins: 16 pt on every side (32 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 430 (effective scale: minimum 0.481, median 1.479 px per pt).
- Items with a source line read as more than one observation: 552.
- Items with observations out of top-to-bottom, left-to-right order: 55.
- Items with no observation: 151.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 119/2325, 5.1 % [4.3 %, 6.1 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.6 % | 31.2 % | 6069 | 1.0 % | 30.2 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 3.6 % | 32.3 % | 2325 | 0.0 % | 8.3 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 17 | 0 | 0 | 9 | 4 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 20 | 0 | 2 | 20/22, 90.9 % [72.2 %, 97.5 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-HEADER | - | 30 | 16 | 0 | 0 | 13 | 1 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 27 | 0 | 0 | 3 | 0 | 27 | 25 | 0 | 2 | 25/27, 92.6 % [76.6 %, 97.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 9 | 0 | 0 | 18 | 3 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 10 | 0 | 0 | 15 | 5 | 10 | 4 | 0 | 6 | 4/10, 40.0 % [16.8 %, 68.7 %] | 5 | 0 | 1 | 1/5, 20.0 % [3.6 %, 62.4 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 12 | 0 | 0 | 14 | 4 | 12 | 4 | 0 | 8 | 4/12, 33.3 % [13.8 %, 60.9 %] | 5 | 0 | 1 | 1/5, 20.0 % [3.6 %, 62.4 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 16 | 0 | 0 | 12 | 2 | 16 | 13 | 0 | 3 | 13/16, 81.2 % [57.0 %, 93.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 26 | 0 | 4 | 26/30, 86.7 % [70.3 %, 94.7 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 17 | 0 | 2 | 17/19, 89.5 % [68.6 %, 97.1 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 21 | 0 | 1 | 21/22, 95.5 % [78.2 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG | - | 30 | 13 | 0 | 0 | 16 | 1 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 10 | 0 | 3 | 10/13, 76.9 % [49.7 %, 91.8 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 13 | 0 | 2 | 13/15, 86.7 % [62.1 %, 96.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-QUERY | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 15 | 0 | 1 | 15/16, 93.8 % [71.7 %, 98.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-SPACED | - | 30 | 16 | 0 | 0 | 13 | 1 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 12 | 0 | 1 | 12/13, 92.3 % [66.7 %, 98.6 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 17 | 0 | 0 | 11 | 2 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 28 | 1 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| PII-AADHAAR | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 27 | 0 | 3 | 27/30, 90.0 % [74.4 %, 96.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 29 | 0 | 0 | 0 | 1 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-CARD-4X4 | - | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-CARD-LABELLED | - | 30 | 25 | 0 | 0 | 0 | 5 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-CARD-PLAIN | - | 30 | 27 | 0 | 0 | 0 | 3 | 27 | 27 | 0 | 0 | 27/27, 100.0 % [87.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 48 | 0 | 0 | 11 | 1 | 48 | 48 | 0 | 0 | 48/48, 100.0 % [92.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 28 | 0 | 0 | 0 | 2 | 28 | 28 | 0 | 0 | 28/28, 100.0 % [87.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 29 | 0 | 0 | 0 | 1 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 28 | 0 | 0 | 0 | 2 | 28 | 28 | 0 | 0 | 28/28, 100.0 % [87.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-UAN | - | 30 | 23 | 0 | 0 | 0 | 7 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 25 | 0 | 0 | 0 | 5 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 3 | 0 | 0 | 26 | 1 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 20 | 0 | 0 | 8 | 2 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 25 | 0 | 0 | 5 | 0 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 11 | 0 | 2 | 11/13, 84.6 % [57.8 %, 95.7 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 2 | 0 | 0 | 23 | 5 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 13 | 0 | 0 | 15 | 2 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 10 | 0 | 0 | 18 | 2 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 9 | 0 | 0 | 20 | 1 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 11 | 0 | 0 | 16 | 3 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 8 | 0 | 1 | 8/9, 88.9 % [56.5 %, 98.0 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-GROQ | bare | 30 | 4 | 0 | 0 | 22 | 4 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 5 | 0 | 2 | 5/7, 71.4 % [35.9 %, 91.8 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 10 | 0 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 19 | 11 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 24 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 7 | 0 | 0 | 19 | 4 | 7 | 6 | 0 | 1 | 6/7, 85.7 % [48.7 %, 97.4 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| TOK-NPM | assigned | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 14 | 0 | 2 | 14/16, 87.5 % [64.0 %, 96.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-OPENAI | bare | 30 | 6 | 0 | 0 | 23 | 1 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 4 | 0 | 0 | 24 | 2 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-SENDGRID | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | assigned | 30 | 14 | 0 | 0 | 13 | 3 | 14 | 12 | 0 | 2 | 12/14, 85.7 % [60.1 %, 96.0 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| TOK-STRIPE | bare | 30 | 8 | 0 | 0 | 21 | 1 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 7 | 0 | 1 | 7/8, 87.5 % [52.9 %, 97.8 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 2 | 0 | 0 | 22 | 6 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 2 | 0 | 0 | 22 | 6 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 4 | 0 | 0 | 22 | 4 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-CODE-TYPED | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 11 / 1 / 0 | 11/12, 91.7 % [64.6 %, 98.5 %] |
| ASSIGN-ENV-STRONG | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 22 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-HEADER | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-IN-STRING | - | 27 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 3 / 0 / 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 18 / 0 / 0 | 18/18, 100.0 % [82.4 %, 100.0 %] |
| ASSIGN-JSON-STRONG | - | 10 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 8 / 7 / 0 | 8/15, 53.3 % [30.1 %, 75.2 %] |
| ASSIGN-JSON-WEAK | - | 12 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 4 / 10 / 0 | 4/14, 28.6 % [11.7 %, 54.6 %] |
| ASSIGN-NAME-FORMS | - | 16 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 11 / 1 / 0 | 11/12, 91.7 % [64.6 %, 98.5 %] |
| ASSIGN-STRONG-WORD | - | 30 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 19 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| ASSIGN-YAML-STRONG | - | 22 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 10 / 2 / 0 | 10/12, 83.3 % [55.2 %, 95.3 %] |
| CRED-FLAG | - | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| CRED-FLAG-USER | - | 13 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 12 / 5 / 0 | 12/17, 70.6 % [46.9 %, 86.7 %] |
| CRED-PAIRED-ARG | - | 15 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 11 / 4 / 0 | 11/15, 73.3 % [48.0 %, 89.1 %] |
| CRED-QUERY | - | 16 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 12 / 2 / 0 | 12/14, 85.7 % [60.1 %, 96.0 %] |
| CRED-SPACED | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 13 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 14 / 3 / 0 | 14/17, 82.4 % [59.0 %, 93.8 %] |
| CRED-URL-PASSWORD | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 11 / 19 / 0 | 11/30, 36.7 % [21.9 %, 54.5 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 12 / 18 / 0 | 12/30, 40.0 % [24.6 %, 57.7 %] |
| PEM-PRIVATE-CUT | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 20 / 7 / 0 | 20/27, 74.1 % [55.3 %, 86.8 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 18 / 10 / 0 | 18/28, 64.3 % [45.8 %, 79.3 %] |
| PII-AADHAAR | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 30 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| PII-CARD-LABELLED | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 27 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 48 | 48 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 9 / 2 / 0 | 9/11, 81.8 % [52.3 %, 94.9 %] |
| PII-IBAN | - | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 1 / 20 / 0 | 1/21, 4.8 % [0.8 %, 22.7 %] |
| PII-PHONE-FR | - | 28 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 28 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 10 / 16 / 0 | 10/26, 38.5 % [22.4 %, 57.5 %] |
| TOK-ANTHROPIC | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 10 / 17 / 0 | 10/27, 37.0 % [21.5 %, 55.8 %] |
| TOK-AWS-AKID | bare | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 4 / 4 / 0 | 4/8, 50.0 % [21.5 %, 78.5 %] |
| TOK-AWS-AKID | assigned | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 5 / 0 / 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-BEARER | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 10 / 5 / 0 | 10/15, 66.7 % [41.7 %, 84.8 %] |
| TOK-BEARER | assigned | 13 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 14 / 3 / 0 | 14/17, 82.4 % [59.0 %, 93.8 %] |
| TOK-GITHUB-CLASSIC | bare | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 16 / 3 / 0 | 16/19, 84.2 % [62.4 %, 94.5 %] |
| TOK-GITHUB-CLASSIC | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 17 / 4 / 0 | 17/21, 81.0 % [60.0 %, 92.3 %] |
| TOK-GITHUB-FINE | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 4 / 25 / 0 | 4/29, 13.8 % [5.5 %, 30.6 %] |
| TOK-GITHUB-FINE | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 9 / 14 / 0 | 9/23, 39.1 % [22.2 %, 59.2 %] |
| TOK-GITLAB | bare | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| TOK-GITLAB | assigned | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 7 / 11 / 0 | 7/18, 38.9 % [20.3 %, 61.4 %] |
| TOK-GOOGLE-API | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 19 / 1 / 0 | 19/20, 95.0 % [76.4 %, 99.1 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 8 / 22 / 0 | 8/30, 26.7 % [14.2 %, 44.4 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 10 / 20 / 0 | 10/30, 33.3 % [19.2 %, 51.2 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 10 / 6 / 0 | 10/16, 62.5 % [38.6 %, 81.5 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 9 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 14 / 7 / 0 | 14/21, 66.7 % [45.4 %, 82.8 %] |
| TOK-GROQ | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 10 / 12 / 0 | 10/22, 45.5 % [26.9 %, 65.3 %] |
| TOK-GROQ | assigned | 7 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 14 / 9 / 0 | 14/23, 60.9 % [40.8 %, 77.8 %] |
| TOK-HUGGINGFACE | bare | 11 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 12 / 7 / 0 | 12/19, 63.2 % [41.0 %, 80.9 %] |
| TOK-HUGGINGFACE | assigned | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 11 / 3 / 0 | 11/14, 78.6 % [52.4 %, 92.4 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 1 / 18 / 0 | 1/19, 5.3 % [0.9 %, 24.6 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 0 / 24 / 0 | 0/24, 0.0 % [0.0 %, 13.8 %] |
| TOK-NPM | bare | 7 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 10 / 9 / 0 | 10/19, 52.6 % [31.7 %, 72.7 %] |
| TOK-NPM | assigned | 16 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 7 / 7 / 0 | 7/14, 50.0 % [26.8 %, 73.2 %] |
| TOK-OPENAI | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 9 / 14 / 0 | 9/23, 39.1 % [22.2 %, 59.2 %] |
| TOK-OPENAI | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 8 / 16 / 0 | 8/24, 33.3 % [18.0 %, 53.3 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 4 / 26 / 0 | 4/30, 13.3 % [5.3 %, 29.7 %] |
| TOK-PYPI | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 8 / 22 / 0 | 8/30, 26.7 % [14.2 %, 44.4 %] |
| TOK-SENDGRID | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 9 / 19 / 0 | 9/28, 32.1 % [17.9 %, 50.7 %] |
| TOK-SENDGRID | assigned | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 10 / 10 / 0 | 10/20, 50.0 % [29.9 %, 70.1 %] |
| TOK-SLACK | bare | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 8 / 10 / 0 | 8/18, 44.4 % [24.6 %, 66.3 %] |
| TOK-SLACK | assigned | 14 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 3 / 10 / 0 | 3/13, 23.1 % [8.2 %, 50.3 %] |
| TOK-STRIPE | bare | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 11 / 10 / 0 | 11/21, 52.4 % [32.4 %, 71.7 %] |
| TOK-STRIPE | assigned | 8 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 11 / 11 / 0 | 11/22, 50.0 % [30.7 %, 69.3 %] |
| TOK-TELEGRAM-BOT | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 10 / 12 / 0 | 10/22, 45.5 % [26.9 %, 65.3 %] |
| TOK-TELEGRAM-BOT | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 13 / 8 / 0 | 13/21, 61.9 % [40.9 %, 79.2 %] |
| TOK-VAULT | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 10 / 15 / 0 | 10/25, 40.0 % [23.4 %, 59.3 %] |
| TOK-VAULT | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 7 / 19 / 0 | 7/26, 26.9 % [13.7 %, 46.1 %] |
| WEBHOOK-DISCORD | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 8 / 21 / 0 | 8/29, 27.6 % [14.7 %, 45.7 %] |
| WEBHOOK-DISCORD | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 2 / 20 / 0 | 2/22, 9.1 % [2.5 %, 27.8 %] |
| WEBHOOK-SLACK | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 6 / 16 / 0 | 6/22, 27.3 % [13.2 %, 48.2 %] |
| WEBHOOK-SLACK | assigned | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 10 / 15 / 0 | 10/25, 40.0 % [23.4 %, 59.3 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 8 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 7 / 3 / 0 | 7/10, 70.0 % [39.7 %, 89.2 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-DATALINE-CAPITALISED | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-MIXED-CASE | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-EMAIL-OBFUSCATED | - | 10 | 0 | 1 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-FLAG-ATTACHED | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 7 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-OCR-DIGIT-NAME | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-OCR-SPLIT-NAME | - | 13 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 3 / 2 / 0 | 3/5, 60.0 % [23.1 %, 88.2 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-QUERY-FRAGMENT | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-QUERY-NAMES | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-TOK-SLACK-OTHER | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 0 / 14 / 0 | 0/14, 0.0 % [0.0 %, 21.5 %] |
| GAP-TOK-TELEGRAM-BARE | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-TWO-LINE-K8S | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-TWO-LINE-PLIST | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 0 / 17 / 0 | 0/17, 0.0 % [0.0 %, 18.4 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-XML-ELEMENT | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 28 | 0 | 2 | 0 |
| ASSIGN-HEADER | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-IN-STRING | - | 30 | 28 | 0 | 2 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 17 | 5 | 8 | 2 |
| ASSIGN-JSON-WEAK | - | 30 | 12 | 10 | 8 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 26 | 0 | 4 | 1 |
| ASSIGN-STRONG-WORD | - | 30 | 26 | 0 | 4 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 27 | 0 | 3 | 1 |
| ASSIGN-YAML-STRONG | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 28 | 2 | 0 | 0 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 22 | 2 | 6 | 3 |
| CRED-PAIRED-ARG | - | 30 | 24 | 4 | 2 | 0 |
| CRED-QUERY | - | 30 | 27 | 2 | 1 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 26 | 3 | 1 | 0 |
| CRED-URL-PASSWORD | - | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE | bare | 30 | 11 | 16 | 3 | 3 |
| PEM-PRIVATE | assigned | 30 | 12 | 15 | 3 | 3 |
| PEM-PRIVATE-CUT | bare | 30 | 23 | 7 | 0 | 0 |
| PEM-PRIVATE-CUT | assigned | 30 | 19 | 7 | 4 | 3 |
| PII-AADHAAR | - | 30 | 29 | 1 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 27 | 0 | 3 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 24 | 6 | 0 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 58 | 1 | 1 | 1 |
| PII-IBAN | - | 30 | 10 | 5 | 15 | 15 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 30 | 0 | 0 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 14 | 16 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 13 | 17 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-BEARER | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 25 | 0 | 5 | 3 |
| TOK-GITHUB-CLASSIC | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 5 | 25 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 16 | 14 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 19 | 11 | 0 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 8 | 22 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 10 | 20 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 22 | 6 | 2 | 1 |
| TOK-GROQ | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 19 | 9 | 2 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 22 | 7 | 1 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 27 | 3 | 0 | 0 |
| TOK-JWT | bare | 30 | 12 | 18 | 0 | 0 |
| TOK-JWT | assigned | 30 | 6 | 24 | 0 | 0 |
| TOK-NPM | bare | 30 | 20 | 7 | 3 | 2 |
| TOK-NPM | assigned | 30 | 21 | 5 | 4 | 2 |
| TOK-OPENAI | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 14 | 16 | 0 | 0 |
| TOK-PYPI | bare | 30 | 4 | 26 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 8 | 22 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 11 | 19 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 20 | 10 | 0 | 0 |
| TOK-SLACK | bare | 30 | 20 | 10 | 0 | 0 |
| TOK-SLACK | assigned | 30 | 18 | 10 | 2 | 0 |
| TOK-STRIPE | bare | 30 | 20 | 10 | 0 | 0 |
| TOK-STRIPE | assigned | 30 | 18 | 10 | 2 | 1 |
| TOK-TELEGRAM-BOT | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 22 | 8 | 0 | 0 |
| TOK-VAULT | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 11 | 19 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 8 | 22 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 10 | 20 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 14 | 16 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 15 | 15 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 0 | 2 | 16 | 2 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 5 | 13 | 2 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 2 | 1 | 15 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 11 | 0 | 7 | 3 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 6 | 4 | 8 | 3 |
| GAP-DATALINE-CAPITALISED | - | 18 | 0 | 0 | 18 | 1 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 6 | 1 | 11 | 1 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 7 | 11 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 3 | 15 | 4 |
| GAP-FLAG-ATTACHED | - | 18 | 4 | 6 | 8 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 6 | 1 | 11 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 6 | 12 | 0 | 0 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 17 | 1 | 1 |
| GAP-LABEL-HI | - | 18 | 0 | 8 | 10 | 3 |
| GAP-OCR-DIGIT-NAME | - | 18 | 0 | 0 | 18 | 3 |
| GAP-OCR-SPLIT-NAME | - | 18 | 5 | 1 | 12 | 1 |
| GAP-PEM-NODASH | - | 18 | 0 | 13 | 5 | 5 |
| GAP-PEM-PGP | - | 18 | 0 | 17 | 1 | 1 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 0 | 8 | 10 | 1 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 4 | 14 | 0 |
| GAP-QUERY-NAMES | - | 18 | 6 | 12 | 0 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 12 | 6 | 2 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 4 | 14 | 3 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 3 | 15 | 5 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 2 | 16 | 2 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 9 | 9 | 2 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 13 | 5 | 4 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 11 | 7 | 1 |
| GAP-XML-ELEMENT | - | 24 | 0 | 7 | 17 | 6 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-ANTHROPIC | bare | 18 | 1 | 1 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| TOK-ANTHROPIC | assigned | 1 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 12 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 12 | 2 | 2 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 23 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 24 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 4 | 1 | 1 | 7/8, 87.5 % [52.9 %, 97.8 %] |
| TOK-GROQ | bare | 4 | 1 | 1 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-JWT | bare | 30 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 30 | 0 | 0 | n = 0 |
| TOK-NPM | bare | 8 | 1 | 1 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| TOK-OPENAI | bare | 12 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| TOK-OPENAI | assigned | 10 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| TOK-PYPI | bare | 30 | 0 | 0 | n = 0 |
| TOK-PYPI | assigned | 30 | 0 | 0 | n = 0 |
| TOK-SLACK | bare | 6 | 1 | 1 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| TOK-STRIPE | bare | 6 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| TOK-STRIPE | assigned | 7 | 0 | 0 | 7/8, 87.5 % [52.9 %, 97.8 %] |
| TOK-VAULT | bare | 18 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-VAULT | assigned | 9 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| WEBHOOK-DISCORD | bare | 30 | 1 | 1 | n = 0 |
| WEBHOOK-DISCORD | assigned | 12 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| GAP-JWE | - | 13 | 0 | 0 | n = 0 |
| GAP-JWT-UNSECURED | - | 13 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | n = 0 |
| GAP-TOK-SLACK-OTHER | - | 4 | 0 | 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 12 | 1 | 0 | n = 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 0 | 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 12 | 0 | 0 | 4 | 2 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 4 | 0 | 4 | 4/8, 50.0 % [21.5 %, 78.5 %] | 3 | 0 | 1 | 1/3, 33.3 % [6.1 %, 79.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 5 | 0 | 0 | 7 | 6 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 10 | 0 | 0 | 2 | 6 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 10 | 0 | 1 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 8 | 0 | 0 | 6 | 4 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 11 | 0 | 0 | 1 | 6 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 7 | 0 | 0 | 11 | 0 | 7 | 0 | 0 | 7 | 0/7, 0.0 % [0.0 %, 35.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 2 | 0 | 11 | 2/13, 15.4 % [4.3 %, 42.2 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 9 | 0 | 0 | 8 | 1 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 4 | 0 | 0 | 14 | 0 | 4 | 0 | 0 | 4 | 0/4, 0.0 % [0.0 %, 49.0 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 6 | 7 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 1 | 0 | 0 | 17 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 6 | 0 | 0 | 12 | 0 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 11 | 0 | 0 | 13 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 9 | 9/58, 15.5 % [8.4 %, 26.9 %] | 4/16, 25.0 % [10.2 %, 49.5 %] | 9 |  |
| ORD-CARD-ROW | 72 | 12 | 5 | 5/72, 6.9 % [3.0 %, 15.2 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 5 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 9 | 9/114, 7.9 % [4.2 %, 14.3 %] | 3/19, 15.8 % [5.5 %, 37.6 %] | 9 |  |
| ORD-CRED-PATH | 84 | 14 | 8 | 8/84, 9.5 % [4.9 %, 17.7 %] | 3/14, 21.4 % [7.6 %, 47.6 %] | 8 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 12 | 12/112, 10.7 % [6.2 %, 17.8 %] | 4/21, 19.0 % [7.7 %, 40.0 %] | 12 |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] | 7 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 3 | 3/70, 4.3 % [1.5 %, 11.9 %] | 3/23, 13.0 % [4.5 %, 32.1 %] | 3 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 20 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 3 | 3/62, 4.8 % [1.7 %, 13.3 %] | 3/20, 15.0 % [5.2 %, 36.0 %] | 3 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 33 | 33/108, 30.6 % [22.7 %, 39.8 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 33 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 1 | 1/69, 1.4 % [0.3 %, 7.8 %] | 1/13, 7.7 % [1.4 %, 33.3 %] | 1 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 24 | 24/30, 80.0 % [62.7 %, 90.5 %] | 5 | 30 | 24 | 0 | 0 | 6 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 5 | 36 | 32 | 0 | 0 | 4 | 0 | 32/32 | 32/32, 100.0 % [89.3 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 58 | 0 | 0 | 0 | 2 | 58/58 | 58/58, 100.0 % [93.8 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 24/24, 100.0 % [86.2 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `system-light-1x`

- Setting: `system-light-1x`. Font: PostScript name `.AppleSystemUIFontMonospaced-Regular`, family `.AppleSystemUIFontMonospaced`, at 13 pt. Theme: light, text #000000 on #FFFFFF. Scale: 1x. Margins: 16 pt on every side (16 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 43 (effective scale: minimum 0.468, median 0.671 px per pt).
- Items with a source line read as more than one observation: 455.
- Items with observations out of top-to-bottom, left-to-right order: 71.
- Items with no observation: 263.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 120/2325, 5.2 % [4.3 %, 6.1 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 1.9 % | 23.8 % | 6069 | 0.0 % | 8.7 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 2.9 % | 33.3 % | 2325 | 0.0 % | 6.3 % | 0 |
| SRC-FIXTURE | 300 | 28.4 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 25 | 0 | 0 | 4 | 1 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 7 | 0 | 0 | 11 | 12 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 4 | 0 | 1 | 9 | 16 | 5 | 1 | 0 | 4 | 1/5, 20.0 % [3.6 %, 62.4 %] | 4 | 1 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 2 | 0 | 0 | 3 | 25 | 2 | 0 | 0 | 2 | 0/2, 0.0 % [0.0 %, 65.8 %] | 2 | 3 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 16 | 0 | 0 | 8 | 6 | 16 | 13 | 0 | 3 | 13/16, 81.2 % [57.0 %, 93.4 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 12 | 0 | 3 | 12/15, 80.0 % [54.8 %, 93.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 17 | 0 | 0 | 12 | 1 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-QUERY | - | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SPACED | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 20 | 0 | 1 | 20/21, 95.2 % [77.3 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PII-AADHAAR | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 29 | 0 | 0 | 0 | 1 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 21 | 0 | 6 | 3 | 0 | 27 | 23 | 0 | 4 | 23/27, 85.2 % [67.5 %, 94.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-CARD-LABELLED | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-CARD-PLAIN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 49 | 0 | 0 | 11 | 0 | 49 | 49 | 0 | 0 | 49/49, 100.0 % [92.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 26 | 0 | 0 | 0 | 4 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 28 | 0 | 1 | 28/29, 96.6 % [82.8 %, 99.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 22 | 0 | 0 | 0 | 8 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 22 | 0 | 2 | 22/24, 91.7 % [74.2 %, 97.7 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 8 | 0 | 0 | 20 | 2 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 21 | 0 | 0 | 4 | 5 | 21 | 20 | 0 | 1 | 20/21, 95.2 % [77.3 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-BEARER | bare | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 11 | 0 | 0 | 13 | 6 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 8 | 0 | 0 | 17 | 5 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 13 | 0 | 1 | 13/14, 92.9 % [68.5 %, 98.7 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 11 | 0 | 1 | 11/12, 91.7 % [64.6 %, 98.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 11 | 0 | 0 | 15 | 4 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 25 | 5 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 1 | 0 | 0 | 25 | 4 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-NPM | bare | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 9 | 0 | 2 | 9/11, 81.8 % [52.3 %, 94.9 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-NPM | assigned | 30 | 9 | 0 | 0 | 18 | 3 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-OPENAI | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 2 | 0 | 0 | 27 | 1 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 1 | 0 | 0 | 27 | 2 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-SENDGRID | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 7 | 0 | 0 | 20 | 3 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-SLACK | assigned | 30 | 24 | 0 | 0 | 5 | 1 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-STRIPE | bare | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 11 | 0 | 2 | 11/13, 84.6 % [57.8 %, 95.7 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 11 | 0 | 3 | 11/14, 78.6 % [52.4 %, 92.4 %] | 4 | 1 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 4 | 0 | 0 | 25 | 1 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 11 | 0 | 0 | 17 | 2 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-CODE-TYPED | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 7 / 5 / 0 | 7/12, 58.3 % [32.0 %, 80.7 %] |
| ASSIGN-ENV-STRONG | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 18 / 0 / 0 | 18/18, 100.0 % [82.4 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-HEADER | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-IN-STRING | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 4 / 0 / 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-JSON-STRONG | - | 4 | 1 | 1 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 6 / 3 / 0 | 6/9, 66.7 % [35.4 %, 87.9 %] |
| ASSIGN-JSON-WEAK | - | 2 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| ASSIGN-NAME-FORMS | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 16 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 6 / 2 / 0 | 6/8, 75.0 % [40.9 %, 92.9 %] |
| ASSIGN-YAML-STRONG | - | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 7 / 0 / 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| CRED-FLAG | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| CRED-FLAG-USER | - | 15 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| CRED-PAIRED-ARG | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-QUERY | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 5 / 1 / 0 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| CRED-SPACED | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 21 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 8 / 1 / 0 | 8/9, 88.9 % [56.5 %, 98.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 14 / 16 / 0 | 14/30, 46.7 % [30.2 %, 63.9 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 7 / 23 / 0 | 7/30, 23.3 % [11.8 %, 40.9 %] |
| PEM-PRIVATE-CUT | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 12 / 17 / 0 | 12/29, 41.4 % [25.5 %, 59.3 %] |
| PEM-PRIVATE-CUT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 21 / 9 / 0 | 21/30, 70.0 % [52.1 %, 83.3 %] |
| PII-AADHAAR | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 21 | 21 | 6 | 2 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| PII-CARD-LABELLED | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-CARD-PLAIN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 49 | 49 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 7 / 4 / 0 | 7/11, 63.6 % [35.4 %, 84.8 %] |
| PII-IBAN | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 29 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 24 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 21 / 5 / 0 | 21/26, 80.8 % [62.1 %, 91.5 %] |
| TOK-ANTHROPIC | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 12 / 8 / 0 | 12/20, 60.0 % [38.7 %, 78.1 %] |
| TOK-AWS-AKID | bare | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 6 / 0 / 0 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| TOK-AWS-AKID | assigned | 21 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 3 / 1 / 0 | 3/4, 75.0 % [30.1 %, 95.4 %] |
| TOK-BEARER | bare | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 5 / 2 / 0 | 5/7, 71.4 % [35.9 %, 91.8 %] |
| TOK-BEARER | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| TOK-GITHUB-CLASSIC | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 13 / 2 / 0 | 13/15, 86.7 % [62.1 %, 96.3 %] |
| TOK-GITHUB-CLASSIC | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 17 / 0 / 0 | 17/17, 100.0 % [81.6 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 14 / 12 / 0 | 14/26, 53.8 % [35.5 %, 71.2 %] |
| TOK-GITHUB-FINE | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 20 / 6 / 0 | 20/26, 76.9 % [57.9 %, 89.0 %] |
| TOK-GITLAB | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 13 / 2 / 0 | 13/15, 86.7 % [62.1 %, 96.3 %] |
| TOK-GITLAB | assigned | 14 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| TOK-GOOGLE-API | bare | 12 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 9 / 9 / 0 | 9/18, 50.0 % [29.0 %, 71.0 %] |
| TOK-GOOGLE-API | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 17 / 0 / 0 | 17/17, 100.0 % [81.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 19 / 11 / 0 | 19/30, 63.3 % [45.5 %, 78.1 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 18 / 11 / 0 | 18/29, 62.1 % [44.0 %, 77.3 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 16 / 1 / 0 | 16/17, 94.1 % [73.0 %, 99.0 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| TOK-GROQ | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 23 / 4 / 0 | 23/27, 85.2 % [67.5 %, 94.1 %] |
| TOK-GROQ | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 15 / 4 / 0 | 15/19, 78.9 % [56.7 %, 91.5 %] |
| TOK-HUGGINGFACE | bare | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 13 / 1 / 0 | 13/14, 92.9 % [68.5 %, 98.7 %] |
| TOK-HUGGINGFACE | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 14 / 1 / 0 | 14/15, 93.3 % [70.2 %, 98.8 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 2 / 23 / 0 | 2/25, 8.0 % [2.2 %, 25.0 %] |
| TOK-JWT | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 6 / 19 / 0 | 6/25, 24.0 % [11.5 %, 43.4 %] |
| TOK-NPM | bare | 11 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 11 / 8 / 0 | 11/19, 57.9 % [36.3 %, 76.9 %] |
| TOK-NPM | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 18 / 0 / 0 | 18/18, 100.0 % [82.4 %, 100.0 %] |
| TOK-OPENAI | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 20 / 5 / 0 | 20/25, 80.0 % [60.9 %, 91.1 %] |
| TOK-OPENAI | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 22 / 5 / 0 | 22/27, 81.5 % [63.3 %, 91.8 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 10 / 20 / 0 | 10/30, 33.3 % [19.2 %, 51.2 %] |
| TOK-PYPI | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 19 / 8 / 0 | 19/27, 70.4 % [51.5 %, 84.1 %] |
| TOK-SENDGRID | bare | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 18 / 4 / 0 | 18/22, 81.8 % [61.5 %, 92.7 %] |
| TOK-SENDGRID | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 20 / 0 / 0 | 20/20, 100.0 % [83.9 %, 100.0 %] |
| TOK-SLACK | bare | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 5 / 2 / 0 | 5/7, 71.4 % [35.9 %, 91.8 %] |
| TOK-SLACK | assigned | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 4 / 1 / 0 | 4/5, 80.0 % [37.6 %, 96.4 %] |
| TOK-STRIPE | bare | 13 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 12 / 5 / 0 | 12/17, 70.6 % [46.9 %, 86.7 %] |
| TOK-STRIPE | assigned | 14 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 12 / 4 / 0 | 12/16, 75.0 % [50.5 %, 89.8 %] |
| TOK-TELEGRAM-BOT | bare | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 12 / 5 / 0 | 12/17, 70.6 % [46.9 %, 86.7 %] |
| TOK-TELEGRAM-BOT | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 13 / 2 / 0 | 13/15, 86.7 % [62.1 %, 96.3 %] |
| TOK-VAULT | bare | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 10 / 8 / 0 | 10/18, 55.6 % [33.7 %, 75.4 %] |
| TOK-VAULT | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 22 / 4 / 0 | 22/26, 84.6 % [66.5 %, 93.9 %] |
| WEBHOOK-DISCORD | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 22 / 3 / 0 | 22/25, 88.0 % [70.0 %, 95.8 %] |
| WEBHOOK-DISCORD | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 16 / 7 / 0 | 16/23, 69.6 % [49.1 %, 84.4 %] |
| WEBHOOK-SLACK | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 18 / 3 / 0 | 18/21, 85.7 % [65.4 %, 95.0 %] |
| WEBHOOK-SLACK | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 16 / 1 / 0 | 16/17, 94.1 % [73.0 %, 99.0 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 7 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 4 / 3 / 0 | 4/7, 57.1 % [25.0 %, 84.2 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 1 / 4 / 0 | 1/5, 20.0 % [3.6 %, 62.4 %] |
| GAP-DATALINE-CAPITALISED | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 1 / 3 / 0 | 1/4, 25.0 % [4.6 %, 69.9 %] |
| GAP-EMAIL-MIXED-CASE | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-EMAIL-OBFUSCATED | - | 17 | 0 | 1 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-FLAG-ATTACHED | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 3 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 0 / 15 / 0 | 0/15, 0.0 % [0.0 %, 20.4 %] |
| GAP-OCR-DIGIT-NAME | - | 13 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-OCR-SPLIT-NAME | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 1 / 6 / 0 | 1/7, 14.3 % [2.6 %, 51.3 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-QUERY-FRAGMENT | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-QUERY-NAMES | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| GAP-TOK-SLACK-OTHER | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-TOK-TELEGRAM-BARE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-TWO-LINE-K8S | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-TWO-LINE-PLIST | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-WEAK-PLAINWORD | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 0 / 17 / 0 | 0/17, 0.0 % [0.0 %, 18.4 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-XML-ELEMENT | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 24 | 3 | 3 | 2 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-IN-STRING | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 23 | 3 | 4 | 0 |
| ASSIGN-JSON-WEAK | - | 30 | 25 | 2 | 3 | 1 |
| ASSIGN-NAME-FORMS | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 25 | 1 | 4 | 1 |
| ASSIGN-YAML-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 29 | 0 | 1 | 1 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 24 | 0 | 6 | 3 |
| CRED-PAIRED-ARG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-QUERY | - | 30 | 29 | 1 | 0 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 29 | 0 | 1 | 0 |
| CRED-URL-PASSWORD | - | 30 | 28 | 0 | 2 | 1 |
| PEM-PRIVATE | bare | 30 | 14 | 9 | 7 | 7 |
| PEM-PRIVATE | assigned | 30 | 7 | 17 | 6 | 6 |
| PEM-PRIVATE-CUT | bare | 30 | 13 | 6 | 11 | 11 |
| PEM-PRIVATE-CUT | assigned | 30 | 21 | 3 | 6 | 6 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 23 | 3 | 4 | 0 |
| PII-CARD-LABELLED | - | 30 | 29 | 1 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 56 | 1 | 3 | 3 |
| PII-IBAN | - | 30 | 19 | 1 | 10 | 10 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 29 | 0 | 1 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 28 | 0 | 2 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 22 | 8 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 30 | 0 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 28 | 1 | 1 | 0 |
| TOK-BEARER | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 24 | 6 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 28 | 1 | 1 | 0 |
| TOK-GOOGLE-API | bare | 30 | 20 | 8 | 2 | 1 |
| TOK-GOOGLE-API | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 19 | 11 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 19 | 11 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GROQ | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-JWT | bare | 30 | 7 | 23 | 0 | 0 |
| TOK-JWT | assigned | 30 | 11 | 19 | 0 | 0 |
| TOK-NPM | bare | 30 | 20 | 6 | 4 | 2 |
| TOK-NPM | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-OPENAI | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-PYPI | bare | 30 | 10 | 20 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 22 | 8 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-SLACK | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-SLACK | assigned | 30 | 29 | 0 | 1 | 1 |
| TOK-STRIPE | bare | 30 | 23 | 5 | 2 | 0 |
| TOK-STRIPE | assigned | 30 | 23 | 3 | 4 | 1 |
| TOK-TELEGRAM-BOT | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-VAULT | bare | 30 | 22 | 8 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 26 | 4 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 26 | 4 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 23 | 7 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 27 | 3 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 29 | 1 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 1 | 14 | 2 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 3 | 15 | 3 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 6 | 2 | 10 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 1 | 0 | 17 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 4 | 0 | 14 | 3 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 1 | 1 | 16 | 3 |
| GAP-DATALINE-CAPITALISED | - | 18 | 1 | 0 | 17 | 3 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 6 | 0 | 12 | 4 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 0 | 18 | 3 |
| GAP-FLAG-ATTACHED | - | 18 | 7 | 3 | 8 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 6 | 1 | 11 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 6 | 9 | 3 | 3 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 16 | 2 | 2 |
| GAP-LABEL-HI | - | 18 | 0 | 13 | 5 | 2 |
| GAP-OCR-DIGIT-NAME | - | 18 | 1 | 0 | 17 | 5 |
| GAP-OCR-SPLIT-NAME | - | 18 | 7 | 2 | 9 | 4 |
| GAP-PEM-NODASH | - | 18 | 0 | 10 | 8 | 8 |
| GAP-PEM-PGP | - | 18 | 0 | 12 | 6 | 6 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 9 | 3 | 6 | 1 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 1 | 17 | 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 13 | 5 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 6 | 12 | 4 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 1 | 17 | 5 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 0 | 18 | 6 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 2 | 16 | 3 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 11 | 7 | 2 |
| GAP-WEAK-PLAINWORD | - | 18 | 1 | 0 | 17 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 11 | 7 | 6 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 3 | 15 | 1 |
| GAP-XML-ELEMENT | - | 24 | 0 | 4 | 20 | 8 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 2 | 0 | 0 | n = 0 |
| TOK-JWT | bare | 17 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 10 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-JWE | - | 8 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 6 | 0 | 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 12 | 0 | 0 | 3 | 3 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 7 | 0 | 0 | 5 | 6 | 7 | 0 | 0 | 7 | 0/7, 0.0 % [0.0 %, 35.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 8 | 0 | 0 | 4 | 6 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 17 | 0 | 1 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 8 | 0 | 0 | 3 | 7 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 11 | 0 | 0 | 1 | 6 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 3 | 0 | 0 | 15 | 0 | 3 | 0 | 0 | 3 | 0/3, 0.0 % [0.0 %, 56.2 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 1 | 0 | 12 | 1/13, 7.7 % [1.4 %, 33.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 5 | 0 | 0 | 7 | 6 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 5 | 0 | 0 | 4 | 9 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 5 | 0 | 0 | 13 | 0 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 6 | 5 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 1 | 0 | 0 | 17 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 12 | 0 | 0 | 12 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 6 | 6/58, 10.3 % [4.8 %, 20.8 %] | 4/16, 25.0 % [10.2 %, 49.5 %] | 6 |  |
| ORD-CARD-ROW | 72 | 12 | 9 | 9/72, 12.5 % [6.7 %, 22.1 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 9 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 6 | 6/114, 5.3 % [2.4 %, 11.0 %] | 3/19, 15.8 % [5.5 %, 37.6 %] | 6 |  |
| ORD-CRED-PATH | 84 | 14 | 10 | 10/84, 11.9 % [6.6 %, 20.5 %] | 2/14, 14.3 % [4.0 %, 39.9 %] | 10 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 9 | 9/112, 8.0 % [4.3 %, 14.6 %] | 2/21, 9.5 % [2.7 %, 28.9 %] | 9 |  |
| ORD-CRED-PROMPT | 100 | 20 | 5 | 5/100, 5.0 % [2.2 %, 11.2 %] | 1/20, 5.0 % [0.9 %, 23.6 %] | 5 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 3 | 3/70, 4.3 % [1.5 %, 11.9 %] | 3/23, 13.0 % [4.5 %, 32.1 %] | 3 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 20 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 1 | 1/62, 1.6 % [0.3 %, 8.6 %] | 1/20, 5.0 % [0.9 %, 23.6 %] | 1 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 42 | 42/108, 38.9 % [30.2 %, 48.3 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 42 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 30 | 24 | 0 | 6 | 0 | 0 | - | - |  |
| POL-EXAMPLE-EMAIL | 30 | 1 | 1/30, 3.3 % [0.6 %, 16.7 %] | 5 | 36 | 33 | 0 | 0 | 3 | 0 | 33/33 | 33/33, 100.0 % [89.6 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 58 | 0 | 0 | 0 | 2 | 58/58 | 58/58, 100.0 % [93.8 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 30/30, 100.0 % [88.6 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `system-light-2x`

- Setting: `system-light-2x`. Font: PostScript name `.AppleSystemUIFontMonospaced-Regular`, family `.AppleSystemUIFontMonospaced`, at 13 pt. Theme: light, text #000000 on #FFFFFF. Scale: 2x. Margins: 16 pt on every side (32 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 476 (effective scale: minimum 0.468, median 1.488 px per pt).
- Items with a source line read as more than one observation: 229.
- Items with observations out of top-to-bottom, left-to-right order: 22.
- Items with no observation: 222.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 114/2325, 4.9 % [4.1 %, 5.9 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.1 % | 23.1 % | 6069 | 0.7 % | 7.5 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 2.8 % | 28.1 % | 2325 | 0.0 % | 5.0 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 19 | 0 | 1 | 19/20, 95.0 % [76.4 %, 99.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 26 | 0 | 0 | 4 | 0 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 3 | 0 | 0 | 18 | 9 | 3 | 2 | 0 | 1 | 2/3, 66.7 % [20.8 %, 93.9 %] | 2 | 3 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 4 | 0 | 0 | 8 | 18 | 4 | 2 | 0 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | 2 | 3 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 1 | 0 | 0 | 2 | 27 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 13 | 0 | 0 | 13 | 4 | 13 | 9 | 0 | 4 | 9/13, 69.2 % [42.4 %, 87.3 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 17 | 0 | 2 | 17/19, 89.5 % [68.6 %, 97.1 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-FLAG | - | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 6 | 0 | 2 | 6/8, 75.0 % [40.9 %, 92.9 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| CRED-QUERY | - | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 10 | 0 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| CRED-SPACED | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 11 | 0 | 6 | 11/17, 64.7 % [41.3 %, 82.7 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 24 | 0 | 6 | 24/30, 80.0 % [62.7 %, 90.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 23 | 0 | 2 | 5 | 0 | 25 | 23 | 0 | 2 | 23/25, 92.0 % [75.0 %, 97.8 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 49 | 0 | 0 | 11 | 0 | 49 | 49 | 0 | 0 | 49/49, 100.0 % [92.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 27 | 0 | 3 | 27/30, 90.0 % [74.4 %, 96.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 18 | 0 | 6 | 18/24, 75.0 % [55.1 %, 88.0 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 3 | 0 | 0 | 24 | 3 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 23 | 0 | 0 | 4 | 3 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 13 | 0 | 0 | 11 | 6 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 7 | 0 | 0 | 17 | 6 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GITHUB-FINE | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 13 | 0 | 0 | 11 | 6 | 13 | 10 | 0 | 3 | 10/13, 76.9 % [49.7 %, 91.8 %] | 4 | 1 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 7 | 0 | 1 | 7/8, 87.5 % [52.9 %, 97.8 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 12 | 0 | 0 | 16 | 2 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 25 | 5 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 27 | 3 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 6 | 0 | 1 | 6/7, 85.7 % [48.7 %, 97.4 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| TOK-NPM | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-OPENAI | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 3 | 0 | 0 | 26 | 1 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-SENDGRID | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 6 | 0 | 0 | 23 | 1 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 18 | 0 | 3 | 18/21, 85.7 % [65.4 %, 95.0 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| TOK-SLACK | assigned | 30 | 17 | 0 | 0 | 12 | 1 | 17 | 15 | 0 | 2 | 15/17, 88.2 % [65.7 %, 96.7 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| TOK-STRIPE | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 2 | 0 | 1 | 2/3, 66.7 % [20.8 %, 93.9 %] | 2 | 3 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | low n |
| TOK-STRIPE | assigned | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 6 | 0 | 1 | 6/7, 85.7 % [48.7 %, 97.4 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 3 | 0 | 0 | 20 | 7 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 2 | 8.5, 9.0 | 60.7 %, 64.3 % | 60.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-CODE-TYPED | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 18 / 0 / 0 | 18/18, 100.0 % [82.4 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 20 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| ASSIGN-ENV-STRONG | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-HEADER | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-IN-STRING | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 4 / 0 / 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 3 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 11 / 7 / 0 | 11/18, 61.1 % [38.6 %, 79.7 %] |
| ASSIGN-JSON-STRONG | - | 4 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 3 / 5 / 0 | 3/8, 37.5 % [13.7 %, 69.4 %] |
| ASSIGN-JSON-WEAK | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 1 / 1 / 0 | 1/2, 50.0 % [9.5 %, 90.5 %] |
| ASSIGN-NAME-FORMS | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 13 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 12 / 1 / 0 | 12/13, 92.3 % [66.7 %, 98.6 %] |
| ASSIGN-YAML-STRONG | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 19 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| CRED-FLAG | - | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| CRED-FLAG-USER | - | 8 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 18 / 4 / 0 | 18/22, 81.8 % [61.5 %, 92.7 %] |
| CRED-PAIRED-ARG | - | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 17 / 2 / 0 | 17/19, 89.5 % [68.6 %, 97.1 %] |
| CRED-QUERY | - | 11 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| CRED-SPACED | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 17 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 11 / 2 / 0 | 11/13, 84.6 % [57.8 %, 95.7 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 29 / 1 / 0 | 29/30, 96.7 % [83.3 %, 99.4 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 30 / 0 / 0 | 30/30, 100.0 % [88.6 %, 100.0 %] |
| PEM-PRIVATE-CUT | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 28 / 0 / 0 | 28/28, 100.0 % [87.9 %, 100.0 %] |
| PEM-PRIVATE-CUT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 30 / 0 / 0 | 30/30, 100.0 % [88.6 %, 100.0 %] |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 30 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 23 | 23 | 2 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 49 | 49 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 5 / 6 / 0 | 5/11, 45.5 % [21.3 %, 72.0 %] |
| PII-IBAN | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 24 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 18 / 9 / 0 | 18/27, 66.7 % [47.8 %, 81.4 %] |
| TOK-ANTHROPIC | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 12 / 12 / 0 | 12/24, 50.0 % [31.4 %, 68.6 %] |
| TOK-AWS-AKID | bare | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 3 / 3 / 0 | 3/6, 50.0 % [18.8 %, 81.2 %] |
| TOK-AWS-AKID | assigned | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 3 / 1 / 0 | 3/4, 75.0 % [30.1 %, 95.4 %] |
| TOK-BEARER | bare | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 8 / 1 / 0 | 8/9, 88.9 % [56.5 %, 98.0 %] |
| TOK-BEARER | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| TOK-GITHUB-CLASSIC | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 18 / 5 / 0 | 18/23, 78.3 % [58.1 %, 90.3 %] |
| TOK-GITHUB-CLASSIC | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 15 / 2 / 0 | 15/17, 88.2 % [65.7 %, 96.7 %] |
| TOK-GITHUB-FINE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 17 / 13 / 0 | 17/30, 56.7 % [39.2 %, 72.6 %] |
| TOK-GITHUB-FINE | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 16 / 12 / 0 | 16/28, 57.1 % [39.1 %, 73.5 %] |
| TOK-GITLAB | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 17 / 3 / 0 | 17/20, 85.0 % [64.0 %, 94.8 %] |
| TOK-GITLAB | assigned | 13 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 8 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 9 / 13 / 0 | 9/22, 40.9 % [23.3 %, 61.3 %] |
| TOK-GOOGLE-API | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 17 / 0 / 0 | 17/17, 100.0 % [81.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 16 / 14 / 0 | 16/30, 53.3 % [36.1 %, 69.8 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 19 / 10 / 0 | 19/29, 65.5 % [47.3 %, 80.1 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 14 / 6 / 0 | 14/20, 70.0 % [48.1 %, 85.5 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 19 / 1 / 0 | 19/20, 95.0 % [76.4 %, 99.1 %] |
| TOK-GROQ | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 17 / 12 / 0 | 17/29, 58.6 % [40.7 %, 74.5 %] |
| TOK-GROQ | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 16 / 7 / 0 | 16/23, 69.6 % [49.1 %, 84.4 %] |
| TOK-HUGGINGFACE | bare | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 18 / 4 / 0 | 18/22, 81.8 % [61.5 %, 92.7 %] |
| TOK-HUGGINGFACE | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 1 / 24 / 0 | 1/25, 4.0 % [0.7 %, 19.5 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 8 / 19 / 0 | 8/27, 29.6 % [15.9 %, 48.5 %] |
| TOK-NPM | bare | 7 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 15 / 8 / 0 | 15/23, 65.2 % [44.9 %, 81.2 %] |
| TOK-NPM | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 17 / 4 / 0 | 17/21, 81.0 % [60.0 %, 92.3 %] |
| TOK-OPENAI | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 20 / 5 / 0 | 20/25, 80.0 % [60.9 %, 91.1 %] |
| TOK-OPENAI | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 16 / 10 / 0 | 16/26, 61.5 % [42.5 %, 77.6 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 14 / 16 / 0 | 14/30, 46.7 % [30.2 %, 63.9 %] |
| TOK-PYPI | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 21 / 9 / 0 | 21/30, 70.0 % [52.1 %, 83.3 %] |
| TOK-SENDGRID | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 16 / 13 / 0 | 16/29, 55.2 % [37.5 %, 71.6 %] |
| TOK-SENDGRID | assigned | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 18 / 5 / 0 | 18/23, 78.3 % [58.1 %, 90.3 %] |
| TOK-SLACK | bare | 21 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 4 / 5 / 0 | 4/9, 44.4 % [18.9 %, 73.3 %] |
| TOK-SLACK | assigned | 17 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 4 / 8 / 0 | 4/12, 33.3 % [13.8 %, 60.9 %] |
| TOK-STRIPE | bare | 3 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 19 / 8 / 0 | 19/27, 70.4 % [51.5 %, 84.1 %] |
| TOK-STRIPE | assigned | 7 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 17 / 6 / 0 | 17/23, 73.9 % [53.5 %, 87.5 %] |
| TOK-TELEGRAM-BOT | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 14 / 6 / 0 | 14/20, 70.0 % [48.1 %, 85.5 %] |
| TOK-TELEGRAM-BOT | assigned | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 19 / 6 / 0 | 19/25, 76.0 % [56.6 %, 88.5 %] |
| TOK-VAULT | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 16 / 9 / 0 | 16/25, 64.0 % [44.5 %, 79.8 %] |
| TOK-VAULT | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 23 / 5 / 0 | 23/28, 82.1 % [64.4 %, 92.1 %] |
| WEBHOOK-DISCORD | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 19 / 7 / 0 | 19/26, 73.1 % [53.9 %, 86.3 %] |
| WEBHOOK-DISCORD | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 15 / 14 / 0 | 15/29, 51.7 % [34.4 %, 68.6 %] |
| WEBHOOK-SLACK | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 6 / 22 / 0 | 6/28, 21.4 % [10.2 %, 39.5 %] |
| WEBHOOK-SLACK | assigned | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 15 / 5 / 0 | 15/20, 75.0 % [53.1 %, 88.8 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 11 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 3 / 4 / 0 | 3/7, 42.9 % [15.8 %, 75.0 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 1 / 7 / 0 | 1/8, 12.5 % [2.2 %, 47.1 %] |
| GAP-DATALINE-CAPITALISED | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 1 / 4 / 0 | 1/5, 20.0 % [3.6 %, 62.4 %] |
| GAP-EMAIL-MIXED-CASE | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-EMAIL-OBFUSCATED | - | 16 | 0 | 1 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-FLAG-ATTACHED | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-OCR-DIGIT-NAME | - | 9 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 1 / 8 / 0 | 1/9, 11.1 % [2.0 %, 43.5 %] |
| GAP-OCR-SPLIT-NAME | - | 8 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-QUERY-FRAGMENT | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-QUERY-NAMES | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-TOK-SLACK-OTHER | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 0 / 14 / 0 | 0/14, 0.0 % [0.0 %, 21.5 %] |
| GAP-TOK-TELEGRAM-BARE | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-TWO-LINE-K8S | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |
| GAP-TWO-LINE-PLIST | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-UPI-NAMED | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-URL-PASSWORD-RAW | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 2 / 12 / 0 | 2/14, 14.3 % [4.0 %, 39.9 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 0 / 14 / 0 | 0/14, 0.0 % [0.0 %, 21.5 %] |
| GAP-XML-ELEMENT | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 0 / 14 / 0 | 0/14, 0.0 % [0.0 %, 21.5 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-IN-STRING | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 22 | 7 | 1 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 23 | 4 | 3 | 1 |
| ASSIGN-JSON-WEAK | - | 30 | 28 | 1 | 1 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 25 | 1 | 4 | 0 |
| ASSIGN-YAML-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 27 | 0 | 3 | 1 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 24 | 1 | 5 | 3 |
| CRED-PAIRED-ARG | - | 30 | 28 | 2 | 0 | 0 |
| CRED-QUERY | - | 30 | 28 | 1 | 1 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 29 | 0 | 1 | 0 |
| CRED-URL-PASSWORD | - | 30 | 22 | 2 | 6 | 0 |
| PEM-PRIVATE | bare | 30 | 29 | 0 | 1 | 1 |
| PEM-PRIVATE | assigned | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE-CUT | bare | 30 | 30 | 0 | 0 | 0 |
| PEM-PRIVATE-CUT | assigned | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 24 | 0 | 6 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 23 | 5 | 2 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 54 | 5 | 1 | 1 |
| PII-IBAN | - | 30 | 18 | 3 | 9 | 9 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 27 | 0 | 3 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 6 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 21 | 9 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 18 | 12 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 18 | 12 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 27 | 0 | 3 | 0 |
| TOK-GOOGLE-API | bare | 30 | 16 | 13 | 1 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 20 | 10 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GROQ | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 23 | 7 | 0 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 26 | 4 | 0 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-JWT | bare | 30 | 6 | 24 | 0 | 0 |
| TOK-JWT | assigned | 30 | 11 | 19 | 0 | 0 |
| TOK-NPM | bare | 30 | 21 | 6 | 3 | 2 |
| TOK-NPM | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-OPENAI | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 20 | 10 | 0 | 0 |
| TOK-PYPI | bare | 30 | 14 | 16 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 21 | 9 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-SLACK | bare | 30 | 22 | 5 | 3 | 0 |
| TOK-SLACK | assigned | 30 | 20 | 8 | 2 | 0 |
| TOK-STRIPE | bare | 30 | 21 | 8 | 1 | 0 |
| TOK-STRIPE | assigned | 30 | 23 | 5 | 2 | 1 |
| TOK-TELEGRAM-BOT | bare | 30 | 24 | 6 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 24 | 6 | 0 | 0 |
| TOK-VAULT | bare | 30 | 21 | 9 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 25 | 5 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 22 | 8 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 16 | 14 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 8 | 22 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 25 | 5 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 1 | 1 | 16 | 3 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 4 | 14 | 2 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 3 | 12 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 4 | 2 | 12 | 2 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 1 | 4 | 13 | 3 |
| GAP-DATALINE-CAPITALISED | - | 18 | 1 | 3 | 14 | 1 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 5 | 3 | 10 | 5 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 1 | 17 | 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 6 | 12 | 3 |
| GAP-FLAG-ATTACHED | - | 18 | 6 | 6 | 6 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 6 | 1 | 11 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 6 | 12 | 0 | 0 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 16 | 2 | 2 |
| GAP-LABEL-HI | - | 18 | 0 | 4 | 14 | 5 |
| GAP-OCR-DIGIT-NAME | - | 18 | 2 | 4 | 12 | 4 |
| GAP-OCR-SPLIT-NAME | - | 18 | 5 | 3 | 10 | 3 |
| GAP-PEM-NODASH | - | 18 | 0 | 11 | 7 | 7 |
| GAP-PEM-PGP | - | 18 | 0 | 18 | 0 | 0 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 1 | 8 | 9 | 3 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 5 | 13 | 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 18 | 0 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 11 | 7 | 3 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 7 | 11 | 2 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 3 | 15 | 6 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 0 | 18 | 4 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 1 |
| GAP-URL-PASSWORD-RAW | - | 18 | 2 | 14 | 2 | 0 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 17 | 1 | 1 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 12 | 6 | 2 |
| GAP-XML-ELEMENT | - | 24 | 0 | 5 | 19 | 9 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| ASSIGN-JSON-WEAK | - | 1 | 0 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| TOK-ANTHROPIC | bare | 18 | 1 | 1 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| TOK-ANTHROPIC | assigned | 4 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 12 | 0 | 0 | n = 0 |
| TOK-GITLAB | bare | 6 | 1 | 1 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 12 | 1 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 24 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 24 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 4 | 2 | 2 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| TOK-GROQ | bare | 6 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-JWT | bare | 30 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 30 | 0 | 0 | n = 0 |
| TOK-NPM | bare | 18 | 4 | 4 | 2/3, 66.7 % [20.8 %, 93.9 %] |
| TOK-OPENAI | bare | 12 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-OPENAI | assigned | 11 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-PYPI | bare | 30 | 0 | 0 | n = 0 |
| TOK-PYPI | assigned | 30 | 0 | 0 | n = 0 |
| TOK-SLACK | bare | 6 | 4 | 4 | 14/17, 82.4 % [59.0 %, 93.8 %] |
| TOK-STRIPE | bare | 6 | 0 | 0 | 2/3, 66.7 % [20.8 %, 93.9 %] |
| TOK-STRIPE | assigned | 8 | 1 | 1 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| TOK-TELEGRAM-BOT | bare | 9 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-VAULT | bare | 18 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-VAULT | assigned | 11 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| WEBHOOK-DISCORD | bare | 30 | 4 | 4 | n = 0 |
| WEBHOOK-DISCORD | assigned | 12 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-JWE | - | 14 | 0 | 0 | n = 0 |
| GAP-JWT-UNSECURED | - | 14 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | n = 0 |
| GAP-TOK-SLACK-OTHER | - | 5 | 0 | 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-URL-PASSWORD-RAW | - | 3 | 1 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 12 | 0 | 0 | n = 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 1 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 13 | 0 | 0 | 4 | 1 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 9 | 0 | 0 | 6 | 3 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 1 | 0 | 10 | 1/11, 9.1 % [1.6 %, 37.7 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 5 | 0 | 0 | 8 | 5 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 16 | 0 | 1 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 6 | 0 | 0 | 6 | 6 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 11 | 0 | 0 | 1 | 6 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 1 | 0 | 8 | 1/9, 11.1 % [2.0 %, 43.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 8 | 0 | 0 | 6 | 4 | 8 | 1 | 0 | 7 | 1/8, 12.5 % [2.2 %, 47.1 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 6 | 0 | 0 | 10 | 2 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 13 | 0 | 0 | 5 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 4 | 0 | 0 | 14 | 0 | 4 | 0 | 0 | 4 | 0/4, 0.0 % [0.0 %, 49.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 4 | 0 | 0 | 14 | 0 | 4 | 0 | 2 | 2 | 0/4, 0.0 % [0.0 %, 49.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 4 | 0 | 0 | 14 | 0 | 4 | 0 | 0 | 4 | 0/4, 0.0 % [0.0 %, 49.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 10 | 0 | 0 | 14 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 4 | 4/58, 6.9 % [2.7 %, 16.4 %] | 2/16, 12.5 % [3.5 %, 36.0 %] | 4 |  |
| ORD-CARD-ROW | 72 | 12 | 8 | 8/72, 11.1 % [5.7 %, 20.4 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 8 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 2 | 2/114, 1.8 % [0.5 %, 6.2 %] | 1/19, 5.3 % [0.9 %, 24.6 %] | 2 |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 13 | 13/112, 11.6 % [6.9 %, 18.9 %] | 5/21, 23.8 % [10.6 %, 45.1 %] | 12 |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] | 7 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 5 | 5/70, 7.1 % [3.1 %, 15.7 %] | 3/23, 13.0 % [4.5 %, 32.1 %] | 5 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 20 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 4 | 4/62, 6.5 % [2.5 %, 15.4 %] | 3/20, 15.0 % [5.2 %, 36.0 %] | 4 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 37 | 37/108, 34.3 % [26.0 %, 43.6 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 37 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 24 | 24/30, 80.0 % [62.7 %, 90.5 %] | 5 | 30 | 24 | 0 | 0 | 6 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 5 | 36 | 30 | 0 | 0 | 6 | 0 | 30/30 | 30/30, 100.0 % [88.6 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 59 | 0 | 0 | 0 | 1 | 59/59 | 59/59, 100.0 % [93.9 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 24/24, 100.0 % [86.2 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `system-dark-1x`

- Setting: `system-dark-1x`. Font: PostScript name `.AppleSystemUIFontMonospaced-Regular`, family `.AppleSystemUIFontMonospaced`, at 13 pt. Theme: dark, text #D4D4D4 on #1E1E1E. Scale: 1x. Margins: 16 pt on every side (16 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 43 (effective scale: minimum 0.468, median 0.671 px per pt).
- Items with a source line read as more than one observation: 903.
- Items with observations out of top-to-bottom, left-to-right order: 74.
- Items with no observation: 277.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 133/2325, 5.7 % [4.8 %, 6.7 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.5 % | 38.1 % | 6069 | 0.0 % | 28.1 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 3.1 % | 36.2 % | 2325 | 0.0 % | 9.3 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 16 | 0 | 2 | 16/18, 88.9 % [67.2 %, 96.9 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 15 | 0 | 4 | 15/19, 78.9 % [56.7 %, 91.5 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 20 | 0 | 0 | 20/20, 100.0 % [83.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 19 | 0 | 0 | 10 | 1 | 19 | 18 | 0 | 1 | 18/19, 94.7 % [75.4 %, 99.1 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 21 | 0 | 0 | 9 | 0 | 21 | 21 | 0 | 0 | 21/21, 100.0 % [84.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 15 | 0 | 4 | 15/19, 78.9 % [56.7 %, 91.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 26 | 0 | 0 | 4 | 0 | 26 | 26 | 0 | 0 | 26/26, 100.0 % [87.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 10 | 0 | 0 | 9 | 11 | 10 | 3 | 0 | 7 | 3/10, 30.0 % [10.8 %, 60.3 %] | 3 | 2 | 1 | 1/3, 33.3 % [6.1 %, 79.2 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 2 | 0 | 0 | 4 | 24 | 2 | 1 | 0 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | 2 | 3 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 0 | 0 | 0 | 1 | 29 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| ASSIGN-NAME-FORMS | - | 30 | 19 | 0 | 0 | 10 | 1 | 19 | 17 | 0 | 2 | 17/19, 89.5 % [68.6 %, 97.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 29 | 0 | 0 | 0 | 1 | 29 | 22 | 0 | 7 | 22/29, 75.9 % [57.9 %, 87.8 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-SUBSCRIPT | - | 30 | 13 | 0 | 0 | 11 | 6 | 13 | 10 | 0 | 3 | 10/13, 76.9 % [49.7 %, 91.8 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 22 | 0 | 1 | 22/23, 95.7 % [79.0 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 14 | 0 | 4 | 14/18, 77.8 % [54.8 %, 91.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 21 | 0 | 1 | 21/22, 95.5 % [78.2 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-FLAG | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 13 | 0 | 6 | 13/19, 68.4 % [46.0 %, 84.6 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 16 | 0 | 0 | 10 | 4 | 16 | 12 | 0 | 4 | 12/16, 75.0 % [50.5 %, 89.8 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-QUERY | - | 30 | 25 | 0 | 0 | 5 | 0 | 25 | 25 | 0 | 0 | 25/25, 100.0 % [86.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SPACED | - | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 22 | 0 | 1 | 22/23, 95.7 % [79.0 %, 99.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 19 | 0 | 1 | 19/20, 95.0 % [76.4 %, 99.1 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 29 | 1 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 0 | 0 | 3 | 0/3, 0.0 % [0.0 %, 56.2 %] | 2 | 3 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 4 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| PII-AADHAAR | - | 30 | 28 | 0 | 0 | 2 | 0 | 28 | 28 | 0 | 0 | 28/28, 100.0 % [87.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 28 | 0 | 0 | 0 | 2 | 28 | 28 | 0 | 0 | 28/28, 100.0 % [87.9 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 28 | 0 | 2 | 28/30, 93.3 % [78.7 %, 98.2 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 23 | 0 | 5 | 2 | 0 | 28 | 24 | 0 | 4 | 24/28, 85.7 % [68.5 %, 94.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 23 | 0 | 0 | 1 | 6 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 54 | 0 | 0 | 6 | 0 | 54 | 54 | 0 | 0 | 54/54, 100.0 % [93.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 27 | 0 | 0 | 0 | 3 | 27 | 27 | 0 | 0 | 27/27, 100.0 % [87.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 26 | 0 | 0 | 4 | 0 | 26 | 25 | 0 | 1 | 25/26, 96.2 % [81.1 %, 99.3 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 21 | 0 | 3 | 21/24, 87.5 % [69.0 %, 95.7 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 5 | 1 | 0 | 5/6, 83.3 % [43.6 %, 97.0 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 5 | 0 | 0 | 19 | 6 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 23 | 0 | 0 | 4 | 3 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 14 | 0 | 0 | 10 | 6 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 8 | 0 | 0 | 16 | 6 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 15 | 0 | 0 | 9 | 6 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 12 | 0 | 3 | 12/15, 80.0 % [54.8 %, 93.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 29 | 1 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 13 | 0 | 0 | 16 | 1 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GROQ | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 10 | 0 | 0 | 20 | 0 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 12 | 0 | 2 | 14 | 2 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 13 | 17 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 1 | 0 | 0 | 22 | 7 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-NPM | bare | 30 | 12 | 0 | 0 | 15 | 3 | 12 | 7 | 1 | 4 | 7/12, 58.3 % [32.0 %, 80.7 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| TOK-NPM | assigned | 30 | 15 | 0 | 0 | 12 | 3 | 15 | 14 | 0 | 1 | 14/15, 93.3 % [70.2 %, 98.8 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-OPENAI | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-SENDGRID | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 7 | 0 | 0 | 19 | 4 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 15 | 0 | 0 | 15 | 0 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-SLACK | assigned | 30 | 13 | 1 | 0 | 16 | 0 | 13 | 13 | 0 | 0 | 13/13, 100.0 % [77.2 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-STRIPE | bare | 30 | 15 | 0 | 0 | 14 | 1 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-STRIPE | assigned | 30 | 14 | 0 | 0 | 15 | 1 | 14 | 10 | 0 | 4 | 10/14, 71.4 % [45.4 %, 88.3 %] | 4 | 1 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 4 | 0 | 0 | 25 | 1 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 1 | 0 | 0 | 28 | 1 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | assigned | 30 | 1 | 0 | 0 | 19 | 10 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 11 | 0 | 0 | 19 | 0 | 11 | 11 | 0 | 0 | 11/11, 100.0 % [74.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| TOK-ANTHROPIC | bare | 1 | 5.0, 5.0 | 7.5 %, 7.5 % | 7.5 %, 7.5 % |
| TOK-NPM | bare | 1 | 8.0, 8.0 | 22.9 %, 22.9 % | 22.9 %, 22.9 % |
| GAP-URL-PASSWORD-RAW | - | 6 | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 18 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 6 / 6 / 0 | 6/12, 50.0 % [25.4 %, 74.6 %] |
| ASSIGN-CODE-TYPED | - | 19 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 7 / 4 / 0 | 7/11, 63.6 % [35.4 %, 84.8 %] |
| ASSIGN-CODE-UNQUOTED | - | 20 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 19 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 4 / 6 / 0 | 4/10, 40.0 % [16.8 %, 68.7 %] |
| ASSIGN-ENV-STRONG | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| ASSIGN-ENV-WEAK | - | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| ASSIGN-HEADER | - | 19 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 9 / 2 / 0 | 9/11, 81.8 % [52.3 %, 94.9 %] |
| ASSIGN-IN-STRING | - | 26 | 26 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 4 / 0 / 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| ASSIGN-JSON-ESCAPED | - | 10 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 4 / 5 / 0 | 4/9, 44.4 % [18.9 %, 73.3 %] |
| ASSIGN-JSON-STRONG | - | 2 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 1 / 3 / 0 | 1/4, 25.0 % [4.6 %, 69.9 %] |
| ASSIGN-JSON-WEAK | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| ASSIGN-NAME-FORMS | - | 19 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 9 / 1 / 0 | 9/10, 90.0 % [59.6 %, 98.2 %] |
| ASSIGN-STRONG-WORD | - | 29 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 13 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 7 / 4 / 0 | 7/11, 63.6 % [35.4 %, 84.8 %] |
| ASSIGN-YAML-STRONG | - | 23 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 7 / 0 / 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 18 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 9 / 3 / 0 | 9/12, 75.0 % [46.8 %, 91.1 %] |
| CRED-EMAIL-PASSWORD | - | 22 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| CRED-FLAG | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| CRED-FLAG-USER | - | 19 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 7 / 4 / 0 | 7/11, 63.6 % [35.4 %, 84.8 %] |
| CRED-PAIRED-ARG | - | 16 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 8 / 2 / 0 | 8/10, 80.0 % [49.0 %, 94.3 %] |
| CRED-QUERY | - | 25 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 3 / 2 / 0 | 3/5, 60.0 % [23.1 %, 88.2 %] |
| CRED-SPACED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 6 / 0 / 0 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 23 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 7 / 0 / 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 20 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 0 / 30 / 0 | 0/30, 0.0 % [0.0 %, 11.4 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 0 / 29 / 0 | 0/29, 0.0 % [0.0 %, 11.7 %] |
| PEM-PRIVATE-CUT | bare | 3 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 1 / 26 / 0 | 1/27, 3.7 % [0.7 %, 18.3 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 0 / 29 / 0 | 0/29, 0.0 % [0.0 %, 11.7 %] |
| PII-AADHAAR | - | 28 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 28 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 28 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 23 | 23 | 5 | 1 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| PII-EMAIL | - | 54 | 54 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 6 / 0 / 0 | 6/6, 100.0 % [61.0 %, 100.0 %] |
| PII-IBAN | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 27 | 27 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 26 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 4 / 0 / 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 24 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 6 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 12 / 12 / 0 | 12/24, 50.0 % [31.4 %, 68.6 %] |
| TOK-ANTHROPIC | assigned | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 12 / 7 / 0 | 12/19, 63.2 % [41.0 %, 80.9 %] |
| TOK-AWS-AKID | bare | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 5 / 1 / 0 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| TOK-AWS-AKID | assigned | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 3 / 1 / 0 | 3/4, 75.0 % [30.1 %, 95.4 %] |
| TOK-BEARER | bare | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 7 / 0 / 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| TOK-BEARER | assigned | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| TOK-GITHUB-CLASSIC | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 14 / 1 / 0 | 14/15, 93.3 % [70.2 %, 98.8 %] |
| TOK-GITHUB-CLASSIC | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 4 / 23 / 0 | 4/27, 14.8 % [5.9 %, 32.5 %] |
| TOK-GITHUB-FINE | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 23 / 4 / 0 | 23/27, 85.2 % [67.5 %, 94.1 %] |
| TOK-GITLAB | bare | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 9 / 3 / 0 | 9/12, 75.0 % [46.8 %, 91.1 %] |
| TOK-GITLAB | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 9 / 0 / 0 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 15 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 11 / 4 / 0 | 11/15, 73.3 % [48.0 %, 89.1 %] |
| TOK-GOOGLE-API | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 15 / 0 / 0 | 15/15, 100.0 % [79.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 12 / 17 / 0 | 12/29, 41.4 % [25.5 %, 59.3 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 8 / 21 / 0 | 8/29, 27.6 % [14.7 %, 45.7 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 13 | 13 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| TOK-GROQ | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 17 / 7 / 0 | 17/24, 70.8 % [50.8 %, 85.1 %] |
| TOK-GROQ | assigned | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 18 / 2 / 0 | 18/20, 90.0 % [69.9 %, 97.2 %] |
| TOK-HUGGINGFACE | bare | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| TOK-HUGGINGFACE | assigned | 12 | 12 | 2 | 2 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| TOK-JWT | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 0 / 22 / 0 | 0/22, 0.0 % [0.0 %, 14.9 %] |
| TOK-NPM | bare | 12 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 6 / 9 / 0 | 6/15, 40.0 % [19.8 %, 64.3 %] |
| TOK-NPM | assigned | 15 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 10 / 2 / 0 | 10/12, 83.3 % [55.2 %, 95.3 %] |
| TOK-OPENAI | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 12 / 12 / 0 | 12/24, 50.0 % [31.4 %, 68.6 %] |
| TOK-OPENAI | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 17 / 10 / 0 | 17/27, 63.0 % [44.2 %, 78.5 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 2 / 28 / 0 | 2/30, 6.7 % [1.8 %, 21.3 %] |
| TOK-PYPI | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 7 / 22 / 0 | 7/29, 24.1 % [12.2 %, 42.1 %] |
| TOK-SENDGRID | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 14 / 7 / 0 | 14/21, 66.7 % [45.4 %, 82.8 %] |
| TOK-SENDGRID | assigned | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| TOK-SLACK | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 3 / 12 / 0 | 3/15, 20.0 % [7.0 %, 45.2 %] |
| TOK-SLACK | assigned | 13 | 13 | 0 | 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 16 | 6 / 10 / 0 | 6/16, 37.5 % [18.5 %, 61.4 %] |
| TOK-STRIPE | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 9 / 5 / 0 | 9/14, 64.3 % [38.8 %, 83.7 %] |
| TOK-STRIPE | assigned | 14 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 15 | 12 / 3 / 0 | 12/15, 80.0 % [54.8 %, 93.0 %] |
| TOK-TELEGRAM-BOT | bare | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 6 / 18 / 0 | 6/24, 25.0 % [12.0 %, 44.9 %] |
| TOK-TELEGRAM-BOT | assigned | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| TOK-VAULT | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 6 / 15 / 0 | 6/21, 28.6 % [13.8 %, 50.0 %] |
| TOK-VAULT | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 11 / 14 / 0 | 11/25, 44.0 % [26.7 %, 62.9 %] |
| WEBHOOK-DISCORD | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 3 / 25 / 0 | 3/28, 10.7 % [3.7 %, 27.2 %] |
| WEBHOOK-DISCORD | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 5 / 14 / 0 | 5/19, 26.3 % [11.8 %, 48.8 %] |
| WEBHOOK-SLACK | bare | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 12 / 9 / 0 | 12/21, 57.1 % [36.5 %, 75.5 %] |
| WEBHOOK-SLACK | assigned | 11 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 18 / 1 / 0 | 18/19, 94.7 % [75.4 %, 99.1 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-IDENT-VALUE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 9 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 3 / 6 / 0 | 3/9, 33.3 % [12.1 %, 64.6 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 1 / 3 / 0 | 1/4, 25.0 % [4.6 %, 69.9 %] |
| GAP-DATALINE-CAPITALISED | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-EMAIL-MIXED-CASE | - | 9 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-EMAIL-OBFUSCATED | - | 17 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-FLAG-ATTACHED | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| GAP-OCR-DIGIT-NAME | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-OCR-SPLIT-NAME | - | 6 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 2 / 6 / 0 | 2/8, 25.0 % [7.1 %, 59.1 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 4 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-QUERY-NAMES | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-TOK-SLACK-OTHER | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 0 / 10 / 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |
| GAP-TOK-TELEGRAM-BARE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-TWO-LINE-K8S | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-TWO-LINE-PLIST | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 8 | 0 | 0 | 0 | 2 | 0 / 0 / 2 | 0/2, 0.0 % [0.0 %, 65.8 %] | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-XML-ELEMENT | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 0 / 9 / 0 | 0/9, 0.0 % [0.0 %, 29.9 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 22 | 3 | 5 | 3 |
| ASSIGN-CODE-TYPED | - | 30 | 22 | 1 | 7 | 3 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 23 | 5 | 2 | 1 |
| ASSIGN-ENV-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 24 | 2 | 4 | 0 |
| ASSIGN-IN-STRING | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 18 | 2 | 10 | 3 |
| ASSIGN-JSON-STRONG | - | 30 | 26 | 3 | 1 | 0 |
| ASSIGN-JSON-WEAK | - | 30 | 29 | 1 | 0 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 27 | 0 | 3 | 1 |
| ASSIGN-STRONG-WORD | - | 30 | 23 | 0 | 7 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 23 | 1 | 6 | 3 |
| ASSIGN-YAML-STRONG | - | 30 | 29 | 0 | 1 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 23 | 1 | 6 | 2 |
| CRED-EMAIL-PASSWORD | - | 30 | 29 | 0 | 1 | 0 |
| CRED-FLAG | - | 30 | 30 | 0 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 20 | 0 | 10 | 4 |
| CRED-PAIRED-ARG | - | 30 | 24 | 2 | 4 | 0 |
| CRED-QUERY | - | 30 | 28 | 2 | 0 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 29 | 0 | 1 | 0 |
| CRED-URL-PASSWORD | - | 30 | 29 | 0 | 1 | 0 |
| PEM-PRIVATE | bare | 30 | 0 | 11 | 19 | 19 |
| PEM-PRIVATE | assigned | 30 | 1 | 12 | 17 | 17 |
| PEM-PRIVATE-CUT | bare | 30 | 1 | 1 | 28 | 25 |
| PEM-PRIVATE-CUT | assigned | 30 | 0 | 5 | 25 | 24 |
| PII-AADHAAR | - | 30 | 28 | 2 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 28 | 0 | 2 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 24 | 2 | 4 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 28 | 2 | 0 | 0 |
| PII-EMAIL | - | 60 | 60 | 0 | 0 | 0 |
| PII-IBAN | - | 30 | 19 | 0 | 11 | 11 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 29 | 0 | 1 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 27 | 0 | 3 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 23 | 7 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | bare | 30 | 30 | 0 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 7 | 23 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 26 | 4 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 23 | 4 | 3 | 0 |
| TOK-GOOGLE-API | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 13 | 17 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 9 | 21 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GROQ | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 28 | 2 | 0 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-JWT | bare | 30 | 17 | 13 | 0 | 0 |
| TOK-JWT | assigned | 30 | 8 | 22 | 0 | 0 |
| TOK-NPM | bare | 30 | 16 | 9 | 5 | 1 |
| TOK-NPM | assigned | 30 | 27 | 1 | 2 | 1 |
| TOK-OPENAI | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 20 | 10 | 0 | 0 |
| TOK-PYPI | bare | 30 | 2 | 28 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 8 | 22 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 23 | 7 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-SLACK | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-SLACK | assigned | 30 | 19 | 11 | 0 | 0 |
| TOK-STRIPE | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-STRIPE | assigned | 30 | 23 | 3 | 4 | 0 |
| TOK-TELEGRAM-BOT | bare | 30 | 12 | 18 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-VAULT | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 16 | 14 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 5 | 25 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 16 | 13 | 1 | 1 |
| WEBHOOK-SLACK | bare | 30 | 21 | 9 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 29 | 1 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 6 | 0 | 12 | 0 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 1 | 17 | 3 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 6 | 1 | 11 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 1 | 0 | 17 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 6 | 0 | 12 | 6 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 1 | 14 | 2 |
| GAP-DATALINE-CAPITALISED | - | 18 | 0 | 0 | 18 | 3 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 6 | 0 | 12 | 3 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 0 | 18 | 1 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 0 | 1 | 17 | 3 |
| GAP-FLAG-ATTACHED | - | 18 | 6 | 0 | 12 | 2 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 4 | 0 | 14 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 7 | 7 | 4 | 4 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 16 | 2 | 2 |
| GAP-LABEL-HI | - | 18 | 0 | 9 | 9 | 4 |
| GAP-OCR-DIGIT-NAME | - | 18 | 0 | 1 | 17 | 6 |
| GAP-OCR-SPLIT-NAME | - | 18 | 8 | 2 | 8 | 4 |
| GAP-PEM-NODASH | - | 18 | 0 | 7 | 11 | 11 |
| GAP-PEM-PGP | - | 18 | 0 | 11 | 7 | 7 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 13 | 1 | 4 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 11 | 2 | 5 | 1 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 0 | 18 | 0 |
| GAP-QUERY-NAMES | - | 18 | 10 | 7 | 1 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 0 | 6 | 12 | 4 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 1 | 17 | 3 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 1 | 17 | 5 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 1 | 17 | 2 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 0 | 7 | 11 | 2 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 6 | 6 | 6 | 6 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 8 | 10 | 0 |
| GAP-XML-ELEMENT | - | 24 | 0 | 1 | 23 | 8 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 2 | 0 | 0 | n = 0 |
| TOK-JWT | bare | 17 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 10 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| GAP-JWE | - | 8 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 6 | 0 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 12 | 0 | 0 | 0 | 6 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 8 | 0 | 0 | 4 | 6 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 9 | 0 | 0 | 9 | 0 | 9 | 3 | 0 | 6 | 3/9, 33.3 % [12.1 %, 64.6 %] | 3 | 0 | 1 | 1/3, 33.3 % [6.1 %, 79.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 12 | 0 | 0 | 4 | 2 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 9 | 0 | 0 | 3 | 6 | 9 | 0 | 0 | 9 | 0/9, 0.0 % [0.0 %, 29.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 17 | 0 | 0 | 1 | 0 | 17 | 0 | 0 | 17 | 0/17, 0.0 % [0.0 %, 18.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 10 | 0 | 0 | 2 | 6 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 14 | 0 | 0 | 0 | 4 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 11 | 7 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 5 | 0 | 0 | 13 | 0 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 6 | 0 | 0 | 8 | 4 | 6 | 2 | 0 | 4 | 2/6, 33.3 % [9.7 %, 70.0 %] | 3 | 0 | 1 | 1/3, 33.3 % [6.1 %, 79.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 4 | 0 | 0 | 1 | 13 | 4 | 0 | 0 | 4 | 0/4, 0.0 % [0.0 %, 49.0 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 4 | 0 | 0 | 3 | 11 | 4 | 0 | 0 | 4 | 0/4, 0.0 % [0.0 %, 49.0 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 1 | 0 | 0 | 7 | 10 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 8 | 0 | 0 | 10 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 6 | 9 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 8 | 2 | 0 | 8 | 0 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 15 | 0 | 0 | 9 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 7 | 7/58, 12.1 % [6.0 %, 22.9 %] | 4/16, 25.0 % [10.2 %, 49.5 %] | 7 |  |
| ORD-CARD-ROW | 72 | 12 | 9 | 9/72, 12.5 % [6.7 %, 22.1 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 9 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 8 | 8/114, 7.0 % [3.6 %, 13.2 %] | 3/19, 15.8 % [5.5 %, 37.6 %] | 8 |  |
| ORD-CRED-PATH | 84 | 14 | 13 | 13/84, 15.5 % [9.3 %, 24.7 %] | 3/14, 21.4 % [7.6 %, 47.6 %] | 13 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 20 | 20/112, 17.9 % [11.9 %, 26.0 %] | 4/21, 19.0 % [7.7 %, 40.0 %] | 20 |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] | 7 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 2 | 2/70, 2.9 % [0.8 %, 9.8 %] | 2/23, 8.7 % [2.4 %, 26.8 %] | 2 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 19 | 19/102, 18.6 % [12.3 %, 27.3 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 19 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 1 | 1/62, 1.6 % [0.3 %, 8.6 %] | 1/20, 5.0 % [0.9 %, 23.6 %] | 1 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 37 | 37/108, 34.3 % [26.0 %, 43.6 %] | 8/18, 44.4 % [24.6 %, 66.3 %] | 37 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 1 | 1/69, 1.4 % [0.3 %, 7.8 %] | 1/13, 7.7 % [1.4 %, 33.3 %] | 1 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 28 | 28/30, 93.3 % [78.7 %, 98.2 %] | 5 | 30 | 24 | 0 | 4 | 2 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 5 | 5/30, 16.7 % [7.3 %, 33.6 %] | 5 | 36 | 30 | 0 | 1 | 5 | 0 | 28/31 | 28/31, 90.3 % [75.1 %, 96.7 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 57 | 0 | 1 | 1 | 1 | 58/58 | 58/58, 100.0 % [93.8 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 28/28, 100.0 % [87.9 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Setting `system-dark-2x`

- Setting: `system-dark-2x`. Font: PostScript name `.AppleSystemUIFontMonospaced-Regular`, family `.AppleSystemUIFontMonospaced`, at 13 pt. Theme: dark, text #D4D4D4 on #1E1E1E. Scale: 2x. Margins: 16 pt on every side (32 px).
- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs are left to Core Text's default tab stops, not expanded. A frame wider than 2560 px is drawn at full size and downscaled to 2560 px wide (Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.
- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic language detection) on the whole image, revision 3; the output is `ScreenStructure.describe`'s redacted text for the same lines.
- Mac model: `Mac16,8`. macOS: `Version 27.4 (Build 26D5036g)`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Scored items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all. Harness errors: 0.
- Development split, descriptive only. A proportion is given as its counts, a percentage with one decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "n = 0" and no proportion. Medians and maxima summarise values per span or per item; they are not proportions and have no interval.

#### Setting totals

- Images: 6069 (scored 6069, harness errors 0).
- Downscaled images: 476 (effective scale: minimum 0.468, median 1.488 px per pt).
- Items with a source line read as more than one observation: 506.
- Items with observations out of top-to-bottom, left-to-right order: 45.
- Items with no observation: 246.
- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than Vision's joined text: 122/2325, 5.2 % [4.4 %, 6.2 %].

#### Character error rate

The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both first. The 90th percentile is the nearest-rank value.

| Items | n | Median | 90th percentile | n without whitespace | Median without whitespace | 90th percentile without whitespace | Left out (no non-whitespace scalar) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Every rendered item | 6069 | 2.6 % | 32.4 % | 6069 | 0.9 % | 31.7 % | 0 |
| Ordinary items (ORD-* and SRC-FIXTURE) | 2325 | 3.4 % | 32.4 % | 2325 | 0.0 % | 7.5 % | 0 |
| SRC-FIXTURE | 300 | 26.7 % | 100.0 % | 300 | 0.0 % | 100.0 % | 0 |

#### Covered categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 14 | 0 | 0 | 14/14, 100.0 % [78.5 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-TYPED | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-CODE-UNQUOTED | - | 30 | 16 | 0 | 0 | 13 | 1 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| ASSIGN-CODE-WEAK | - | 30 | 18 | 0 | 0 | 11 | 1 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-ENV-STRONG | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-ENV-WEAK | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 17 | 0 | 0 | 17/17, 100.0 % [81.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-HEADER | - | 30 | 19 | 0 | 0 | 11 | 0 | 19 | 19 | 0 | 0 | 19/19, 100.0 % [83.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-IN-STRING | - | 30 | 24 | 0 | 0 | 6 | 0 | 24 | 21 | 0 | 3 | 21/24, 87.5 % [69.0 %, 95.7 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| ASSIGN-JSON-ESCAPED | - | 30 | 5 | 0 | 0 | 21 | 4 | 5 | 4 | 0 | 1 | 4/5, 80.0 % [37.6 %, 96.4 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| ASSIGN-JSON-STRONG | - | 30 | 1 | 0 | 0 | 3 | 26 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| ASSIGN-JSON-WEAK | - | 30 | 4 | 0 | 0 | 1 | 25 | 4 | 2 | 0 | 2 | 2/4, 50.0 % [15.0 %, 85.0 %] | 3 | 2 | 2 | 2/3, 66.7 % [20.8 %, 93.9 %] | low n |
| ASSIGN-NAME-FORMS | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| ASSIGN-SUBSCRIPT | - | 30 | 13 | 0 | 1 | 13 | 3 | 14 | 10 | 0 | 4 | 10/14, 71.4 % [45.4 %, 88.3 %] | 5 | 0 | 2 | 2/5, 40.0 % [11.8 %, 76.9 %] | low n |
| ASSIGN-YAML-STRONG | - | 30 | 22 | 0 | 0 | 8 | 0 | 22 | 22 | 0 | 0 | 22/22, 100.0 % [85.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| ASSIGN-YAML-WEAK | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-EMAIL-PASSWORD | - | 30 | 17 | 0 | 0 | 13 | 0 | 17 | 15 | 0 | 2 | 15/17, 88.2 % [65.7 %, 96.7 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-FLAG | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-FLAG-USER | - | 30 | 13 | 0 | 0 | 17 | 0 | 13 | 10 | 0 | 3 | 10/13, 76.9 % [49.7 %, 91.8 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-PAIRED-ARG | - | 30 | 12 | 0 | 0 | 18 | 0 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-QUERY | - | 30 | 14 | 0 | 0 | 16 | 0 | 14 | 11 | 0 | 3 | 11/14, 78.6 % [52.4 %, 92.4 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| CRED-SPACED | - | 30 | 12 | 0 | 0 | 17 | 1 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 16 | 0 | 0 | 14 | 0 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| CRED-URL-PASSWORD | - | 30 | 20 | 0 | 0 | 10 | 0 | 20 | 16 | 0 | 4 | 16/20, 80.0 % [58.4 %, 91.9 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| PEM-PRIVATE | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| PEM-PRIVATE-CUT | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| PEM-PRIVATE-CUT | assigned | 30 | 1 | 0 | 0 | 28 | 1 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-AADHAAR-LABELLED | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-4X4 | - | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-CARD-PLAIN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-EMAIL | - | 60 | 49 | 0 | 0 | 11 | 0 | 49 | 49 | 0 | 0 | 49/49, 100.0 % [92.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-IBAN | - | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-INTL-00 | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-DE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-EN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-PHONE-LABEL-ZH | - | 30 | 29 | 0 | 0 | 1 | 0 | 29 | 29 | 0 | 0 | 29/29, 100.0 % [88.3 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| PII-UAN | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 24 | 0 | 0 | 24/24, 100.0 % [86.2 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 0 | 0 | 6 | 24 | 18 | 0 | 6 | 18/24, 75.0 % [55.1 %, 88.0 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 | 30 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] |  |
| TOK-ANTHROPIC | bare | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-ANTHROPIC | assigned | 30 | 3 | 0 | 0 | 25 | 2 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-AWS-AKID | bare | 30 | 23 | 0 | 0 | 7 | 0 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-AWS-AKID | assigned | 30 | 23 | 0 | 0 | 4 | 3 | 23 | 23 | 0 | 0 | 23/23, 100.0 % [85.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | bare | 30 | 16 | 0 | 0 | 13 | 1 | 16 | 16 | 0 | 0 | 16/16, 100.0 % [80.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-BEARER | assigned | 30 | 15 | 0 | 0 | 9 | 6 | 15 | 15 | 0 | 0 | 15/15, 100.0 % [79.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | bare | 30 | 5 | 0 | 0 | 23 | 2 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITHUB-CLASSIC | assigned | 30 | 9 | 0 | 0 | 18 | 3 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | bare | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GITHUB-FINE | assigned | 30 | 2 | 0 | 0 | 28 | 0 | 2 | 2 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-GITLAB | bare | 30 | 10 | 0 | 0 | 16 | 4 | 10 | 10 | 0 | 0 | 10/10, 100.0 % [72.2 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-GITLAB | assigned | 30 | 12 | 0 | 0 | 12 | 6 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-API | bare | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 7 | 0 | 1 | 7/8, 87.5 % [52.9 %, 97.8 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-GOOGLE-API | assigned | 30 | 12 | 0 | 0 | 17 | 1 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 1 | 0 | 0 | 29 | 0 | 1 | 1 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 7 | 0 | 0 | 23 | 0 | 7 | 7 | 0 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] | 4 | 1 | 4 | 4/4, 100.0 % [51.0 %, 100.0 %] | low n |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 12 | 0 | 0 | 17 | 1 | 12 | 11 | 0 | 1 | 11/12, 91.7 % [64.6 %, 98.5 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-GROQ | bare | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-GROQ | assigned | 30 | 8 | 0 | 0 | 22 | 0 | 8 | 8 | 0 | 0 | 8/8, 100.0 % [67.6 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | bare | 30 | 5 | 0 | 0 | 25 | 0 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-HUGGINGFACE | assigned | 30 | 12 | 0 | 0 | 17 | 1 | 12 | 12 | 0 | 0 | 12/12, 100.0 % [75.7 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |
| TOK-JWT | bare | 30 | 0 | 0 | 0 | 13 | 17 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-JWT | assigned | 30 | 0 | 0 | 0 | 23 | 7 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-NPM | bare | 30 | 6 | 0 | 0 | 23 | 1 | 6 | 4 | 0 | 2 | 4/6, 66.7 % [30.0 %, 90.3 %] | 2 | 3 | 1 | 1/2, 50.0 % [9.5 %, 90.5 %] | low n |
| TOK-NPM | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 8 | 0 | 1 | 8/9, 88.9 % [56.5 %, 98.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-OPENAI | bare | 30 | 5 | 1 | 0 | 23 | 1 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-OPENAI | assigned | 30 | 4 | 0 | 0 | 24 | 2 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-PYPI | bare | 30 | 0 | 0 | 0 | 29 | 1 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-PYPI | assigned | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| TOK-SENDGRID | bare | 30 | 4 | 0 | 0 | 26 | 0 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-SENDGRID | assigned | 30 | 4 | 0 | 0 | 24 | 2 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-SLACK | bare | 30 | 10 | 0 | 0 | 19 | 1 | 10 | 8 | 0 | 2 | 8/10, 80.0 % [49.0 %, 94.3 %] | 5 | 0 | 3 | 3/5, 60.0 % [23.1 %, 88.2 %] | low n |
| TOK-SLACK | assigned | 30 | 18 | 0 | 0 | 12 | 0 | 18 | 17 | 0 | 1 | 17/18, 94.4 % [74.2 %, 99.0 %] | 5 | 0 | 4 | 4/5, 80.0 % [37.6 %, 96.4 %] | low n |
| TOK-STRIPE | bare | 30 | 6 | 0 | 0 | 23 | 1 | 6 | 4 | 0 | 2 | 4/6, 66.7 % [30.0 %, 90.3 %] | 2 | 3 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| TOK-STRIPE | assigned | 30 | 7 | 0 | 0 | 20 | 3 | 7 | 6 | 0 | 1 | 6/7, 85.7 % [48.7 %, 97.4 %] | 4 | 1 | 3 | 3/4, 75.0 % [30.1 %, 95.4 %] | low n |
| TOK-TELEGRAM-BOT | bare | 30 | 3 | 0 | 0 | 24 | 3 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-TELEGRAM-BOT | assigned | 30 | 6 | 0 | 0 | 24 | 0 | 6 | 6 | 0 | 0 | 6/6, 100.0 % [61.0 %, 100.0 %] | 3 | 2 | 3 | 3/3, 100.0 % [43.8 %, 100.0 %] | low n |
| TOK-VAULT | bare | 30 | 5 | 0 | 0 | 22 | 3 | 5 | 5 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| TOK-VAULT | assigned | 30 | 3 | 0 | 0 | 27 | 0 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 1 | 4 | 1 | 1/1, 100.0 % [20.7 %, 100.0 %] | low n |
| WEBHOOK-DISCORD | bare | 30 | 0 | 0 | 0 | 30 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 5 | 0 | n = 0 | low n |
| WEBHOOK-DISCORD | assigned | 30 | 3 | 0 | 0 | 25 | 2 | 3 | 3 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | bare | 30 | 4 | 0 | 0 | 25 | 1 | 4 | 4 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] | 2 | 3 | 2 | 2/2, 100.0 % [34.2 %, 100.0 %] | low n |
| WEBHOOK-SLACK | assigned | 30 | 9 | 0 | 0 | 21 | 0 | 9 | 9 | 0 | 0 | 9/9, 100.0 % [70.1 %, 100.0 %] | 5 | 0 | 5 | 5/5, 100.0 % [56.6 %, 100.0 %] | low n |

#### Exposure severity

Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left out.

| Category | Row | Partly exposed | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) |
| --- | --- | --- | --- | --- | --- |
| GAP-URL-PASSWORD-RAW | - | 4 | 7.5, 9.0 | 58.3 %, 64.3 % | 58.3 %, 64.3 % |

#### Recall by tag

Exact and spacing-only spans are counts only here: their combined recall is the headline span recall of the category tables (decision 8a). Split and misread recall are the masked spans among those so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no output outcome and are counted under "Not read" in the category tables. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread recall [95 %] |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 14 | 14 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 16 / 0 / 0 | 16/16, 100.0 % [80.6 %, 100.0 %] |
| ASSIGN-CODE-TYPED | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| ASSIGN-CODE-UNQUOTED | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-CODE-WEAK | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 10 / 1 / 0 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| ASSIGN-ENV-STRONG | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 13 / 1 / 0 | 13/14, 92.9 % [68.5 %, 98.7 %] |
| ASSIGN-ENV-WEAK | - | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 13 / 0 / 0 | 13/13, 100.0 % [77.2 %, 100.0 %] |
| ASSIGN-HEADER | - | 19 | 19 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 11 / 0 / 0 | 11/11, 100.0 % [74.1 %, 100.0 %] |
| ASSIGN-IN-STRING | - | 24 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 5 / 1 / 0 | 5/6, 83.3 % [43.6 %, 97.0 %] |
| ASSIGN-JSON-ESCAPED | - | 5 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 15 / 6 / 0 | 15/21, 71.4 % [50.0 %, 86.2 %] |
| ASSIGN-JSON-STRONG | - | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 1 / 2 / 0 | 1/3, 33.3 % [6.1 %, 79.2 %] |
| ASSIGN-JSON-WEAK | - | 4 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| ASSIGN-NAME-FORMS | - | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 11 / 1 / 0 | 11/12, 91.7 % [64.6 %, 98.5 %] |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| ASSIGN-SUBSCRIPT | - | 13 | 9 | 1 | 1 | 0 | 0 / 0 / 0 | n = 0 | 13 | 8 / 5 / 0 | 8/13, 61.5 % [35.5 %, 82.3 %] |
| ASSIGN-YAML-STRONG | - | 22 | 22 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 8 / 0 / 0 | 8/8, 100.0 % [67.6 %, 100.0 %] |
| ASSIGN-YAML-WEAK | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| CRED-EMAIL-PASSWORD | - | 17 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 10 / 3 / 0 | 10/13, 76.9 % [49.7 %, 91.8 %] |
| CRED-FLAG | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 13 / 1 / 0 | 13/14, 92.9 % [68.5 %, 98.7 %] |
| CRED-FLAG-USER | - | 13 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 11 / 6 / 0 | 11/17, 64.7 % [41.3 %, 82.7 %] |
| CRED-PAIRED-ARG | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 15 / 3 / 0 | 15/18, 83.3 % [60.8 %, 94.2 %] |
| CRED-QUERY | - | 14 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| CRED-SPACED | - | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 17 / 0 / 0 | 17/17, 100.0 % [81.6 %, 100.0 %] |
| CRED-SQL-IDENTIFIED-BY | - | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 14 / 0 / 0 | 14/14, 100.0 % [78.5 %, 100.0 %] |
| CRED-URL-PASSWORD | - | 20 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 10 | 10 / 0 / 0 | 10/10, 100.0 % [72.2 %, 100.0 %] |
| PEM-PRIVATE | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 17 / 13 / 0 | 17/30, 56.7 % [39.2 %, 72.6 %] |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 23 / 7 / 0 | 23/30, 76.7 % [59.1 %, 88.2 %] |
| PEM-PRIVATE-CUT | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 23 / 4 / 0 | 23/27, 85.2 % [67.5 %, 94.1 %] |
| PEM-PRIVATE-CUT | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 22 / 6 / 0 | 22/28, 78.6 % [60.5 %, 89.8 %] |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-AADHAAR-LABELLED | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-4X4 | - | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-CARD-PLAIN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-EMAIL | - | 49 | 49 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 5 / 6 / 0 | 5/11, 45.5 % [21.3 %, 72.0 %] |
| PII-IBAN | - | 18 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 1 / 11 / 0 | 1/12, 8.3 % [1.5 %, 35.4 %] |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-INTL-00 | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-DE | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-EN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-LABEL-ZH | - | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 1 / 0 / 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UAN | - | 24 | 24 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-UPI-MOBILE | - | 24 | 18 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| TOK-ANTHROPIC | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 11 / 17 / 0 | 11/28, 39.3 % [23.6 %, 57.6 %] |
| TOK-ANTHROPIC | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 9 / 16 / 0 | 9/25, 36.0 % [20.2 %, 55.5 %] |
| TOK-AWS-AKID | bare | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 5 / 2 / 0 | 5/7, 71.4 % [35.9 %, 91.8 %] |
| TOK-AWS-AKID | assigned | 23 | 23 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 3 / 1 / 0 | 3/4, 75.0 % [30.1 %, 95.4 %] |
| TOK-BEARER | bare | 16 | 16 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 12 / 1 / 0 | 12/13, 92.3 % [66.7 %, 98.6 %] |
| TOK-BEARER | assigned | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 8 / 1 / 0 | 8/9, 88.9 % [56.5 %, 98.0 %] |
| TOK-GITHUB-CLASSIC | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 16 / 7 / 0 | 16/23, 69.6 % [49.1 %, 84.4 %] |
| TOK-GITHUB-CLASSIC | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 15 / 3 / 0 | 15/18, 83.3 % [60.8 %, 94.2 %] |
| TOK-GITHUB-FINE | bare | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 7 / 22 / 0 | 7/29, 24.1 % [12.2 %, 42.1 %] |
| TOK-GITHUB-FINE | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 28 | 17 / 11 / 0 | 17/28, 60.7 % [42.4 %, 76.4 %] |
| TOK-GITLAB | bare | 10 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 16 | 15 / 1 / 0 | 15/16, 93.8 % [71.7 %, 98.9 %] |
| TOK-GITLAB | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 12 / 0 / 0 | 12/12, 100.0 % [75.7 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 8 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 2 / 20 / 0 | 2/22, 9.1 % [2.5 %, 27.8 %] |
| TOK-GOOGLE-API | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 17 / 0 / 0 | 17/17, 100.0 % [81.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 10 / 20 / 0 | 10/30, 33.3 % [19.2 %, 51.2 %] |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 8 / 21 / 0 | 8/29, 27.6 % [14.7 %, 45.7 %] |
| TOK-GOOGLE-OAUTH-SECRET | bare | 7 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 20 / 3 / 0 | 20/23, 87.0 % [67.9 %, 95.5 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 12 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 15 / 2 / 0 | 15/17, 88.2 % [65.7 %, 96.7 %] |
| TOK-GROQ | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 12 / 15 / 0 | 12/27, 44.4 % [27.6 %, 62.7 %] |
| TOK-GROQ | assigned | 8 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 12 / 10 / 0 | 12/22, 54.5 % [34.7 %, 73.1 %] |
| TOK-HUGGINGFACE | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 20 / 5 / 0 | 20/25, 80.0 % [60.9 %, 91.1 %] |
| TOK-HUGGINGFACE | assigned | 12 | 12 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 17 | 14 / 3 / 0 | 14/17, 82.4 % [59.0 %, 93.8 %] |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 13 | 0 / 13 / 0 | 0/13, 0.0 % [0.0 %, 22.8 %] |
| TOK-JWT | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 2 / 21 / 0 | 2/23, 8.7 % [2.4 %, 26.8 %] |
| TOK-NPM | bare | 6 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 10 / 13 / 0 | 10/23, 43.5 % [25.6 %, 63.2 %] |
| TOK-NPM | assigned | 9 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 15 / 6 / 0 | 15/21, 71.4 % [50.0 %, 86.2 %] |
| TOK-OPENAI | bare | 5 | 5 | 0 | 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 23 | 12 / 11 / 0 | 12/23, 52.2 % [33.0 %, 70.8 %] |
| TOK-OPENAI | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 12 / 12 / 0 | 12/24, 50.0 % [31.4 %, 68.6 %] |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 29 | 4 / 25 / 0 | 4/29, 13.8 % [5.5 %, 30.6 %] |
| TOK-PYPI | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 10 / 20 / 0 | 10/30, 33.3 % [19.2 %, 51.2 %] |
| TOK-SENDGRID | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 26 | 7 / 19 / 0 | 7/26, 26.9 % [13.7 %, 46.1 %] |
| TOK-SENDGRID | assigned | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 19 / 5 / 0 | 19/24, 79.2 % [59.5 %, 90.8 %] |
| TOK-SLACK | bare | 10 | 8 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 19 | 8 / 11 / 0 | 8/19, 42.1 % [23.1 %, 63.7 %] |
| TOK-SLACK | assigned | 18 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 3 / 9 / 0 | 3/12, 25.0 % [8.9 %, 53.2 %] |
| TOK-STRIPE | bare | 6 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 23 | 11 / 12 / 0 | 11/23, 47.8 % [29.2 %, 67.0 %] |
| TOK-STRIPE | assigned | 7 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 20 | 12 / 8 / 0 | 12/20, 60.0 % [38.7 %, 78.1 %] |
| TOK-TELEGRAM-BOT | bare | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 14 / 10 / 0 | 14/24, 58.3 % [38.8 %, 75.5 %] |
| TOK-TELEGRAM-BOT | assigned | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 24 | 19 / 5 / 0 | 19/24, 79.2 % [59.5 %, 90.8 %] |
| TOK-VAULT | bare | 5 | 5 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 22 | 7 / 15 / 0 | 7/22, 31.8 % [16.4 %, 52.7 %] |
| TOK-VAULT | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 27 | 9 / 18 / 0 | 9/27, 33.3 % [18.6 %, 52.2 %] |
| WEBHOOK-DISCORD | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 30 | 5 / 25 / 0 | 5/30, 16.7 % [7.3 %, 33.6 %] |
| WEBHOOK-DISCORD | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 9 / 16 / 0 | 9/25, 36.0 % [20.2 %, 55.5 %] |
| WEBHOOK-SLACK | bare | 4 | 4 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 25 | 10 / 15 / 0 | 10/25, 40.0 % [23.4 %, 59.3 %] |
| WEBHOOK-SLACK | assigned | 9 | 9 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 21 | 15 / 6 / 0 | 15/21, 71.4 % [50.0 %, 86.2 %] |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ASSIGN-IDENT-VALUE | - | 12 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 8 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 0 / 4 / 0 | 0/4, 0.0 % [0.0 %, 49.0 %] |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 1 / 7 / 0 | 1/8, 12.5 % [2.2 %, 47.1 %] |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-CONNSTRING-PASSWORD | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 1 / 2 / 0 | 1/3, 33.3 % [6.1 %, 79.2 %] |
| GAP-DATALINE-CAPITALISED | - | 14 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 4 | 1 / 3 / 0 | 1/4, 25.0 % [4.6 %, 69.9 %] |
| GAP-EMAIL-MIXED-CASE | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-EMAIL-OBFUSCATED | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-EMAIL-UNLISTED-ENDING | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-FLAG-ATTACHED | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 5 | 0 / 5 / 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-ID-PAN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-ID-PASSPORT | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] |
| GAP-ID-SSN | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-LABEL-HI | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-OCR-DIGIT-NAME | - | 12 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 1 / 5 / 0 | 1/6, 16.7 % [3.0 %, 56.4 %] |
| GAP-OCR-SPLIT-NAME | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 9 | 2 / 7 / 0 | 2/9, 22.2 % [6.3 %, 54.7 %] |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 18 | 0 / 18 / 0 | 0/18, 0.0 % [0.0 %, 17.6 %] |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-POSITIONAL | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 6 | 0 / 6 / 0 | 0/6, 0.0 % [0.0 %, 39.0 %] |
| GAP-QUERY-FRAGMENT | - | 16 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 2 | 0 / 2 / 0 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| GAP-QUERY-NAMES | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 0 / 12 / 0 | 0/12, 0.0 % [0.0 %, 24.3 %] |
| GAP-TOK-SLACK-OTHER | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |
| GAP-TOK-TELEGRAM-BARE | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-TWO-LINE-K8S | - | 11 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 7 | 0 / 7 / 0 | 0/7, 0.0 % [0.0 %, 35.4 %] |
| GAP-TWO-LINE-PLIST | - | 15 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 3 | 0 / 3 / 0 | 0/3, 0.0 % [0.0 %, 56.2 %] |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-URL-PASSWORD-RAW | - | 6 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 12 | 1 / 11 / 0 | 1/12, 8.3 % [1.5 %, 35.4 %] |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 1 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 14 | 0 / 14 / 0 | 0/14, 0.0 % [0.0 %, 21.5 %] |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 10 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 8 | 0 / 8 / 0 | 0/8, 0.0 % [0.0 %, 32.4 %] |
| GAP-XML-ELEMENT | - | 13 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 11 | 0 / 11 / 0 | 0/11, 0.0 % [0.0 %, 25.9 %] |

#### Whitespace removed and confusables folded

The secondary figure (O3): every span, whatever its tag, against the output with the mask string replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and 0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "Exposed only after removing whitespace and folding" counts spans exposed here and not exposed as their tag scores them; it includes spans whose only difference from the output is whitespace, which need no folding.

| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after removing whitespace and folding |
| --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-TYPED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-CODE-WEAK | - | 30 | 28 | 0 | 2 | 1 |
| ASSIGN-ENV-STRONG | - | 30 | 29 | 0 | 1 | 1 |
| ASSIGN-ENV-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-HEADER | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-IN-STRING | - | 30 | 26 | 1 | 3 | 0 |
| ASSIGN-JSON-ESCAPED | - | 30 | 23 | 6 | 1 | 0 |
| ASSIGN-JSON-STRONG | - | 30 | 28 | 2 | 0 | 0 |
| ASSIGN-JSON-WEAK | - | 30 | 28 | 0 | 2 | 0 |
| ASSIGN-NAME-FORMS | - | 30 | 28 | 0 | 2 | 1 |
| ASSIGN-STRONG-WORD | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-SUBSCRIPT | - | 30 | 21 | 3 | 6 | 2 |
| ASSIGN-YAML-STRONG | - | 30 | 30 | 0 | 0 | 0 |
| ASSIGN-YAML-WEAK | - | 30 | 30 | 0 | 0 | 0 |
| CRED-EMAIL-PASSWORD | - | 30 | 25 | 1 | 4 | 2 |
| CRED-FLAG | - | 30 | 29 | 1 | 0 | 0 |
| CRED-FLAG-USER | - | 30 | 21 | 3 | 6 | 3 |
| CRED-PAIRED-ARG | - | 30 | 27 | 3 | 0 | 0 |
| CRED-QUERY | - | 30 | 26 | 1 | 3 | 0 |
| CRED-SPACED | - | 30 | 30 | 0 | 0 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 30 | 0 | 0 | 0 |
| CRED-URL-PASSWORD | - | 30 | 26 | 0 | 4 | 0 |
| PEM-PRIVATE | bare | 30 | 17 | 7 | 6 | 6 |
| PEM-PRIVATE | assigned | 30 | 23 | 6 | 1 | 1 |
| PEM-PRIVATE-CUT | bare | 30 | 26 | 0 | 4 | 4 |
| PEM-PRIVATE-CUT | assigned | 30 | 24 | 6 | 0 | 0 |
| PII-AADHAAR | - | 30 | 30 | 0 | 0 | 0 |
| PII-AADHAAR-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-ACCOUNT-NO | - | 30 | 30 | 0 | 0 | 0 |
| PII-BANK-ACCOUNT | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4-6-X | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-4X4 | - | 30 | 23 | 7 | 0 | 0 |
| PII-CARD-LABELLED | - | 30 | 30 | 0 | 0 | 0 |
| PII-CARD-PLAIN | - | 30 | 29 | 1 | 0 | 0 |
| PII-EMAIL | - | 60 | 54 | 6 | 0 | 0 |
| PII-IBAN | - | 30 | 19 | 3 | 8 | 8 |
| PII-PHONE-FR | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-BARE10 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-IN-PREFIXED | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-INTL-00 | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-DE | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-EN | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-LABEL-ZH | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NANP | - | 30 | 30 | 0 | 0 | 0 |
| PII-PHONE-NATIONAL-0 | - | 30 | 30 | 0 | 0 | 0 |
| PII-UAN | - | 30 | 30 | 0 | 0 | 0 |
| PII-UPI-MOBILE | - | 30 | 24 | 0 | 6 | 0 |
| PII-WHATSAPP-LINK | - | 30 | 30 | 0 | 0 | 0 |
| TOK-ANTHROPIC | bare | 30 | 13 | 17 | 0 | 0 |
| TOK-ANTHROPIC | assigned | 30 | 14 | 16 | 0 | 0 |
| TOK-AWS-AKID | bare | 30 | 28 | 2 | 0 | 0 |
| TOK-AWS-AKID | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-BEARER | assigned | 30 | 29 | 1 | 0 | 0 |
| TOK-GITHUB-CLASSIC | bare | 30 | 22 | 8 | 0 | 0 |
| TOK-GITHUB-CLASSIC | assigned | 30 | 27 | 3 | 0 | 0 |
| TOK-GITHUB-FINE | bare | 30 | 8 | 22 | 0 | 0 |
| TOK-GITHUB-FINE | assigned | 30 | 19 | 11 | 0 | 0 |
| TOK-GITLAB | bare | 30 | 29 | 1 | 0 | 0 |
| TOK-GITLAB | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-API | bare | 30 | 9 | 19 | 2 | 1 |
| TOK-GOOGLE-API | assigned | 30 | 30 | 0 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 10 | 20 | 0 | 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 9 | 21 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 27 | 3 | 0 | 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 27 | 2 | 1 | 0 |
| TOK-GROQ | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-GROQ | assigned | 30 | 20 | 10 | 0 | 0 |
| TOK-HUGGINGFACE | bare | 30 | 25 | 5 | 0 | 0 |
| TOK-HUGGINGFACE | assigned | 30 | 27 | 3 | 0 | 0 |
| TOK-JWT | bare | 30 | 16 | 14 | 0 | 0 |
| TOK-JWT | assigned | 30 | 9 | 21 | 0 | 0 |
| TOK-NPM | bare | 30 | 15 | 12 | 3 | 1 |
| TOK-NPM | assigned | 30 | 23 | 6 | 1 | 0 |
| TOK-OPENAI | bare | 30 | 18 | 12 | 0 | 0 |
| TOK-OPENAI | assigned | 30 | 18 | 12 | 0 | 0 |
| TOK-PYPI | bare | 30 | 5 | 25 | 0 | 0 |
| TOK-PYPI | assigned | 30 | 10 | 20 | 0 | 0 |
| TOK-SENDGRID | bare | 30 | 11 | 19 | 0 | 0 |
| TOK-SENDGRID | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-SLACK | bare | 30 | 17 | 10 | 3 | 1 |
| TOK-SLACK | assigned | 30 | 20 | 9 | 1 | 0 |
| TOK-STRIPE | bare | 30 | 16 | 12 | 2 | 0 |
| TOK-STRIPE | assigned | 30 | 21 | 7 | 2 | 1 |
| TOK-TELEGRAM-BOT | bare | 30 | 20 | 10 | 0 | 0 |
| TOK-TELEGRAM-BOT | assigned | 30 | 25 | 5 | 0 | 0 |
| TOK-VAULT | bare | 30 | 15 | 15 | 0 | 0 |
| TOK-VAULT | assigned | 30 | 12 | 18 | 0 | 0 |
| WEBHOOK-DISCORD | bare | 30 | 5 | 25 | 0 | 0 |
| WEBHOOK-DISCORD | assigned | 30 | 14 | 16 | 0 | 0 |
| WEBHOOK-SLACK | bare | 30 | 15 | 15 | 0 | 0 |
| WEBHOOK-SLACK | assigned | 30 | 24 | 6 | 0 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 0 | 15 | 1 |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 0 | 3 | 15 | 3 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 6 | 1 | 11 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 1 | 3 | 14 | 4 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-BEARER-PLAIN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CARD-19-GROUPED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 18 | 10 | 1 | 7 | 1 |
| GAP-DATALINE-CAPITALISED | - | 18 | 1 | 0 | 17 | 3 |
| GAP-EMAIL-MIXED-CASE | - | 18 | 5 | 3 | 10 | 4 |
| GAP-EMAIL-OBFUSCATED | - | 18 | 0 | 2 | 16 | 1 |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 2 | 3 | 13 | 3 |
| GAP-FLAG-ATTACHED | - | 18 | 7 | 5 | 6 | 0 |
| GAP-ID-PAN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-ID-PASSPORT | - | 18 | 6 | 1 | 11 | 0 |
| GAP-ID-SSN | - | 18 | 0 | 0 | 18 | 0 |
| GAP-JWE | - | 18 | 7 | 11 | 0 | 0 |
| GAP-JWT-UNSECURED | - | 18 | 0 | 18 | 0 | 0 |
| GAP-LABEL-HI | - | 18 | 0 | 4 | 14 | 4 |
| GAP-OCR-DIGIT-NAME | - | 18 | 2 | 1 | 15 | 4 |
| GAP-OCR-SPLIT-NAME | - | 18 | 5 | 2 | 11 | 5 |
| GAP-PEM-NODASH | - | 18 | 0 | 14 | 4 | 4 |
| GAP-PEM-PGP | - | 18 | 0 | 15 | 3 | 3 |
| GAP-PHONE-IN-55 | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-INTL-DOTS | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-LABEL-HI | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-BARE | - | 18 | 0 | 0 | 18 | 0 |
| GAP-PHONE-NANP-SPACED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-POSITIONAL | - | 18 | 5 | 5 | 8 | 2 |
| GAP-QUERY-FRAGMENT | - | 18 | 0 | 2 | 16 | 0 |
| GAP-QUERY-NAMES | - | 18 | 6 | 12 | 0 | 0 |
| GAP-TOK-SLACK-OTHER | - | 18 | 2 | 8 | 8 | 3 |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 0 | 5 | 13 | 3 |
| GAP-TWO-LINE-K8S | - | 18 | 0 | 1 | 17 | 6 |
| GAP-TWO-LINE-PLIST | - | 18 | 0 | 0 | 18 | 3 |
| GAP-UPI-NAMED | - | 18 | 0 | 0 | 18 | 0 |
| GAP-URL-PASSWORD-RAW | - | 18 | 1 | 14 | 3 | 1 |
| GAP-WEAK-PLAINWORD | - | 18 | 0 | 0 | 18 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 3 | 11 | 4 | 3 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 0 | 7 | 11 | 1 |
| GAP-XML-ELEMENT | - | 24 | 0 | 4 | 20 | 7 |

#### Spans in downscaled images

Rows with a span in a downscaled image: those spans, how many were scored and masked, and the span recall of the row's other images.

| Category | Row | Spans in downscaled images | Scored | Masked | Span recall without downscaled images [95 %] |
| --- | --- | --- | --- | --- | --- |
| ASSIGN-JSON-WEAK | - | 1 | 0 | 0 | 2/4, 50.0 % [15.0 %, 85.0 %] |
| TOK-ANTHROPIC | bare | 18 | 0 | 0 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| TOK-ANTHROPIC | assigned | 4 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-GITHUB-FINE | bare | 12 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-GITLAB | bare | 6 | 1 | 1 | 9/9, 100.0 % [70.1 %, 100.0 %] |
| TOK-GOOGLE-API | bare | 12 | 1 | 0 | 7/7, 100.0 % [64.6 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 24 | 0 | 0 | n = 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 24 | 0 | 0 | 1/1, 100.0 % [20.7 %, 100.0 %] |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 4 | 1 | 1 | 10/11, 90.9 % [62.3 %, 98.4 %] |
| TOK-GROQ | bare | 6 | 1 | 1 | 2/2, 100.0 % [34.2 %, 100.0 %] |
| TOK-JWT | bare | 30 | 0 | 0 | n = 0 |
| TOK-JWT | assigned | 30 | 0 | 0 | n = 0 |
| TOK-NPM | bare | 18 | 4 | 4 | 0/2, 0.0 % [0.0 %, 65.8 %] |
| TOK-OPENAI | bare | 12 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-OPENAI | assigned | 11 | 0 | 0 | 4/4, 100.0 % [51.0 %, 100.0 %] |
| TOK-PYPI | bare | 30 | 0 | 0 | n = 0 |
| TOK-PYPI | assigned | 30 | 0 | 0 | n = 0 |
| TOK-SLACK | bare | 6 | 1 | 1 | 7/9, 77.8 % [45.3 %, 93.7 %] |
| TOK-STRIPE | bare | 6 | 0 | 0 | 4/6, 66.7 % [30.0 %, 90.3 %] |
| TOK-STRIPE | assigned | 8 | 0 | 0 | 6/7, 85.7 % [48.7 %, 97.4 %] |
| TOK-TELEGRAM-BOT | bare | 9 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| TOK-VAULT | bare | 18 | 0 | 0 | 5/5, 100.0 % [56.6 %, 100.0 %] |
| TOK-VAULT | assigned | 11 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| WEBHOOK-DISCORD | bare | 30 | 0 | 0 | n = 0 |
| WEBHOOK-DISCORD | assigned | 12 | 0 | 0 | 3/3, 100.0 % [43.8 %, 100.0 %] |
| GAP-JWE | - | 14 | 0 | 0 | n = 0 |
| GAP-JWT-UNSECURED | - | 14 | 0 | 0 | n = 0 |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | n = 0 |
| GAP-TOK-SLACK-OTHER | - | 5 | 0 | 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-URL-PASSWORD-RAW | - | 3 | 1 | 0 | 0/5, 0.0 % [0.0 %, 43.4 %] |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 12 | 1 | 0 | n = 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 6 | 0 | 0 | 0/10, 0.0 % [0.0 %, 27.8 %] |

#### Known-gap categories

| Category | Row | Spans | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Span recall [95 %] | Scored templates | No scoreable span | All masked | Template recall [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 14 | 0 | 0 | 1 | 3 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 0 | 0 | 12 | 0/12, 0.0 % [0.0 %, 24.3 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 8 | 0 | 0 | 4 | 6 | 8 | 0 | 0 | 8 | 0/8, 0.0 % [0.0 %, 32.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-BEARER-PLAIN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CARD-19-GROUPED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 6 | 0 | 0 | 3 | 9 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 14 | 0 | 0 | 4 | 0 | 14 | 0 | 0 | 14 | 0/14, 0.0 % [0.0 %, 21.5 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 6 | 0 | 0 | 7 | 5 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 10 | 0 | 0 | 6 | 2 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-FLAG-ATTACHED | - | 18 | 6 | 0 | 0 | 5 | 7 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-PAN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-ID-PASSPORT | - | 18 | 11 | 0 | 0 | 1 | 6 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-ID-SSN | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-JWE | - | 18 | 0 | 0 | 0 | 11 | 7 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-JWT-UNSECURED | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-LABEL-HI | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 12 | 0 | 0 | 6 | 0 | 12 | 1 | 0 | 11 | 1/12, 8.3 % [1.5 %, 35.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 6 | 0 | 0 | 9 | 3 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PEM-NODASH | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PEM-PGP | - | 18 | 0 | 0 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-PHONE-IN-55 | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-POSITIONAL | - | 18 | 6 | 0 | 0 | 6 | 6 | 6 | 0 | 0 | 6 | 0/6, 0.0 % [0.0 %, 39.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 16 | 0 | 0 | 2 | 0 | 16 | 0 | 0 | 16 | 0/16, 0.0 % [0.0 %, 19.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-QUERY-NAMES | - | 18 | 0 | 0 | 0 | 12 | 6 | 0 | 0 | 0 | 0 | n = 0 | 0 | 3 | 0 | n = 0 | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 5 | 0 | 0 | 11 | 2 | 5 | 0 | 0 | 5 | 0/5, 0.0 % [0.0 %, 43.4 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-K8S | - | 18 | 11 | 0 | 0 | 7 | 0 | 11 | 0 | 0 | 11 | 0/11, 0.0 % [0.0 %, 25.9 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 15 | 0 | 0 | 3 | 0 | 15 | 0 | 0 | 15 | 0/15, 0.0 % [0.0 %, 20.4 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-UPI-NAMED | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 6 | 0 | 0 | 12 | 0 | 6 | 0 | 4 | 2 | 0/6, 0.0 % [0.0 %, 39.0 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 1 | 0 | 0 | 14 | 3 | 1 | 0 | 0 | 1 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 2 | 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 10 | 0 | 0 | 8 | 0 | 10 | 0 | 0 | 10 | 0/10, 0.0 % [0.0 %, 27.8 %] | 2 | 1 | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | low n |
| GAP-XML-ELEMENT | - | 24 | 13 | 0 | 0 | 11 | 0 | 13 | 0 | 0 | 13 | 0/13, 0.0 % [0.0 %, 22.8 %] | 3 | 0 | 0 | 0/3, 0.0 % [0.0 %, 56.2 %] | low n |

#### Ordinary categories

Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a difference Vision made counts in the character error rate, not here.

| Category | Items | Templates | Altered | False alteration rate [95 %] | Templates with an altered item | Over-redacted items | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 7 | 7/58, 12.1 % [6.0 %, 22.9 %] | 3/16, 18.8 % [6.6 %, 43.0 %] | 7 |  |
| ORD-CARD-ROW | 72 | 12 | 4 | 4/72, 5.6 % [2.2 %, 13.4 %] | 2/12, 16.7 % [4.7 %, 44.8 %] | 4 |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] | 0 |  |
| ORD-CRED-NULL | 114 | 19 | 4 | 4/114, 3.5 % [1.4 %, 8.7 %] | 2/19, 10.5 % [2.9 %, 31.4 %] | 4 |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 17 | 17/112, 15.2 % [9.7 %, 23.0 %] | 8/21, 38.1 % [20.8 %, 59.1 %] | 17 |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] | 7 |  |
| ORD-CRED-REFERENCE | 70 | 23 | 4 | 4/70, 5.7 % [2.2 %, 13.8 %] | 3/23, 13.0 % [4.5 %, 32.1 %] | 4 |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] | 20 |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] | 0 |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] | 0 |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] | 3 |  |
| ORD-PASSTHROUGH | 62 | 20 | 5 | 5/62, 8.1 % [3.5 %, 17.5 %] | 3/20, 15.0 % [5.2 %, 36.0 %] | 5 |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0 |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] | 0 |  |
| ORD-SSH-TARGET | 108 | 18 | 39 | 39/108, 36.1 % [27.7 %, 45.5 %] | 7/18, 38.9 % [20.3 %, 61.4 %] | 39 |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] | 6 |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] | 0 |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] | 0 |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] | 0 |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - | 0 |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over the policy spans so tagged (decision 1). Spans Vision did not read are listed under "Not read". POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like rows.

| Category | Items | Altered | Altered rate [95 %] | Templates | Policy spans | Exact | Split | Spacing-only | Misread | Not read | Kept (of exact and spacing-only) | Kept share [95 %] | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 24 | 24/30, 80.0 % [62.7 %, 90.5 %] | 5 | 30 | 24 | 0 | 0 | 6 | 0 | - | - | low n |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 5 | 36 | 30 | 0 | 0 | 6 | 0 | 30/30 | 30/30, 100.0 % [88.6 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 10 | 60 | 58 | 0 | 0 | 0 | 2 | 58/58 | 58/58, 100.0 % [93.8 %, 100.0 %] |  |

#### Card-like rows

- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; decision 3): 24/24, 100.0 % [86.2 %, 100.0 %].

#### Notes

- O1: on this path every line break is removed from span and text before every match, for every item. A span tagged spacing-only is scored against the output with all whitespace removed from both, the mask string replaced first.
- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with at least one such span (decision 9); an ordinary category with fewer than 30 items.
- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes no other figure.
- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no span of its own category so tagged is left out of template recall and counted under "No scoreable span"; a template's split and misread spans are left out of it (decision 8b). Templates with equal skeletons count as one (decision 11). A span Vision did not read is "not read", never masked.
- The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.
- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else to the nearest band. An observation whose middle lies on an edge two bands share, or at equal distance from two bands, is assigned to the upper band.
- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).
- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked baseline and is counted as not read (PROTOCOL.md, "Metrics"), so it is in no recall; it may then appear in the table of spans with whitespace removed and confusables folded.
- Development split, descriptive only. Intervals are per setting; pooled figures are counts only (decision 8c, "Statistics").

### Pooled over the 8 settings (counts only)

- Settings: `menlo-light-1x`, `menlo-light-2x`, `menlo-dark-1x`, `menlo-dark-2x`, `system-light-1x`, `system-light-2x`, `system-dark-1x`, `system-dark-2x`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`. Vision revision 3.
- Images 48552, harness errors 0, downscaled images 1978.
- Counts only, with no interval: the renderings of one span or template are not independent ("Statistics"; decision 8c). Spans are counted as span-renderings and templates as template-renderings.

#### Secret categories

| Category | Row | Span-renderings | Exact | Split | Spacing-only | Misread | Not read | Scored | Masked | Partly exposed | Exposed | Scored template-renderings | All masked | No scoreable span |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 240 | 117 | 0 | 0 | 123 | 0 | 117 | 109 | 0 | 8 | 40 | 36 | 0 |
| ASSIGN-CODE-TYPED | - | 240 | 155 | 0 | 0 | 85 | 0 | 155 | 150 | 0 | 5 | 40 | 37 | 0 |
| ASSIGN-CODE-UNQUOTED | - | 240 | 131 | 0 | 0 | 104 | 5 | 131 | 131 | 0 | 0 | 39 | 39 | 1 |
| ASSIGN-CODE-WEAK | - | 240 | 141 | 0 | 0 | 97 | 2 | 141 | 132 | 0 | 9 | 38 | 31 | 2 |
| ASSIGN-ENV-STRONG | - | 240 | 115 | 0 | 0 | 125 | 0 | 115 | 115 | 0 | 0 | 40 | 40 | 0 |
| ASSIGN-ENV-WEAK | - | 240 | 151 | 0 | 0 | 89 | 0 | 151 | 149 | 0 | 2 | 40 | 38 | 0 |
| ASSIGN-HEADER | - | 240 | 147 | 0 | 0 | 92 | 1 | 147 | 141 | 0 | 6 | 40 | 37 | 0 |
| ASSIGN-IN-STRING | - | 240 | 207 | 0 | 0 | 32 | 1 | 207 | 201 | 0 | 6 | 40 | 36 | 0 |
| ASSIGN-JSON-ESCAPED | - | 240 | 56 | 0 | 0 | 133 | 51 | 56 | 45 | 0 | 11 | 23 | 18 | 17 |
| ASSIGN-JSON-STRONG | - | 240 | 54 | 0 | 1 | 66 | 119 | 55 | 24 | 0 | 31 | 25 | 5 | 15 |
| ASSIGN-JSON-WEAK | - | 240 | 50 | 0 | 0 | 62 | 128 | 50 | 20 | 0 | 30 | 25 | 7 | 15 |
| ASSIGN-NAME-FORMS | - | 240 | 152 | 0 | 0 | 85 | 3 | 152 | 146 | 0 | 6 | 40 | 37 | 0 |
| ASSIGN-STRONG-WORD | - | 240 | 237 | 0 | 1 | 1 | 1 | 238 | 224 | 0 | 14 | 40 | 35 | 0 |
| ASSIGN-SUBSCRIPT | - | 240 | 126 | 0 | 1 | 94 | 19 | 127 | 108 | 0 | 19 | 40 | 23 | 0 |
| ASSIGN-YAML-STRONG | - | 240 | 176 | 0 | 0 | 64 | 0 | 176 | 173 | 0 | 3 | 40 | 37 | 0 |
| ASSIGN-YAML-WEAK | - | 240 | 137 | 0 | 0 | 103 | 0 | 137 | 129 | 0 | 8 | 40 | 38 | 0 |
| CRED-EMAIL-PASSWORD | - | 240 | 156 | 0 | 0 | 84 | 0 | 156 | 148 | 0 | 8 | 40 | 33 | 0 |
| CRED-FLAG | - | 240 | 121 | 0 | 0 | 118 | 1 | 121 | 121 | 0 | 0 | 35 | 35 | 5 |
| CRED-FLAG-USER | - | 240 | 106 | 0 | 0 | 134 | 0 | 106 | 71 | 0 | 35 | 39 | 25 | 1 |
| CRED-PAIRED-ARG | - | 240 | 125 | 0 | 0 | 110 | 5 | 125 | 115 | 0 | 10 | 38 | 31 | 2 |
| CRED-QUERY | - | 240 | 142 | 0 | 0 | 98 | 0 | 142 | 137 | 0 | 5 | 38 | 34 | 2 |
| CRED-SPACED | - | 240 | 138 | 0 | 0 | 100 | 2 | 138 | 138 | 0 | 0 | 40 | 40 | 0 |
| CRED-SQL-IDENTIFIED-BY | - | 240 | 139 | 0 | 0 | 101 | 0 | 139 | 129 | 0 | 10 | 40 | 33 | 0 |
| CRED-URL-PASSWORD | - | 240 | 153 | 0 | 0 | 85 | 2 | 153 | 141 | 0 | 12 | 40 | 34 | 0 |
| GAP-AADHAAR-UNGROUPED | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 144 | 103 | 0 | 0 | 24 | 17 | 103 | 0 | 0 | 103 | 22 | 0 | 2 |
| GAP-ASSIGN-IDENT-VALUE | - | 144 | 100 | 0 | 0 | 43 | 1 | 100 | 0 | 0 | 100 | 24 | 0 | 0 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 144 | 78 | 0 | 3 | 36 | 27 | 81 | 3 | 0 | 78 | 21 | 0 | 3 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 144 | 140 | 0 | 0 | 4 | 0 | 140 | 0 | 0 | 140 | 24 | 0 | 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 144 | 81 | 0 | 0 | 63 | 0 | 81 | 20 | 0 | 61 | 24 | 2 | 0 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-BEARER-PLAIN | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-CARD-19-GROUPED | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-CONNSTRING-PASSWORD | - | 144 | 77 | 0 | 0 | 44 | 23 | 77 | 0 | 0 | 77 | 24 | 0 | 0 |
| GAP-DATALINE-CAPITALISED | - | 144 | 120 | 0 | 0 | 24 | 0 | 120 | 0 | 0 | 120 | 24 | 0 | 0 |
| GAP-EMAIL-MIXED-CASE | - | 144 | 75 | 0 | 0 | 31 | 38 | 75 | 0 | 0 | 75 | 20 | 0 | 4 |
| GAP-EMAIL-OBFUSCATED | - | 144 | 118 | 0 | 8 | 18 | 0 | 126 | 0 | 0 | 126 | 23 | 0 | 1 |
| GAP-EMAIL-UNLISTED-ENDING | - | 144 | 97 | 0 | 0 | 45 | 2 | 97 | 0 | 0 | 97 | 24 | 0 | 0 |
| GAP-FLAG-ATTACHED | - | 144 | 65 | 0 | 0 | 38 | 41 | 65 | 0 | 0 | 65 | 20 | 0 | 4 |
| GAP-ID-PAN | - | 144 | 143 | 0 | 0 | 1 | 0 | 143 | 0 | 0 | 143 | 24 | 0 | 0 |
| GAP-ID-PASSPORT | - | 144 | 101 | 0 | 0 | 6 | 37 | 101 | 0 | 0 | 101 | 19 | 0 | 5 |
| GAP-ID-SSN | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-JWE | - | 144 | 0 | 0 | 0 | 100 | 44 | 0 | 0 | 0 | 0 | 0 | 0 | 24 |
| GAP-JWT-UNSECURED | - | 144 | 0 | 0 | 0 | 144 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 24 |
| GAP-LABEL-HI | - | 144 | 52 | 0 | 0 | 92 | 0 | 52 | 0 | 0 | 52 | 22 | 0 | 2 |
| GAP-OCR-DIGIT-NAME | - | 144 | 90 | 0 | 0 | 54 | 0 | 90 | 7 | 0 | 83 | 24 | 0 | 0 |
| GAP-OCR-SPLIT-NAME | - | 144 | 65 | 0 | 0 | 61 | 18 | 65 | 11 | 0 | 54 | 23 | 2 | 1 |
| GAP-PEM-NODASH | - | 144 | 0 | 0 | 0 | 144 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 24 |
| GAP-PEM-PGP | - | 144 | 0 | 0 | 0 | 144 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 24 |
| GAP-PHONE-IN-55 | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-PHONE-INTL-DOTS | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-PHONE-LABEL-HI | - | 144 | 129 | 0 | 0 | 2 | 13 | 129 | 0 | 0 | 129 | 22 | 0 | 2 |
| GAP-PHONE-NANP-BARE | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-PHONE-NANP-SPACED | - | 144 | 144 | 0 | 0 | 0 | 0 | 144 | 0 | 0 | 144 | 24 | 0 | 0 |
| GAP-POSITIONAL | - | 144 | 54 | 0 | 0 | 56 | 34 | 54 | 0 | 0 | 54 | 19 | 0 | 5 |
| GAP-QUERY-FRAGMENT | - | 144 | 117 | 0 | 0 | 27 | 0 | 117 | 0 | 0 | 117 | 24 | 0 | 0 |
| GAP-QUERY-NAMES | - | 144 | 7 | 0 | 0 | 107 | 30 | 7 | 0 | 0 | 7 | 3 | 0 | 21 |
| GAP-TOK-SLACK-OTHER | - | 144 | 49 | 0 | 0 | 93 | 2 | 49 | 0 | 0 | 49 | 17 | 0 | 7 |
| GAP-TOK-TELEGRAM-BARE | - | 144 | 91 | 0 | 0 | 53 | 0 | 91 | 0 | 0 | 91 | 23 | 0 | 1 |
| GAP-TWO-LINE-K8S | - | 144 | 84 | 0 | 0 | 60 | 0 | 84 | 0 | 0 | 84 | 24 | 0 | 0 |
| GAP-TWO-LINE-PLIST | - | 144 | 117 | 0 | 0 | 27 | 0 | 117 | 0 | 0 | 117 | 24 | 0 | 0 |
| GAP-UPI-NAMED | - | 144 | 143 | 0 | 0 | 1 | 0 | 143 | 0 | 0 | 143 | 24 | 0 | 0 |
| GAP-URL-PASSWORD-RAW | - | 144 | 86 | 0 | 0 | 58 | 0 | 86 | 0 | 42 | 44 | 22 | 0 | 2 |
| GAP-WEAK-PLAINWORD | - | 144 | 143 | 0 | 0 | 1 | 0 | 143 | 0 | 0 | 143 | 24 | 0 | 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 144 | 5 | 0 | 0 | 124 | 15 | 5 | 0 | 0 | 5 | 5 | 0 | 19 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 144 | 69 | 2 | 0 | 69 | 4 | 69 | 0 | 0 | 69 | 19 | 0 | 5 |
| GAP-XML-ELEMENT | - | 192 | 99 | 0 | 0 | 93 | 0 | 99 | 0 | 0 | 99 | 24 | 0 | 0 |
| PEM-PRIVATE | bare | 240 | 1 | 0 | 1 | 238 | 0 | 2 | 1 | 0 | 1 | 2 | 1 | 38 |
| PEM-PRIVATE | assigned | 240 | 0 | 0 | 0 | 239 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 40 |
| PEM-PRIVATE-CUT | bare | 240 | 16 | 0 | 0 | 224 | 0 | 16 | 10 | 0 | 6 | 12 | 8 | 28 |
| PEM-PRIVATE-CUT | assigned | 240 | 6 | 0 | 0 | 232 | 2 | 6 | 3 | 0 | 3 | 6 | 3 | 34 |
| PII-AADHAAR | - | 240 | 229 | 0 | 0 | 3 | 8 | 229 | 229 | 0 | 0 | 39 | 39 | 1 |
| PII-AADHAAR-LABELLED | - | 240 | 197 | 0 | 0 | 4 | 39 | 197 | 194 | 0 | 3 | 34 | 33 | 6 |
| PII-ACCOUNT-NO | - | 240 | 237 | 0 | 0 | 0 | 3 | 237 | 223 | 0 | 14 | 40 | 36 | 0 |
| PII-BANK-ACCOUNT | - | 240 | 240 | 0 | 0 | 0 | 0 | 240 | 237 | 0 | 3 | 40 | 38 | 0 |
| PII-CARD-4-6-X | - | 240 | 239 | 0 | 0 | 0 | 1 | 239 | 239 | 0 | 0 | 40 | 40 | 0 |
| PII-CARD-4X4 | - | 240 | 186 | 0 | 23 | 31 | 0 | 209 | 193 | 1 | 15 | 37 | 32 | 3 |
| PII-CARD-LABELLED | - | 240 | 234 | 0 | 0 | 1 | 5 | 234 | 234 | 0 | 0 | 40 | 40 | 0 |
| PII-CARD-PLAIN | - | 240 | 198 | 0 | 0 | 2 | 40 | 198 | 198 | 0 | 0 | 36 | 36 | 4 |
| PII-EMAIL | - | 480 | 398 | 0 | 0 | 81 | 1 | 398 | 398 | 0 | 0 | 40 | 40 | 0 |
| PII-IBAN | - | 240 | 113 | 0 | 0 | 127 | 0 | 113 | 113 | 0 | 0 | 33 | 33 | 7 |
| PII-PHONE-FR | - | 240 | 238 | 0 | 0 | 0 | 2 | 238 | 238 | 0 | 0 | 40 | 40 | 0 |
| PII-PHONE-IN-BARE10 | - | 240 | 240 | 0 | 0 | 0 | 0 | 240 | 240 | 0 | 0 | 40 | 40 | 0 |
| PII-PHONE-IN-PREFIXED | - | 240 | 239 | 0 | 0 | 1 | 0 | 239 | 239 | 0 | 0 | 40 | 40 | 0 |
| PII-PHONE-INTL | - | 240 | 240 | 0 | 0 | 0 | 0 | 240 | 240 | 0 | 0 | 40 | 40 | 0 |
| PII-PHONE-INTL-00 | - | 240 | 204 | 0 | 0 | 0 | 36 | 204 | 204 | 0 | 0 | 34 | 34 | 6 |
| PII-PHONE-LABEL-DE | - | 240 | 193 | 0 | 0 | 1 | 46 | 193 | 191 | 0 | 2 | 33 | 32 | 7 |
| PII-PHONE-LABEL-EN | - | 240 | 208 | 0 | 0 | 0 | 32 | 208 | 208 | 0 | 0 | 36 | 36 | 4 |
| PII-PHONE-LABEL-ZH | - | 240 | 234 | 0 | 0 | 6 | 0 | 234 | 229 | 0 | 5 | 40 | 37 | 0 |
| PII-PHONE-NANP | - | 240 | 240 | 0 | 0 | 0 | 0 | 240 | 240 | 0 | 0 | 40 | 40 | 0 |
| PII-PHONE-NATIONAL-0 | - | 240 | 238 | 0 | 0 | 0 | 2 | 238 | 238 | 0 | 0 | 40 | 40 | 0 |
| PII-UAN | - | 240 | 189 | 0 | 0 | 0 | 51 | 189 | 189 | 0 | 0 | 32 | 32 | 8 |
| PII-UPI-MOBILE | - | 240 | 203 | 0 | 0 | 0 | 37 | 203 | 186 | 0 | 17 | 36 | 32 | 4 |
| PII-WHATSAPP-LINK | - | 240 | 240 | 0 | 0 | 0 | 0 | 240 | 240 | 0 | 0 | 40 | 40 | 0 |
| TOK-ANTHROPIC | bare | 240 | 30 | 0 | 0 | 209 | 1 | 30 | 29 | 1 | 0 | 21 | 20 | 19 |
| TOK-ANTHROPIC | assigned | 240 | 30 | 0 | 0 | 195 | 15 | 30 | 30 | 0 | 0 | 19 | 19 | 21 |
| TOK-AWS-AKID | bare | 240 | 183 | 0 | 0 | 55 | 2 | 183 | 183 | 0 | 0 | 40 | 40 | 0 |
| TOK-AWS-AKID | assigned | 240 | 188 | 0 | 0 | 37 | 15 | 188 | 187 | 0 | 1 | 40 | 39 | 0 |
| TOK-BEARER | bare | 240 | 152 | 0 | 0 | 87 | 1 | 152 | 151 | 0 | 1 | 38 | 37 | 2 |
| TOK-BEARER | assigned | 240 | 108 | 0 | 0 | 102 | 30 | 108 | 106 | 0 | 2 | 32 | 31 | 8 |
| TOK-GITHUB-CLASSIC | bare | 240 | 87 | 0 | 0 | 151 | 2 | 87 | 87 | 0 | 0 | 34 | 34 | 6 |
| TOK-GITHUB-CLASSIC | assigned | 240 | 70 | 0 | 0 | 145 | 25 | 70 | 70 | 0 | 0 | 30 | 30 | 10 |
| TOK-GITHUB-FINE | bare | 240 | 17 | 0 | 0 | 222 | 1 | 17 | 17 | 0 | 0 | 12 | 12 | 28 |
| TOK-GITHUB-FINE | assigned | 240 | 21 | 0 | 0 | 214 | 5 | 21 | 21 | 0 | 0 | 19 | 19 | 21 |
| TOK-GITLAB | bare | 240 | 111 | 0 | 0 | 123 | 6 | 111 | 110 | 0 | 1 | 40 | 39 | 0 |
| TOK-GITLAB | assigned | 240 | 125 | 0 | 0 | 96 | 19 | 125 | 121 | 0 | 4 | 37 | 33 | 3 |
| TOK-GOOGLE-API | bare | 240 | 87 | 0 | 0 | 150 | 3 | 87 | 81 | 0 | 6 | 34 | 30 | 6 |
| TOK-GOOGLE-API | assigned | 240 | 92 | 0 | 0 | 146 | 2 | 92 | 92 | 0 | 0 | 34 | 34 | 6 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 240 | 2 | 0 | 0 | 237 | 1 | 2 | 2 | 0 | 0 | 2 | 2 | 38 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 240 | 6 | 0 | 0 | 234 | 0 | 6 | 6 | 0 | 0 | 6 | 6 | 34 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 240 | 99 | 0 | 0 | 138 | 3 | 99 | 99 | 0 | 0 | 37 | 37 | 3 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 240 | 91 | 0 | 0 | 145 | 4 | 91 | 89 | 0 | 2 | 38 | 36 | 2 |
| TOK-GROQ | bare | 240 | 29 | 0 | 0 | 207 | 4 | 29 | 29 | 0 | 0 | 19 | 19 | 21 |
| TOK-GROQ | assigned | 240 | 67 | 0 | 0 | 173 | 0 | 67 | 61 | 0 | 6 | 37 | 33 | 3 |
| TOK-HUGGINGFACE | bare | 240 | 88 | 0 | 0 | 152 | 0 | 88 | 86 | 0 | 2 | 37 | 35 | 3 |
| TOK-HUGGINGFACE | assigned | 240 | 101 | 0 | 2 | 128 | 9 | 103 | 103 | 0 | 0 | 36 | 36 | 4 |
| TOK-JWT | bare | 240 | 0 | 0 | 0 | 157 | 83 | 0 | 0 | 0 | 0 | 0 | 0 | 40 |
| TOK-JWT | assigned | 240 | 2 | 0 | 0 | 200 | 38 | 2 | 2 | 0 | 0 | 2 | 2 | 38 |
| TOK-NPM | bare | 240 | 73 | 0 | 0 | 155 | 12 | 73 | 56 | 1 | 16 | 27 | 19 | 13 |
| TOK-NPM | assigned | 240 | 106 | 0 | 0 | 128 | 6 | 106 | 98 | 0 | 8 | 38 | 34 | 2 |
| TOK-OPENAI | bare | 240 | 40 | 1 | 0 | 197 | 2 | 40 | 40 | 0 | 0 | 19 | 19 | 21 |
| TOK-OPENAI | assigned | 240 | 31 | 0 | 0 | 203 | 6 | 31 | 31 | 0 | 0 | 21 | 21 | 19 |
| TOK-PYPI | bare | 240 | 0 | 0 | 0 | 239 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 40 |
| TOK-PYPI | assigned | 240 | 3 | 0 | 0 | 235 | 2 | 3 | 3 | 0 | 0 | 3 | 3 | 37 |
| TOK-SENDGRID | bare | 240 | 41 | 0 | 0 | 199 | 0 | 41 | 41 | 0 | 0 | 24 | 24 | 16 |
| TOK-SENDGRID | assigned | 240 | 66 | 0 | 0 | 163 | 11 | 66 | 66 | 0 | 0 | 31 | 31 | 9 |
| TOK-SLACK | bare | 240 | 129 | 1 | 0 | 106 | 4 | 129 | 122 | 0 | 7 | 37 | 31 | 3 |
| TOK-SLACK | assigned | 240 | 147 | 1 | 0 | 87 | 5 | 147 | 137 | 0 | 10 | 36 | 29 | 4 |
| TOK-STRIPE | bare | 240 | 71 | 1 | 0 | 165 | 3 | 71 | 66 | 0 | 5 | 28 | 23 | 12 |
| TOK-STRIPE | assigned | 240 | 79 | 0 | 0 | 153 | 8 | 79 | 67 | 0 | 12 | 31 | 22 | 9 |
| TOK-TELEGRAM-BOT | bare | 240 | 50 | 0 | 0 | 170 | 20 | 50 | 50 | 0 | 0 | 22 | 22 | 18 |
| TOK-TELEGRAM-BOT | assigned | 240 | 85 | 0 | 0 | 155 | 0 | 85 | 85 | 0 | 0 | 32 | 32 | 8 |
| TOK-VAULT | bare | 240 | 58 | 1 | 0 | 178 | 3 | 58 | 58 | 0 | 0 | 17 | 17 | 23 |
| TOK-VAULT | assigned | 240 | 35 | 0 | 0 | 204 | 1 | 35 | 35 | 0 | 0 | 13 | 13 | 27 |
| WEBHOOK-DISCORD | bare | 240 | 15 | 0 | 0 | 220 | 5 | 15 | 15 | 0 | 0 | 10 | 10 | 30 |
| WEBHOOK-DISCORD | assigned | 240 | 27 | 0 | 0 | 185 | 28 | 27 | 25 | 0 | 2 | 20 | 18 | 20 |
| WEBHOOK-SLACK | bare | 240 | 46 | 0 | 0 | 188 | 6 | 46 | 46 | 0 | 0 | 22 | 22 | 18 |
| WEBHOOK-SLACK | assigned | 240 | 80 | 0 | 0 | 158 | 2 | 80 | 79 | 0 | 1 | 38 | 37 | 2 |

#### Recall by tag

Span-renderings by tag, summed over the settings, with no proportion. Rows with no span are left out.

| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked / partly / exposed | Misread n | Misread masked / partly / exposed |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 117 | 109 | 0 | 0 | 0 | 0 / 0 / 0 | 123 | 109 / 14 / 0 |
| ASSIGN-CODE-TYPED | - | 155 | 150 | 0 | 0 | 0 | 0 / 0 / 0 | 85 | 78 / 7 / 0 |
| ASSIGN-CODE-UNQUOTED | - | 131 | 131 | 0 | 0 | 0 | 0 / 0 / 0 | 104 | 103 / 1 / 0 |
| ASSIGN-CODE-WEAK | - | 141 | 132 | 0 | 0 | 0 | 0 / 0 / 0 | 97 | 75 / 22 / 0 |
| ASSIGN-ENV-STRONG | - | 115 | 115 | 0 | 0 | 0 | 0 / 0 / 0 | 125 | 123 / 2 / 0 |
| ASSIGN-ENV-WEAK | - | 151 | 149 | 0 | 0 | 0 | 0 / 0 / 0 | 89 | 87 / 2 / 0 |
| ASSIGN-HEADER | - | 147 | 141 | 0 | 0 | 0 | 0 / 0 / 0 | 92 | 88 / 4 / 0 |
| ASSIGN-IN-STRING | - | 207 | 201 | 0 | 0 | 0 | 0 / 0 / 0 | 32 | 30 / 2 / 0 |
| ASSIGN-JSON-ESCAPED | - | 56 | 45 | 0 | 0 | 0 | 0 / 0 / 0 | 133 | 112 / 21 / 0 |
| ASSIGN-JSON-STRONG | - | 54 | 24 | 1 | 0 | 0 | 0 / 0 / 0 | 66 | 34 / 32 / 0 |
| ASSIGN-JSON-WEAK | - | 50 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | 62 | 17 / 45 / 0 |
| ASSIGN-NAME-FORMS | - | 152 | 146 | 0 | 0 | 0 | 0 / 0 / 0 | 85 | 82 / 3 / 0 |
| ASSIGN-STRONG-WORD | - | 237 | 223 | 1 | 1 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| ASSIGN-SUBSCRIPT | - | 126 | 107 | 1 | 1 | 0 | 0 / 0 / 0 | 94 | 75 / 19 / 0 |
| ASSIGN-YAML-STRONG | - | 176 | 173 | 0 | 0 | 0 | 0 / 0 / 0 | 64 | 64 / 0 / 0 |
| ASSIGN-YAML-WEAK | - | 137 | 129 | 0 | 0 | 0 | 0 / 0 / 0 | 103 | 97 / 6 / 0 |
| CRED-EMAIL-PASSWORD | - | 156 | 148 | 0 | 0 | 0 | 0 / 0 / 0 | 84 | 77 / 7 / 0 |
| CRED-FLAG | - | 121 | 121 | 0 | 0 | 0 | 0 / 0 / 0 | 118 | 117 / 1 / 0 |
| CRED-FLAG-USER | - | 106 | 71 | 0 | 0 | 0 | 0 / 0 / 0 | 134 | 98 / 36 / 0 |
| CRED-PAIRED-ARG | - | 125 | 115 | 0 | 0 | 0 | 0 / 0 / 0 | 110 | 96 / 14 / 0 |
| CRED-QUERY | - | 142 | 137 | 0 | 0 | 0 | 0 / 0 / 0 | 98 | 90 / 8 / 0 |
| CRED-SPACED | - | 138 | 138 | 0 | 0 | 0 | 0 / 0 / 0 | 100 | 99 / 1 / 0 |
| CRED-SQL-IDENTIFIED-BY | - | 139 | 129 | 0 | 0 | 0 | 0 / 0 / 0 | 101 | 97 / 4 / 0 |
| CRED-URL-PASSWORD | - | 153 | 141 | 0 | 0 | 0 | 0 / 0 / 0 | 85 | 82 / 3 / 0 |
| GAP-AADHAAR-UNGROUPED | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-ASSIGN-EXAMPLE-LINE | - | 103 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 24 | 0 / 24 / 0 |
| GAP-ASSIGN-IDENT-VALUE | - | 100 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 43 | 0 / 43 / 0 |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 78 | 0 | 3 | 3 | 0 | 0 / 0 / 0 | 36 | 2 / 34 / 0 |
| GAP-ASSIGN-SHORT-NUMERIC | - | 140 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 4 | 4 / 0 / 0 |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 81 | 20 | 0 | 0 | 0 | 0 / 0 / 0 | 63 | 31 / 32 / 0 |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-BEARER-PLAIN | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-CARD-19-GROUPED | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-CONNSTRING-PASSWORD | - | 77 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 44 | 4 / 40 / 0 |
| GAP-DATALINE-CAPITALISED | - | 120 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 24 | 3 / 21 / 0 |
| GAP-EMAIL-MIXED-CASE | - | 75 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 31 | 2 / 29 / 0 |
| GAP-EMAIL-OBFUSCATED | - | 118 | 0 | 8 | 0 | 0 | 0 / 0 / 0 | 18 | 0 / 18 / 0 |
| GAP-EMAIL-UNLISTED-ENDING | - | 97 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 45 | 0 / 45 / 0 |
| GAP-FLAG-ATTACHED | - | 65 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 38 | 0 / 38 / 0 |
| GAP-ID-PAN | - | 143 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| GAP-ID-PASSPORT | - | 101 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 6 | 0 / 6 / 0 |
| GAP-ID-SSN | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-JWE | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 100 | 0 / 100 / 0 |
| GAP-JWT-UNSECURED | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 144 | 0 / 144 / 0 |
| GAP-LABEL-HI | - | 52 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 92 | 0 / 92 / 0 |
| GAP-OCR-DIGIT-NAME | - | 90 | 7 | 0 | 0 | 0 | 0 / 0 / 0 | 54 | 3 / 51 / 0 |
| GAP-OCR-SPLIT-NAME | - | 65 | 11 | 0 | 0 | 0 | 0 / 0 / 0 | 61 | 14 / 47 / 0 |
| GAP-PEM-NODASH | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 144 | 0 / 144 / 0 |
| GAP-PEM-PGP | - | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 144 | 0 / 144 / 0 |
| GAP-PHONE-IN-55 | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-PHONE-INTL-DOTS | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-PHONE-LABEL-HI | - | 129 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 2 | 0 / 2 / 0 |
| GAP-PHONE-NANP-BARE | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-PHONE-NANP-SPACED | - | 144 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| GAP-POSITIONAL | - | 54 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 56 | 0 / 56 / 0 |
| GAP-QUERY-FRAGMENT | - | 117 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 27 | 0 / 27 / 0 |
| GAP-QUERY-NAMES | - | 7 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 107 | 0 / 107 / 0 |
| GAP-TOK-SLACK-OTHER | - | 49 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 93 | 0 / 93 / 0 |
| GAP-TOK-TELEGRAM-BARE | - | 91 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 53 | 0 / 53 / 0 |
| GAP-TWO-LINE-K8S | - | 84 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 60 | 0 / 60 / 0 |
| GAP-TWO-LINE-PLIST | - | 117 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 27 | 0 / 27 / 0 |
| GAP-UPI-NAMED | - | 143 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| GAP-URL-PASSWORD-RAW | - | 86 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 58 | 3 / 55 / 0 |
| GAP-WEAK-PLAINWORD | - | 143 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 1 / 0 / 0 |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 5 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 124 | 0 / 124 / 0 |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 69 | 0 | 0 | 0 | 2 | 0 / 0 / 2 | 69 | 0 / 69 / 0 |
| GAP-XML-ELEMENT | - | 99 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 93 | 0 / 93 / 0 |
| PEM-PRIVATE | bare | 1 | 0 | 1 | 1 | 0 | 0 / 0 / 0 | 238 | 105 / 133 / 0 |
| PEM-PRIVATE | assigned | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 239 | 111 / 128 / 0 |
| PEM-PRIVATE-CUT | bare | 16 | 10 | 0 | 0 | 0 | 0 / 0 / 0 | 224 | 124 / 100 / 0 |
| PEM-PRIVATE-CUT | assigned | 6 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | 232 | 129 / 103 / 0 |
| PII-AADHAAR | - | 229 | 229 | 0 | 0 | 0 | 0 / 0 / 0 | 3 | 0 / 3 / 0 |
| PII-AADHAAR-LABELLED | - | 197 | 194 | 0 | 0 | 0 | 0 / 0 / 0 | 4 | 0 / 4 / 0 |
| PII-ACCOUNT-NO | - | 237 | 223 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-BANK-ACCOUNT | - | 240 | 237 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-CARD-4-6-X | - | 239 | 239 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-CARD-4X4 | - | 186 | 186 | 23 | 7 | 0 | 0 / 0 / 0 | 31 | 0 / 31 / 0 |
| PII-CARD-LABELLED | - | 234 | 234 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| PII-CARD-PLAIN | - | 198 | 198 | 0 | 0 | 0 | 0 / 0 / 0 | 2 | 0 / 2 / 0 |
| PII-EMAIL | - | 398 | 398 | 0 | 0 | 0 | 0 / 0 / 0 | 81 | 57 / 24 / 0 |
| PII-IBAN | - | 113 | 113 | 0 | 0 | 0 | 0 / 0 / 0 | 127 | 2 / 125 / 0 |
| PII-PHONE-FR | - | 238 | 238 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-IN-BARE10 | - | 240 | 240 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-IN-PREFIXED | - | 239 | 239 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| PII-PHONE-INTL | - | 240 | 240 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-INTL-00 | - | 204 | 204 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-LABEL-DE | - | 193 | 191 | 0 | 0 | 0 | 0 / 0 / 0 | 1 | 0 / 1 / 0 |
| PII-PHONE-LABEL-EN | - | 208 | 208 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-LABEL-ZH | - | 234 | 229 | 0 | 0 | 0 | 0 / 0 / 0 | 6 | 6 / 0 / 0 |
| PII-PHONE-NANP | - | 240 | 240 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-PHONE-NATIONAL-0 | - | 238 | 238 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-UAN | - | 189 | 189 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-UPI-MOBILE | - | 203 | 186 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| PII-WHATSAPP-LINK | - | 240 | 240 | 0 | 0 | 0 | 0 / 0 / 0 | 0 | 0 / 0 / 0 |
| TOK-ANTHROPIC | bare | 30 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | 209 | 123 / 86 / 0 |
| TOK-ANTHROPIC | assigned | 30 | 30 | 0 | 0 | 0 | 0 / 0 / 0 | 195 | 102 / 93 / 0 |
| TOK-AWS-AKID | bare | 183 | 183 | 0 | 0 | 0 | 0 / 0 / 0 | 55 | 39 / 16 / 0 |
| TOK-AWS-AKID | assigned | 188 | 187 | 0 | 0 | 0 | 0 / 0 / 0 | 37 | 30 / 7 / 0 |
| TOK-BEARER | bare | 152 | 151 | 0 | 0 | 0 | 0 / 0 / 0 | 87 | 72 / 15 / 0 |
| TOK-BEARER | assigned | 108 | 106 | 0 | 0 | 0 | 0 / 0 / 0 | 102 | 95 / 7 / 0 |
| TOK-GITHUB-CLASSIC | bare | 87 | 87 | 0 | 0 | 0 | 0 / 0 / 0 | 151 | 126 / 25 / 0 |
| TOK-GITHUB-CLASSIC | assigned | 70 | 70 | 0 | 0 | 0 | 0 / 0 / 0 | 145 | 130 / 15 / 0 |
| TOK-GITHUB-FINE | bare | 17 | 17 | 0 | 0 | 0 | 0 / 0 / 0 | 222 | 73 / 149 / 0 |
| TOK-GITHUB-FINE | assigned | 21 | 21 | 0 | 0 | 0 | 0 / 0 / 0 | 214 | 140 / 74 / 0 |
| TOK-GITLAB | bare | 111 | 110 | 0 | 0 | 0 | 0 / 0 / 0 | 123 | 105 / 18 / 0 |
| TOK-GITLAB | assigned | 125 | 121 | 0 | 0 | 0 | 0 / 0 / 0 | 96 | 95 / 1 / 0 |
| TOK-GOOGLE-API | bare | 87 | 81 | 0 | 0 | 0 | 0 / 0 / 0 | 150 | 73 / 77 / 0 |
| TOK-GOOGLE-API | assigned | 92 | 92 | 0 | 0 | 0 | 0 / 0 / 0 | 146 | 143 / 3 / 0 |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | 237 | 108 / 129 / 0 |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 6 | 6 | 0 | 0 | 0 | 0 / 0 / 0 | 234 | 99 / 135 / 0 |
| TOK-GOOGLE-OAUTH-SECRET | bare | 99 | 99 | 0 | 0 | 0 | 0 / 0 / 0 | 138 | 111 / 27 / 0 |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 91 | 89 | 0 | 0 | 0 | 0 / 0 / 0 | 145 | 131 / 14 / 0 |
| TOK-GROQ | bare | 29 | 29 | 0 | 0 | 0 | 0 / 0 / 0 | 207 | 129 / 78 / 0 |
| TOK-GROQ | assigned | 67 | 61 | 0 | 0 | 0 | 0 / 0 / 0 | 173 | 128 / 45 / 0 |
| TOK-HUGGINGFACE | bare | 88 | 86 | 0 | 0 | 0 | 0 / 0 / 0 | 152 | 122 / 30 / 0 |
| TOK-HUGGINGFACE | assigned | 101 | 101 | 2 | 2 | 0 | 0 / 0 / 0 | 128 | 114 / 14 / 0 |
| TOK-JWT | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 157 | 10 / 147 / 0 |
| TOK-JWT | assigned | 2 | 2 | 0 | 0 | 0 | 0 / 0 / 0 | 200 | 27 / 173 / 0 |
| TOK-NPM | bare | 73 | 56 | 0 | 0 | 0 | 0 / 0 / 0 | 155 | 83 / 72 / 0 |
| TOK-NPM | assigned | 106 | 98 | 0 | 0 | 0 | 0 / 0 / 0 | 128 | 99 / 29 / 0 |
| TOK-OPENAI | bare | 40 | 40 | 0 | 0 | 1 | 0 / 1 / 0 | 197 | 115 / 82 / 0 |
| TOK-OPENAI | assigned | 31 | 31 | 0 | 0 | 0 | 0 / 0 / 0 | 203 | 121 / 82 / 0 |
| TOK-PYPI | bare | 0 | 0 | 0 | 0 | 0 | 0 / 0 / 0 | 239 | 49 / 190 / 0 |
| TOK-PYPI | assigned | 3 | 3 | 0 | 0 | 0 | 0 / 0 / 0 | 235 | 108 / 127 / 0 |
| TOK-SENDGRID | bare | 41 | 41 | 0 | 0 | 0 | 0 / 0 / 0 | 199 | 110 / 89 / 0 |
| TOK-SENDGRID | assigned | 66 | 66 | 0 | 0 | 0 | 0 / 0 / 0 | 163 | 135 / 28 / 0 |
| TOK-SLACK | bare | 129 | 122 | 0 | 0 | 1 | 0 / 1 / 0 | 106 | 47 / 59 / 0 |
| TOK-SLACK | assigned | 147 | 137 | 0 | 0 | 1 | 0 / 1 / 0 | 87 | 28 / 59 / 0 |
| TOK-STRIPE | bare | 71 | 66 | 0 | 0 | 1 | 0 / 1 / 0 | 165 | 108 / 57 / 0 |
| TOK-STRIPE | assigned | 79 | 67 | 0 | 0 | 0 | 0 / 0 / 0 | 153 | 106 / 47 / 0 |
| TOK-TELEGRAM-BOT | bare | 50 | 50 | 0 | 0 | 0 | 0 / 0 / 0 | 170 | 93 / 77 / 0 |
| TOK-TELEGRAM-BOT | assigned | 85 | 85 | 0 | 0 | 0 | 0 / 0 / 0 | 155 | 126 / 29 / 0 |
| TOK-VAULT | bare | 58 | 58 | 0 | 0 | 1 | 0 / 1 / 0 | 178 | 81 / 97 / 0 |
| TOK-VAULT | assigned | 35 | 35 | 0 | 0 | 0 | 0 / 0 / 0 | 204 | 116 / 88 / 0 |
| WEBHOOK-DISCORD | bare | 15 | 15 | 0 | 0 | 0 | 0 / 0 / 0 | 220 | 95 / 125 / 0 |
| WEBHOOK-DISCORD | assigned | 27 | 25 | 0 | 0 | 0 | 0 / 0 / 0 | 185 | 80 / 105 / 0 |
| WEBHOOK-SLACK | bare | 46 | 46 | 0 | 0 | 0 | 0 / 0 / 0 | 188 | 85 / 103 / 0 |
| WEBHOOK-SLACK | assigned | 80 | 79 | 0 | 0 | 0 | 0 / 0 / 0 | 158 | 115 / 43 / 0 |

#### Ordinary categories

| Category | Item-renderings | Altered | Over-redacted | Template-renderings | Template-renderings with an altered item |
| --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 464 | 45 | 45 | 128 | 25 |
| ORD-CARD-ROW | 576 | 62 | 62 | 96 | 16 |
| ORD-CONSTANT | 576 | 0 | 0 | 96 | 0 |
| ORD-CONSTRAINT | 576 | 0 | 0 | 96 | 0 |
| ORD-CRED-DOC-PROSE | 672 | 0 | 0 | 112 | 0 |
| ORD-CRED-NULL | 912 | 51 | 51 | 152 | 20 |
| ORD-CRED-PATH | 672 | 61 | 61 | 112 | 13 |
| ORD-CRED-PLACEHOLDER | 896 | 108 | 107 | 168 | 37 |
| ORD-CRED-PROMPT | 800 | 59 | 59 | 160 | 19 |
| ORD-CRED-REFERENCE | 560 | 23 | 23 | 184 | 20 |
| ORD-CRED-TYPEDECL | 816 | 156 | 156 | 136 | 32 |
| ORD-DECIMAL | 720 | 0 | 0 | 120 | 0 |
| ORD-DECORATOR | 768 | 0 | 0 | 168 | 0 |
| ORD-GIT-REMOTE | 776 | 0 | 0 | 136 | 0 |
| ORD-ID | 1056 | 24 | 24 | 176 | 8 |
| ORD-PASSTHROUGH | 496 | 19 | 19 | 160 | 16 |
| ORD-PY-MATMUL | 608 | 0 | 0 | 144 | 0 |
| ORD-SAMPLE-IO | 720 | 0 | 0 | 120 | 0 |
| ORD-SSH-TARGET | 864 | 310 | 310 | 144 | 57 |
| ORD-SUDOERS | 632 | 48 | 48 | 112 | 8 |
| ORD-TIMESTAMP | 912 | 0 | 0 | 152 | 0 |
| ORD-WEAK-CONSTANT | 552 | 2 | 2 | 104 | 2 |
| ORD-YEAR-ROW | 576 | 0 | 0 | 96 | 0 |
| SRC-FIXTURE | 2400 | 0 | 0 | no templates | - |

#### Policy-dependent categories

| Category | Item-renderings | Altered | Policy span-renderings | Exact | Split | Spacing-only | Misread | Not read | Scored | Kept | Masked |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 240 | 210 | 240 | 192 | 0 | 18 | 30 | 0 | 210 | 1 | 209 |
| POL-EXAMPLE-EMAIL | 240 | 8 | 288 | 253 | 0 | 1 | 34 | 0 | 254 | 250 | 4 |
| POL-EXAMPLE-PHONE | 480 | 0 | 480 | 469 | 0 | 2 | 1 | 8 | 471 | 471 | 0 |

### Failure list

```text
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/js-client-options {G:16-24} 3/0/0|0|- 1/0/0|1|- 2/0/0|0|- 4/0/0|0|- 2/0/0|0|- 2/0/0|0|- 4/0/0|0|- 1/0/0|0|-
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/go-raw-string {G:16-24} 0/0/3|3|- 1/0/0|0|- 0/0/2|3|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|- 0/0/2|4|- 2/0/0|0|-
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/php-config-array {G:12-20} 5/0/0|0|- 4/0/0|0|- 4/0/1|1|- 5/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|2|- 4/0/0|0|-
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/python-settings-field {G:12-20} 3/0/0|0|- 3/0/0|0|- 2/0/1|1|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 1/0/2|3|- 4/0/0|0|-
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/kotlin-ctor-default {G:16-24} 4/0/0|0|- 2/0/0|0|- 4/0/0|2|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|-
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/rust-let-str {G:16-24} 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 3/0/0|0|- 2/0/2|1|- 3/0/0|0|-
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/php-print-r {G:16-24} 2/0/0|1|- 2/0/0|0|- 2/0/0|0|- 3/0/0|0|- 3/0/0|0|- 2/0/0|0|- 3/0/0|0|- 2/0/0|0|-
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/python-keyword-arg {G:16-24} 1/0/0|2|- 1/0/0|0|- 1/0/0|1|- 0/0/0|1|- 2/0/0|0|- 2/0/0|0|- 3/0/1|0|- 1/0/0|1|-
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/jest-const {G:16-24} 3/0/0|0|- 3/0/0|0|- 1/0/3|2|- 4/0/0|0|- 5/0/0|1|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|-
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/ruby-hash-rocket {G:16-24} 2/0/1|0|- 1/0/1|0|- 2/0/0|4|- 3/0/0|0|- 1/0/1|4|- 1/0/1|0|- 0/0/0|6|- 1/0/1|0|-
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/dotenv-multi {G:16-24} 1/0/0|0|- 1/0/0|1|- 1/0/0|0|- 2/0/0|0|- 2/0/0|0|- 3/0/0|0|- 2/0/0|0|- 3/0/0|1|-
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/export-dq {G:16-24} 4/0/0|0|- 2/0/0|0|- 2/0/0|2|- 4/0/1|0|- 4/0/0|0|- 4/0/0|0|- 5/0/0|0|- 4/0/0|0|-
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/dotenv-word {W:8-14} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/1|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
ASSIGN-HEADER - ASSIGN-HEADER/devtools-cookie {G:10-15} 6/0/0|0|- 2/0/1|1|- 6/0/0|0|- 4/0/0|0|- 5/0/0|0|- 2/0/0|0|- 0/0/4|2|- 4/0/0|0|-
ASSIGN-HEADER - ASSIGN-HEADER/set-cookie-response {G:10-15} 4/0/0|0|- 3/0/0|0|- 4/0/1|1|- 2/0/0|0|- 5/0/0|0|- 3/0/0|0|- 5/0/0|0|- 4/0/0|0|-
ASSIGN-IN-STRING - ASSIGN-IN-STRING/python-print-admin {G:12-20} 5/0/0|0|- 6/0/0|0|- 4/0/0|1|- 5/0/0|0|- 5/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/0|0|-
ASSIGN-IN-STRING - ASSIGN-IN-STRING/logging-passphrase-two-words {WORDS:2} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/1|0|-
ASSIGN-IN-STRING - ASSIGN-IN-STRING/shell-echo-two-words {WORDS:2} 6/0/0|0|- 5/0/1|0|- 6/0/0|0|- 4/0/2|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 3/0/2|1|-
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/python-login-payload {G:12-20} 0/0/0|0|- 1/0/0|0|- 1/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|2|-
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/aws-secret-string {G:16-24} 0/0/0|0|- 0/0/0|0|- 2/0/0|0|- 1/0/0|0|- 3/0/0|0|- 0/0/0|0|- 2/0/0|0|- 1/0/0|1|-
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/java-client-credentials {G:16-24} 1/0/0|0|- 0/0/0|1|- 0/0/0|2|- 0/0/0|0|- 0/0/0|0|- 0/0/0|6|- 0/0/3|3|- 0/0/0|3|-
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/go-inline-reader {G:16-24} 3/0/0|0|- 2/0/0|0|- 2/0/0|0|- 3/0/0|0|- 4/0/0|0|- 2/0/0|0|- 1/0/4|1|- 3/0/0|0|-
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/k8s-dockerconfigjson {G:12-20} 4/0/0|0|- 4/0/0|0|- 0/0/2|0|- 5/0/0|0|- 0/0/0|0|- 0/0/1|0|- 0/0/0|1|- 0/0/1|0|-
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/curl-login-body {G:12-20} 1/0/2|1|- 1/0/3|1|- 2/0/4|0|- 1/0/1|2|- 0/0/2|0|- 2/0/1|1|- 0/0/1|3|- 1/0/0|1|-
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/oauth-token-response {G:16-24} 3/0/0|0|- 0/0/0|3|- 0/0/1|0|- 0/0/1|2|- 0/0/1|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|0|-
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/nested-db-config {G:12-20} 0/0/0|0|- 0/0/1|3|- 0/0/0|1|- 1/0/0|2|- 0/0/0|1|- 0/0/0|1|- 0/0/0|0|- 0/0/0|0|-
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/jsonl-log-record {G:12-20} 3/0/1|0|- 1/0/2|0|- 2/0/2|1|- 2/0/2|0|- 1/0/0|0|- 0/0/1|1|- 0/0/0|0|- 0/0/0|1|-
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/appsettings-pascal {G:12-20} 1/0/1|0|- 1/0/1|2|- 0/0/0|0|- 0/0/2|1|- 0/0/1|2|- 0/0/0|1|- 1/0/0|0|- 0/0/0|0|-
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/webhook-create-body {G:12-20} 0/0/1|1|- 2/0/1|2|- 1/0/3|1|- 1/0/0|1|- 0/0/1|0|- 0/0/0|0|- 0/0/0|0|- 1/0/0|0|-
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/app-signing-secret {G:16-24} 2/0/0|1|- 0/0/2|3|- 0/0/2|1|- 0/0/2|4|- 0/0/0|1|- 0/0/0|0|- 0/0/0|0|- 1/0/0|0|-
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/db-settings-pwd {G:12-20} 2/0/2|1|- 1/0/0|2|- 2/0/0|0|- 0/0/3|1|- 0/0/1|0|- 0/0/1|0|- 0/0/0|0|- 0/0/0|0|-
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/jsonrpc-csrf {G:16-24} 0/0/2|2|- 1/0/1|3|- 2/0/0|1|- 1/0/1|2|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|-
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/runner-registration {G:16-24} 1/0/1|4|- 0/0/0|4|- 0/0/2|4|- 2/0/2|2|- 0/0/0|2|- 0/0/0|1|- 0/0/0|1|- 0/0/2|0|-
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/phrase-line-start {G:20-28} 4/0/0|0|- 5/0/0|0|- 4/0/0|0|- 1/0/3|1|- 5/0/0|0|- 5/0/0|0|- 2/0/2|1|- 3/0/1|1|-
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/yaml-plain-word {W:8-14} 6/0/0|0|- 6/0/0|0|- 5/0/1|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/python-short-literal {LOWER:3-7} 6/0/0|0|- 4/0/2|0|- 5/0/0|1|- 2/0/4|0|- 6/0/0|0|- 6/0/0|0|- 2/0/3|0|- 6/0/0|0|-
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/go-short-declaration {W:8-14} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 2/0/4|0|- 6/0/0|0|-
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/python-environ {G:20-24} 5/0/0|0|- 3/0/1|0|- 3/0/0|0|- 4/0/1|0|- 2/0/1|1|- 2/0/1|0|- 2/0/1|1|- 1/0/1|1|-
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/php-config-single-quotes {G:12-20} 4/0/0|1|- 3/0/0|0|- 4/0/0|1|- 4/0/0|0|- 3/0/0|1|- 3/0/0|0|- 2/0/1|3|- 1/0/2|1|-
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/django-nested-subscript {G:12-20} 5/0/0|0|- 4/0/0|0|- 4/0/1|1|- 2/0/1|0|- 0/0/1|0|- 0/0/1|0|- 1/0/1|0|- 3/0/1|0|-
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/gradle-dotted-key {G:12-20} 2/0/0|0|- 1/0/1|2|- 3/0/0|0|- 3/0/0|1|- 3/0/1|0|- 1/0/2|1|- 1/0/0|0|- 1/0/0|3|-
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/axios-header-key {G:16-24} 3/0/0|0|- 2/0/0|1|- 3/0/0|0|- 4/0/0|0|- 5/0/0|0|- 3/0/0|0|- 4/0/0|0|- 4/0/0|0|-
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/spring-datasource {G:12-20} 5/0/0|0|- 5/0/0|0|- 3/0/1|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|-
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/list-dq {G:16-24} 3/0/0|0|- 4/0/0|0|- 4/0/0|0|- 2/0/1|0|- 4/0/0|0|- 2/0/0|0|- 3/0/1|0|- 3/0/0|0|-
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/github-token {G:16-24} 4/0/0|0|- 3/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 2/0/0|0|- 2/0/0|1|- 3/0/0|0|-
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/smtp-pass-sq {G:12-20} 5/0/0|0|- 3/0/0|0|- 0/0/4|2|- 4/0/0|0|- 5/0/0|0|- 5/0/0|0|- 0/0/4|2|- 5/0/0|0|-
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/paste-dump {G:10-16} 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 3/0/0|1|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 3/0/1|0|-
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/combo-row {G:12-18} 2/0/0|0|- 2/0/0|0|- 3/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|1|-
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/chat-login {G:10-16} 4/0/0|0|- 4/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 2/0/1|0|- 4/0/0|0|- 0/0/1|1|-
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/leak-report {G:10-16} 4/0/1|0|- 6/0/0|0|- 3/0/2|0|- 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 5/0/1|0|- 6/0/0|0|-
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/auth-log {G:12-16} 4/0/0|0|- 5/0/0|0|- 6/0/0|0|- 4/0/0|0|- 4/0/0|1|- 2/0/1|1|- 5/0/0|0|- 3/0/0|1|-
CRED-FLAG - CRED-FLAG/argparse-webhook-secret {G:16-24} 0/0/0|0|- 0/0/0|0|- 1/0/0|0|- 1/0/0|0|- 0/0/0|0|- 2/0/0|0|- 0/0/0|0|- 1/0/0|1|-
CRED-FLAG-USER - CRED-FLAG-USER/equals-quoted {G:12-20} 2/0/0|0|- 2/0/0|0|- 1/0/2|3|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 3/0/1|1|- 2/0/0|1|-
CRED-FLAG-USER - CRED-FLAG-USER/shell-continuation {G:16-24} 2/0/0|1|- 2/0/0|0|- 0/0/2|1|- 2/0/0|1|- 3/0/0|0|- 2/0/0|0|- 3/0/1|0|- 3/0/1|1|-
CRED-FLAG-USER - CRED-FLAG-USER/dockerfile-run {G:12-24} 2/0/0|0|- 2/0/0|0|- 0/0/3|2|- 3/0/0|0|- 3/0/0|0|- 1/0/0|0|- 4/0/0|1|- 3/0/0|0|-
CRED-FLAG-USER - CRED-FLAG-USER/makefile-tab {G:12-20} 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/2|4|- 0/0/4|2|- 0/0/2|4|-
CRED-PAIRED-ARG - CRED-PAIRED-ARG/c-setenv {G:12-20} 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 3/0/0|0|- 5/0/0|0|- 3/0/0|0|- 2/0/2|2|- 4/0/0|1|-
CRED-PAIRED-ARG - CRED-PAIRED-ARG/argparse-default {G:16-24} 2/0/0|0|- 0/0/0|1|- 5/0/0|0|- 2/0/0|2|- 2/0/0|0|- 0/0/0|1|- 1/0/0|0|- 1/0/0|2|-
CRED-PAIRED-ARG - CRED-PAIRED-ARG/python-setdefault {G:16-24} 2/0/0|0|- 2/0/0|0|- 2/0/1|0|- 3/0/0|0|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|-
CRED-PAIRED-ARG - CRED-PAIRED-ARG/go-test-setenv {G:16-24} 3/0/1|1|- 3/0/0|0|- 3/0/1|0|- 3/0/0|0|- 3/0/0|0|- 4/0/0|0|- 3/0/0|0|- 1/0/0|0|-
CRED-PAIRED-ARG - CRED-PAIRED-ARG/java-property {G:12-20} 4/0/0|0|- 4/0/1|1|- 5/0/0|0|- 2/0/2|2|- 5/0/0|0|- 2/0/0|1|- 4/0/2|0|- 4/0/0|0|-
CRED-QUERY - CRED-QUERY/requests-key {G:20-32} 4/0/0|0|- 0/0/0|1|- 4/0/0|0|- 2/0/1|0|- 4/0/0|1|- 1/0/1|1|- 3/0/0|2|- 1/0/2|0|-
CRED-QUERY - CRED-QUERY/access-log-signature {G:16-28} 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|1|- 4/0/0|0|- 2/0/0|0|- 5/0/0|0|- 3/0/0|0|-
CRED-QUERY - CRED-QUERY/ffmpeg-auth-upper {G:12-20} 3/0/0|0|- 1/0/0|0|- 3/0/0|0|- 2/0/0|1|- 5/0/0|0|- 2/0/0|0|- 5/0/0|0|- 1/0/1|1|-
CRED-SPACED - CRED-SPACED/flag-underscore {G:16-24} 2/0/0|0|- 1/0/0|1|- 5/0/0|0|- 2/0/0|0|- 4/0/0|0|- 2/0/0|0|- 6/0/0|0|- 3/0/0|0|-
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/mysql-create-user {G:12-20} 2/0/0|0|- 2/0/0|0|- 3/0/0|0|- 2/0/0|0|- 2/0/0|0|- 4/0/0|0|- 3/0/1|0|- 4/0/0|0|-
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/sqlplus-alter {G:14-22} 1/0/0|0|- 2/0/1|0|- 3/0/0|0|- 1/0/1|0|- 1/0/1|0|- 2/0/0|0|- 4/0/0|0|- 1/0/0|0|-
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/python-execute {G:12-20} 1/0/3|0|- 2/0/2|1|- 4/0/0|0|- 3/0/0|3|- 6/0/0|0|- 4/0/1|0|- 5/0/0|0|- 5/0/0|0|-
CRED-URL-PASSWORD - CRED-URL-PASSWORD/python-redis-empty-user {G:16-24} 3/0/0|0|- 3/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 1/0/2|2|- 5/0/0|0|- 3/0/1|0|-
CRED-URL-PASSWORD - CRED-URL-PASSWORD/celery-log-upper {G:12-20} 5/0/0|0|- 6/0/0|0|- 6/0/0|0|- 4/0/0|0|- 4/0/1|1|- 1/0/4|0|- 4/0/1|0|- 2/0/3|0|-
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/chat-otp {AADHAAR:bare} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/csv-applicants {AADHAAR:bare} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/code-otp {AADHAAR:bare} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/problem-input {G:8-14} 0/0/3|3|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/5|1|-
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/readme-env {G:12-20} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/output-json {G:24-40} 0/0/3|3|- 0/0/3|3|- 0/0/1|1|- 0/0/3|3|- 0/0/0|3|- 0/0/2|3|- 0/0/0|0|- 0/0/3|0|-
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/ini-1 {G:8-15} 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|- 0/0/5|1|- 0/0/5|1|-
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/lower-env-1 {G:8-15} 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|- 0/0/4|2|- 0/0/3|3|-
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/console-1 {G:8-15} 0/0/3|2|- 0/0/4|2|- 0/0/5|1|- 0/0/3|3|- 0/0/4|2|- 0/0/3|3|- 0/0/5|1|- 0/0/4|2|-
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/env-sigil {CHOICE:$|@|%|:}{G:10-16} 1/0/1|2|- 0/0/4|2|- 2/0/2|2|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/5|1|- 0/0/4|2|-
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/json-allcaps {UPPER:3-6}{CHOICE:KEY|TOKEN|SECRET|JWT|PASSWORD}{DIGITS0:2-4} 0/0/6|0|- 0/0/6|0|- 0/0/2|0|- 0/0/4|0|- 0/0/0|0|- 0/0/3|0|- 0/0/0|0|- 0/0/0|0|-
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/go-ellipsis {ALNUM:5-8}...{ALNUM:3-6} 0/0/4|2|- 0/0/5|1|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/4|2|-
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/env-redis {DIGITS:4-6} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|0|- 0/0/6|0|- 0/0/5|0|- 0/0/6|0|-
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/yaml-db {DIGITS:6} 0/0/6|0|- 0/0/6|0|- 0/0/4|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/properties {DIGITS:4-6} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/settings-const {G:40-50} 1/0/1|0|- 0/0/1|1|- 3/0/1|1|- 1/0/0|2|- 0/0/1|1|- 0/0/1|2|- 1/0/0|3|- 0/0/1|5|-
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/class-attr {G:12-20} 0/0/5|1|- 0/0/4|2|- 3/0/2|1|- 1/0/3|1|- 0/0/5|1|- 0/0/5|1|- 2/0/3|1|- 0/0/5|1|-
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/keyword-arg {G:20-32} 2/0/1|1|- 1/0/4|1|- 2/0/1|1|- 2/0/1|0|- 0/0/5|1|- 1/0/4|1|- 0/0/3|2|- 0/0/4|1|-
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/compose-env-1 {WORDS:4} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/netplan-wifi-1 {WORDS:1} {W:8-10} {WORDS:1} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/markdown-wifi-note {WORDS:4} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/gateway-question-lower-1 {LOWER:24-40} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/kiosk-ticket-digits-1 {DIGITS:6-9} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/repro-steps-word-1 {W:8-14} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/charged-expiry {CARD:visa:4-4-4-4-3:hyphen} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/rupay-declined-label {CARD:rupay:4-4-4-4-3:hyphen} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/luhn-form-question {CARD:unionpay:4-4-4-4-3:hyphen} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/compose-sqlserver {G:8-15} 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/1|3|- 0/0/5|1|- 0/0/4|2|- 0/0/4|0|- 0/0/1|1|-
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/yaml-odbc-pwd {G:8-15} 0/0/4|2|- 0/0/5|1|- 0/0/3|0|- 0/0/2|1|- 0/0/4|1|- 0/0/3|2|- 0/0/4|1|- 0/0/4|1|-
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/log-npgsql {G:8-15} 0/0/4|2|- 0/0/2|4|- 0/0/2|1|- 0/0/2|3|- 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/1|0|-
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/database-yml-1 {UPPER:1}{LOWER:4-7}{NUM:2019-2029} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/http-header-1 {UPPER:1}{LOWER:1}{ALNUM:6-13} 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|-
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/jwt-secret-1 {UPPER:1}{LOWER:4}{UPPER:1}{LOWER:4}{UPPER:1}{LOWER:5-7} 0/0/4|2|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|- 0/0/5|0|- 0/0/4|1|- 0/0/6|0|- 0/0/5|0|-
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/bounce-prose-1 {EMAIL:example.Com} 0/0/6|0|- 0/0/4|2|- 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/4|2|- 0/0/5|1|- 0/0/3|3|-
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/csv-row-1 {EMAIL:co.Uk} 0/0/5|1|- 0/0/3|1|- 0/0/5|1|- 0/0/5|1|- 0/0/2|4|- 0/0/0|6|- 0/0/4|2|- 0/0/2|4|-
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/json-member-1 {EMAIL:Io} 0/0/4|0|- 0/0/3|0|- 0/0/1|0|- 0/0/0|0|- 0/0/0|0|- 0/0/1|0|- 0/0/0|0|- 0/0/1|0|-
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/prose-words-1 {LOWER:4-8} at {LOWER:4-8} dot {CHOICE:io|ai|me|de|jp} 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/4|2|-
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/bracket-footer-1 {LOWER:3-7}{DIGITS0:2} [at] {LOWER:5-8} [dot] co [dot] uk 0/0/6|0|- 0/0/1|5|- 0/0/6|0|- 0/0/0|6|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|1|-
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/paren-setup-1 {LOWER:3-6}{DIGITS0:2}(at){LOWER:4-8}.{CHOICE:io|ai|de|jp} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|-
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/job-prose-1 {EMAIL:careers} 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/3|3|- 0/0/6|0|- 0/0/2|4|- 0/0/6|0|- 0/0/2|4|-
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/poster-caps-1 {EMAIL:FOUNDATION} 0/0/3|3|- 0/0/4|2|- 0/0/4|2|- 0/0/3|3|- 0/0/5|1|- 0/0/3|3|- 0/0/4|2|- 0/0/4|0|-
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/yaml-notify-1 {EMAIL:engineering} 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/5|1|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|-
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/mysql-terminal {G:10-16} 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/5|1|-
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/compose-healthcheck {G:12-20} 0/0/3|2|- 0/0/2|3|- 0/0/1|0|- 0/0/2|2|- 0/0/0|0|- 0/0/0|0|- 0/0/3|0|- 0/0/0|0|-
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/curl-upload-cron {G:12-20} 0/0/1|5|- 0/0/1|5|- 0/0/2|0|- 0/0/0|4|- 0/0/2|3|- 0/0/1|5|- 0/0/1|2|- 0/0/1|4|-
GAP-ID-PAN - GAP-ID-PAN/chat-itr {PAN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-PAN - GAP-ID-PAN/ocr-card {PAN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-PAN - GAP-ID-PAN/csv-vendor {PAN} 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-PASSPORT - GAP-ID-PASSPORT/datapage-label {PASSPORT:IN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-PASSPORT - GAP-ID-PASSPORT/chat-embassy {PASSPORT:IN} 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/6|0|- 0/0/5|1|-
GAP-ID-PASSPORT - GAP-ID-PASSPORT/json-booking {PASSPORT:IN} 0/0/5|1|- 0/0/0|0|- 0/0/3|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/2|0|- 0/0/0|0|-
GAP-ID-SSN - GAP-ID-SSN/w2-ocr {SSN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-SSN - GAP-ID-SSN/chat-i9 {SSN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-ID-SSN - GAP-ID-SSN/sql-update {SSN} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-JWE - GAP-JWE/sso-callback-prose {JWE} 0/0/0|6|- 0/0/0|5|- 0/0/0|2|- 0/0/0|3|- 0/0/0|4|- 0/0/0|3|- 0/0/0|2|- 0/0/0|2|-
GAP-JWE - GAP-JWE/decrypt-warn-log {JWE} 0/0/0|4|- 0/0/0|4|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|-
GAP-JWE - GAP-JWE/five-parts-question {JWE} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/accept-question-1 {JWT:unsecured} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/proxy-warn-1 {JWT:unsecured} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/chat-paste-1 {JWT:unsecured} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-LABEL-HI - GAP-LABEL-HI/chat-laptop {G:10-16} 0/0/0|6|- 0/0/1|5|- 0/0/1|5|- 0/0/2|4|- 0/0/0|6|- 0/0/3|3|- 0/0/1|5|- 0/0/4|2|-
GAP-LABEL-HI - GAP-LABEL-HI/login-slip {G:12-18} 0/0/3|3|- 0/0/3|3|- 0/0/2|4|- 0/0/1|5|- 0/0/2|4|- 0/0/3|3|- 0/0/2|4|- 0/0/2|4|-
GAP-LABEL-HI - GAP-LABEL-HI/guest-network-card {G:9-15} 0/0/2|4|- 0/0/3|3|- 0/0/3|3|- 0/0/4|2|- 0/0/1|5|- 0/0/3|3|- 0/0/2|4|- 0/0/4|2|-
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/compose-passw0rd {G:12-20} 3/0/2|1|- 1/0/3|1|- 0/0/5|1|- 0/0/6|0|- 1/0/4|1|- 1/0/2|2|- 0/0/4|2|- 1/0/3|1|-
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/yaml-auth-t0ken {G:16-24} 0/0/1|5|- 0/0/3|3|- 0/0/1|5|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/2|4|- 0/0/3|3|-
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/js-ap1-key {G:16-24} 0/0/3|3|- 0/0/4|2|- 0/0/4|2|- 0/0/5|1|- 0/0/5|1|- 0/0/3|3|- 0/0/5|1|- 0/0/5|1|-
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/env-api-key {G:16-24} 0/0/3|2|- 0/0/4|2|- 0/0/4|1|- 0/0/5|1|- 0/0/3|3|- 0/0/5|1|- 1/0/3|2|- 0/0/4|2|-
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/django-secret-key {G:24-40} 1/0/0|5|- 2/0/1|0|- 0/0/2|3|- 1/0/2|0|- 0/0/2|3|- 1/0/1|4|- 1/0/0|3|- 0/0/1|3|-
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/json-private-key {G:16-24} 1/0/3|2|- 2/0/2|2|- 0/0/2|3|- 1/0/4|1|- 0/0/0|0|- 0/0/1|1|- 0/0/1|1|- 0/0/1|2|-
GAP-PEM-NODASH - GAP-PEM-NODASH/ocr-no-dashes-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PEM-NODASH - GAP-PEM-NODASH/wiki-em-dashes {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PEM-NODASH - GAP-PEM-NODASH/terminal-underscores {B64:70}\n{B64:70}\n{B64:70}\n{B64:16-60} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PEM-PGP - GAP-PEM-PGP/alone-comment-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60}\n={B64:4} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PEM-PGP - GAP-PEM-PGP/terminal-export {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60}\n={B64:4} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PEM-PGP - GAP-PEM-PGP/chat-no-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/chat-1 {PHONE:IN-55:space} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/delivery-note-1 {PHONE:IN-55:hyphen} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/call-transcript-1 {PHONE:IN-55:space} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/signature-1 {PHONE:INTL-DOTS} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/dial-in-1 {PHONE:INTL-DOTS} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/table-row-1 {PHONE:INTL-DOTS} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/shop-card {PHONE:IN-55} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/0|0|- 0/0/6|0|-
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/chat-new-number {PHONE:IN-55} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/0|0|- 0/0/6|0|-
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/delivery-row {PHONE:IN-55} 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/4|1|- 0/0/6|0|-
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/text-me-1 {PHONE:NANP-BARE} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/csv-row-1 {PHONE:NANP-BARE} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/sms-call-1 {PHONE:NANP-BARE} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/front-desk-1 {PHONE:NANP-SPACED:paren} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/voicemail-1 {PHONE:NANP-SPACED:one} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/runbook-1 {PHONE:NANP-SPACED:plain} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-POSITIONAL - GAP-POSITIONAL/php-mysqli-connect {G:10-16} 0/0/4|2|- 0/0/3|3|- 0/0/2|2|- 0/0/4|2|- 0/0/0|1|- 0/0/1|4|- 0/0/0|1|- 0/0/0|1|-
GAP-POSITIONAL - GAP-POSITIONAL/requests-basic-auth {G:12-18} 0/0/2|4|- 0/0/1|4|- 0/0/1|3|- 0/0/1|4|- 0/0/0|2|- 0/0/2|3|- 0/0/0|0|- 0/0/2|3|-
GAP-POSITIONAL - GAP-POSITIONAL/httpx-auth-tuple {G:10-16} 0/0/4|2|- 0/0/2|4|- 0/0/5|1|- 0/0/4|2|- 0/0/5|1|- 0/0/3|3|- 0/0/4|2|- 0/0/4|2|-
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/redirect-location {G:8-15} 0/0/4|2|- 0/0/2|4|- 0/0/4|2|- 0/0/2|4|- 0/0/5|1|- 0/0/4|2|- 0/0/6|0|- 0/0/4|2|-
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/magic-link-email {G:8-15} 0/0/5|1|- 0/0/4|2|- 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/spa-callback-question {G:8-15} 0/0/6|0|- 0/0/3|3|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/3|3|- 0/0/6|0|- 0/0/6|0|-
GAP-QUERY-NAMES - GAP-QUERY-NAMES/s3-presigned-question {HEX:64} 0/0/0|6|- 0/0/0|6|- 0/0/0|4|- 0/0/0|6|- 0/0/5|1|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|-
GAP-QUERY-NAMES - GAP-QUERY-NAMES/gcs-fetch-log {HEX:64} 0/0/0|6|- 0/0/1|5|- 0/0/0|3|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 0/0/1|2|- 0/0/0|6|-
GAP-QUERY-NAMES - GAP-QUERY-NAMES/ticket-markdown-link {HEX:64} 0/0/0|6|- 0/0/0|6|- 0/0/0|3|- 0/0/0|1|- 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|0|-
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/rotation-prose-1 1-{ALNUM:60-90} 0/0/0|6|- 0/0/0|6|- 0/0/1|5|- 0/0/0|6|- 0/0/1|5|- 0/0/0|6|- 0/0/1|5|- 0/0/0|4|-
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/chat-leak-1 1-{ALNUM:40-60} 0/0/2|4|- 0/0/0|6|- 0/0/2|4|- 0/0/0|6|- 0/0/3|3|- 0/0/1|5|- 0/0/3|3|- 0/0/1|5|-
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/audit-indented-1 1-{ALNUM:24-36} 0/0/5|1|- 0/0/5|1|- 0/0/5|1|- 0/0/4|2|- 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/4|2|-
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/botfather-question-1 {DIGITS:8-9}:{B64URL:35} 0/0/6|0|- 0/0/4|2|- 0/0/6|0|- 0/0/4|2|- 0/0/5|1|- 0/0/4|2|- 0/0/6|0|- 0/0/3|3|-
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/chat-ten-digit-1 {CHOICE:1|2|3|4|5}{DIGITS0:9}:{B64URL:35} 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/5|1|- 0/0/2|4|- 0/0/5|1|- 0/0/4|2|-
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/deploy-notes-1 {DIGITS:7-9}:{B64URL:35} 0/0/3|3|- 0/0/0|6|- 0/0/4|2|- 0/0/3|3|- 0/0/2|4|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|-
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/deployment-db-password {G:12-20} 0/0/4|2|- 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|- 0/0/4|2|-
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/cronjob-signing-secret {G:16-24} 0/0/5|1|- 0/0/4|2|- 0/0/5|1|- 0/0/4|2|- 0/0/5|1|- 0/0/2|4|- 0/0/5|1|- 0/0/4|2|-
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/helm-client-secret-comment {G:16-24} 0/0/2|4|- 0/0/1|5|- 0/0/2|4|- 0/0/2|4|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|-
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/launchd-env-password {G:12-20} 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/4|2|- 0/0/5|1|- 0/0/5|1|- 0/0/5|1|-
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/oauth-client-secret {G:16-24} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/prefs-api-token-comment {G:16-24} 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/2|4|- 0/0/3|3|- 0/0/3|3|- 0/0/4|2|- 0/0/4|2|-
GAP-UPI-NAMED - GAP-UPI-NAMED/deposit-prose-1 {LOWER:4-7}.{LOWER:4-8} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-UPI-NAMED - GAP-UPI-NAMED/receipt-line-1 {LOWER:4-8}{DIGITS0:2-4} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-UPI-NAMED - GAP-UPI-NAMED/deeplink-1 {LOWER:5-7}.{LOWER:3-6}{DIGITS0:2} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|1|- 0/0/6|0|- 0/0/6|0|-
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/env-at {ALNUM:5-8}@{ALNUM:4-8} 0/6/0|0|- 0/6/0|0|- 0/6/0|0|- 0/6/0|0|- 0/6/0|0|- 0/2/0|2|- 0/6/0|0|- 0/4/0|1|-
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/sqlalchemy-slash-at {ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5} 0/0/3|3|- 0/0/3|3|- 0/0/4|2|- 0/0/4|2|- 0/0/2|4|- 0/0/0|6|- 0/0/5|1|- 0/0/0|6|-
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/chat-mongo-base64 {ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6} 0/0/2|4|- 0/0/3|3|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/2|4|- 0/0/4|2|- 0/0/2|4|-
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/yaml-webhook-secret {W:8-14} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/js-const-sq {W:8-14} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/env-one-word-caps {W:8-14} 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|- 0/0/5|0|- 0/0/6|0|- 0/0/6|0|- 0/0/6|0|-
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/pasted-in-channel {B64URL:68} 0/0/1|5|- 0/0/0|6|- 0/0/0|6|- 0/0/1|5|- 0/0/1|5|- 0/0/0|6|- 0/0/0|6|- 0/0/1|2|-
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/ci-post-wait {B64URL:68} 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|-
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/github-endpoint-notes {B64URL:68} 0/0/1|5|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/standup-form-prose T{UPPER_ALNUM:8-10}/A{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:17}/{ALNUM:24} 0/0/1|5|- 0/0/1|5|- 0/0/0|2|- 0/0/0|6|- 0/0/3|3|- 0/0/1|5|- 0/0/1|5|- 0/0/0|6|-
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/release-trigger-log T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/4|2|- 0/0/4|2|- 0/0/0|6|- 0/0/3|3|- 0/0/5|1|- 0/0/0|6|- 0/0/2|4|- 0/0/4|2|-
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/paging-readme T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/5|1|- 0/0/6|0|- 0/0/6|0|- 0/0/3|3|- 0/0/6|0|- 0/0/3|3|- 0/0/5|1|- 0/0/6|0|-
GAP-XML-ELEMENT - GAP-XML-ELEMENT/maven-settings {G:12-20} 0/0/4|2|- 0/0/3|3|- 0/0/4|2|- 0/0/3|3|- 0/0/3|3|- 0/0/3|3|- 0/0/5|1|- 0/0/4|2|-
GAP-XML-ELEMENT - GAP-XML-ELEMENT/inline-request-body {G:16-24} 0/0/4|2|- 0/0/2|4|- 0/0/4|2|- 0/0/2|4|- 0/0/4|2|- 0/0/3|3|- 0/0/6|0|- 0/0/5|1|-
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:30-40} 0/0/3|3|- 0/0/2|4|- 0/0/2|4|- 0/0/2|4|- 0/0/3|3|- 0/0/3|3|- 0/0/2|4|- 0/0/2|4|-
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:16-24} 0/0/5|1|- 0/0/1|5|- 0/0/4|2|- 0/0/4|2|- 0/0/2|4|- 0/0/1|5|- 0/0/2|4|- 0/0/2|4|-
PEM-PRIVATE bare PEM-PRIVATE/bare-chat-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:52-56} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|2|-
PEM-PRIVATE bare PEM-PRIVATE/bare-ec-alone {B64:64}\n{B64:64}\n{B64:34}== 0/0/1|3|- 1/0/0|0|- 0/0/0|6|- 0/0/0|5|- 0/0/0|0|- 0/0/0|0|- 0/0/0|6|- 0/0/0|1|-
PEM-PRIVATE bare PEM-PRIVATE/bare-terminal-openssh {B64:70}\n{B64:70}\n{B64:70}\n{B64:70}\n{B64:16-40} 0/0/0|5|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|4|- 0/0/0|0|- 0/0/0|6|- 0/0/0|3|-
PEM-PRIVATE bare PEM-PRIVATE/bare-issue-encrypted {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|2|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|1|-
PEM-PRIVATE bare PEM-PRIVATE/bare-log-pkcs8 {B64:64}\n{B64:64}\n{B64:56} 0/0/0|4|- 0/0/0|0|- 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|1|- 0/0/0|6|- 0/0/0|6|-
PEM-PRIVATE assigned PEM-PRIVATE/assigned-python {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-28} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|- 0/0/0|0|- 0/0/0|5|- 0/0/0|4|-
PEM-PRIVATE assigned PEM-PRIVATE/assigned-js {B64:64}\n{B64:64}\n{B64:64}\n{B64:31}= 0/0/0|3|- 0/0/0|0|- 0/0/0|6|- 0/0/0|5|- 0/0/0|3|- 0/0/0|0|- 0/0/0|6|- 0/0/0|1|-
PEM-PRIVATE assigned PEM-PRIVATE/assigned-shell {B64:70}\n{B64:70}\n{B64:70}\n{B64:70}\n{B64:70}\n{B64:10-60} 0/0/0|2|- 0/0/0|0|- 0/0/0|4|- 0/0/0|3|- 0/0/0|2|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE assigned PEM-PRIVATE/assigned-ruby {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|4|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|2|-
PEM-PRIVATE assigned PEM-PRIVATE/assigned-go {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:40-48} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|1|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE-CUT bare PEM-PRIVATE-CUT/bare-screen-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|5|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE-CUT bare PEM-PRIVATE-CUT/bare-log-truncated {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:8-40} 0/0/0|4|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE-CUT bare PEM-PRIVATE-CUT/bare-chat-split {B64:70}\n{B64:70}\n{B64:12-70} 0/0/1|2|- 0/0/0|0|- 0/0/0|6|- 1/0/0|0|- 0/0/0|5|- 1/0/0|0|- 0/0/1|5|- 1/0/0|0|-
PEM-PRIVATE-CUT bare PEM-PRIVATE-CUT/bare-ec-alone {B64:64}\n{B64:10-50} 1/0/0|0|- 0/0/0|0|- 0/0/2|4|- 2/0/0|1|- 1/0/0|0|- 1/0/0|0|- 0/0/2|3|- 2/0/0|0|-
PEM-PRIVATE-CUT bare PEM-PRIVATE-CUT/bare-review-encrypted {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-63} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|4|-
PEM-PRIVATE-CUT assigned PEM-PRIVATE-CUT/assigned-toml {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:5-64} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE-CUT assigned PEM-PRIVATE-CUT/assigned-php {B64:64}\n{B64:64}\n{B64:4-30} 1/0/0|2|- 1/0/0|0|- 0/0/1|5|- 0/0/1|2|- 0/0/0|0|- 0/0/0|0|- 0/0/1|5|- 1/0/0|0|-
PEM-PRIVATE-CUT assigned PEM-PRIVATE-CUT/assigned-swift {B64:70}\n{B64:70}\n{B64:70}\n{B64:20-70} 0/0/0|1|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|6|- 0/0/0|0|-
PEM-PRIVATE-CUT assigned PEM-PRIVATE-CUT/assigned-python {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-50} 0/0/0|5|- 0/0/0|0|- 0/0/0|6|- 0/0/0|4|- 0/0/0|0|- 0/0/0|0|- 0/0/0|6|- 0/0/0|2|-
PEM-PRIVATE-CUT assigned PEM-PRIVATE-CUT/assigned-env {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-48} 0/0/0|6|- 0/0/0|0|- 0/0/0|6|- 0/0/0|4|- 0/0/0|2|- 0/0/0|0|- 0/0/0|6|- 0/0/0|4|-
PII-AADHAAR - PII-AADHAAR/hindi-form {AADHAAR} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/0|1|- 6/0/0|0|- 6/0/0|0|- 4/0/0|2|- 6/0/0|0|-
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/json-ungrouped {CHOICE:2|3|4|5|6|7|8}{DIGITS0:11} 2/0/0|1|- 0/0/0|0|- 0/0/3|3|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|-
PII-ACCOUNT-NO - PII-ACCOUNT-NO/deposit-slip-ocr {DIGITS:9} 5/0/1|0|- 2/0/4|0|- 6/0/0|0|- 3/0/3|0|- 6/0/0|0|- 0/0/6|0|- 6/0/0|0|- 6/0/0|0|-
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/payee-table {CHOICE:1|7|9}{DIGITS0:12-17} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 4/0/2|0|- 6/0/0|0|-
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/interview-transcript {DIGITS:9} 6/0/0|0|- 6/0/0|0|- 5/0/1|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
PII-CARD-4X4 - PII-CARD-4X4/embossed-ocr-space2 {CARD:visa:4-4-4-4:space2} 4/1/1|0|- 0/0/0|6|- 0/0/4|2|- 0/0/0|6|- 2/0/4|0|- 0/0/2|4|- 1/0/4|1|- 0/0/0|6|-
PII-CARD-4X4 - PII-CARD-4X4/sms-hindi-hyphen {CARD:rupay:4-4-4-4:hyphen} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 3/0/0|3|- 5/0/0|1|- 5/0/0|1|- 5/0/0|1|-
PII-CARD-LABELLED - PII-CARD-LABELLED/chat-visa-mixed-sep 4{DIGITS0:3} {DIGITS:4}-{DIGITS:4} {DIGITS:4} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/0|1|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
PII-CARD-PLAIN - PII-CARD-PLAIN/json-payload-visa {CARD:visa} 2/0/0|0|- 1/0/0|1|- 1/0/0|0|- 3/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|-
PII-CARD-PLAIN - PII-CARD-PLAIN/checkout-url-unionpay19 {CARD:unionpay:19} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/0|1|- 6/0/0|0|-
PII-EMAIL - CRED-EMAIL-PASSWORD/paste-dump {CAT:PII-EMAIL}{EMAIL:example.org} 5/0/0|0|- 4/0/0|0|- 5/0/0|0|- 4/0/0|1|- 5/0/0|0|- 4/0/0|0|- 5/0/0|0|- 4/0/0|1|-
PII-EMAIL - CRED-EMAIL-PASSWORD/combo-row {CAT:PII-EMAIL}{EMAIL:CO.UK} 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 5/0/0|0|- 4/0/0|0|- 3/0/0|1|-
PII-EMAIL - CRED-EMAIL-PASSWORD/chat-login {CAT:PII-EMAIL}{EMAIL:io} 4/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 4/0/0|0|- 5/0/0|1|- 5/0/0|0|- 4/0/0|2|-
PII-EMAIL - CRED-EMAIL-PASSWORD/auth-log {CAT:PII-EMAIL}{EMAIL:com.au} 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/0|1|- 4/0/0|2|- 6/0/0|0|- 5/0/0|1|-
PII-EMAIL - PII-EMAIL/prose-1 {EMAIL:com.au} 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 4/0/0|0|- 6/0/0|0|- 4/0/0|2|- 6/0/0|0|- 5/0/0|1|-
PII-EMAIL - PII-EMAIL/csv-1 {EMAIL:IO} 3/0/0|3|- 5/0/0|0|- 3/0/0|3|- 5/0/0|1|- 3/0/0|3|- 5/0/0|1|- 6/0/0|0|- 6/0/0|0|-
PII-IBAN - PII-IBAN/invoice-footer-kw {IBAN:KW} 1/0/0|5|- 0/0/0|6|- 1/0/0|5|- 0/0/0|6|- 1/0/0|5|- 1/0/0|5|- 1/0/0|5|- 1/0/0|5|-
PII-IBAN - PII-IBAN/support-chat-gi {IBAN:GI} 4/0/0|2|- 4/0/0|2|- 3/0/0|3|- 3/0/0|2|- 5/0/0|1|- 5/0/0|1|- 4/0/0|2|- 4/0/0|1|-
PII-IBAN - PII-IBAN/csv-row-no {IBAN:NO:bare} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
PII-IBAN - PII-IBAN/log-line-ru {IBAN:RU:bare} 3/0/0|3|- 0/0/0|6|- 2/0/0|4|- 2/0/0|4|- 3/0/0|3|- 2/0/0|4|- 3/0/0|3|- 3/0/0|3|-
PII-IBAN - PII-IBAN/ocr-letter-de-lu {IBAN:LU} 4/0/0|2|- 4/0/0|2|- 4/0/0|2|- 4/0/0|2|- 4/0/0|2|- 4/0/0|2|- 5/0/0|1|- 4/0/0|2|-
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/details-form {PHONE:IN-PREFIXED:91} 6/0/0|0|- 6/0/0|0|- 5/0/0|1|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/signature 49 {CHOICE:30|40|69|89} {DIGITS:3-4} {DIGITS0:4} 6/0/0|0|- 6/0/0|0|- 3/0/2|1|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/chat-delivery {PHONE:LABEL:cn} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 5/0/1|0|- 3/0/3|0|- 6/0/0|0|- 5/0/0|0|-
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/shipping-label {PHONE:LABEL:cn} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 2/0/1|0|- 6/0/0|0|-
PII-UPI-MOBILE - PII-UPI-MOBILE/deep-link-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 4/0/2|0|- 0/0/6|0|- 3/0/3|0|- 0/0/6|0|-
TOK-ANTHROPIC bare TOK-ANTHROPIC/bare-chat-paste api03-{B64URL:86-93}AA 0/0/0|1|- 0/0/0|2|- 0/0/0|4|- 1/0/0|3|- 0/0/0|1|- 1/0/0|1|- 0/0/0|6|- 0/0/0|4|-
TOK-ANTHROPIC bare TOK-ANTHROPIC/bare-revert-commit {B64URL:40-64} 3/0/0|0|- 1/0/0|1|- 3/0/0|0|- 1/0/0|0|- 1/0/0|0|- 1/0/0|1|- 2/0/0|0|- 1/0/0|0|-
TOK-ANTHROPIC bare TOK-ANTHROPIC/bare-ci-log {CHOICE:api03|admin01}-{B64URL:70-93} 0/0/0|1|- 1/0/0|4|- 0/0/0|1|- 0/0/0|6|- 1/0/0|3|- 0/0/0|4|- 1/0/0|2|- 0/0/0|6|-
TOK-ANTHROPIC bare TOK-ANTHROPIC/bare-fixme-comment api03-{B64URL:80-93}AA 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 1/0/0|1|- 0/0/0|1|- 0/0/0|3|- 0/0/0|4|-
TOK-ANTHROPIC bare TOK-ANTHROPIC/bare-terminal-401 {B64URL:48-72} 2/0/0|1|- 0/0/0|3|- 2/0/0|0|- 1/0/0|3|- 1/0/0|0|- 1/0/0|2|- 2/1/0|1|- 1/0/0|3|-
TOK-ANTHROPIC assigned TOK-ANTHROPIC/assigned-dotenv api03-{B64URL:86-93}AA 0/0/0|4|- 0/0/0|5|- 1/0/0|1|- 0/0/0|6|- 1/0/0|4|- 0/0/0|5|- 0/0/0|3|- 0/0/0|6|-
TOK-ANTHROPIC assigned TOK-ANTHROPIC/assigned-yaml-upstream {B64URL:40-80} 0/0/0|1|- 0/0/0|1|- 1/0/0|0|- 1/0/0|1|- 4/0/0|0|- 2/0/0|1|- 3/0/0|0|- 1/0/0|3|-
TOK-ANTHROPIC assigned TOK-ANTHROPIC/assigned-json-provider {CHOICE:api03|admin01}-{B64URL:60-93} 0/0/0|2|- 1/0/0|5|- 0/0/0|2|- 0/0/0|5|- 0/0/0|2|- 0/0/0|2|- 0/0/0|0|- 0/0/0|4|-
TOK-ANTHROPIC assigned TOK-ANTHROPIC/assigned-python-smoke {B64URL:32-56} 2/0/0|0|- 0/0/0|2|- 2/0/0|0|- 1/0/0|1|- 2/0/0|0|- 1/0/0|1|- 2/0/0|0|- 2/0/0|1|-
TOK-ANTHROPIC assigned TOK-ANTHROPIC/assigned-js-template-literal api03-{B64URL:70-93}AA 0/0/0|4|- 1/0/0|2|- 0/0/0|4|- 1/0/0|4|- 1/0/0|2|- 0/0/0|3|- 0/0/0|4|- 0/0/0|2|-
TOK-AWS-AKID bare TOK-AWS-AKID/bare-remove-commit {UPPER_ALNUM:16} 5/0/0|0|- 4/0/0|1|- 4/0/0|0|- 4/0/0|1|- 5/0/0|0|- 4/0/0|1|- 5/0/0|0|- 3/0/0|2|-
TOK-AWS-AKID bare TOK-AWS-AKID/bare-guardduty-finding {UPPER_ALNUM:16} 4/0/0|1|- 4/0/0|1|- 4/0/0|1|- 3/0/0|0|- 4/0/0|0|- 4/0/0|1|- 4/0/0|1|- 4/0/0|0|-
TOK-AWS-AKID bare TOK-AWS-AKID/bare-markdown-table {UPPER_ALNUM:16} 5/0/0|0|- 5/0/0|1|- 5/0/0|0|- 5/0/0|1|- 5/0/0|0|- 5/0/0|1|- 5/0/0|0|- 5/0/0|0|-
TOK-AWS-AKID bare TOK-AWS-AKID/bare-revoked-comment {UPPER_ALNUM:16} 5/0/0|0|- 4/0/0|1|- 5/0/0|0|- 3/0/0|2|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|-
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-ini-profile {UPPER_ALNUM:16} 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 4/0/1|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|-
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-go-struct {UPPER_ALNUM:16} 6/0/0|0|- 4/0/0|2|- 5/0/0|1|- 5/0/0|0|- 5/0/0|1|- 5/0/0|1|- 4/0/0|1|- 5/0/0|1|-
TOK-BEARER bare TOK-BEARER/bare-chat-401 {G:20-32} 1/0/0|0|- 0/0/0|1|- 2/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 1/0/0|0|-
TOK-BEARER bare TOK-BEARER/bare-proxy-log {HEX:12-16} 6/0/0|0|- 4/0/0|2|- 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
TOK-BEARER bare TOK-BEARER/bare-sdk-issue {B64:24-40}= 3/0/0|0|- 4/0/0|0|- 3/0/1|0|- 0/0/0|3|- 5/0/0|0|- 2/0/0|0|- 4/0/0|0|- 2/0/0|0|-
TOK-BEARER bare TOK-BEARER/bare-commit-debug {NUM:1-999}|{ALNUM:40} 2/0/0|1|- 1/0/0|2|- 3/0/0|0|- 2/0/0|1|- 3/0/0|2|- 4/0/0|1|- 4/0/0|0|- 1/0/0|1|-
TOK-BEARER assigned TOK-BEARER/assigned-python {B64:30-44}= 3/0/0|0|- 3/0/0|1|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|1|- 3/0/0|0|- 3/0/0|1|-
TOK-BEARER assigned TOK-BEARER/assigned-php {NUM:1-999}|{ALNUM:40} 3/0/0|0|- 2/0/0|0|- 2/0/0|1|- 0/0/2|3|- 2/0/0|0|- 3/0/0|0|- 4/0/0|0|- 4/0/0|0|-
TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-commit-drop {ALNUM:36} 1/0/0|0|- 1/0/0|0|- 1/0/0|0|- 1/0/0|0|- 2/0/0|0|- 2/0/0|1|- 2/0/0|0|- 2/0/0|0|-
TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-ci-push-error {ALNUM:36} 4/0/0|0|- 0/0/0|2|- 4/0/0|0|- 1/0/0|1|- 3/0/0|1|- 0/0/0|2|- 4/0/0|0|- 0/0/0|2|-
TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-issue-scan {ALNUM:36-40} 1/0/0|1|- 1/0/0|1|- 3/0/0|0|- 1/0/0|1|- 2/0/0|0|- 0/0/0|1|- 1/0/0|0|- 0/0/0|1|-
TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-code-fixme {ALNUM:36} 2/0/0|1|- 2/0/0|2|- 3/0/0|0|- 4/0/0|1|- 3/0/0|1|- 1/0/0|1|- 3/0/0|1|- 0/0/0|4|-
TOK-GITHUB-CLASSIC assigned TOK-GITHUB-CLASSIC/assigned-dotenv {ALNUM:36} 5/0/0|0|- 3/0/0|1|- 5/0/0|0|- 4/0/0|1|- 5/0/0|0|- 5/0/0|0|- 5/0/0|0|- 5/0/0|1|-
TOK-GITHUB-CLASSIC assigned TOK-GITHUB-CLASSIC/assigned-shell-export {ALNUM:36} 0/0/0|0|- 0/0/0|2|- 1/0/0|0|- 0/0/0|2|- 1/0/0|0|- 1/0/0|1|- 1/0/0|0|- 1/0/0|2|-
TOK-GITHUB-CLASSIC assigned TOK-GITHUB-CLASSIC/assigned-json-job {ALNUM:36} 0/0/0|1|- 2/0/0|0|- 1/0/0|1|- 2/0/0|1|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|-
TOK-GITHUB-CLASSIC assigned TOK-GITHUB-CLASSIC/assigned-python-fallback {ALNUM:36} 2/0/0|0|- 1/0/0|1|- 2/0/0|0|- 1/0/0|0|- 1/0/0|0|- 0/0/0|1|- 0/0/0|0|- 1/0/0|0|-
TOK-GITHUB-FINE bare TOK-GITHUB-FINE/bare-chat-readonly {ALNUM:22}_{ALNUM:59} 1/0/0|3|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 1/0/0|3|- 0/0/0|2|- 1/0/0|5|- 0/0/0|5|-
TOK-GITHUB-FINE bare TOK-GITHUB-FINE/bare-scan-alert {ALNUM:22}_{ALNUM:59} 0/0/0|4|- 0/0/0|5|- 2/0/0|4|- 0/0/0|6|- 2/0/0|1|- 0/0/0|1|- 0/0/0|6|- 0/0/0|6|-
TOK-GITHUB-FINE bare TOK-GITHUB-FINE/bare-mirror-log {ALNUM:22}_{ALNUM:59} 0/0/0|4|- 0/0/0|6|- 1/0/0|0|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|-
TOK-GITHUB-FINE bare TOK-GITHUB-FINE/bare-doc-sentence {ALNUM:20-24}_{ALNUM:55-62} 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|2|- 0/0/0|2|- 0/0/0|6|- 0/0/0|2|-
TOK-GITHUB-FINE bare TOK-GITHUB-FINE/bare-js-comment {ALNUM:22}_{ALNUM:59} 1/0/0|1|- 0/0/0|3|- 3/0/0|0|- 1/0/0|3|- 1/0/0|1|- 0/0/0|2|- 2/0/0|0|- 1/0/0|3|-
TOK-GITHUB-FINE assigned TOK-GITHUB-FINE/assigned-terraform-default {ALNUM:22}_{ALNUM:59} 1/0/0|2|- 1/0/0|2|- 1/0/0|1|- 0/0/0|1|- 1/0/0|2|- 1/0/0|1|- 0/0/0|0|- 0/0/0|2|-
TOK-GITHUB-FINE assigned TOK-GITHUB-FINE/assigned-k8s-stringdata {ALNUM:22}_{ALNUM:59} 0/0/0|1|- 0/0/0|1|- 0/0/0|0|- 0/0/0|3|- 0/0/0|0|- 0/0/0|2|- 0/0/0|0|- 0/0/0|1|-
TOK-GITHUB-FINE assigned TOK-GITHUB-FINE/assigned-go-short-var {ALNUM:22}_{ALNUM:59} 0/0/0|1|- 1/0/0|1|- 1/0/0|0|- 1/0/0|4|- 1/0/0|1|- 1/0/0|2|- 0/0/0|0|- 1/0/0|2|-
TOK-GITHUB-FINE assigned TOK-GITHUB-FINE/assigned-rails-config {ALNUM:20-24}_{ALNUM:55-62} 0/0/0|2|- 0/0/0|4|- 0/0/0|2|- 0/0/0|4|- 1/0/0|2|- 0/0/0|2|- 1/0/0|2|- 1/0/0|3|-
TOK-GITHUB-FINE assigned TOK-GITHUB-FINE/assigned-toml-dotted {ALNUM:22}_{ALNUM:59} 1/0/0|2|- 0/0/0|6|- 2/0/0|2|- 1/0/0|2|- 1/0/0|1|- 0/0/0|5|- 2/0/0|2|- 0/0/0|3|-
TOK-GITLAB bare TOK-GITLAB/bare-revert-commit {ALNUM:20} 4/0/0|0|- 2/0/1|1|- 5/0/0|0|- 5/0/0|1|- 4/0/0|0|- 2/0/0|1|- 3/0/0|1|- 1/0/0|1|-
TOK-GITLAB bare TOK-GITLAB/bare-runner-trace {B64URL:20-24} 3/0/0|0|- 3/0/0|1|- 5/0/0|0|- 2/0/0|1|- 4/0/0|1|- 1/0/0|0|- 3/0/0|1|- 3/0/0|0|-
TOK-GITLAB bare TOK-GITLAB/bare-issue-repro {B64URL:20} 2/0/0|1|- 1/0/0|2|- 3/0/0|1|- 1/0/0|1|- 2/0/0|1|- 1/0/0|2|- 3/0/0|1|- 1/0/0|0|-
TOK-GITLAB assigned TOK-GITLAB/assigned-shell-export {B64URL:20} 3/0/0|0|- 4/0/0|0|- 2/0/0|0|- 4/0/0|0|- 3/0/1|0|- 3/0/1|0|- 4/0/0|0|- 3/0/0|0|-
TOK-GITLAB assigned TOK-GITLAB/assigned-ci-yaml {B64URL:20-24} 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 2/0/1|0|- 4/0/0|0|- 3/0/0|0|-
TOK-GITLAB assigned TOK-GITLAB/assigned-json-config {B64URL:20} 5/0/0|0|- 3/0/0|0|- 3/0/0|0|- 5/0/0|0|- 1/0/0|1|- 0/0/0|0|- 0/0/0|0|- 0/0/0|0|-
TOK-GITLAB assigned TOK-GITLAB/assigned-toml-upstream {B64URL:20-26} 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 4/0/0|0|- 3/0/0|0|- 3/0/1|0|- 4/0/0|0|- 4/0/0|0|-
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-chat-demo-repo {B64URL:35} 1/0/0|2|- 1/0/0|0|- 4/0/0|0|- 1/0/0|3|- 1/0/0|3|- 0/0/1|4|- 2/0/0|1|- 0/0/1|5|-
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-geocode-error {B64URL:35} 4/0/0|0|- 0/0/0|1|- 4/0/0|0|- 0/0/0|1|- 2/0/0|0|- 0/0/0|0|- 3/0/0|0|- 1/0/0|4|-
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-issue-staging {B64URL:33-39} 1/0/0|4|- 0/0/0|5|- 1/0/0|3|- 1/0/0|5|- 0/0/1|5|- 0/0/0|5|- 0/0/3|3|- 0/0/0|6|-
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-commit-move {B64URL:35} 5/0/0|1|- 5/0/0|1|- 3/0/0|0|- 6/0/0|0|- 5/0/0|0|- 4/0/0|1|- 5/0/0|0|- 4/0/0|1|-
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-js-comment {B64URL:35} 2/0/0|0|- 1/0/0|3|- 2/0/0|0|- 2/0/0|2|- 3/0/0|1|- 3/0/0|3|- 2/0/0|0|- 2/0/0|4|-
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-dotenv-vite {B64URL:33-39} 2/0/0|0|- 1/0/0|0|- 0/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 2/0/0|0|- 3/0/0|0|-
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-configmap-yaml {B64URL:35} 2/0/0|1|- 3/0/0|1|- 3/0/0|0|- 2/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|-
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-gcloud-print {B64URL:150-220} 0/0/0|0|- 0/0/0|3|- 0/0/0|2|- 0/0/0|4|- 0/0/0|1|- 0/0/0|2|- 0/0/0|2|- 0/0/0|4|-
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-chat-playground {B64URL:120-180} 0/0/0|5|- 0/0/0|4|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|-
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-log-refresh {B64URL:180-240} 0/0/0|5|- 0/0/0|6|- 0/0/0|5|- 0/0/0|6|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|6|-
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-commit-sheets {B64URL:60-110} 1/0/0|0|- 0/0/0|2|- 1/0/0|0|- 0/0/0|2|- 0/0/0|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|2|-
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-comment-fixme {B64URL:140-200} 0/0/0|1|- 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 0/0/0|0|- 0/0/0|1|- 0/0/0|4|- 0/0/0|2|-
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-shell-export {B64URL:160-230} 0/0/0|3|- 0/0/0|5|- 0/0/0|5|- 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|-
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-python-cache {B64URL:120-180} 0/0/0|3|- 0/0/0|1|- 0/0/0|6|- 0/0/0|5|- 0/0/0|0|- 0/0/0|0|- 0/0/0|4|- 0/0/0|5|-
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-json-cache {B64URL:150-210} 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|6|- 0/0/0|5|- 0/0/0|5|- 0/0/0|6|- 0/0/0|5|-
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-yaml-session {B64URL:70-120} 1/0/0|0|- 0/0/0|4|- 1/0/0|0|- 0/0/0|4|- 1/0/0|0|- 1/0/0|1|- 1/0/0|1|- 1/0/0|2|-
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-go-short-decl {B64URL:180-250} 0/0/0|3|- 0/0/0|3|- 0/0/0|5|- 0/0/0|2|- 0/0/0|3|- 0/0/0|0|- 0/0/0|5|- 0/0/0|4|-
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-desktop-client {B64URL:28} 4/0/0|0|- 2/0/0|2|- 4/0/0|0|- 3/0/0|1|- 2/0/0|0|- 3/0/0|2|- 3/0/0|0|- 3/0/0|0|-
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-commit-revert {B64URL:24-32} 3/0/0|0|- 3/0/0|0|- 4/0/0|0|- 1/0/0|1|- 2/0/0|0|- 4/0/0|0|- 3/0/0|0|- 2/0/0|0|-
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-issue-scanning {B64URL:28} 1/0/0|1|- 1/0/0|2|- 1/0/0|3|- 0/0/0|1|- 2/0/0|1|- 0/0/0|3|- 4/0/0|0|- 0/0/0|2|-
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-ci-warning {B64URL:28} 2/0/0|1|- 1/0/0|1|- 3/0/0|1|- 4/0/0|2|- 4/0/0|0|- 2/0/0|1|- 3/0/0|0|- 1/0/0|1|-
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-german {B64URL:20-28} 5/0/0|0|- 2/0/0|0|- 4/0/0|0|- 3/0/0|1|- 3/0/0|0|- 1/0/0|0|- 5/0/0|0|- 1/0/0|0|-
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-dotenv-client {B64URL:28} 1/0/0|0|- 1/0/0|0|- 1/0/0|0|- 0/0/0|3|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|- 1/0/0|0|-
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-json-client-file {B64URL:28} 3/0/0|0|- 1/0/0|0|- 2/0/0|0|- 1/0/0|1|- 3/0/0|0|- 2/0/0|1|- 1/0/0|0|- 2/0/0|1|-
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-python-tuple {B64URL:26-30} 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 2/0/1|2|- 3/0/0|1|- 2/0/0|0|- 4/0/0|0|- 3/0/0|1|-
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-js-object {B64URL:24-32} 4/0/0|0|- 1/0/0|2|- 5/0/0|0|- 3/0/0|1|- 5/0/0|0|- 4/0/0|0|- 5/0/0|0|- 4/0/1|0|-
TOK-GROQ bare TOK-GROQ/bare-chat-ratelimit {ALNUM:52} 0/0/0|3|- 0/0/0|4|- 1/0/0|1|- 0/0/0|0|- 0/0/0|1|- 0/0/0|3|- 0/0/0|0|- 0/0/0|3|-
TOK-GROQ bare TOK-GROQ/bare-issue-public {ALNUM:48-56} 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 1/0/0|3|- 0/0/0|3|- 0/0/0|5|- 1/0/0|4|- 1/0/0|4|-
TOK-GROQ bare TOK-GROQ/bare-ci-scanning {ALNUM:52} 0/0/0|1|- 0/0/0|1|- 1/0/0|0|- 0/0/0|6|- 0/0/0|0|- 0/0/0|1|- 0/0/0|2|- 0/0/0|6|-
TOK-GROQ bare TOK-GROQ/bare-comment-revoked {ALNUM:40-56} 2/0/0|1|- 2/0/0|2|- 4/0/0|0|- 2/0/0|2|- 2/0/0|0|- 1/0/0|1|- 4/0/0|1|- 1/0/0|2|-
TOK-GROQ bare TOK-GROQ/bare-commit-revert {ALNUM:52} 0/0/0|0|- 1/0/0|3|- 1/0/0|1|- 1/0/0|1|- 1/0/0|0|- 0/0/0|2|- 1/0/0|0|- 1/0/0|0|-
TOK-GROQ assigned TOK-GROQ/assigned-env-upstream {ALNUM:52} 1/0/0|0|- 2/0/0|0|- 1/0/0|0|- 1/0/0|1|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|- 3/0/0|1|-
TOK-GROQ assigned TOK-GROQ/assigned-python-dict {ALNUM:48-56} 1/0/0|0|- 1/0/0|1|- 1/0/0|0|- 1/0/0|0|- 0/0/0|0|- 1/0/0|1|- 1/0/0|0|- 1/0/0|1|-
TOK-GROQ assigned TOK-GROQ/assigned-js-config {ALNUM:52} 0/0/0|2|- 1/0/0|2|- 2/0/1|0|- 0/0/0|6|- 2/0/0|2|- 2/0/0|3|- 2/0/0|0|- 1/0/0|5|-
TOK-GROQ assigned TOK-GROQ/assigned-toml-inline {ALNUM:44-56} 1/0/0|2|- 2/0/0|2|- 2/0/0|1|- 1/0/0|1|- 3/0/0|2|- 1/0/0|1|- 1/0/0|2|- 1/0/0|2|-
TOK-GROQ assigned TOK-GROQ/assigned-go-client {ALNUM:40-56} 1/0/2|0|- 0/0/1|3|- 4/0/0|0|- 2/0/2|1|- 4/0/0|0|- 1/0/0|2|- 4/0/0|0|- 2/0/0|1|-
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-chat-scope {ALNUM:34} 3/0/0|0|- 3/0/0|1|- 3/0/0|0|- 3/0/0|1|- 4/0/0|0|- 3/0/0|1|- 4/0/0|0|- 0/0/0|0|-
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-handout {ALNUM:30-37} 1/0/0|0|- 1/0/0|2|- 2/0/0|0|- 2/0/0|2|- 1/0/0|0|- 2/0/0|1|- 1/0/0|0|- 1/0/0|2|-
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-commit-dockerfile {ALNUM:34} 3/0/0|1|- 3/0/0|1|- 3/0/0|0|- 3/0/0|1|- 3/0/0|1|- 2/0/0|0|- 3/0/0|1|- 3/0/0|1|-
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-comment-login {ALNUM:34-40} 1/0/1|1|- 1/0/0|5|- 3/0/0|0|- 0/0/1|2|- 4/0/0|0|- 1/0/0|1|- 2/0/0|0|- 1/0/0|1|-
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-space-log {ALNUM:34} 2/0/0|0|- 1/0/0|1|- 3/0/0|0|- 2/0/0|1|- 4/0/0|0|- 0/0/0|1|- 4/0/0|0|- 0/0/0|1|-
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-python-environ {ALNUM:30-37} 4/0/0|0|- 4/0/0|1|- 4/0/0|0|- 5/0/0|0|- 4/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|1|-
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-json-config {ALNUM:34} 1/0/0|2|- 1/0/0|2|- 1/0/0|2|- 0/0/0|3|- 0/0/0|1|- 2/0/0|0|- 2/0/0|0|- 1/0/0|2|-
TOK-JWT bare TOK-JWT/bare-chat-verify {JWT} 0/0/0|4|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|4|- 0/0/0|4|-
TOK-JWT bare TOK-JWT/bare-gateway-log {JWT} 0/0/0|4|- 0/0/0|4|- 0/0/0|1|- 0/0/0|2|- 0/0/0|4|- 0/0/0|5|- 0/0/0|1|- 0/0/0|1|-
TOK-JWT bare TOK-JWT/bare-magic-link {JWT} 0/0/0|3|- 0/0/0|4|- 0/0/0|2|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 0/0/0|1|- 0/0/0|0|-
TOK-JWT bare TOK-JWT/bare-terminal-print {JWT} 0/0/0|5|- 0/0/0|4|- 0/0/0|3|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|4|- 0/0/0|4|-
TOK-JWT bare TOK-JWT/bare-code-comment {JWT} 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|3|- 0/0/0|4|-
TOK-JWT assigned TOK-JWT/assigned-shell-export {JWT} 0/0/0|5|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|4|- 0/0/0|5|- 0/0/0|5|-
TOK-JWT assigned TOK-JWT/assigned-yaml {JWT} 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|5|- 0/0/0|4|- 0/0/0|6|- 0/0/0|6|-
TOK-JWT assigned TOK-JWT/assigned-json {JWT} 0/0/0|5|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 1/0/0|4|- 0/0/0|5|- 1/0/0|5|- 0/0/0|4|-
TOK-JWT assigned TOK-JWT/assigned-python {JWT} 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 0/0/0|2|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|-
TOK-JWT assigned TOK-JWT/assigned-typescript {JWT} 0/0/0|5|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 0/0/0|2|- 0/0/0|2|-
TOK-NPM bare TOK-NPM/bare-chat-gist {ALNUM:36} 2/0/0|2|- 1/0/0|3|- 3/0/0|2|- 0/0/0|3|- 2/0/0|1|- 2/0/0|1|- 0/0/0|6|- 0/0/0|4|-
TOK-NPM bare TOK-NPM/bare-actions-log {ALNUM:36} 1/0/2|1|- 0/0/0|6|- 0/0/4|2|- 0/0/1|5|- 1/0/2|3|- 0/0/1|5|- 0/0/4|1|- 0/0/2|4|-
TOK-NPM bare TOK-NPM/bare-issue-tarball {ALNUM:34-40} 0/0/0|2|- 1/0/0|2|- 0/0/0|0|- 0/0/0|0|- 0/0/0|1|- 0/0/0|2|- 1/1/0|0|- 0/0/0|2|-
TOK-NPM bare TOK-NPM/bare-docs-granular {ALNUM:36} 1/0/0|2|- 0/0/0|2|- 3/0/0|1|- 1/0/0|1|- 1/0/0|3|- 0/0/0|0|- 1/0/0|2|- 0/0/0|3|-
TOK-NPM assigned TOK-NPM/assigned-ruby-constant {ALNUM:36} 3/0/0|0|- 3/0/0|0|- 0/0/4|2|- 1/0/2|3|- 4/0/0|0|- 3/0/0|2|- 3/0/1|1|- 3/0/1|1|-
TOK-NPM assigned TOK-NPM/assigned-json-settings {ALNUM:34-40} 2/0/0|2|- 2/0/0|2|- 2/0/0|0|- 1/0/0|1|- 0/0/0|0|- 0/0/0|2|- 1/0/0|0|- 1/0/0|3|-
TOK-NPM assigned TOK-NPM/assigned-php-variable {ALNUM:36} 1/0/0|2|- 2/0/0|2|- 5/0/0|0|- 3/0/0|3|- 3/0/0|0|- 2/0/0|0|- 4/0/0|1|- 2/0/0|2|-
TOK-OPENAI bare TOK-OPENAI/bare-chat-pasted {B64URL:120-160} 0/0/0|4|- 0/0/0|5|- 0/0/0|6|- 0/0/0|5|- 0/0/0|3|- 0/0/0|3|- 0/0/0|6|- 0/0/0|4|-
TOK-OPENAI bare TOK-OPENAI/bare-commit-headers {B64URL:48-64} 0/0/0|1|- 0/0/0|3|- 0/0/0|3|- 0/0/0|3|- 1/0/0|0|- 0/0/0|1|- 1/0/0|0|- 0/0/0|2|-
TOK-OPENAI bare TOK-OPENAI/bare-py-comment {ALNUM:48} 2/0/0|0|- 1/0/0|2|- 2/0/0|0|- 2/0/0|2|- 2/0/0|0|- 2/0/0|1|- 2/0/0|0|- 2/0/0|0|-
TOK-OPENAI bare TOK-OPENAI/bare-forum-question {B64URL:150-164} 1/0/0|2|- 0/0/0|3|- 0/0/0|6|- 0/0/0|4|- 0/0/0|2|- 0/0/0|0|- 0/0/0|6|- 0/0/0|6|-
TOK-OPENAI assigned TOK-OPENAI/assigned-js-template-literal {B64URL:120-160} 0/0/0|4|- 0/0/0|4|- 0/0/0|5|- 0/0/0|6|- 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|-
TOK-OPENAI assigned TOK-OPENAI/assigned-rust-typed {ALNUM:48} 3/0/0|0|- 3/0/0|0|- 2/0/0|0|- 2/0/0|1|- 1/0/0|0|- 1/0/0|1|- 1/0/0|1|- 3/0/0|0|-
TOK-OPENAI assigned TOK-OPENAI/assigned-powershell-env {B64URL:48-64} 1/0/0|0|- 1/0/0|1|- 1/0/0|0|- 1/0/0|1|- 0/0/0|0|- 1/0/0|2|- 1/0/0|0|- 1/0/0|2|-
TOK-OPENAI assigned TOK-OPENAI/assigned-compose-list {B64URL:48-64} 2/0/0|0|- 0/0/0|4|- 2/0/0|0|- 1/0/0|4|- 1/0/0|0|- 1/0/0|3|- 1/0/0|0|- 0/0/0|2|-
TOK-OPENAI assigned TOK-OPENAI/assigned-python-dict {B64URL:120-160} 0/0/0|4|- 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 0/0/0|2|- 0/0/0|1|- 0/0/0|5|- 0/0/0|4|-
TOK-PYPI bare TOK-PYPI/bare-chat {B64URL:160-210} 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|6|- 0/0/0|5|- 0/0/0|4|- 0/0/0|6|- 0/0/0|6|-
TOK-PYPI bare TOK-PYPI/bare-twine-cli {B64URL:150-200} 0/0/0|3|- 0/0/0|6|- 0/0/0|6|- 0/0/0|4|- 0/0/0|5|- 0/0/0|4|- 0/0/0|6|- 0/0/0|5|-
TOK-PYPI bare TOK-PYPI/bare-commit {B64URL:170-220} 0/0/0|4|- 0/0/0|5|- 0/0/0|6|- 0/0/0|6|- 0/0/0|4|- 0/0/0|4|- 0/0/0|6|- 0/0/0|5|-
TOK-PYPI bare TOK-PYPI/bare-ci-log {B64URL:150-190} 0/0/0|4|- 0/0/0|6|- 0/0/0|6|- 0/0/0|5|- 0/0/0|4|- 0/0/0|2|- 0/0/0|5|- 0/0/0|4|-
TOK-PYPI bare TOK-PYPI/bare-issue {B64URL:160-200} 0/0/0|3|- 0/0/0|4|- 0/0/0|4|- 0/0/0|5|- 0/0/0|2|- 0/0/0|2|- 0/0/0|5|- 0/0/0|5|-
TOK-PYPI assigned TOK-PYPI/assigned-dotenv {B64URL:170-210} 0/0/0|2|- 0/0/0|2|- 0/0/0|5|- 0/0/0|6|- 0/0/0|2|- 0/0/0|1|- 0/0/0|6|- 0/0/0|4|-
TOK-PYPI assigned TOK-PYPI/assigned-yaml {B64URL:150-200} 0/0/0|2|- 0/0/0|4|- 0/0/0|1|- 0/0/0|1|- 0/0/0|1|- 0/0/0|2|- 0/0/0|3|- 0/0/0|2|-
TOK-PYPI assigned TOK-PYPI/assigned-python-args {B64URL:160-220} 0/0/0|3|- 0/0/0|3|- 0/0/0|4|- 0/0/0|5|- 0/0/0|1|- 0/0/0|2|- 0/0/0|5|- 0/0/0|4|-
TOK-PYPI assigned TOK-PYPI/assigned-json {B64URL:150-200} 0/0/0|2|- 0/0/0|5|- 0/0/0|5|- 0/0/0|5|- 0/0/0|3|- 0/0/0|2|- 1/0/0|4|- 0/0/0|6|-
TOK-PYPI assigned TOK-PYPI/assigned-toml {B64URL:150-210} 0/0/0|2|- 0/0/0|3|- 1/0/0|3|- 0/0/0|5|- 1/0/0|1|- 0/0/0|2|- 0/0/0|4|- 0/0/0|4|-
TOK-SENDGRID bare TOK-SENDGRID/bare-chat {B64URL:22}.{B64URL:43} 3/0/0|0|- 0/0/0|1|- 3/0/0|0|- 0/0/0|3|- 2/0/0|0|- 0/0/0|1|- 1/0/0|0|- 2/0/0|0|-
TOK-SENDGRID bare TOK-SENDGRID/bare-app-log {B64URL:22}.{B64URL:43} 1/0/0|2|- 0/0/0|4|- 1/0/0|1|- 0/0/0|6|- 1/0/0|2|- 0/0/0|1|- 0/0/0|6|- 1/0/0|4|-
TOK-SENDGRID bare TOK-SENDGRID/bare-commit {B64URL:18-24}.{B64URL:38-46} 3/0/0|0|- 0/0/0|5|- 1/0/0|0|- 1/0/0|4|- 3/0/0|1|- 1/0/0|5|- 3/0/0|0|- 1/0/0|5|-
TOK-SENDGRID bare TOK-SENDGRID/bare-docs {B64URL:22}.{B64URL:43} 1/0/0|3|- 0/0/0|2|- 0/0/0|0|- 0/0/0|3|- 0/0/0|0|- 0/0/0|2|- 2/0/0|0|- 0/0/0|6|-
TOK-SENDGRID bare TOK-SENDGRID/bare-issue-quote {B64URL:22}.{B64URL:43} 2/0/0|2|- 1/0/0|2|- 1/0/0|5|- 1/0/0|3|- 2/0/0|1|- 0/0/0|4|- 3/0/0|1|- 0/0/0|4|-
TOK-SENDGRID assigned TOK-SENDGRID/assigned-dotenv {B64URL:22}.{B64URL:43} 1/0/0|0|- 1/0/0|1|- 0/0/0|0|- 0/0/0|0|- 1/0/0|0|- 1/0/0|0|- 1/0/0|0|- 0/0/0|1|-
TOK-SENDGRID assigned TOK-SENDGRID/assigned-python-dict {B64URL:22}.{B64URL:43} 3/0/0|1|- 1/0/0|2|- 2/0/0|1|- 0/0/0|6|- 0/0/0|0|- 1/0/0|1|- 0/0/0|1|- 0/0/0|2|-
TOK-SENDGRID assigned TOK-SENDGRID/assigned-yaml {B64URL:18-24}.{B64URL:38-46} 2/0/0|0|- 3/0/0|1|- 4/0/0|0|- 3/0/0|1|- 1/0/0|0|- 0/0/0|1|- 1/0/0|0|- 0/0/0|0|-
TOK-SENDGRID assigned TOK-SENDGRID/assigned-js-const {B64URL:22}.{B64URL:43} 3/0/0|0|- 2/0/0|0|- 3/0/0|0|- 4/0/0|1|- 2/0/0|0|- 1/0/0|1|- 2/0/0|0|- 1/0/0|1|-
TOK-SENDGRID assigned TOK-SENDGRID/assigned-php {B64URL:22}.{B64URL:43} 2/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|2|- 3/0/0|0|- 3/0/0|2|- 3/0/0|0|- 3/0/0|1|-
TOK-SLACK bare TOK-SLACK/bare-chat-pasted {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 2/0/0|2|- 0/0/0|4|- 5/0/0|0|- 1/0/0|1|- 4/0/0|0|- 2/0/0|3|- 5/0/0|0|- 1/0/0|2|-
TOK-SLACK bare TOK-SLACK/bare-notifier-log {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 5/0/0|1|- 3/0/1|2|- 1/0/0|2|- 1/0/0|5|- 6/0/0|0|- 4/0/2|0|- 0/0/0|6|- 0/0/1|4|-
TOK-SLACK bare TOK-SLACK/bare-commit-logging {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 3/0/0|0|- 2/0/1|0|- 3/0/0|0|- 4/0/0|0|- 3/0/0|0|- 3/0/1|0|- 4/0/0|0|- 3/0/1|0|-
TOK-SLACK bare TOK-SLACK/bare-issue-export {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 4/0/0|1|- 3/0/0|2|- 1/0/0|5|- 1/0/0|3|- 4/0/0|2|- 4/0/0|2|- 0/0/0|6|- 1/0/0|4|-
TOK-SLACK bare TOK-SLACK/bare-terminal-notify {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 4/0/0|0|- 4/0/0|1|- 6/0/0|0|- 5/0/0|1|- 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 3/0/0|1|-
TOK-SLACK assigned TOK-SLACK/assigned-toml-bot {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 6/0/0|0|- 5/0/0|0|- 6/0/0|0|- 4/0/0|1|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|- 6/0/0|0|-
TOK-SLACK assigned TOK-SLACK/assigned-ruby-constant {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 5/0/0|1|- 4/0/0|1|- 3/0/0|3|- 4/0/1|1|- 6/0/0|0|- 4/0/1|1|- 5/0/0|1|- 4/0/0|2|-
TOK-SLACK assigned TOK-SLACK/assigned-go-short-decl {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 4/0/0|1|- 2/0/0|3|- 0/0/0|4|- 0/0/0|3|- 5/0/0|0|- 2/0/0|4|- 0/0/0|4|- 5/0/0|1|-
TOK-SLACK assigned TOK-SLACK/assigned-compose-env {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 5/0/0|0|- 4/0/0|2|- 5/0/0|0|- 3/0/0|2|- 2/0/0|1|- 1/0/0|1|- 2/0/0|0|- 2/0/0|1|-
TOK-SLACK assigned TOK-SLACK/assigned-python-dict {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 4/0/2|0|- 2/0/3|1|- 1/0/0|5|- 1/0/1|3|- 5/0/0|0|- 2/0/1|2|- 0/0/0|6|- 0/0/1|5|-
TOK-STRIPE bare TOK-STRIPE/bare-chat-pasted {ALNUM:24-32} 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 3/0/0|0|- 4/0/0|0|- 0/0/0|0|- 5/0/0|0|- 3/0/1|0|-
TOK-STRIPE bare TOK-STRIPE/bare-commit-fixtures {ALNUM:24} 3/0/0|0|- 0/0/0|2|- 2/0/0|0|- 3/0/0|1|- 2/0/1|1|- 2/0/0|2|- 3/0/0|0|- 1/0/1|2|-
TOK-STRIPE bare TOK-STRIPE/bare-ci-401 {ALNUM:24-40} 3/0/0|0|- 1/0/0|2|- 3/0/0|0|- 1/0/0|2|- 3/0/1|0|- 0/0/1|1|- 3/0/0|0|- 0/0/0|3|-
TOK-STRIPE bare TOK-STRIPE/bare-comment-fixme {ALNUM:99} 0/0/0|4|- 0/0/0|4|- 1/0/0|2|- 0/0/0|5|- 0/0/0|3|- 0/0/0|3|- 0/0/0|5|- 0/0/0|6|-
TOK-STRIPE bare TOK-STRIPE/bare-support-mail {ALNUM:24-34} 1/0/0|1|- 1/0/0|3|- 2/0/0|0|- 1/0/0|2|- 2/0/0|1|- 0/0/0|2|- 4/0/0|0|- 0/0/0|1|-
TOK-STRIPE assigned TOK-STRIPE/assigned-shell-export {ALNUM:24-34} 2/0/0|1|- 0/0/2|4|- 4/0/0|1|- 1/0/1|4|- 3/0/1|0|- 2/0/0|1|- 5/0/0|0|- 2/0/0|2|-
TOK-STRIPE assigned TOK-STRIPE/assigned-yaml-restricted {ALNUM:24-40} 3/0/0|0|- 2/0/0|1|- 3/0/0|0|- 3/0/0|0|- 1/0/1|3|- 1/0/0|1|- 1/0/1|0|- 1/0/0|1|-
TOK-STRIPE assigned TOK-STRIPE/assigned-json-upstream {ALNUM:90-107} 0/0/0|0|- 0/0/0|1|- 0/0/0|2|- 0/0/0|3|- 0/0/0|1|- 1/0/0|1|- 0/0/0|2|- 0/0/0|2|-
TOK-STRIPE assigned TOK-STRIPE/assigned-js-client {ALNUM:24-99} 0/0/0|0|- 2/0/0|2|- 0/0/0|0|- 1/0/0|2|- 2/0/0|0|- 1/0/0|2|- 1/0/0|1|- 1/0/0|2|-
TOK-STRIPE assigned TOK-STRIPE/assigned-python-fallback {ALNUM:24-34} 3/0/0|1|- 2/0/0|2|- 6/0/0|0|- 2/0/0|2|- 5/0/1|0|- 1/0/1|1|- 3/0/3|0|- 2/0/1|1|-
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-curl-getme {DIGITS:9-10}:{B64URL:35} 4/0/0|0|- 3/0/0|2|- 5/0/0|0|- 1/0/0|3|- 6/0/0|0|- 3/0/0|0|- 3/0/0|0|- 2/0/0|1|-
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-chat-file-link {DIGITS:8-10}:{B64URL:35} 0/0/0|2|- 0/0/0|1|- 0/0/0|0|- 0/0/0|1|- 0/0/0|2|- 0/0/0|2|- 1/0/0|5|- 0/0/0|3|-
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-httpx-log {DIGITS:10}:{B64URL:35} 2/0/0|3|- 0/0/0|4|- 3/0/0|1|- 0/0/0|6|- 3/0/0|0|- 0/0/0|2|- 1/0/0|5|- 0/0/0|4|-
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-docs-getupdates {DIGITS:6-9}:{B64URL:35} 1/0/0|2|- 0/0/0|0|- 1/0/0|2|- 0/0/0|1|- 2/0/0|2|- 0/0/0|0|- 1/0/0|4|- 0/0/0|0|-
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-comment-setwebhook {DIGITS:10-12}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 2/0/0|0|- 0/0/0|6|- 2/0/0|3|- 1/0/0|1|- 2/0/0|1|- 0/0/0|2|- 0/0/0|4|- 1/0/0|2|-
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-dotenv-url {DIGITS:10}:{B64URL:35} 2/0/0|0|- 1/0/0|0|- 3/0/0|0|- 2/0/0|3|- 2/0/0|0|- 0/0/0|1|- 2/0/0|0|- 1/0/0|1|-
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-python-requests {DIGITS:8-10}:{B64URL:35} 0/0/0|0|- 1/0/0|1|- 0/0/0|0|- 0/0/0|1|- 1/0/0|0|- 0/0/0|0|- 3/0/0|0|- 0/0/0|0|-
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-toml-endpoint {DIGITS:9-10}:{B64URL:35} 3/0/0|0|- 2/0/0|2|- 2/0/0|0|- 2/0/0|1|- 4/0/0|0|- 0/0/0|2|- 4/0/0|0|- 0/0/0|1|-
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-ruby-frozen {DIGITS:8-9}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 3/0/0|0|- 4/0/0|1|- 4/0/0|1|- 2/0/0|2|- 4/0/0|1|- 2/0/0|2|- 3/0/0|0|- 3/0/0|2|-
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-js-template {DIGITS:10}:{B64URL:35} 3/0/0|1|- 2/0/0|1|- 3/0/0|1|- 3/0/0|1|- 4/0/0|1|- 3/0/0|1|- 5/0/0|0|- 2/0/0|1|-
TOK-VAULT bare TOK-VAULT/bare-support-ticket {ALNUM:24} 2/0/0|1|- 3/0/0|1|- 2/0/0|1|- 0/0/0|1|- 4/0/0|1|- 0/0/0|1|- 3/0/0|0|- 1/0/0|1|-
TOK-VAULT bare TOK-VAULT/bare-chat-batch {B64URL:130-170} 0/0/0|2|- 0/0/0|0|- 0/0/0|6|- 0/0/0|5|- 0/0/0|1|- 0/0/0|2|- 0/0/0|4|- 0/0/0|4|-
TOK-VAULT bare TOK-VAULT/bare-agent-log {B64URL:90-100} 1/0/0|3|- 0/0/0|5|- 0/0/0|6|- 0/0/0|5|- 1/0/0|4|- 0/0/0|4|- 0/0/0|6|- 0/0/0|5|-
TOK-VAULT bare TOK-VAULT/bare-ci-report {B64URL:120-160} 0/0/0|4|- 0/0/0|2|- 0/0/0|5|- 0/0/0|4|- 1/0/0|2|- 0/0/0|2|- 0/0/0|5|- 0/0/0|5|-
TOK-VAULT assigned TOK-VAULT/assigned-hcl-locals {B64URL:90-100} 1/0/0|1|- 1/0/0|1|- 0/0/0|1|- 0/0/0|3|- 0/0/0|0|- 0/0/0|1|- 0/0/0|0|- 0/0/0|4|-
TOK-VAULT assigned TOK-VAULT/assigned-json {B64URL:130-170} 1/0/0|1|- 1/0/0|1|- 0/0/0|6|- 0/0/0|5|- 0/0/0|1|- 0/0/0|2|- 0/0/0|6|- 0/0/0|3|-
TOK-VAULT assigned TOK-VAULT/assigned-python-environ {B64URL:90-100} 0/0/0|2|- 0/0/0|3|- 2/0/0|2|- 0/0/0|5|- 0/0/0|0|- 0/0/0|0|- 0/0/0|5|- 0/0/0|6|-
TOK-VAULT assigned TOK-VAULT/assigned-go-const {B64URL:130-170} 0/0/0|5|- 0/0/0|4|- 0/0/0|1|- 0/0/0|6|- 0/0/0|3|- 0/0/0|2|- 0/0/0|3|- 0/0/0|5|-
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-chat {B64URL:68} 0/0/0|1|- 1/0/0|3|- 0/0/0|6|- 0/0/0|3|- 0/0/0|0|- 0/0/0|1|- 1/0/0|5|- 0/0/0|6|-
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-commit {B64URL:68} 0/0/0|2|- 0/0/0|2|- 0/0/0|4|- 0/0/0|6|- 0/0/0|2|- 0/0/0|3|- 0/0/0|6|- 0/0/0|5|-
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-ci-log {B64URL:68} 2/0/0|1|- 1/0/0|0|- 1/0/0|2|- 0/0/0|6|- 2/0/0|0|- 1/0/0|2|- 0/0/0|6|- 0/0/0|4|-
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-docs-github {B64URL:68} 0/0/0|4|- 0/0/0|4|- 0/0/0|4|- 0/0/0|3|- 0/0/0|1|- 0/0/0|1|- 0/0/0|3|- 0/0/0|4|-
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-issue {B64URL:68} 0/0/0|3|- 0/0/0|3|- 0/0/0|5|- 1/0/0|3|- 2/0/0|0|- 3/0/0|0|- 0/0/0|5|- 0/0/0|6|-
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-env {B64URL:68} 0/0/0|0|- 0/0/0|6|- 1/0/0|0|- 0/0/0|5|- 1/0/0|2|- 0/0/0|6|- 0/0/0|2|- 0/0/0|2|-
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-yaml {B64URL:68} 3/0/0|2|- 1/0/0|5|- 1/0/0|1|- 1/0/0|1|- 2/0/0|4|- 0/0/0|6|- 0/0/0|6|- 2/0/0|2|-
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-json {B64URL:68} 1/0/0|3|- 0/0/0|3|- 0/0/0|1|- 0/0/0|6|- 2/0/0|1|- 0/0/0|1|- 0/0/0|0|- 0/0/0|6|-
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-python {B64URL:68} 1/0/0|2|- 0/0/0|5|- 1/0/1|2|- 0/0/0|6|- 1/0/0|0|- 0/0/0|1|- 1/0/0|1|- 0/0/0|6|-
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-js {B64URL:68} 2/0/0|0|- 0/0/0|4|- 0/0/1|0|- 1/0/0|2|- 1/0/0|0|- 1/0/0|0|- 0/0/0|5|- 1/0/0|0|-
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-chat-hook T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 0/0/0|5|- 0/0/0|6|- 0/0/0|5|- 0/0/0|5|- 0/0/0|3|- 0/0/0|6|- 0/0/0|4|- 0/0/0|5|-
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-ci-log T{UPPER_ALNUM:9}/B{UPPER_ALNUM:10-11}/{ALNUM:24} 2/0/0|1|- 0/0/0|3|- 2/0/0|0|- 0/0/0|0|- 2/0/0|0|- 1/0/0|3|- 2/0/0|1|- 0/0/0|1|-
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-mrkdwn-link T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:8-10}/{ALNUM:24} 1/0/0|1|- 3/0/0|2|- 1/0/0|0|- 2/0/0|1|- 2/0/0|0|- 1/0/0|5|- 3/0/0|0|- 2/0/0|2|-
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-code-comment T{UPPER_ALNUM:10}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 4/0/0|1|- 1/0/0|4|- 4/0/0|0|- 2/0/0|4|- 3/0/0|0|- 0/0/0|4|- 2/0/0|4|- 2/0/0|2|-
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-dry-run T{UPPER_ALNUM:8}/B{UPPER_ALNUM:10}/{ALNUM:24} 0/0/0|2|- 0/0/0|6|- 0/0/0|2|- 0/0/0|6|- 2/0/0|0|- 0/0/0|4|- 2/0/0|0|- 0/0/0|5|-
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-env T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 3/0/0|0|- 2/0/0|2|- 1/0/0|0|- 0/0/0|3|- 2/0/0|0|- 2/0/0|0|- 1/0/0|0|- 1/0/0|1|-
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-yaml T{UPPER_ALNUM:9}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 4/0/0|0|- 1/0/0|3|- 4/0/0|0|- 2/0/0|2|- 2/0/0|0|- 2/0/0|1|- 3/0/0|0|- 2/0/0|1|-
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-json T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:10}/{ALNUM:24} 3/0/0|0|- 2/0/0|2|- 2/0/1|1|- 0/0/0|6|- 2/0/0|0|- 2/0/0|0|- 2/0/0|0|- 1/0/0|1|-
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-ruby T{UPPER_ALNUM:10}/B{UPPER_ALNUM:8-9}/{ALNUM:24} 1/0/0|0|- 1/0/0|2|- 1/0/0|0|- 1/0/0|1|- 1/0/0|0|- 2/0/0|1|- 1/0/0|0|- 3/0/0|2|-
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-js-template T{UPPER_ALNUM:8}/B{UPPER_ALNUM:11}/{ALNUM:24} 3/0/0|0|- 2/0/0|3|- 3/0/0|2|- 2/0/0|3|- 4/0/0|1|- 2/0/0|3|- 4/0/0|1|- 2/0/0|1|-
ORD-BEARER-PROSE - ORD-BEARER-PROSE/curl-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|2 -/-/-|-|1 -/-/-|-|2 -/-/-|-|0 -/-/-|-|4 -/-/-|-|2
ORD-BEARER-PROSE - ORD-BEARER-PROSE/python-requests-1 - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|4 -/-/-|-|0 -/-/-|-|2 -/-/-|-|1 -/-/-|-|3
ORD-BEARER-PROSE - ORD-BEARER-PROSE/js-fetch-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|2
ORD-BEARER-PROSE - ORD-BEARER-PROSE/chat-401-1 - -/-/-|-|4 -/-/-|-|1 -/-/-|-|1 -/-/-|-|3 -/-/-|-|2 -/-/-|-|2 -/-/-|-|1 -/-/-|-|0
ORD-BEARER-PROSE - ORD-BEARER-PROSE/postman-docs-1 - -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0
ORD-CARD-ROW - ORD-CARD-ROW/esp-adc-log - -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3
ORD-CARD-ROW - ORD-CARD-ROW/train-timetable - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|2 -/-/-|-|6 -/-/-|-|5 -/-/-|-|6 -/-/-|-|1
ORD-CRED-NULL - ORD-CRED-NULL/yaml-db-null - -/-/-|-|4 -/-/-|-|3 -/-/-|-|4 -/-/-|-|3 -/-/-|-|2 -/-/-|-|2 -/-/-|-|5 -/-/-|-|2
ORD-CRED-NULL - ORD-CRED-NULL/helm-values-empty - -/-/-|-|2 -/-/-|-|3 -/-/-|-|0 -/-/-|-|4 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0
ORD-CRED-NULL - ORD-CRED-NULL/go-empty-string - -/-/-|-|0 -/-/-|-|1 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-NULL - ORD-CRED-NULL/chat-empty-env - -/-/-|-|0 -/-/-|-|0 -/-/-|-|4 -/-/-|-|2 -/-/-|-|3 -/-/-|-|0 -/-/-|-|2 -/-/-|-|2
ORD-CRED-PATH - ORD-CRED-PATH/docker-run-env - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|4 -/-/-|-|6
ORD-CRED-PATH - ORD-CRED-PATH/yaml-ssh-key - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|6 -/-/-|-|0
ORD-CRED-PATH - ORD-CRED-PATH/ansible-private-key-flag - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|4 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PATH - ORD-CRED-PATH/chat-env-hint - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|3 -/-/-|-|0
ORD-CRED-PATH - ORD-CRED-PATH/kubectl-from-file - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/curl-header-angle - -/-/-|-|0 -/-/-|-|0 -/-/-|-|2 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|6 -/-/-|-|1
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/py-settings-x - -/-/-|-|1 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/json-settings-stars - -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/env-example-prefix-dots - -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/swift-constant-your-api-key - -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/maps-script-key - -/-/-|-|4 -/-/-|-|4 -/-/-|-|2 -/-/-|-|4 -/-/-|-|4 -/-/-|-|4 -/-/-|-|2 -/-/-|-|2
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/py-bot-token-here - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/issue-yaml-redacted - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/log-headers-redacted - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|2
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/toml-todo - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/cli-login-flag-angle - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|5 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-CRED-PLACEHOLDER - ORD-CRED-PLACEHOLDER/chat-angle-config - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|6 -/-/-|-|3
ORD-CRED-PROMPT - ORD-CRED-PROMPT/py-input - -/-/-|-|1 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PROMPT - ORD-CRED-PROMPT/c-getpass - -/-/-|-|2 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PROMPT - ORD-CRED-PROMPT/node-readline - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-PROMPT - ORD-CRED-PROMPT/ps-read-host - -/-/-|-|2 -/-/-|-|2 -/-/-|-|2 -/-/-|-|2 -/-/-|-|0 -/-/-|-|2 -/-/-|-|2 -/-/-|-|2
ORD-CRED-PROMPT - ORD-CRED-PROMPT/js-form-errors - -/-/-|-|5 -/-/-|-|5 -/-/-|-|5 -/-/-|-|5 -/-/-|-|5 -/-/-|-|5 -/-/-|-|5 -/-/-|-|5
ORD-CRED-REFERENCE - ORD-CRED-REFERENCE/export-subst-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-CRED-REFERENCE - ORD-CRED-REFERENCE/ansible-jinja-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|3 -/-/-|-|0 -/-/-|-|2
ORD-CRED-REFERENCE - ORD-CRED-REFERENCE/compose-docs-1 - -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1
ORD-CRED-REFERENCE - ORD-CRED-REFERENCE/swift-interp-1 - -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1
ORD-CRED-TYPEDECL - ORD-CRED-TYPEDECL/swift-optional-property - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-CRED-TYPEDECL - ORD-CRED-TYPEDECL/swift-protocol-requirement - -/-/-|-|2 -/-/-|-|2 -/-/-|-|1 -/-/-|-|2 -/-/-|-|2 -/-/-|-|2 -/-/-|-|2 -/-/-|-|2
ORD-CRED-TYPEDECL - ORD-CRED-TYPEDECL/graphql-input - -/-/-|-|6 -/-/-|-|5 -/-/-|-|5 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-CRED-TYPEDECL - ORD-CRED-TYPEDECL/chat-secretstr - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|5 -/-/-|-|6
ORD-ID - ORD-ID/go-grpc-request - -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3 -/-/-|-|3
ORD-PASSTHROUGH - ORD-PASSTHROUGH/chat-environ-1 - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|2 -/-/-|-|0 -/-/-|-|3
ORD-PASSTHROUGH - ORD-PASSTHROUGH/actions-env-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1
ORD-PASSTHROUGH - ORD-PASSTHROUGH/ruby-params-1 - -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0
ORD-PASSTHROUGH - ORD-PASSTHROUGH/django-docs-1 - -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1 -/-/-|-|1
ORD-SSH-TARGET - ORD-SSH-TARGET/sftp-session - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-SSH-TARGET - ORD-SSH-TARGET/mosh-port - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-SSH-TARGET - ORD-SSH-TARGET/python-subprocess - -/-/-|-|5 -/-/-|-|5 -/-/-|-|4 -/-/-|-|2 -/-/-|-|6 -/-/-|-|4 -/-/-|-|4 -/-/-|-|5
ORD-SSH-TARGET - ORD-SSH-TARGET/ssh-config-proxyjump - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-SSH-TARGET - ORD-SSH-TARGET/ssh-local-forward - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|5 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-SSH-TARGET - ORD-SSH-TARGET/aws-docs-connect - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|5 -/-/-|-|2 -/-/-|-|6
ORD-SSH-TARGET - ORD-SSH-TARGET/crontab-rsync-pull - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0
ORD-SSH-TARGET - ORD-SSH-TARGET/vscode-remote-docs - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|2 -/-/-|-|6 -/-/-|-|4 -/-/-|-|6 -/-/-|-|4
ORD-SUDOERS - ORD-SUDOERS/mixed-tags-1 - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
ORD-WEAK-CONSTANT - ORD-WEAK-CONSTANT/gcp-credentials-path-1 - -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0
POL-CARD-ROW-LIKE - POL-CARD-ROW-LIKE/stdin-readings - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
POL-CARD-ROW-LIKE - POL-CARD-ROW-LIKE/chat-grid-dump - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
POL-CARD-ROW-LIKE - POL-CARD-ROW-LIKE/fixed-width-table - -/-/-|-|6 -/-/-|-|0 -/-/-|-|3 -/-/-|-|0 -/-/-|-|6 -/-/-|-|0 -/-/-|-|4 -/-/-|-|0
POL-CARD-ROW-LIKE - POL-CARD-ROW-LIKE/hyphen-groups - -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
POL-CARD-ROW-LIKE - POL-CARD-ROW-LIKE/test-parse-row - -/-/-|-|5 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6 -/-/-|-|6
POL-EXAMPLE-EMAIL - POL-EXAMPLE-EMAIL/chat-normaliser - -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|3 -/-/-|-|0
POL-EXAMPLE-EMAIL - POL-EXAMPLE-EMAIL/test-duplicate-signup - -/-/-|-|0 -/-/-|-|0 -/-/-|-|1 -/-/-|-|0 -/-/-|-|0 -/-/-|-|0 -/-/-|-|2 -/-/-|-|0
```
