# Redaction benchmark: protocol

Copyright (c) 2026 Vineet Bhatt.

This is milestone M2 of DEVELOPMENT_ROADMAP.md, "Next milestones". The protocol is committed before anything is scored, so that its definitions, categories, thresholds and reporting rules cannot be bent to fit the results.

**Version 1, 2026-12-12.** The definitions in this file are fixed now. Appendix A, the exact category list, is written with the corpus generator and committed before the first scoring run; it is part of version 1. No corpus, harness or result exists yet.

**Changing the protocol.** A change after the first scoring is allowed only as a new, dated version of this file, which must state three things:
- which results its authors had already seen;
- each definition, category, threshold or rule it changes, and why;
- that the change was made after seeing results.

Results are reported under the version they used. Every later results file also reports the primary results under version 1, for as long as version 1's definitions can be computed from the stored outcomes. Version 1's results files are never replaced.

This protocol was reviewed before it was committed. An Opus research-methods critic and a Sonnet fact-checker, with a skeptic for each finding, upheld 24 findings, and a consistency check of the rewrite upheld 8 more. All were applied.

## Why

Redaction is privacy-critical (CLAUDE.md). The only figures recorded so far come from probe corpora that were never committed, so nobody can rerun them. After the CAP-2/17/18 commit, 134 of 207 leak lines were caught, and 0 of 252, 12 of 448 and 55 of 3,000 ordinary lines were changed (PROJECT_STATUS.md, update log). This benchmark replaces them with numbers that anyone can rerun from the public repository. It measures what the redaction hides, what it leaks and what ordinary text it damages, on a test set that the rules were not tuned on.

It supports claims of the form "on this corpus, at this commit, the screen-text path masked every span in k of n held-out templates of category C (95 % interval a–b)". It cannot support a claim that redaction is safe in general. The corpus is synthetic text, and real screens hold forms it does not. Unreadable text, faces and graphical codes are out of scope. Split tokens are seen only on the OCR path.

## What is measured

Each path is scored separately.

1. **Text path.** `ScreenPrivacy.redact(_:)` (`Sources/NexusCapture/ScreenPrivacy.swift`). Each corpus item goes in, and the output is compared with it.
2. **OCR path.** Each item is rendered as an image (see "OCR rendering"), read by `ScreenFrameAnalyzer` (`Sources/NexusCapture/ScreenAnalysis.swift`, as `Sources/NexusBench/main.swift` does) and redacted as the app redacts screen text. This adds the errors Vision makes when it reads text.
   - The analyser returns only redacted text, capped at 12,000 characters.
   - The harness therefore needs Vision's text before redaction. Before any scoring, one internal function in ScreenAnalysis.swift will return the Vision lines, and `ScreenFrameAnalyzer.read` will call it too. That keeps the harness on the app's own request settings.
   - This is a refactor with no change in behaviour, in its own commit, with a test that `read`'s output is unchanged.
   - Each image is read by a fresh analyser, so its duplicate-frame shortcut cannot apply. A nil result is a harness error, not a miss.
3. **Prompt path.** `Prompt.redact(_:)` (`Sources/NexusIntelligence/Interview.swift`, reached with `@testable import NexusIntelligence`).
   - The app applies it to the typed question, earlier turns, screen evidence and the profile. Through `TranscriptExcerpt.redacted(_:)`, which adds a trim of leading and trailing whitespace, it applies it to spoken questions and transcript excerpts.
   - It uses its own narrower patterns (INT-12), so it is expected to miss more. That is measured, not assumed.
   - `Prompt.redact` and `TranscriptExcerpt.redacted` are reported as two rows, each with its own reference text.
4. **Screen-to-prompt path** (descriptive only, outside the gate). `Prompt.redact(ScreenPrivacy.redact(x))`: what a model receives from the screen.

## Items, spans and labels

- **Items.** A **corpus item** is one or more lines of text, as they could appear on a screen, in a transcript or in a question. Most items are one line.
  - A multi-line item, such as a two-line pair or a PEM or PGP block, is passed to every path as its lines joined with `\n`, as ScreenAnalysis.swift joins them. On the OCR path it is rendered as one image with one text line per source line.
  - Everything below that says "line" means "item".
- **Spans.** A **secret span** is the secret material only. It excludes:
  - fixed provider prefixes (`ghp_`, `sk_live_`) and schemes (`Bearer`);
  - hosts and path stems (`hooks.slack.com/services/`);
  - labels (`Aadhaar:`, `API_KEY=`) and quotes.

  Appendix A fixes the boundary for every category. Spans in one item never overlap or nest. Where one secret could be read two ways (a JWT after `Bearer`, or the email and the password in `email:password`), the item holds one span per distinct secret, each labelled with the category of the rule it is meant to test.
- **Secret and ordinary items.** A **secret item** holds at least one span; an **ordinary item** holds none.
- **One rule per category.** Each category measures one rule.
  - In the context categories (credential values in place, assignment lines, known-gap context forms), span values come from a generator that matches no token format, no JWT shape and no card, phone or ID checksum. The generator asserts this, by running the token-format patterns over each value and rejecting any match.
  - Token-format categories are generated both bare in prose and inside an assignment line, and reported as separate rows.
  - A mask by a second rule does not count against a category's recall.
- **The example-line exemption.** The screen redaction deliberately leaves phone numbers and email addresses alone on a line that, after leading whitespace is removed and case is ignored, starts with `input:`, `output:`, `example` (with no colon, so `Examples` and `example.com` also match) or `explanation:`.
  - On such a line, a phone or email shape is policy-dependent (see "Categories"), not a covered span. The generator assigns this label from the rule, not from the author's intent.
  - Spans of every other category are scored on any line, these included.
  - A covered phone or email item never starts with one of these prefixes.
- **The 4-character rule.** The generator rejects any item in which the text outside a span, or the mask string `[redacted]` (compared case-insensitively), shares a run of `min(4, |s|)` Unicode scalars with that span `s`. It reports the number of rejected candidates per category. A fragment of a span found in an output can therefore only have come from the span.

## Outcome definitions

Matching is case-sensitive and runs over Unicode scalars, after both strings are put in NFC form. For a multi-line item, `\n` is removed from both the span and the output before matching, so a span may cross a line break.

For each secret span `s` and the path's output `o`, after every occurrence of the mask string in `o` is replaced by U+0000, which no span contains:
- **masked**: no run of `min(4, |s|)` consecutive scalars of `s` appears in `o`;
- **exposed**: `s` appears in `o` verbatim;
- **partly exposed**: neither.

A span counts as masked whether the redactor replaced only the span or the whole item.

**Reference text for ordinary items.** An ordinary item is **altered** if the output differs in any byte from its path's reference text, and **kept** otherwise. The reference is:
- **text path:** the input;
- **prompt path:** the input, when scoring `Prompt.redact`. When scoring `TranscriptExcerpt.redacted`, it is the input with the same trim applied, so a trim alone is never an alteration. An indented ordinary item tests this rule.
- **OCR path:** the text Vision read, before redaction, with the pieces of a line that Vision split or merged joined in reading order. Differences caused by Vision are not alterations; they count in the OCR error rate.
- **screen-to-prompt path:** the input. Neither function trims, so any byte difference is an alteration, including those made by `ScreenPrivacy.redact`.

## Metrics

Per path and per category:
- **Span recall:** masked spans divided by all spans. **Template recall:** templates whose spans are all masked, divided by all templates (see "Statistics").
- **Partial exposure** and **full exposure:** the shares partly exposed and exposed.
- **Exposure severity**, over partly exposed spans:
  - the longest surviving run of consecutive scalars;
  - the share of the span covered by surviving runs of 4 or more scalars;
  - the longest run as a share of span length.

  Each is reported as a median and a maximum, so that 4 leaked characters of a 40-character key can be told from 39.
- **False alteration rate**, per ordinary category: altered items divided by all items. There is no pooled figure across categories.
- **Collateral on secret items** (descriptive): the share of non-span text not kept, in order, in the output. This is the longest common subsequence, so an inserted mask does not count as damage. It describes how much surrounding code a whole-line mask removes, and is not scored as an error.

Precision of altered items is not reported. It depends on the corpus's mix of secret and ordinary items, while recall and the false alteration rate do not.

**On the OCR path**, each span is first scored against Vision's text before redaction, which is its **baseline**, and then tagged by the first of these that holds:
- **exact:** the span occurs verbatim in one Vision observation;
- **split:** it occurs verbatim in the joined text, but across a newline;
- **spacing-only:** it occurs once all whitespace is removed from both;
- **misread:** none of these.

A span that Vision did not read at all (baseline masked) is counted as "not read by OCR" before any tag is tried, so the five counts (exact, split, spacing-only, misread and not read) add up to the number of spans. For a span that crosses a source line break, exact and split are judged against the source layout: exact if Vision's line breaks fall only where the source has them, split if Vision adds one where the source has none.

The headline OCR recall counts spans tagged exact or spacing-only. Split and misread spans are listed separately. A span whose baseline is masked, because Vision did not read it, is reported as "not read by OCR", never as masked.

As a secondary figure, each span is also scored with whitespace removed, and with O/0, l/1/I, S/5 and B/8 mapped to one symbol on both sides. A span misread by one confusable character, which a person could still read, is then visible.

The **OCR character error rate** is the Levenshtein distance between Vision's joined text and the source, in scalars, divided by the source's length. It is reported as a median and a 90th percentile per setting, with and without whitespace. Each setting also reports the share of ordinary items whose output contains `[redacted]`, which is over-redaction without OCR error.

## Statistics

- **Templates.** The counting unit is the **template**: one fixed item shape for one category, with only generated values and whitespace left free. Two templates that differ only in values, whitespace or an interchangeable neutral word are near-duplicates and count as one.
- **Intervals.**
  - Every proportion is reported with its counts and a 95 % Wilson score interval (z = 1.96).
  - Primary result 1 is template recall, with its interval computed over templates, the unit of independence.
  - Primary result 2 is a rate over items, because an ordinary item has no span to mask. Its interval is over items, so it is descriptive about independence: items from one template are correlated. It is reported with the number of templates, and with the share of templates that have at least one altered item.
  - Intervals over spans are given as descriptive; they are narrower than the evidence supports when templates are few.
  - On the OCR path, intervals are per setting. The pooled figure is given as counts only, because the 8 renderings of one span are not independent.
- **Low n.** This is the only definition. A secret category with fewer than 30 spans or fewer than 5 templates, or an ordinary category with fewer than 30 items, is marked "low n", whatever its target. Known-gap categories, with a target of 3 templates, are therefore low n by design. A cell with n = 0 is reported as "n = 0", with no proportion or interval.
- **Primary results.** Only these may be quoted outside benchmarks/results/ (in the README, on the website, in docs/CAPTURE.md):
  1. per covered category, held-out text-path template recall;
  2. per ordinary category, the held-out text-path false alteration rate.

  Everything else is descriptive: the OCR and prompt paths, per-setting results, known-gap and policy-dependent categories, and development-split results. Descriptive intervals are not adjusted for multiple comparisons. Any statement about all categories at once uses Bonferroni intervals (confidence 1 − 0.05/k, where k is the number of categories in the statement).
- **Comparing versions.** No significance test is used to compare versions; they are compared by counts and intervals.

### Gap and claim status, fixed now

- **A gap is closed** only if, on a held-out split written after the fix, every template of that gap has all its spans masked on the text path.
  - A split written to show a gap closed needs at least 10 templates for that gap, more than the 3-template target of an ordinary split.
  - The report states the number of templates and the upper limit of the 95 % Wilson interval on the miss rate. With no misses that is 3.84/(n + 3.84), about 28 % at n = 10.
  - With fewer than 10 templates, the report says "no miss observed in n templates", never "closed". Until then the gap stays listed in docs/CAPTURE.md.
  - A gap fixed because of a held-out failure cannot be shown closed on the split that exposed it; that split is retired, as "Retirement" says.
  - Development-split passes are regression evidence only.
- **A covered category fails its documented claim** if its primary held-out recall has an upper 95 % bound below 1, which means at least one template was missed. The failure is listed in docs/CAPTURE.md as a gap, in the same change as the results, until it is shown fixed by the rule above.

## Categories

Appendix A alone defines the categories. For each category it gives:
- an ID;
- its exact form, for example AWS-AKID: "AKIA or ASIA followed by 16 upper-case letters or digits";
- its status;
- its span boundary;
- its template target.

docs/CAPTURE.md and Phase 4 of DEVELOPMENT_ROADMAP.md are background; where they differ from Appendix A, Appendix A governs. Appendix A records the commit of CAPTURE.md it was written against.

Phone formats, non-English label languages and provider families are each listed by ID: no "documented formats" or "other than those listed". Categories, IDs and statuses change only in a new protocol version. A gap found by a failure is added to docs/CAPTURE.md as documentation, and becomes a category only in the next version.

The statuses are:
- **Covered:** every secret type `ScreenPrivacy.swift` handles at the commit, even where docs/CAPTURE.md does not name it. That includes:
  - the provider token families and JWTs;
  - generated-looking Bearer values;
  - webhook URLs, including Slack's and Discord's;
  - Telegram bot tokens and PEM private-key blocks, including blocks cut off at the end of a region;
  - credential values in place: URL passwords, credential flags, query keys, `IDENTIFIED BY` clauses and `email:password`;
  - assignment lines in `.env`, YAML, JSON and code forms;
  - and personal data: emails at real endings, cards, every phone pattern, Aadhaar, IBAN, labelled bank and UAN numbers, UPI IDs and `wa.me` links.
- **Known gap:** the gaps listed in docs/CAPTURE.md and Phase 4. Phase 4 is the superset:
  - two-line pairs (Kubernetes `- name:` / `value:`, and plist `<key>` / `<string>`), as multi-line items;
  - OCR-style misspellings (`PASSW0RD`, `API_ KEY`);
  - non-English labels, by language ID;
  - positional secrets (`mysqli_connect(..., "pw")`, `HTTPBasicAuth("u", "pw")`);
  - connection-string `Password=…;` values without digits in the name position;
  - XML elements;
  - PGP and non-dash PEM headers;
  - plain-word values for weak names;
  - US numbers without separators or a label;
  - unlabelled Indian 5-5 numbers;
  - PAN, SSN and passport numbers;
  - obfuscated emails;
  - all-lowercase or all-digit Bearer values;
  - and email endings in mixed case (`Example.Com`), which `isEmailAddress` rejects on purpose, so that `obj.Method` stays unchanged.
- **Ordinary:** the forms docs/CAPTURE.md says are kept:
  - constants such as `1000000007`, constraints and sample input;
  - timestamps, decimals and IDs;
  - Python `q @ k` and decorators;
  - `git@host:` remotes and ssh targets;
  - prose about Bearer authentication;
  - and lines that only pass a credential around (`self.password = password`).
- **Policy-dependent** (reported separately, never pooled into recall or the false alteration rate):
  - Emails and phone numbers on example lines. The screen path is scored against the documented policy of keeping them. The prompt path masks them by design, and is reported as "masked by design".
  - Rows of four 4-digit numbers, split in two:
    - Rows that fail the network-prefix or Luhn check are ordinary.
    - Rows that pass both are "card-like". Their masked rate is compared with the about 3 % in docs/CAPTURE.md, not scored as an error.
- **Project source:** lines copied once from Sources into a committed fixture file, and each reviewed by a person before it is committed.
  - A line holding a placeholder credential, user info in a URL or a sample email is relabelled or dropped first, so the fixture holds no secret-like value.
  - The lines are never re-read from Sources, so later edits there do not change the corpus. Changing the fixture is a new corpus version.
  - This category is reported separately.
- **OTHER:** held-out secrets that fit no listed category. They are scored and reported by shape, and excluded from the covered-category claims.

## The corpus

- **Generator.** The corpus is generated by Swift code in the test target. Secret values are assembled at run time by string concatenation, from fixed templates, as CLAUDE.md requires.
  - The repository holds no literal token, and no generated value is written to disk. The one file on disk is the reviewed project-source fixture, which holds only copied source lines.
  - The generator carries its own PRNG (SplitMix64), and its own range-selection and shuffle code. It never uses the standard library's random APIs, whose algorithms may change between Swift releases.
  - The corpus hash is the SHA-256 of the generated items, followed by the fixture's lines, in order, computed in memory.
  - A default-run test asserts that the development corpus hash equals the hash recorded for the current corpus version.
  - A generator change that alters any item is a new corpus version, with a new hash and a new gate baseline.
- **Where the values come from.**
  - Token, card, IBAN, Aadhaar and phone shapes follow each provider's public documentation or standard: the provider's docs, ISO 13616, and the Luhn and Verhoeff definitions. The source is named in a comment on each generator; where no public shape exists, the comment records what was used.
  - **Email addresses** are generated as local@label.ending. The endings come from a fixed list in Appendix A: example.com, example.org and example.net (RFC 2606), plus at least 10 real endings outside the redaction's generic-domain list (such as careers, io, ai, co.uk and com.au). A share are written in upper case.
  - **Phone numbers** use fictional ranges where a format has one, and, for a share of North American spans, valid area codes outside 555-01xx, generated at run time.
  - Values are shown in results only by their shape, for example "aadhaar, 4-4-4 digits".
- **Development split.** It may be read, debugged and used to change the rules. Its ordinary items include newly written problem statements, constants, timestamps and sample input and output, plus the reviewed project-source lines.
- **Held-out split.** It is written by someone who did not write the rules and has not read `ScreenPrivacy.swift`, `RedactionTests.swift` or the development split's failures. The owner chooses who: a classmate, a faculty member, or an agent session. If an agent, its model is named in the results and its transcript kept.
  - **Where it is written.** The writer works in an empty folder, not in this repository. The folder holds only:
    - this protocol, with Appendix A;
    - the template-format specification, a named file committed with the generator, which also states the span-boundary rules, the 4-character rule and the example-line exemption;
    - the public provider documents and standards that Appendix A lists.

    The writer is not given the repository, docs/CAPTURE.md or any source file. Within the limits those documents set, the writer may vary values' length and alphabet, and may give literal value shapes.
  - **Kept private until retired.** The templates stay outside the repository, in the owner's private storage, until the split is retired. The repository holds only the SHA-256 of the generated held-out corpus and the generator commit, recorded in benchmarks/results/ before the first scoring run. The templates are published in the commit that retires the split.
  - **Tied to the generator.** A held-out result is valid only at the generator commit recorded with its hash. A generator change that alters any held-out item retires the split.
  - **No overlap with development.** Before the hash is recorded, held-out templates whose skeleton (values replaced by their class) equals a development template are removed, and their number is recorded.
  - **Never edited** after any result on it has been seen.
  - **Run log.** Every held-out run is appended, with its commit and date, to `benchmarks/results/heldout-runs.md`. Only the first run counts as held-out; later runs are labelled "re-used, run k".
  - **Retirement.** This is the only retirement rule. If a rule is changed after a held-out result, and the change touches a category where that result showed a miss, the split is retired and a new one is written. The retirement is recorded. The run log makes this checkable; it cannot prove intent, and this protocol says so.
  - **Opt-in.** Held-out scoring is gated by an environment variable. That keeps it off the default run, but does not by itself stop reuse; the run log is the control.
- **Size, fixed now.**
  - Every covered category: at least 30 spans from at least 5 templates.
  - Every known-gap category: at least 3 templates.
  - Every ordinary category: at least 30 items.
  - The development split: at least 1,000 ordinary items in all, not counting project source.
  - The held-out split: at least 1,000 ordinary items in all, or a smaller count stated in Appendix A before scoring.

  "Low n" is marked by the rule in "Statistics", whatever the target. A category is never padded with near-duplicates, and no target is lowered after results are seen. The targets are proposals for the owner to confirm.

## OCR rendering

Fixed before scoring:
- **Fonts:** Menlo, and the system's monospaced font (SF Mono, through `NSFont.monospacedSystemFont`), both at 13 points.
- **Themes:** #000000 on #FFFFFF, and #D4D4D4 on #1E1E1E.
- **Scales:** 1x and 2x.
- **Drawing:** one text line per source line, drawn with Core Text (`CTLineDraw`) into an sRGB bitmap. Antialiasing is on and font smoothing is left at the system default. Text is never wrapped or clipped. Margins are 16 px at 1x and 32 px at 2x. The image is as wide as its longest line plus both margins.
- **Frame cap:** the app limits captured frames to a maximum edge of 2,560 px. A wider image is downscaled to 2,560 px with the same filter in every setting, as a capture would be. The effective scale is recorded, and the number of downscaled images is reported per setting, with recall also given with them split out.
- **The whole image is the region.** Vision runs with the app's settings: `.accurate`, `usesLanguageCorrection = false` and `automaticallyDetectsLanguage = true`.
- **Recorded:** the request revision used and the Mac model. Results from different revisions or models are not pooled.

These are synthetic renders of single lines, not captures of real screens.

## The harness and the regression gate

- **What runs when.** The text and prompt paths run as XCTest cases in the default suite, on the development split only. The OCR path and the held-out split are opt-in. A run prints its counts, its intervals and the corpus hash it asserted.
- **The baseline.** The gate is one default-run test on the development split, run separately on the text path and on the prompt path. On the prompt path it covers both `Prompt.redact` and `TranscriptExcerpt.redacted`, and fails on a regression in either. Its baseline file is committed with the commit where the harness first runs. For each path, and on the prompt path for each function, it lists, by stable item ID (template ID and instance number, never the value):
  - each span's outcome;
  - each ordinary item's status.
- **When it fails.** In every category, known-gap ones included, it fails if:
  - any span gets worse, in the order masked, partly exposed, exposed; or
  - any kept ordinary item becomes altered.

  Improvements never fail it. A count that stays equal because one item improved and another got worse still fails.
- **Updating the baseline.**
  - An improvement updates the baseline in the same change.
  - A change that makes any item worse needs the owner's recorded approval, with the item IDs and the reason, and updates the baseline in that change.
  - When the corpus version changes, the gate compares the IDs present in both versions. Removing an item that was masked or kept needs the owner's approval.
- **Mutation check.** The gate is mutation-checked once: weakening one rule, such as removing one provider prefix, must make it fail, and restoring the rule must make it pass.

## Reporting

Each scoring run is recorded in a dated file in benchmarks/results/, such as `2026-12-20-redaction.md`, containing:
- **The setup:**
  - the commit, the macOS build, the Mac model, and the Xcode and Swift versions;
  - the protocol version, the generator commit, the corpus hash asserted, and the Vision request revision.
- **Primary results first,** then the descriptive results.
- **For each path and category:**
  - n spans and n templates;
  - masked, partly exposed and exposed, with span recall and template recall, each with its interval;
  - exposure severity;
  - low-n marks.
- **For each ordinary and policy-dependent category:** n, altered, and the rate with its interval.
- **On the OCR path:** the error rate per setting, recall by tag, "not read by OCR", the confusable figure, and downscaled images.
- **A failure list:**
  - Development misses and alterations are listed by category and shape.
  - Held-out misses are given as counts per category only, until the split is retired, and then by shape.
  - A value is never listed.
- **For any version after 1:** version 1's primary results beside the new ones.

A published results file is never edited, except to correct an error; later runs get new files. A number may appear on the website or in the README only after the owner has reviewed the results file it comes from (DEVELOPMENT_ROADMAP.md, "Not now").

## Decisions for the owner

1. Who writes the held-out split. *Decided 2026-12-12 by the owner: an agent session, working outside this repository as "Where it is written" says, started only after Appendix A and the template-format specification are committed. Its model is named in the results and its transcript is kept, because it shares a model family with the rules' authors.*
2. Confirm the default that held-out templates stay private until the split is retired. The generator and the development templates are public; they hold templates and seeds, not values.
3. Confirm the size targets:
   - 5 templates per covered category;
   - 3 per known gap in an ordinary split, and at least 10 in a split written to show a gap closed;
   - 30 items per ordinary category;
   - 1,000 ordinary items per split.
4. After the first results: which gaps to fix now and which to document. A fix to a rule in a category where a held-out miss was shown retires that split (see "Retirement").

## Appendix A: categories

To be written with the generator, and committed before the first scoring run, as part of version 1.
