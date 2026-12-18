# Redaction benchmark: protocol

Copyright (c) 2026 Vineet Bhatt.

This is milestone M2 of DEVELOPMENT_ROADMAP.md, "Next milestones". The protocol is committed before anything is scored, so that its definitions, categories, thresholds and reporting rules cannot be bent to fit the results.

**Version 1, 2026-12-12.** The definitions in this file are fixed now. Appendix A, the exact category list, was committed on 2026-12-12 before any corpus or scoring, and is part of version 1; the generator follows it. No corpus, harness or result exists yet.

**Clarified before any corpus, 2026-12-12.** Writing and testing the template format (benchmarks/redaction/TEMPLATE_FORMAT.md) showed places where this file was unclear or disagreed with Appendix A. They were fixed in the commit that added the format, before any corpus, harness or result existed:
- **Spans.** Spans may be labelled with another category, and policy-dependent items mark a policy span ("Items, spans and labels").
- **Template recall** counts a template's spans of its own category only ("Metrics").
- **Context values and example lines.** The context-value checks are the format's. The example-line prefix is judged on each line of an item, after leading spaces and tabs, as Appendix A says and the code does. The generator enforces the policy label by rejecting a mislabelled template, not by relabelling it.
- **Forms, checked by running the code on 2026-12-12.**
  - GAP-EMAIL-MIXED-CASE judges only the last label.
  - PII-PHONE-INTL needs a digit directly after the `+`.
  - The covered email endings include dotted ones whose last label has two letters.
  - The gap label rows allow zero or one space after the separator.
- **OCR over-redaction** counts `[redacted]` beyond the occurrences already in the input ("Metrics").
- **The corpus.** The generator shuffles nothing, and the corpus hash's serialisation is defined in the format ("The corpus").
- **Email endings.** `careers` is no longer named as a covered email ending; Appendix A lists it as a gap ending.
- **File names.** The format and the skeleton are named by file.
- **OTHER.** A held-out OTHER template is generated and reported by its shape (Appendix A, "OTHER").
- **2026-12-13, while building the generator's value classes.** A review that ran each class against Appendix A's forms found two shapes that fall inside covered forms. GAP-PHONE-INTL-DOTS now also leaves out `+NXX.NXX.XXXX`, which line 191 matches whatever the country code, and GAP-ID-SSN leaves out areas 001 to 009, whose numbers fit PII-PHONE-INTL-00. TEMPLATE_FORMAT.md was changed to match, with G's guarantee, the JWT and JWE byte sizes and the draw-order wording. The same review found two value shapes that its classes now avoid: a 19-digit card whose later group starts with `0` (its tail fits PII-PHONE-NATIONAL-0, so GAP-CARD-19-GROUPED would be fully masked), and a bare Aadhaar number starting `91` and a digit from 6 to 9 (it fits PII-PHONE-IN-PREFIXED).
- **2026-12-13, while building the generator's item checks.** A review of the checks against this file found six places where TEMPLATE_FORMAT.md was unclear. It now says where a digit run of check 3.2 may start and end, that check 3.5 applies R without its U-CFG exception, that the ordinary-item total leaves out the project-source fixture (as "The corpus" says), that the fixture's last LF may be left out and that the held-out split takes no fixture, that the held-out split cannot be generated without the development templates, and that a skeleton keeps a literal brace doubled. No rule of this file changed.
- **2026-12-14, while writing the development templates.** Four rows left case or a required character unclear. Checked against the lines they cite, they now say that CRED-FLAG needs a `-` or `--` before its words, and that CRED-SQL-IDENTIFIED-BY, PII-BANK-ACCOUNT and PII-ACCOUNT-NO match in any case throughout. Writing the known-gap templates showed more unclear wording. GAP-CONNSTRING-PASSWORD and GAP-ASSIGN-EXAMPLE-LINE cited notes 4 and 1, which Appendix A never had: note 1 is generator rule 1 under "Conventions", and the reference to note 4 is removed. GAP-OCR-DIGIT-NAME's "words do not split at digits" now agrees with "Names". GAP-QUERY-NAMES and GAP-QUERY-FRAGMENT now state what the assignment rule already implies for them. GAP-PHONE-NANP-BARE, GAP-PHONE-IN-55 and GAP-AADHAAR-UNGROUPED now say that their "no label" means no label that a covered row reads before a number, as "Conventions" already require of a known-gap item; another field name, such as `uid=`, may appear. No form changed.

**Owner decisions before any template, 2026-12-13.** The owner confirmed decisions 2 and 3 and Appendix A's confirmations, and cut the non-English label gaps to Hindi, removing 13 known-gap categories (Appendix A, "Owner confirmations and limitations"). No template, corpus, harness or result existed, so the change is made inside version 1. From the first scoring on, categories change only in a new version ("Categories", "Changing the protocol").

**Owner decisions on the first corpus version, 2026-12-15.** The project-source fixture holds 300 lines from `Sources/` at commit 398e2fc. Every line of every Swift file there that is not empty or only spaces and tabs was ranked by the SHA-256 of `nexus-redaction-fixture-v1|<path>|<line number>`, and candidates were screened in rank order for the three reasons "Project source" names. One was dropped: a comment holding the literal form `scheme://user@host`. The first 300 kept lines are stored in path and line order, and the owner reviewed and approved each one on 2026-12-15. The development seed, the first corpus hash and the default-run hash test are recorded only once PII-IBAN has its templates, so that corpus version 1 meets every size rule ("The corpus", "Size, fixed now"). Before the hash is recorded, a temporary probe ran the development items through the text path under three trial seeds, to find any template outside its form. It found none: every covered span was masked, and every known-gap span stayed visible apart from GAP-URL-PASSWORD-RAW's raw `@` variant, which its row says is partly hidden. The ordinary items' outcomes were seen; no template was changed because of them (Appendix A, "False-alteration sources found in mapping"). The probe is not kept.

**Owner decision on the IBAN table, 2026-12-16.** SWIFT's site refuses automated downloads, and the owner could not get the IBAN Registry file, so on 2026-12-16 the owner chose instead a public file that says it was generated from it. This replaces the source named in decision 4 of 2026-12-13 (Appendix A, "Owner confirmations and limitations"). The generator's IBAN table is copied from python-stdnum's `stdnum/iban.dat` at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff (2026-01-04; LGPL-2.1-or-later). Its header says it was generated from SWIFT's `iban-registry-v101.txt`, that is, release 101 by its file name; release 101 itself was not read. Only each country's code and BBAN pattern are copied; a country's length is 4 plus the number of characters its pattern describes. Before the decision, the file's 89 countries were compared with php-iban's `registry.txt` at commit f68c3f7 and Apache Commons Validator's `IBANValidator.java` at commit 4098f0c. All three list the same 89 countries, and 87 agree exactly. The two others differ in php-iban only, and both differences come from php-iban's pull request 169, merged as f68c3f7 on 2026-12-13; before it, php-iban agreed with the file for both countries. For Brazil, the pull request says that release 103 (September 2026) made the BBAN `8!c5!n10!n1!c1!c` from August 2026; that release could not be read, so the claim is unchecked. For Honduras, it changes the account part from `20!n` to `20!c` and cites a Honduran central-bank resolution (BCH Resolución 204-5/2024); it does not say what the registry holds, and Apache Commons Validator agrees with the file. The table keeps release 101 for both, as the owner decided (Appendix A, "Limitations"). Territories that share another country's format, such as Åland, the French overseas territories, Guernsey, Jersey and the Isle of Man, have no entries of their own, as in the file. The held-out writer gets the same file at the same commit in place of the registry (Appendix A, "Documents for the held-out writer"). PII-IBAN's source column is unchanged: the file says it was generated from a registry release, and the writer's documents name it as the registry's stand-in. TEMPLATE_FORMAT.md's `IBAN:CC` row and IBAN spread recipe now name the file rather than the registry. No template used the table before this decision: the table was empty, and PII-IBAN had no templates.

**Corpus version 1, 2026-12-16.** With the five PII-IBAN templates written, the development file holds 1,008 templates, which make 5,769 items, and every category and row meets its target ("Size, fixed now"). Before any hash, the temporary probe of 2026-12-15 was run again under the same three trial seeds: every PII-IBAN span was masked, and every other count was the same as before. The probe is not kept. The development seed is 5240278010183294023: the first 8 bytes, read big-endian, of the SHA-256 of the UTF-8 text `nexus-redaction-development-seed-v1`. The owner approved this rule on 2026-12-16, before the development corpus was generated with it; the probes used only the trial seeds 1 to 3, so no redaction outcome under this seed had been seen. This order is recorded here and cannot be checked from the repository. With that seed and the 300-line project-source fixture, the development corpus hash of corpus version 1 is `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`. The default-run test `CorpusVersionTests` asserts this hash, and recomputes the seed from its rule ("The corpus"). A change that alters any item is a new corpus version, with a new hash.

**Owner decisions before any scoring, 2026-12-16.** Before the harness scored anything, the owner settled the readings below, which this file left open or which it amends. Each is marked either as a clarification, which states what the text already implies, or as a pre-scoring amendment, which adds to the text or changes it; the body of this file was changed to match each amendment. No scored result existed, and the harness had scored nothing; the only outcomes seen were those of the temporary probes recorded above.
1. **Example-line items** (clarification). For POL-EXAMPLE-EMAIL and POL-EXAMPLE-PHONE, every path reports n, altered and the rate with its interval ("Reporting"). The text path adds the outcome counts of the policy spans and the kept share, a kept span being one left exposed as the policy says. The OCR path scores policy spans against Vision's text as it scores secret spans: the kept share counts only spans tagged exact or spacing-only, a spacing-only span being kept when it occurs in the output once whitespace is removed from both, and spans Vision did not read are listed. On the prompt and screen-to-prompt paths, the same figures are labelled "masked by design" and count as neither recall nor error.
2. **Policy items in the gate** (pre-scoring amendment: adds a gate rule). The baseline records every policy outcome and item status. On the text path, a kept POL-EXAMPLE-* item that becomes altered fails the gate, as an ordinary item would. On the prompt path, for both functions, a POL-EXAMPLE-* span that gets worse in the order masked, partly exposed, exposed fails. POL-CARD-ROW-LIKE is recorded and never gated. Read literally, "any span gets worse" would also gate policy spans on the text path, and would fail a fix that restores the policy of keeping them.
3. **The card-like share** (pre-scoring amendment to confirmation 1 of 2026-12-13: settles which rows it counts, and adds a figure). The confirmed share, card-like rows divided by all rows of four 4-digit numbers, is counted per line over the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, and is labelled "set by the templates written; not comparable with 3 %", because item check 4 makes every ORD-CARD-ROW row fail the card check and POL-CARD-ROW-LIKE templates are written to pass it. Beside it, the results report the exact card-like share of rows of four random groups from 0000 to 9999, computed from the 16-digit prefixes of PII-CARD-4X4 and the Luhn rule (3.387 % for the prefixes as Appendix A lists them), and the masked rate within card-like rows. The exact share for random rows is the figure compared with docs/CAPTURE.md's "about 3 %"; "Categories" and confirmation 1 now say so.
4. **The OCR reference text** (pre-scoring amendment: Vision's order stands for reading order). For an ordinary item on the OCR path, the reference is exactly the text the app redacts: the joined text that `ScreenStructure.describe` passes to `ScreenPrivacy.redact`, which is Vision's lines joined with line breaks in the order Vision returns them, before redaction. The output is `describe`'s redacted text for the same lines, so reference and output come from one Vision request. The same joined text is "Vision's joined text" for the split tag, the character error rate and the over-redaction count. Each setting reports how many items had a source line read as more than one observation, how many had observations out of top-to-bottom and left-to-right order, and how many had no observation at all. Misordering can turn a split span into a misread one, and an ordinary item that Vision did not read at all has an empty reference, so redaction cannot alter it; these counts show how often either happens.
5. **Medians and percentiles** (clarification). A median is the middle value, or the mean of the two middle values when n is even. The 90th percentile is the nearest-rank value: the smallest observed value with at least 90 % of the values at or below it.
6. **Bonferroni's k** (pre-scoring amendment: from the number of categories to the number of intervals). k is the number of intervals the statement makes, each bare and assigned row counting once. For a statement about all covered categories, z rises from 3.388 (k = 71) to 3.467 (k = 95).
7. **Corpus versions** (pre-scoring amendment). Every corpus version is recorded in benchmarks/redaction/CORPUS_VERSIONS.md, with its number, date, reason, what changed, hash and the results already seen, and corpus version 1 is copied there. Recording a corpus version there is not a change to this file ("The corpus").
8. **OCR recall details** (clarifications). (a) Headline span recall is the masked spans among those tagged exact or spacing-only, divided by the spans so tagged, per setting. (b) A template with no span of its own category tagged exact or spacing-only in a setting is left out of that setting's template recall, and counted in a "no scoreable span" column; a template with such spans is all masked when every one of them is masked, and its split and misread spans are left out. (c) Pooled counts are sums over the 8 settings, labelled span-renderings and template-renderings. (d) The character error rate covers every rendered item, the fixture's included, and is also given for ordinary items alone.
9. **Low n for policy-dependent categories** (pre-scoring amendment: extends the low-n definition). A policy-dependent category with fewer than 30 policy spans or fewer than 5 templates is low n, as a secret category would be, because its figures are span outcomes that are correlated within a template.
10. **Collateral on secret items** (pre-scoring amendment: adds a category figure, and leaves out the OCR path). For one item it is the longest common subsequence between the item with its spans removed and the output, after every mask string in the output is replaced by U+0000 as in "Outcome definitions", so the mask's letters never stand in for lost text. On the `TranscriptExcerpt.redacted` row the item is first trimmed as that row's reference is. For a path and category it is the lost non-span scalars divided by all non-span scalars, with the median of the items' shares beside it. It is reported on the text and prompt paths only, because on the OCR path Vision's misreads would count as damage. The owner settled the mask and the trim while the scoring core was being written, still before any scoring.
11. **Merged templates** (clarification). Templates with equal skeletons count as one (TEMPLATE_FORMAT.md, "Skeleton"). A merged secret unit is all masked only if every span of its own category, which is every untagged span, of every member is masked; a merged ordinary unit has an altered item if any member has one.
12. **The project-source fixture** (clarification). SRC-FIXTURE has no templates. Its table shows "no templates", n items, altered and the rate with its interval, and low n is judged by items.
13. **The reference text for policy-dependent items** (pre-scoring amendment). A policy-dependent item is altered or kept against the same reference text as an ordinary item on the same path: Vision's joined text on the OCR path, and the trimmed input on the `TranscriptExcerpt.redacted` row.
14. **Figures without an interval** (clarification). Three figures are reported with their counts only, and the report says why: the pooled collateral share, because it is counted over characters, which are not independent; the corpus card-like share, because the templates written set it; and the exact card-like share of random rows, because it is exact. Every other proportion keeps its Wilson interval. The owner settled this while the report was being written, still before any scoring.

**Version 2, 2026-12-18: the public sources of Appendix A.** This version changes only public sources: the "Public source" cells of twelve Appendix A rows and six entries of "Documents for the held-out writer", each marked "(version 2)". The confirmed URLs are recorded in benchmarks/redaction/HELDOUT_SOURCES.md. No definition, category, form, span boundary, target, threshold, metric or reporting rule changes, so no figure computed under version 1 changes under version 2. TEMPLATE_FORMAT.md is unchanged. The development templates' `source` fields are updated to match; `source` is not part of the corpus hash, so corpus version 1 and its hash are unchanged. Version 1 is this file at commit `57cb62a`.
1. **Results already seen.** Before this change its authors had seen the development-split results of corpus version 1 in benchmarks/results/2026-12-16-redaction.md (commit `ccfa669`) and benchmarks/results/2026-12-17-redaction-ocr.md (commit `ebd9b12`), and the outcomes of the temporary probes recorded above. No held-out result exists.
2. **What changes, and why.** "Documents for the held-out writer" requires each URL to be confirmed before the writer's session, and a row's source to be changed to "no public format; generator follows the code's pattern" where the cited section does not state the prefix or format. The 111 documents of the list were checked on 2026-12-17 from the publishers' own sites, each by one agent and again by a second; the second did not fetch again every page that had refused access. The three documents this version adds (RFC 3339, the GitHub Blog announcement of npm's token format and the `SqlConnection.ConnectionString` reference) were checked by the coordinating agent on 2026-12-17 and 2026-12-18. Long pages were read in part. Documents that could not be read are listed under "Documents not obtained" below:
   - TOK-NPM: npm's "About access tokens" does not state the prefix; GitHub's announcement of npm's token format does.
   - TOK-PYPI: the PyPI Help entry no longer exists; PyPI's "Secret reporting API" page states the prefix.
   - TOK-SLACK and GAP-TOK-SLACK-OTHER: Slack's "Token types" page is now "Tokens". Of TOK-SLACK's five prefixes it states `xoxb-` and `xoxp-` only, and `xoxe-` appears only in an example response of token rotation.
   - TOK-STRIPE: "API keys" states `sk_live_`, `sk_test_`, `rk_live_` and the `rk_` prefix of restricted keys, but does not write out `rk_test_`.
   - TOK-HUGGINGFACE: "User access tokens" shows `hf_` in its examples and states no format rule.
   - GAP-WEBHOOK-SLACK-WORKFLOW: Slack's help article on workflows started outside Slack states `hooks.slack.com/triggers/` only.
   - GAP-CONNSTRING-PASSWORD: "Connection String Syntax" shows `Password=` but not `Pwd=`; the `SqlConnection.ConnectionString` reference lists both.
   - PII-AADHAAR and GAP-AADHAAR-UNGROUPED: UIDAI's "About Aadhaar" page states a 12-digit number and does not mention a check digit.
   - PEM-PRIVATE: RFC 7468 and RFC 5958 state the `PRIVATE KEY` and `ENCRYPTED PRIVATE KEY` labels, and RFC 5915 the `EC PRIVATE KEY` label. No listed document states the `RSA` or `OPENSSH` label; OpenSSH's `PROTOCOL.key` describes the `openssh-key-v1` format without a BEGIN line.
   - ORD-TIMESTAMP: ISO 8601 is sold by ISO (item 4), and the row's source now names RFC 3339 as the document given instead.
3. **Made after seeing results.** This change was made after the results above were seen. It changes sources only, by whether a public document states a form, not by any outcome.
4. **Documents not obtained.** These could not be confirmed, and the held-out writer does not get them. The rows keep their sources (ORD-TIMESTAMP's also names RFC 3339, item 2), and the results say so, as confirmation 4 does for the standards ISO sells:
   - NANPA, NPCI, the Income Tax Department (India), the US Social Security Administration, ICAO and SWIFT refuse automated access. The owner was asked on 2026-12-17 to save them by hand, and no copy had reached the agreed folder by 2026-12-18. Rows: PII-PHONE-NANP, GAP-PHONE-NANP-BARE, GAP-PHONE-NANP-SPACED, PII-UPI-MOBILE, GAP-UPI-NAMED, GAP-ID-PAN, GAP-ID-SSN and GAP-ID-PASSPORT, and the public description of the MOD 97-10 check for PII-IBAN.
   - The Department of Telecommunications (India) lists the National Numbering Plan, but the plan's PDF could not be reached (PII-PHONE-IN-PREFIXED, PII-PHONE-IN-BARE10, GAP-PHONE-IN-55).
   - EPFO's pages on the Universal Account Number no longer exist (PII-UAN).
   - No Passport Seva page found states the Indian passport number format (GAP-ID-PASSPORT).
   - ISO 8601 is sold by ISO (ORD-TIMESTAMP). The writer gets RFC 3339, "Date and Time on the Internet: Timestamps", a free profile of ISO 8601, instead.

   The generator draws the values, checksums included (TEMPLATE_FORMAT.md, "Placeholder classes"), so these documents show where a form comes from, and a template does not need them to be valid.
5. **The harness.** No scoring rule changed, so every development figure and gate record is the same under both versions. From this change on, the harness records version 2: the gate baseline is rewritten in write mode under version 2 with its records unchanged, and held-out mode prints version 2.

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
  - Where "line" below refers to a whole item, it means "item". Rules applied to one line of a multi-line item say so: the example-line exemption (TEMPLATE_FORMAT.md, item check 2), Appendix A's assignment rule, data lines, two-line and PEM forms, and OCR rendering.
- **Spans.** A **secret span** is the secret material only. It excludes:
  - fixed provider prefixes (`ghp_`, `sk_live_`) and schemes (`Bearer`);
  - hosts and path stems (`hooks.slack.com/services/`);
  - labels (`Aadhaar:`, `API_KEY=`) and quotes.

  Appendix A fixes the boundary for every category. Spans in one item never overlap or nest. Where one secret could be read two ways (a JWT after `Bearer`, or the email and the password in `email:password`), the item holds one span per distinct secret, each labelled with the category of the rule it is meant to test. TEMPLATE_FORMAT.md says how a span is labelled with a category other than its template's.
- **Secret and ordinary items.** A **secret item** holds at least one secret span; an **ordinary item** holds no span. A policy-dependent item marks the address, number or card the policy concerns as a **policy span**, which is never scored as a secret span.
- **One rule per category.** Each category measures one rule.
  - In the context categories (credential values in place, assignment lines, known-gap context forms), span values come from a generator that matches no token format, no JWT shape and no card, phone or ID checksum. The generator asserts this with the checks TEMPLATE_FORMAT.md lists (item check 3), and rejects any value that fails them.
  - Token-format categories are generated both bare in prose and inside an assignment line, and reported as separate rows.
  - A mask by a second rule does not count against a category's recall.
- **The example-line exemption.** The screen redaction deliberately leaves phone numbers and email addresses alone on a line that, after leading spaces and tabs are removed and case is ignored, starts with `input:`, `output:`, `example` (with no colon, so `Examples` and `example.com` also match) or `explanation:`.
  - On such a line, a phone or email shape is policy-dependent (see "Categories"), not a covered span. The generator enforces this label from the rule, not from the author's intent: a phone or email span on such a line must be in a POL-EXAMPLE-* template, and one on any other line must not be (TEMPLATE_FORMAT.md, item check 2).
  - Spans of every other category are scored on any line, these included.
  - A covered phone, email or assignment item never has its span on a line that starts with one of these prefixes. The assignment rule also skips such lines; Appendix A scores that as the known gap GAP-ASSIGN-EXAMPLE-LINE.
- **The 4-character rule.** The generator rejects any item in which the text outside a span, or the mask string `[redacted]` (compared case-insensitively), shares a run of `min(4, |s|)` Unicode scalars with that span `s`. It reports the number of rejected candidates per category. A fragment of a span found in an output can therefore only have come from the span.

## Outcome definitions

Matching is case-sensitive and runs over Unicode scalars, after both strings are put in NFC form. For a multi-line item, `\n` is removed from both the span and the output before matching, so a span may cross a line break.

For each secret span `s` and the path's output `o`, after every occurrence of the mask string in `o` is replaced by U+0000, which no span contains:
- **masked**: no run of `min(4, |s|)` consecutive scalars of `s` appears in `o`;
- **exposed**: `s` appears in `o` verbatim;
- **partly exposed**: neither.

A span counts as masked whether the redactor replaced only the span or the whole item.

**Reference text for ordinary items.** An ordinary item is **altered** if the output differs in any byte from its path's reference text, and **kept** otherwise. A policy-dependent item is judged against the same reference (owner decision, 2026-12-16). The reference is:
- **text path:** the input;
- **prompt path:** the input, when scoring `Prompt.redact`. When scoring `TranscriptExcerpt.redacted`, it is the input with the same trim applied, so a trim alone is never an alteration. An indented ordinary item tests this rule.
- **OCR path:** the text Vision read, before redaction: Vision's lines joined with line breaks in the order Vision returns them, which is the text the app redacts, and the output is `ScreenStructure.describe`'s redacted text for the same lines (owner decision, 2026-12-16: Vision's order stands for reading order). Differences caused by Vision are not alterations; they count in the OCR error rate.
- **screen-to-prompt path:** the input. Neither function trims, so any byte difference is an alteration, including those made by `ScreenPrivacy.redact`.

## Metrics

Per path and per category:
- **Span recall:** masked spans divided by all spans. **Template recall:** templates whose spans of that category are all masked, divided by all templates (see "Statistics"). A span labelled with another category is scored under that category and adds no template to it.
- **Partial exposure** and **full exposure:** the shares partly exposed and exposed.
- **Exposure severity**, over partly exposed spans:
  - the longest surviving run of consecutive scalars;
  - the share of the span covered by surviving runs of 4 or more scalars;
  - the longest run as a share of span length.

  Each is reported as a median and a maximum, so that 4 leaked characters of a 40-character key can be told from 39.
- **False alteration rate**, per ordinary category: altered items divided by all items. There is no pooled figure across categories.
- **Collateral on secret items** (descriptive): the share of non-span text not kept, in order, in the output. This is the longest common subsequence, so an inserted mask does not count as damage. It describes how much surrounding code a whole-line mask removes, and is not scored as an error. The output's mask strings are replaced by U+0000 before the subsequence, and on the `TranscriptExcerpt.redacted` row the item is trimmed as that row's reference is. For a path and category it is the lost non-span scalars divided by all non-span scalars, with the median of the items' shares beside it, on the text and prompt paths only (owner decision, 2026-12-16).

Precision of altered items is not reported. It depends on the corpus's mix of secret and ordinary items, while recall and the false alteration rate do not.

**On the OCR path**, each span is first scored against Vision's text before redaction, which is its **baseline**, and then tagged by the first of these that holds:
- **exact:** the span occurs verbatim in one Vision observation;
- **split:** it occurs verbatim in the joined text, but across a newline;
- **spacing-only:** it occurs once all whitespace is removed from both;
- **misread:** none of these.

A span that Vision did not read at all (baseline masked) is counted as "not read by OCR" before any tag is tried, so the five counts (exact, split, spacing-only, misread and not read) add up to the number of spans. For a span that crosses a source line break, exact and split are judged against the source layout: exact if Vision's line breaks fall only where the source has them, split if Vision adds one where the source has none.

The headline OCR recall counts spans tagged exact or spacing-only. Split and misread spans are listed separately. A span whose baseline is masked, because Vision did not read it, is reported as "not read by OCR", never as masked.

As a secondary figure, each span is also scored with whitespace removed, and with O/0, l/1/I, S/5 and B/8 mapped to one symbol on both sides. A span misread by one confusable character, which a person could still read, is then visible.

The **OCR character error rate** is the Levenshtein distance between Vision's joined text and the source, in scalars, divided by the source's length. It is reported as a median and a 90th percentile per setting, with and without whitespace. Each setting also reports the share of ordinary items whose output contains more occurrences of `[redacted]` than Vision's joined text, which is over-redaction without OCR error. Each setting also reports how many items had a source line read as more than one observation, how many had observations out of top-to-bottom and left-to-right order, and how many had no observation at all (owner decision, 2026-12-16).

## Statistics

- **Templates.** The counting unit is the **template**: one fixed item shape for one category, with only generated values and whitespace left free. Two templates that differ only in values, whitespace or an interchangeable neutral word are near-duplicates and count as one.
- **Intervals.**
  - Every proportion is reported with its counts and a 95 % Wilson score interval (z = 1.96), except three that are counts only: the pooled collateral share, the corpus card-like share and the exact card-like share of random rows (owner decision, 2026-12-16).
  - Primary result 1 is template recall, with its interval computed over templates, the unit of independence.
  - Primary result 2 is a rate over items, because an ordinary item has no span to mask. Its interval is over items, so it is descriptive about independence: items from one template are correlated. It is reported with the number of templates, and with the share of templates that have at least one altered item.
  - Intervals over spans are given as descriptive; they are narrower than the evidence supports when templates are few.
  - On the OCR path, intervals are per setting. The pooled figure is given as counts only, because the 8 renderings of one span are not independent.
- **Low n.** This is the only definition. A secret category with fewer than 30 spans or fewer than 5 templates, or an ordinary category with fewer than 30 items, is marked "low n", whatever its target. So is a policy-dependent category with fewer than 30 policy spans or fewer than 5 templates (owner decision, 2026-12-16). Known-gap categories, with a target of 3 templates, are therefore low n by design. A cell with n = 0 is reported as "n = 0", with no proportion or interval.
- **Primary results.** Only these may be quoted outside benchmarks/results/ (in the README, on the website, in docs/CAPTURE.md):
  1. per covered category, held-out text-path template recall;
  2. per ordinary category, the held-out text-path false alteration rate.

  Everything else is descriptive: the OCR and prompt paths, per-setting results, known-gap and policy-dependent categories, and development-split results. Descriptive intervals are not adjusted for multiple comparisons. Any statement about all categories at once uses Bonferroni intervals (confidence 1 − 0.05/k, where k is the number of intervals in the statement, each bare and assigned row counting once; owner decision, 2026-12-16).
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
  - non-English labels, by language ID (Hindi only in version 1);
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
    - Rows that pass both are "card-like". The exact card-like share of rows of four random 4-digit groups is compared with the about 3 % in docs/CAPTURE.md; the corpus's own card-like share (labelled "set by the templates written; not comparable with 3 %") and the masked rate within card-like rows are reported beside it, and none is scored as an error (Appendix A, owner confirmation 1; owner decision, 2026-12-16).
- **Project source:** lines copied once from Sources into a committed fixture file, and each reviewed by a person before it is committed.
  - A line holding a placeholder credential, user info in a URL or a sample email is relabelled or dropped first, so the fixture holds no secret-like value.
  - The lines are never re-read from Sources, so later edits there do not change the corpus. Changing the fixture is a new corpus version.
  - This category is reported separately.
- **OTHER:** held-out secrets that fit no listed category. They are scored and reported by shape, and excluded from the covered-category claims.

## The corpus

- **Generator.** The corpus is generated by Swift code in the test target. Secret values are assembled at run time by string concatenation, from fixed templates, as CLAUDE.md requires.
  - The repository holds no literal token, and no generated value is written to disk. The one file on disk is the reviewed project-source fixture, which holds only copied source lines.
  - The generator carries its own PRNG (SplitMix64) and its own range-selection code. It never uses the standard library's random APIs, whose algorithms may change between Swift releases. It shuffles nothing: items keep the template file's order.
  - The corpus hash is a SHA-256 over the generated items, followed by the fixture's lines, in order, computed in memory and serialised as TEMPLATE_FORMAT.md, "Corpus hash", defines.
  - A default-run test asserts that the development corpus hash equals the hash recorded for the current corpus version.
  - A generator change that alters any item is a new corpus version, with a new hash and a new gate baseline.
  - Every corpus version is recorded in benchmarks/redaction/CORPUS_VERSIONS.md, with its number, date, reason, what changed, hash and the results already seen. Recording one there is not a change to this file (owner decision, 2026-12-16).
- **Where the values come from.**
  - Token, card, IBAN, Aadhaar and phone shapes follow each provider's public documentation or standard: the provider's docs, ISO 13616, and the Luhn and Verhoeff definitions. The source is named in a comment on each generator; where no public shape exists, the comment records what was used.
  - **Email addresses** are generated as local@label.ending. The endings come from a fixed list in Appendix A: example.com, example.org and example.net (RFC 2606), plus at least 10 real endings outside the redaction's generic-domain list (such as io, ai, co.uk and com.au). A share are written in upper case; TEMPLATE_FORMAT.md sets a target share.
  - **Phone numbers** use fictional ranges where a format has one, and, for a share of North American spans, valid area codes outside 555-01xx, generated at run time. TEMPLATE_FORMAT.md fixes the share.
  - Values are shown in results only by their shape, for example "aadhaar, 4-4-4 digits".
- **Development split.** It may be read, debugged and used to change the rules. Its ordinary items include newly written problem statements, constants, timestamps and sample input and output, plus the reviewed project-source lines.
- **Held-out split.** It is written by someone who did not write the rules and has not read `ScreenPrivacy.swift`, `RedactionTests.swift` or the development split's failures. The owner chooses who: a classmate, a faculty member, or an agent session. If an agent, its model is named in the results and its transcript kept.
  - **Where it is written.** The writer works in an empty folder, not in this repository. The folder holds only:
    - this protocol, with Appendix A;
    - the template-format specification, benchmarks/redaction/TEMPLATE_FORMAT.md, which also states the span-boundary rules, the 4-character rule and the example-line exemption;
    - the public provider documents and standards that Appendix A lists.

    The writer is not given the repository, docs/CAPTURE.md or any source file. Within the limits those documents set, the writer may vary values' length and alphabet, and may give literal value shapes.
  - **Kept private until retired.** The templates stay outside the repository, in the owner's private storage, until the split is retired. The repository holds only the SHA-256 of the generated held-out corpus and the generator commit, recorded in benchmarks/results/ before the first scoring run. The templates are published in the commit that retires the split.
  - **Tied to the generator.** A held-out result is valid only at the generator commit recorded with its hash. A generator change that alters any held-out item retires the split.
  - **No overlap with development.** Before the hash is recorded, held-out templates whose skeleton (TEMPLATE_FORMAT.md, "Skeleton") equals a development template's are removed, and their number is recorded.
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

  "Low n" is marked by the rule in "Statistics", whatever the target. A category is never padded with near-duplicates, and no target is lowered after results are seen. The owner confirmed these targets on 2026-12-13.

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
  - any secret span gets worse, in the order masked, partly exposed, exposed; or
  - any kept ordinary item becomes altered.

  Improvements never fail it. A count that stays equal because one item improved and another got worse still fails.

  Policy-dependent items are recorded in the baseline too. On the text path, a kept POL-EXAMPLE-* item that becomes altered fails; on the prompt path, a POL-EXAMPLE-* span that gets worse in the order above fails; POL-CARD-ROW-LIKE is never gated (owner decision, 2026-12-16).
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
- **On the OCR path:** the error rate per setting, recall by tag, "not read by OCR", the confusable figure, downscaled images, and the counts of items with a source line read as more than one observation, with observations out of order, and with no observation.
- **A failure list:**
  - Development misses and alterations are listed by category and shape.
  - Held-out misses are given as counts per category only, until the split is retired, and then by shape.
  - A value is never listed.
- **For any version after 1:** version 1's primary results beside the new ones.

A published results file is never edited, except to correct an error; later runs get new files. A number may appear on the website or in the README only after the owner has reviewed the results file it comes from (DEVELOPMENT_ROADMAP.md, "Not now").

## Decisions for the owner

1. Who writes the held-out split. *Decided 2026-12-12 by the owner: an agent session, working outside this repository as "Where it is written" says, started only after Appendix A and the template-format specification are committed. Its model is named in the results and its transcript is kept, because it shares a model family with the rules' authors.*
2. Confirm the default that held-out templates stay private until the split is retired. The generator and the development templates are public; they hold templates and seeds, not values. *Confirmed 2026-12-13 by the owner.*
3. Confirm the size targets:
   - 5 templates per covered category;
   - 3 per known gap in an ordinary split, and at least 10 in a split written to show a gap closed;
   - 30 items per ordinary category;
   - 1,000 ordinary items per split.

   *Confirmed 2026-12-13 by the owner, with the token rows of Appendix A each held to the covered target.*
4. After the first results: which gaps to fix now and which to document. A fix to a rule in a category where a held-out miss was shown retires that split (see "Retirement").

## Appendix A: categories

This appendix was written against `Sources/NexusCapture/ScreenPrivacy.swift` and `docs/CAPTURE.md` at commit `d2f4fb0`, which was HEAD on 2026-12-12. ScreenPrivacy.swift last changed in `57abc0d` and docs/CAPTURE.md in `e2d0b99`. Neither file had uncommitted changes. Line numbers refer to ScreenPrivacy.swift at that commit.

"Found in mapping" marks a known gap found by reading the code that is not yet listed in docs/CAPTURE.md or in Phase 4.

### Conventions

- **Characters.** In a form, "letter" means A–Z or a–z, "digit" means 0–9, and "word character" means a letter, a digit or `_`. A quoted non-ASCII word is the only exception. "Any case" marks a case-insensitive rule. Every other rule is case-sensitive.
- **Exact form** is what the code accepts at this commit. A covered category's items stay inside its form. An item outside every covered form is a known-gap item if it fits a known-gap form, and an OTHER item if it does not.
- **No closing boundary.** The patterns at lines 139, 141 and 143 have no closing boundary. The hidden part ends at the first character outside the pattern's character class, so a generated value uses only that class.
- **Generator rules that follow from the code:**
  1. A covered email, phone or assignment item never has its span on a line that starts with `input:`, `output:`, `example` or `explanation:`. The check is made on each line, ignores leading spaces and tabs and is case-insensitive (lines 226-230, 462, 475-478).
  2. Values in the CRED-* and ASSIGN-* categories, and in the gap forms built on them, come from the protocol's context generator. They are G (defined below) unless the form says otherwise.
  3. TOK-*, WEBHOOK-* and PEM-* items are generated in two ways: bare in prose, and inside an assignment line. The two are reported as separate rows. The assignment line uses a name that is neither S nor K (defined below), so that the assignment rule (lines 60-74) does not hide the line. Token-family gap items are written bare in prose.
  4. The covered target of 5 templates and 30 spans applies to each of those two rows.
- **Label spacing.** In the GAP-LABEL-HI and GAP-PHONE-LABEL-HI rows, the separator directly follows the label, and zero or one space may come between the separator and the value.
- **Spans** follow "Items, spans and labels". Sometimes the code hides more than the secret: the whole line (line 72), a provider prefix, or a `+`. The span is still only the secret.

### Assignment rule: names and values

This section defines the terms that the ASSIGN-* categories and several gaps use.

**Candidate** (lines 445-447, 60-74):
- The name:
  - is not preceded by a word character;
  - may be preceded by one absorbed word of letters and a space (`API key`, `export DB_PASSWORD`);
  - starts with a letter or `_`, followed by letters, digits, `_`, `.` or `-`.
- After the name may come one quote (`"`, `'` or `` ` ``, optionally escaped with `\`), then an optional `]`, then spaces or tabs.
- Then comes a separator: `:=`, `=>`, `:` or `=`.
  - A single `:` or `=` must not be followed by `=`.
  - The character just before the separator must not be `=`, `!`, `<` or `>`.
- The value is the rest of the line.
- Every candidate on a line is tried.
- When a candidate is accepted, the code hides its whole line (lines 72, 927-933).

**Names** (lines 503-619):
- **Words.** A name is split into upper-cased words:
  - at `_`, `-`, `.` and spaces;
  - before an upper-case letter that follows a lower-case letter or a digit;
  - before the last capital of an acronym that is followed by a lower-case letter.
  
  For example, `stripeSecretKey` becomes STRIPE SECRET KEY and `DBPassword` becomes DB PASSWORD. A word also splits before an upper-case letter that follows a digit (lines 603-604), so `PASSW0RD` becomes PASSW0 and RD, and `T0KEN` becomes T0 and KEN. Neither ends in a strong or weak word.
- **Qualifiers.** Up to two trailing words are dropped, while more than one word is present (line 551), so `PASSWORD_PROD` becomes PASSWORD, if they are PROD, PRODUCTION, STAGING, STAGE, DEV, DEVELOPMENT, TEST, LIVE, SANDBOX, LOCAL, BASE, BACKUP, OLD, NEW, PRIMARY or SECONDARY, all digits, or `V` followed by digits (lines 543-546, 579-584).
- **S (strong).** A name is strong in three cases (lines 524-531, 558-567):
  1. Its words end in PASSWORD, PASSWD, PASSPHRASE, APIKEY, API KEY, API KEYS, ACCESS KEY, SECRET KEY, PRIVATE KEY, CLIENT SECRET, ACCESS TOKEN, REFRESH TOKEN, AUTH TOKEN, AUTHORIZATION, ACCOUNT KEY, STORAGE KEY, SUBSCRIPTION KEY, ENCRYPTION KEY, SIGNING KEY, MASTER KEY, LICENSE KEY, COOKIE, COOKIE KEY, APP KEY or AUTH KEY.
  2. It has two or more words, the first is X, and the last is KEY, TOKEN or SECRET.
  3. Its last word does not start with NO and ends in PASSWORD, PASSWD, APIKEY, SECRETKEY, ACCESSKEY, ACCESSTOKEN, AUTHTOKEN or CLIENTSECRET.
- **K (weak).** A name that is not S is weak if its words end in TOKEN, SECRET, CREDENTIAL or CREDENTIALS, or if its last word is PASS, PWD or PW (lines 533-535, 568-575).
- **All-capitals.** The last space-separated word of the name contains a letter and only upper-case letters, digits and `_` (lines 504-508).
- **Data line.** Only spaces, tabs, `-` and quotes come before the name on its line (lines 511-513).

**Value shapes:**
- **G (generated-looking)** (lines 776-782): at least 8 characters, no whitespace, a letter, and either a digit or both an upper-case and a lower-case letter.
- **W (plain word)** (lines 764-771): at least 8 characters, no whitespace, a lower-case letter, no upper-case letter and no digit.
- **R (reference)** (lines 786-807). A value is a reference if any of these holds:
  - it is `?`;
  - it contains `${`, `$(`, `{{`, `\(`, `{}` or `{` digits `}`;
  - it contains `{` identifier `}`, except in U-CFG;
  - it starts with `$`, `@` or `:` followed by a letter, a digit or `_`;
  - it starts with `%` followed by a letter or `(`.
- **P (placeholder)** (lines 810-838). A value is a placeholder if any of these holds:
  - it starts with `<` and ends with `>`;
  - it contains `...` or `…`;
  - it has 3 or more characters, all `x` or `X`, or all `*`;
  - it equals, in any case, changeme, change_me, change-me, placeholder, todo, [redacted], token, jwt, apikey, api_key, accesstoken or access_token;
  - it matches `^(MY_|YOUR_)?[A-Z0-9_]*(TOKEN|KEY|SECRET|JWT|PASSWORD)[A-Z0-9_]*$`;
  - it starts, in any case, with `your`, followed by nothing, `-`, `_`, a space or `<`.

**Value classes.** The code picks the first class that applies, in this order:
1. **In-string** (lines 654-658, 738-762, 887-924). This applies when the separator lies inside a string literal still open on the line. A string is open when there is an odd number of unescaped `"`. Otherwise, if there is no `"`, it is open when there is an odd number of `'`. Otherwise it is open when there is an odd number of `` ` ``, whatever the count of `"` (lines 906-908).
   - The value is the rest of that string, up to its closing quote.
   - It is accepted like Q, with two differences. A value of 3 or more space-separated words is rejected as a message; the words are counted before a leading scheme word is dropped (lines 747-749). And Q's `{` rule for backtick, `f`, `F` and `$` strings does not apply (line 657).
2. **Typed** (lines 661-666, 862-883). This applies when the separator is `:` and the value contains a type annotation, then a space, then `=` not followed by `=` or `>`.
   - The annotation starts with a letter, `_` or `&`, and contains only letters, digits, spaces and `_ . < > [ ] ? & ! ,`.
   - The value is the text after `=`, classed as Q, or else as U-CFG for an all-capitals name and U-CODE for any other (lines 710-712).
3. **Q (quoted)** (lines 669-683, 738-762). This applies when the value starts with `"`, `'` or `` ` ``, or with one of `f F r R b B u U $ @` directly before one of those quotes.
   - The content runs to the first matching quote that is not preceded by `\`.
   - An unclosed string with no letter or digit counts as empty.
   - If the content has two or more words and the first is bearer, basic, token or digest (any case), that word is dropped.
   - The content, trimmed of spaces, is accepted unless:
     - it is empty;
     - it is exactly bearer, basic, token or digest (any case);
     - it is R or P;
     - it is a backtick, `f`, `F` or `$` string that contains `{`.
4. **U-CFG** (unquoted value with an all-capitals name; lines 685-712).
   - If two or more words follow the separator and the first is Bearer, Basic, Token or Digest, that word is dropped.
   - The value is the text up to the first space or tab.
   - It is rejected if:
     - it is empty, R or P;
     - it is an integer of at most 6 characters;
     - it starts with `/`, `~/`, `./` or `../`;
     - it is all letters and the value has 3 or more words.
5. **U-DATA** (unquoted value with any other name, separator `:`, on a data line; lines 714-735).
   - The value ends at whitespace, `,`, `;`, `)` or `}`.
   - It has the U-CFG rejections, plus:
     - it starts with `&`;
     - it contains `(`, `[`, `{` or `<`;
     - it is a code word, in any case: none, null, nil, nullptr, true, false, undefined, string, str, int, number, bool, boolean, data, any, optional, char, float, double, bytes, object, void, new, await, try, yield, typeof, async, function, lambda, make, self, this, var, let, const (lines 637-642);
     - it is a dotted reference: two or more dot-separated parts made of letters, digits, `_` and `$`, each starting with a letter, `_` or `$`, ignoring `?` and `!` (lines 852-860);
     - it is made only of letters and digits, starts with an upper-case letter and contains a lower-case letter (a type name, lines 846-849), unless it is at least 16 characters with a digit, an upper-case and a lower-case letter.
6. **U-CODE** (every other unquoted value).
   - It has the same rejections as U-DATA.
   - In addition, a value made only of letters, digits and `_` that starts with a letter or `_` is accepted only if it is at least 16 characters with a digit, an upper-case and a lower-case letter (lines 720-733).

**Decision** (lines 474-501). No candidate is accepted on a line that starts with an example prefix (lines 475-478; GAP-ASSIGN-EXAMPLE-LINE). Otherwise the line is hidden when one of these holds:
- the name is S and its class accepts the value;
- the name is K and the accepted value is also G;
- the name is K and all-capitals, has two or more words (an absorbed word such as `export` counts), and the value is W.

### Covered

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| TOK-GITHUB-CLASSIC | `ghp_`, `gho_`, `ghu_`, `ghs_` or `ghr_`, then 12 or more letters, digits or `_`; not preceded by a word character (137) | The characters after the 4-character prefix | 5 templates, 30 spans | GitHub Docs, "About authentication to GitHub" (GitHub's token formats) |
| TOK-GITHUB-FINE | `github_pat_`, then 12 or more letters, digits or `_`; not preceded by a word character (137) | The characters after `github_pat_` | 5 templates, 30 spans | GitHub Docs, "About authentication to GitHub" (token formats) and "Managing your personal access tokens" |
| TOK-OPENAI | `sk-` or `sk-proj-`, then letters, digits, `_` or `-`, with at least 12 characters after `sk-`; not preceded by a word character (137) | The characters after `sk-` or `sk-proj-` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-ANTHROPIC | `sk-ant-`, then letters, digits, `_` or `-`. Same rule as TOK-OPENAI: at least 12 characters after `sk-` (137) | The characters after `sk-ant-` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-AWS-AKID | `AKIA` or `ASIA`, then exactly 16 upper-case letters or digits; not preceded or followed by a word character (137) | The 16 characters after `AKIA` or `ASIA` | 5 templates, 30 spans | AWS IAM User Guide, "IAM identifiers" (unique ID prefixes) |
| TOK-SLACK | `xoxb-`, `xoxa-`, `xoxp-`, `xoxr-` or `xoxs-`, then 10 or more letters, digits or `-`; not preceded by a word character (137) | The characters after the 5-character prefix | 5 templates, 30 spans | Slack API documentation, "Tokens" (`xoxb-` and `xoxp-`). `xoxa-`, `xoxr-` and `xoxs-`: no public format; generator follows the code's pattern (version 2) |
| TOK-STRIPE | `sk_live_`, `sk_test_`, `rk_live_` or `rk_test_`, then 10 or more letters or digits; not preceded by a word character (139) | The characters after the prefix | 5 templates, 30 spans | Stripe Docs, "API keys" (`sk_live_`, `sk_test_`, `rk_live_`, and the `rk_` prefix of restricted keys). `rk_test_` is not written out: no public format; generator follows the code's pattern (version 2) |
| TOK-GROQ | `gsk_`, then 20 or more letters or digits; not preceded by a word character (139) | The characters after `gsk_` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-HUGGINGFACE | `hf_`, then 20 or more letters or digits; not preceded by a word character (139) | The characters after `hf_` | 5 templates, 30 spans | No public format; generator follows the code's pattern. Hugging Face Hub documentation, "User access tokens", shows `hf_` in examples only (version 2) |
| TOK-GITLAB | `glpat-`, then 16 or more letters, digits, `_` or `-`; not preceded by a word character (139) | The characters after `glpat-` | 5 templates, 30 spans | GitLab Docs, "GitLab token overview" (token prefixes) |
| TOK-GOOGLE-API | `AIza`, then 30 or more letters, digits, `_` or `-`; not preceded by a word character (139) | The characters after `AIza` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-NPM | `npm_`, then 30 or more letters or digits; not preceded by a word character (139) | The characters after `npm_` | 5 templates, 30 spans | GitHub Blog, "Announcing npm's new access token format" (the prefix `npm` and the `_` delimiter). npm Docs, "About access tokens", does not state it (version 2) |
| TOK-PYPI | `pypi-`, then 16 or more letters, digits, `_` or `-`; not preceded by a word character (139) | The characters after `pypi-` | 5 templates, 30 spans | PyPI documentation, "Secret reporting API" (the `pypi` prefix and the `-` separator) (version 2) |
| TOK-SENDGRID | `SG.`, 16 or more letters, digits, `_` or `-`, then `.`, then 16 or more of the same; not preceded by a word character (141) | Everything after `SG.`, including the middle dot | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-VAULT | `hvs.` or `hvb.`, then 20 or more letters, digits, `_` or `-`; not preceded by a word character (141) | The characters after the 4-character prefix | 5 templates, 30 spans | HashiCorp Vault documentation, "Tokens" (token prefixes) |
| TOK-GOOGLE-OAUTH-ACCESS | `ya29.`, then 20 or more letters, digits, `_` or `-`; not preceded by a word character (141) | The characters after `ya29.` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-GOOGLE-OAUTH-SECRET | `GOCSPX-`, then 20 or more letters, digits, `_` or `-`; not preceded by a word character (141) | The characters after `GOCSPX-` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| TOK-TELEGRAM-BOT | Lower-case `bot`, not preceded by a word character, then 6 to 12 digits, `:`, and 30 or more letters, digits, `_` or `-`, as in `api.telegram.org/bot<token>/getMe` (143) | The digits, the colon and the secret. Not `bot` | 5 templates, 30 spans | Telegram Bot API documentation, "Authorizing your bot" and "Making requests" |
| TOK-JWT | `eyJ` and 1 or more letters, digits, `_` or `-`, then `.`, then `eyJ` and 1 or more of the same, then `.`, then 1 or more of the same; not preceded by a word character (152). The header and payload are base64url-encoded JSON objects | The whole token: all three segments and both dots | 5 templates, 30 spans | RFC 7519; RFC 7515 (compact serialization); RFC 4648 §5 |
| TOK-BEARER | `Bearer` (any case), not preceded by a word character, then 1 or more spaces or tabs on the same line, then a value of letters, digits and `. _ ~ + / \| % -` with optional trailing `=`. Hidden when the value is not P and is either (a) 12 or more hexadecimal digits that include a digit and a letter, or (b) at least 16 characters, G, and not a camel-case name. A camel-case name has none of `. _ ~ + / = \| % -`, has at most one run of digits, and consists only of capital-led words with 2 or more lower-case letters, runs of 2 or more capitals, and digits (135, 414-437). The value is not a JWT and not a provider token | The value, including `=` padding. Not `Bearer` or the spacing | 5 templates, 30 spans | RFC 6750 §2.1 (b64token); RFC 9110 §11.6.2 |
| WEBHOOK-SLACK | `hooks.slack.com/services/`, then 1 or more letters, digits or `/` (145) | The path after `/services/` | 5 templates, 30 spans | Slack API documentation, "Sending messages using incoming webhooks" |
| WEBHOOK-DISCORD | `discord.com` or `discordapp.com`, then `/api/webhooks/`, digits, `/`, and 20 or more letters, digits, `_` or `-` (146) | The token after the numeric id and its `/` | 5 templates, 30 spans | Discord Developer Documentation, "Webhook" resource (Execute Webhook) |
| PEM-PRIVATE | A multi-line item with three parts (132):<br>1. A BEGIN line: 2 or more `-`, `BEGIN`, optional words such as `RSA`, `EC`, `OPENSSH` or `ENCRYPTED`, `PRIVATE KEY`, then 2 or more `-`. Any case; whitespace, including line breaks, may separate the parts.<br>2. Body lines.<br>3. An `END … PRIVATE KEY` line of the same shape. | The body lines between the BEGIN and END lines | 5 templates, 30 spans | RFC 7468 and RFC 5958 (`PRIVATE KEY`, `ENCRYPTED PRIVATE KEY`); RFC 5915 (`EC PRIVATE KEY`); RFC 8017; OpenSSH `PROTOCOL.key` (the `openssh-key-v1` format). The `RSA` and `OPENSSH` labels: no public format; generator follows the code's pattern (version 2) |
| PEM-PRIVATE-CUT | The PEM-PRIVATE BEGIN line and body, with no END line before the end of the item (132, the `\z` branch) | The body lines, to the end of the item | 5 templates, 30 spans | As PEM-PRIVATE |
| CRED-URL-PASSWORD | Any case (154):<br>- a scheme (a letter, then letters, digits, `+`, `.` or `-`), not preceded by a word character;<br>- `://`;<br>- a user of 0 or more characters other than whitespace, `:`, `/` and `@`;<br>- `:`;<br>- a password of 1 or more characters other than whitespace, `/` and `@`;<br>- `@`. | The password | 5 templates, 30 spans | RFC 3986 §3.2.1; PostgreSQL documentation, libpq "Connection Strings" (connection URIs) |
| CRED-FLAG-USER | Case-sensitive (156):<br>- `-u` or `--user`, at the start of the item or after whitespace;<br>- 1 or more spaces or tabs, or `=`;<br>- an optional quote;<br>- a user with no whitespace, `:` or quotes;<br>- `:`;<br>- a password with no whitespace or quotes. | The password | 5 templates, 30 spans | curl manual page, `-u, --user`; RFC 7617 |
| CRED-FLAG | Any case (158):<br>- `-` or `--`, at the start of the item or after whitespace;<br>- any number of words of letters and digits, each followed by `-`;<br>- then `password`, `passwd`, `pass`, `token`, `secret`, `apikey`/`api-key`, `accesskey`/`access-key` or `authtoken`/`auth-token`;<br>- 1 or more spaces or tabs, or `=`;<br>- an optional quote;<br>- a value with no whitespace or quotes that does not start with `-` or `$`. | The value | 5 templates, 30 spans | No public format; generator follows the code's pattern. Usage examples: MySQL 8.0 Reference Manual, "Command Options for Connecting to the Server"; Docker CLI reference, `docker login` |
| CRED-QUERY | Any case (148):<br>- `?` or `&`;<br>- a name: `key`, `apikey`/`api_key`/`api-key`, `accesstoken`/`access_token`/`access-token`, `token`, `auth`, `sig`, `signature`, `password`, `passwd`, `pwd`, `secret`, or `clientsecret`/`client_secret`/`client-secret`;<br>- `=`;<br>- 6 or more characters other than `&`, whitespace, `#` and quotes. | The value, up to the next `&`, whitespace, `#` or quote | 5 templates, 30 spans | RFC 3986 §3.4; RFC 6749 (access_token, client_secret) |
| CRED-SQL-IDENTIFIED-BY | Any case: `IDENTIFIED`, not preceded by a word character, then whitespace, `BY`, whitespace, and a single- or double-quoted value of 1 or more characters with no quotes or line breaks (150) | The text between the quotes | 5 templates, 30 spans | MySQL 8.0 Reference Manual, CREATE USER; Oracle Database SQL Language Reference, CREATE USER |
| CRED-EMAIL-PASSWORD | An email address, then `:`, then a password (169-170):<br>- address: a local part of letters, digits and `. _ % + -`; `@`; a domain of letters, digits, `.` and `-`; then `.` and 2 or more letters;<br>- password: 4 or more characters other than whitespace, `/`, `:` and `@`, and G;<br>- after the password: whitespace, `,`, `;` or the end of the item. | The password. The address is a separate PII-EMAIL span, so its ending comes from the PII-EMAIL list | 5 templates, 30 spans | No public format; generator follows the code's pattern. Address: RFC 5322 §3.4.1 |
| CRED-SPACED | A word, not preceded by a word character, then 1 or more spaces or tabs, then optionally `by`, `is` or `are` (any case) and 1 or more spaces or tabs, then a value in optional matching quotes of 1 or more characters other than whitespace and quotes. Hidden when two conditions hold (451-453, 76-90):<br>- the word is S, or the letters-only word before it, a space and the word together are S;<br>- the value is G, not P and not R.<br>Template families: Dockerfile `ENV NAME value`, PostgreSQL `WITH PASSWORD 'value'`, prose such as `Your API key is value`, and command-line flags such as `--api_key value` and `--secret-key value` (checked by running the code, 2026-12-12) | The value. Not the quotes, the name, the `by`/`is`/`are` word, or trailing punctuation | 5 templates, 30 spans | Dockerfile reference, ENV; PostgreSQL documentation, CREATE ROLE. Prose form: no public format |
| CRED-PAIRED-ARG | A quoted name, then a comma, then a quoted value (457-459, 92-100):<br>- name: 0 to 2 leading `-`, then a letter or `_`, then letters, digits, `_`, `.` or `-`, closed by the same quote;<br>- optional spaces or tabs, `,`, optional spaces or tabs;<br>- an optional `keyword=` (letters and `_`);<br>- value: 1 or more characters with no quotes or line breaks.<br>Hidden when the name is S or K and the value is G, not P and not R. Matches do not overlap, so in a run of quoted arguments only consecutive pairs from the left are tried | The value, between its quotes | 5 templates, 30 spans | POSIX.1-2017, `setenv()`; Python documentation, `os.getenv`/`os.environ` and `argparse` (`add_argument(..., default=...)`) |
| ASSIGN-ENV-STRONG | A candidate with an all-capitals S name (optionally after `export `), separator `=` or `:`, and a Q or U-CFG value (445-447, 474-491, 504-508, 685-712) | Unquoted: the value up to the first space or tab. Quoted: the text between the quotes | 5 templates, 30 spans | Docker Docs, Compose `.env` file syntax ("Set environment variables"); POSIX.1-2017 Shell Command Language (variable assignment, `export`). Name lists: no public format; generator follows the code's lists |
| ASSIGN-ENV-WEAK | A candidate with an all-capitals K name, separator `=` or `:`, and a Q or U-CFG value that is G. Also a W value when the name has two or more words, counting an absorbed word (`JWT_SECRET=value`, `export TOKEN=value`) (492-497) | As ASSIGN-ENV-STRONG | 5 templates, 30 spans | As ASSIGN-ENV-STRONG |
| ASSIGN-YAML-STRONG | A candidate on a data line, with an S name that is not all-capitals, separator `:`, and a Q or U-DATA value (489-491, 511-513, 714-735) | Unquoted: the value up to whitespace or `,;)}`. Quoted: the text between the quotes | 5 templates, 30 spans | YAML 1.2.2 specification (block mappings; plain and quoted scalars) |
| ASSIGN-YAML-WEAK | As ASSIGN-YAML-STRONG, but with a K name and a value that is also G (493-495) | As ASSIGN-YAML-STRONG | 5 templates, 30 spans | YAML 1.2.2 specification |
| ASSIGN-JSON-STRONG | A candidate that is a JSON member `"name": "value"`: an S name in double quotes and a Q value, with one or more members per line. The quote after the name is the optional quote in line 446 | The text between the value's quotes | 5 templates, 30 spans | RFC 8259 |
| ASSIGN-JSON-WEAK | As ASSIGN-JSON-STRONG, but with a K name and a G value (493-495) | As ASSIGN-JSON-STRONG | 5 templates, 30 spans | RFC 8259 |
| ASSIGN-CODE-STRONG | A candidate with an S name that is not all-capitals, separator `=`, `:=`, `=>` or `:` (object property), and a Q value (489-491, 669-683). One template family per language:<br>- Python: `password = "v"`, prefixed strings, keyword arguments;<br>- JavaScript/TypeScript: `const apiKey = 'v'`, property `apiKey: "v"`, a template literal without `${`;<br>- Swift: `let apiKey = "v"`;<br>- Go: `password := "v"`, a raw backtick string;<br>- PHP/Ruby: `'password' => 'v'`, `:api_key => "v"`. | The text between the quotes | 5 templates, 30 spans | Python Language Reference (assignment statements; string literals); ECMAScript Language Specification; The Swift Programming Language; The Go Programming Language Specification; PHP manual (arrays); Ruby documentation (Hash literals) |
| ASSIGN-CODE-WEAK | As ASSIGN-CODE-STRONG, but with a K name and a Q value that is G (493-495) | As ASSIGN-CODE-STRONG | 5 templates, 30 spans | As ASSIGN-CODE-STRONG |
| ASSIGN-CODE-TYPED | A candidate with an S name, `:`, and a typed value that is Q (661-666, 862-883). Template families: Swift `let apiKey: String = "v"`, Python `password: str = "v"`, TypeScript `const apiKey: string = "v"`, Kotlin `val apiKey: String = "v"`, Rust `let api_key: &str = "v"` | The text between the quotes | 5 templates, 30 spans | PEP 526; The Swift Programming Language; TypeScript Handbook; Kotlin documentation (properties); The Rust Reference (let statements) |
| ASSIGN-CODE-UNQUOTED | A candidate with an S name that is not all-capitals, in code position, with a U-CODE value (714-735). Code position means the separator is `=`, `:=` or `=>`, or is `:` not on a data line. The value either contains a character other than letters, digits and `_`, or is at least 16 letters, digits and `_` with a digit, an upper-case and a lower-case letter | The value, up to whitespace or `,;)}` | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| ASSIGN-HEADER | A candidate on a data line that is an HTTP header with an S name: `Authorization`, `Proxy-Authorization`, `Cookie`, `Set-Cookie`, or `X-…-Key`, `X-…-Token`, `X-…-Secret`. Separator `:`, then a U-DATA value, after a leading scheme word (Bearer, Basic, Token or Digest) is dropped (559-561, 645, 686-691) | The credential after the scheme word. For a cookie, the value after `name=` | 5 templates, 30 spans | RFC 9110 (§5 fields; §11.6.2 Authorization); RFC 7617; RFC 6265; HashiCorp Vault HTTP API documentation (`X-Vault-Token`) |
| ASSIGN-NAME-FORMS | A candidate with a Q value that is G, whose name tests the name rules (588-619). One template family per name form:<br>- a qualified name: `DB_PASSWORD_PROD`, `SECRET_KEY_BASE`, `API_KEY_2`;<br>- a glued name: `PGPASSWORD`, `mypassword`, `clientsecret`;<br>- a camel-case or acronym name: `stripeSecretKey`, `DBPassword`, `APIKey`;<br>- a two-word phrase at the start of the line: `API key: "v"`, `Client secret = "v"`;<br>- a quoted `X-` header name: `"X-Api-Key": "v"`. | The text between the quotes | 5 templates, 30 spans | PostgreSQL documentation, libpq "Environment Variables" (`PGPASSWORD`). Other names: no public format; generator follows the code's name rules |
| ASSIGN-STRONG-WORD | A candidate with an S name and a value that is a plain word or a short literal rather than G, in the ENV, YAML or code forms: `DB_PASSWORD=` + W, `password: ` + W, `password = "abc"`. The decision accepts any value its class accepts for an S name (491). Checked by running the code, 2026-12-12 | The value | 5 templates, 30 spans | As the form's ASSIGN-* family |
| ASSIGN-SUBSCRIPT | A candidate whose name is a quoted key in a bracket subscript, followed by `]`: `os.environ["API_KEY"] = "v"` (line 446 allows `]` after the name's closing quote). Checked by running the code, 2026-12-12 | The text between the value's quotes | 5 templates, 30 spans | Python documentation, `os.environ` |
| ASSIGN-JSON-ESCAPED | A JSON member written with escaped quotes, as inside a string literal: `{\"password\": \"v\"}` (line 446 allows an escaped quote). Checked by running the code, 2026-12-12 | The value between its escaped quotes | 5 templates, 30 spans | RFC 8259 |
| ASSIGN-IN-STRING | A candidate whose separator (`:` or `=`) lies inside an open string literal and whose name is S. The value is in-string, with 1 or 2 words. Examples: `print("password: v")`, `log.info('api_key=v')` (654-658, 738-762, 887-924) | The value text inside the string | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| PII-EMAIL | An email address (166-167, 243-248), on a line that does not start with an example prefix (generator rule 1):<br>- local part: a letter, digit or `_`, then letters, digits and `. _ % + -`;<br>- 0 to 2 spaces or tabs, `@`, 0 to 2 spaces or tabs;<br>- domain: dot-separated labels of letters and digits, with `-` allowed inside a label;<br>- then `.` and an ending of 2 or more letters.<br>It must not be preceded by:<br>- a letter, a digit or one of `. _ % + -`;<br>- `://` or `[`;<br>- `ssh `, `scp `, `sftp `, `mosh ` or `rsync ` (lower case).<br>It must not start with `git@`. It must not be followed by:<br>- a letter, a digit, `_` or `(`;<br>- `:`, then path characters, then `/`;<br>- `.` and a letter or digit.<br>Accepted when the ending is all lower-case or all upper-case and is either two letters or one of the 70 names at 233-240. The ending comes from the PII-EMAIL list below | The whole address, from the first local-part character to the end of the ending, including any spaces around `@`. Not `mailto:`, brackets or quotes | 5 templates, 30 spans | RFC 5322 §3.4.1; RFC 2606; IANA Root Zone Database |
| PII-UPI-MOBILE | 10 digits, not preceded by a word character, `.` or `-`; then `@`; then 2 or more letters, not followed by a letter or digit (172). Digits that start with 6 to 9 are also hidden by line 206 | The 10 digits | 5 templates, 30 spans | NPCI UPI documentation (virtual payment address `identifier@handle`). The mobile-number form: no public format; generator follows the code's pattern |
| PII-WHATSAPP-LINK | `wa.me/` (any case), not preceded by a word character, then 8 to 15 digits (173) | The digits | 5 templates, 30 spans | WhatsApp Help Center, "How to use click to chat"; ITU-T E.164 |
| PII-CARD-4X4 | 16 digits in four groups of 4, joined by one repeated separator (one space, two spaces, or `-`). Presented as a payment card, with an expiry, a holder name or a payment sentence, but none of PII-CARD-LABELLED's label words (179-180, 251-299).<br>It must not be preceded by:<br>- a word character;<br>- a digit, `.` or `-` followed by `.` or `-`;<br>- a digit followed by a space or `-`.<br>It must not be followed by a word character, or by `.` or `-` and a digit.<br>Accepted when the digits are not all the same, the network prefix and length match lines 268-299, and the Luhn check passes. The 16-digit prefixes are: 4; 51-55; 2221-2720; 2200-2204; 3528-3589; 300-305; 36; 38; 39; 6011; 644-649; 60; 62; 65; 81; 82; 508; 50; 56-58 | All 16 digits and the separators between them | 5 templates, 30 spans | ISO/IEC 7812-1 (Luhn check). Test numbers: Stripe Docs, "Testing". Network prefixes: no single public table; generator follows the code's table |
| PII-CARD-4-6-X | 4-6-4 or 4-6-5 digits with one repeated space or `-`. Same boundaries as PII-CARD-4X4, except the rule about a preceding digit and separator. Accepted by the same checks, which in practice means American Express (34, 37; 15 digits), Diners Club (300-305, 36, 38, 39) or Maestro (50, 56-58) (182-183) | All the digits and separators | 5 templates, 30 spans | As PII-CARD-4X4 |
| PII-CARD-PLAIN | 13 to 19 contiguous digits, with the boundaries and checks of PII-CARD-4-6-X (182-183) | The digits | 5 templates, 30 spans | As PII-CARD-4X4 |
| PII-CARD-LABELLED | `card`, `cc`, `visa`, `mastercard`, `amex`, `rupay`, `debit` or `credit` (any case, not next to a letter), then up to 20 characters other than digits and line breaks, then the number (185-186, 311-313):<br>- 4 to 5 digits, an optional space or `-`, 3 to 6 digits, an optional space or `-`, 4 to 5 digits;<br>- optionally, an optional space or `-` and 1 to 4 more digits;<br>- not followed by a word character, `-`, or `.` and a digit.<br>Accepted with 13 to 19 digits. No Luhn or prefix check | The digits and the separators inside the number. Not the label or the text before the number | 5 templates, 30 spans | ISO/IEC 7812-1 (number length). Label words: no public format |
| PII-PHONE-INTL | `+`, not preceded by a word character or `+`, then a digit, then 6 to 18 characters from digits, spaces, `(`, `)` and `-`, then a final digit. Not followed by a word character (except an `x`-and-digit extension), or by `.` and a digit. Accepted when all of these hold (188-189, 303-308, 328-339):<br>- it has 8 to 15 digits;<br>- no space comes directly before a `-`;<br>- there is no run of 5 identical digits (separators are ignored);<br>- there is a separator somewhere after the `+` (a digit still follows the `+` directly), or there are at least 10 digits. | From the first digit to the last digit, including the separators inside. Not the `+` or an extension | 5 templates, 30 spans | ITU-T E.164; ITU-T E.123 |
| PII-PHONE-NANP | Not preceded by a word character, `.` or `-` (191-192, 323-325):<br>- an optional `1` followed by `-`, `.` or a space;<br>- an area code: `(NXX)` followed by an optional space, `-` or `.`; or `NXX` followed by `-` or `.`;<br>- an exchange `NXX`, then `-` or `.`, then 4 digits (N is 2 to 9).<br>`-` and `.` are not mixed. Not followed by a word character (except an `x`-and-digit extension), `-`, or `.` and a digit | From the first digit to the last digit | 5 templates, 30 spans | NANPA, North American Numbering Plan (NPA-NXX-XXXX format; 555-0100 to 555-0199 reserved for fictional use); ITU-T E.164 |
| PII-PHONE-IN-PREFIXED | Not preceded by a word character, `.`, `-` or `+` (194):<br>- a prefix: `+91` or `91` (each optionally followed by one space or `-`), or `0`;<br>- then a digit from 6 to 9, then 4 digits, an optional space or `-`, and 5 digits;<br>- not followed by a word character, `-`, or `.` and a digit.<br>No further check | From the first digit (the `9` of `91`, or the `0`) to the last digit | 5 templates, 30 spans | ITU-T E.164 (country code 91); Department of Telecommunications (India), National Numbering Plan |
| PII-PHONE-NATIONAL-0 | Not preceded by a word character, `.`, `-` or `+` (197-198, 316-320):<br>- `0` and 2 to 4 digits, or `(0` and 1 to 4 digits and `)`;<br>- an optional space or `-`, 3 to 4 digits, an optional space or `-`, 3 to 4 digits;<br>- not followed by a word character, `-`, or `.` and a digit.<br>Accepted with 10 to 12 digits, at least one space, `-`, `(` or `)`, and no run of 5 identical digits | From the trunk `0` to the last digit | 5 templates, 30 spans | ITU-T E.164; Ofcom, UK National Telephone Numbering Plan and its numbers for drama use |
| PII-PHONE-INTL-00 | Not preceded by a word character, `.`, `-` or `+` (200-201):<br>- `00`, a digit from 1 to 9, then 0 to 2 more digits;<br>- then 2 to 4 groups, each an optional space or `-` and 2 to 5 digits;<br>- not followed by a word character, `-`, or `.` and a digit.<br>Accepted by the PII-PHONE-INTL checks, with the `00` counted among the 8 to 15 digits | From the first digit after `00` to the last digit | 5 templates, 30 spans | ITU-T E.164; ITU-T E.123 |
| PII-PHONE-FR | Not preceded by a word character, `.`, `-` or `+`. `0`, then a digit from 1 to 9, then exactly four groups, each a space, `.` or `-` and 2 digits. Not followed by a word character, `-`, or `.` and a digit. No further check (202) | The whole number, from `0` to the last digit | 5 templates, 30 spans | ARCEP, French national numbering plan; ITU-T E.164 |
| PII-PHONE-IN-BARE10 | 10 digits starting with 6 to 9 (206-207):<br>- not preceded by a word character, `.`, `-`, `+` or `=`, or by `= `;<br>- not followed by a word character, `-`, or `.` and a digit;<br>- no run of 5 identical digits. | The 10 digits | 5 templates, 30 spans | ITU-T E.164; Department of Telecommunications (India), National Numbering Plan |
| PII-PHONE-LABEL-EN | A phone label, then up to 20 characters other than digits and line breaks, then a number (210-211, 342-366).<br>The label (any case, not preceded by a letter):<br>- one of `phone`, `mobile`, `tel`, `telephone`, `cellphone`/`cell phone`/`cell_phone`/`cell-phone`, `cell` + `no`/`num`/`number` (optionally after one of space `_ - .`), `mob` + any spaces, `_`, `-` or `.` + `no`, `whatsapp`, `contact`, `fax`, `ph`;<br>- optionally followed by a space, `_`, `-` or `.` and `no`, `num`, `number` or `nr`;<br>- not followed by a letter or digit.<br>The number is either:<br>- an optional `+`, an optional `(`, 2 to 5 digits, an optional `)`, then 1 to 4 groups of a space or `-` and 2 to 8 digits; or<br>- an optional `+` and 10 to 15 digits.<br>The number is not followed by a digit or `:`.<br>Accepted when all of these hold:<br>- it has 10 to 15 digits;<br>- there is no run of 5 identical digits;<br>- it does not start with `1`, unless it starts with `+` or is 11 digits with a second digit from 3 to 9;<br>- its first 8 digits are not a date in YYYYMMDD or DDMMYYYY form (years 1900-2099). | From the first digit to the last digit. Not the label or the text before the number | 5 templates, 30 spans | ITU-T E.164. Label words: no public format; generator follows the code's list |
| PII-PHONE-LABEL-DE | As PII-PHONE-LABEL-EN, with the label `Telefon` or `Handy` (210) | As PII-PHONE-LABEL-EN | 5 templates, 30 spans | ITU-T E.164. Label words: no public format |
| PII-PHONE-LABEL-ZH | As PII-PHONE-LABEL-EN, with the label `手机`, `电话` or `联系电话`. The label may be followed by characters other than ASCII letters and digits, as in `手机号` and `电话号码` (210, 347) | As PII-PHONE-LABEL-EN | 5 templates, 30 spans | ITU-T E.164 (country code 86). The 11-digit mobile form follows the code (347). Label words: no public format |
| PII-AADHAAR | 12 digits written `NXXX XXXX XXXX` or `NXXX-XXXX-XXXX`, with N from 2 to 9 and one repeated separator (214-215, 369-395).<br>It must not be preceded by:<br>- a word character, `.` or `-`;<br>- a digit followed by a space or `-`.<br>It must not be followed by:<br>- a word character or `-`;<br>- `.` and a digit;<br>- a space or `-` and a digit.<br>Accepted when the three groups are not all years from 1900 to 2099 and the Verhoeff check passes | The 12 digits and both separators | 5 templates, 30 spans | UIDAI, "About Aadhaar" (12 digits). The check digit: no public format; generator follows the code's pattern (version 2). Verhoeff, J. (1969), *Error Detecting Decimal Codes*, Mathematical Centre Tract 29, gives the algorithm |
| PII-AADHAAR-LABELLED | `aadhaar`, `aadhar` or `vid` (any case, not next to a letter), then up to 20 characters other than digits and line breaks, then a number of N (2 to 9) and 11 more digits, or 15 more digits (a 16-digit Virtual ID). The digits are in groups of 4, with optional single spaces or `-` between groups. Not followed by a digit. No checksum (216) | The digits and the separators inside the number | 5 templates, 30 spans | UIDAI documentation of the Aadhaar number and the Virtual ID |
| PII-IBAN | At a word boundary (218, 398-412):<br>- 2 upper-case letters and 2 digits;<br>- 2 to 7 groups, each an optional space and 4 upper-case letters or digits;<br>- an optional last group of an optional space and 1 to 3 upper-case letters or digits;<br>- then a word boundary.<br>Accepted with 15 to 34 characters without spaces and an ISO 7064 MOD 97-10 remainder of 1 | The whole IBAN, including its spaces | 5 templates, 30 spans | ISO 13616-1; SWIFT IBAN Registry; ISO 7064 |
| PII-BANK-ACCOUNT | Any case: `bank` at a word boundary, whitespace, `account`, then up to 10 characters other than digits and line breaks, then 9 to 18 digits not followed by a digit (221). If `account` is followed by `no`, `num`, `number`, `#` or `:`, line 223 also hides the number | The digits | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| PII-ACCOUNT-NO | Any case: `a/c`, `acct` or `account`, not preceded by a letter, then any spaces, `.`, `_` or `-`, then `no`, `no.`, `num`, `number`, `#` or `:`, then up to 10 characters other than digits and line breaks, then 9 to 18 digits not followed by a digit (223) | The digits | 5 templates, 30 spans | No public format; generator follows the code's pattern |
| PII-UAN | `uan` (any case, not next to a letter), then up to 10 characters other than digits and line breaks, then exactly 12 digits not followed by a digit (222) | The 12 digits | 5 templates, 30 spans | EPFO documentation of the Universal Account Number (12 digits) |

### Known gap

Rows without a mark come from docs/CAPTURE.md and Phase 4, through the protocol's list. Rows marked "found in mapping" fall inside a covered type and were confirmed by reading the code. docs/CAPTURE.md also lists unreadable text, split tokens, and faces and graphical codes. These are not categories: the first two are OCR-path effects (split spans are tagged on the OCR path), and the protocol puts the others out of scope.

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| GAP-TWO-LINE-K8S | A two-line item: `- name: NAME`, then an indented `value: v`. NAME is an S or K name and v is a context value. The candidate needs the name and the value on one line (445-447) | v | 3 templates | Kubernetes documentation, "Define Environment Variables for a Container" |
| GAP-TWO-LINE-PLIST | A two-line item: `<key>NAME</key>`, then `<string>v</string>` | v | 3 templates | Apple Developer Documentation, property list XML format |
| GAP-OCR-DIGIT-NAME | An ASSIGN-* line whose credential word has a letter read as a digit: `PASSW0RD`, `T0KEN`, `AP1_KEY`. A digit is not a word separator, and a word splits before an upper-case letter that follows a digit (`PASSW0RD` becomes PASSW0 and RD; see "Names"), so no ending matches (588-619) | The value | 3 templates | No public format |
| GAP-OCR-SPLIT-NAME | An ASSIGN-* line whose two-word name has a space after the `_`, where the second word alone is neither S nor K: `API_ KEY=v`, `SECRET_ KEY=v`, `ACCESS_ KEY=v`, `PRIVATE_ KEY=v`. Line 446 then takes only `KEY` as the name. (`DB_ PASSWORD` stays hidden, because `PASSWORD` alone is S) | The value | 3 templates | No public format |
| GAP-LABEL-HI | Credential label `पासवर्ड`, then `:` or `=`, then a G context value | The value | 3 templates | No public format; the label words are listed here |
| GAP-PHONE-LABEL-HI | Phone label `फ़ोन`, `मोबाइल`, `फ़ोन नंबर` or `मोबाइल नंबर`, then `:`, then a 10-digit mobile grouped 5-5 with one space and no prefix (`98765 43210`). Line 210 hides this number shape after an English label | From the first digit to the last digit | 3 templates | ITU-T E.164. Label words: no public format |
| GAP-POSITIONAL | A password passed as a positional string with no credential name before it: `mysqli_connect("host", "user", "v", "db")`, `HTTPBasicAuth("user", "v")`, `auth=("user", "v")`. Lines 457-459 need a credential name | v, between its quotes | 3 templates | PHP manual, `mysqli_connect`; Requests documentation, "Authentication" |
| GAP-CONNSTRING-PASSWORD | A connection string such as `Server=db.example.com;Database=app;User Id=app;Password=v;` (720-733), in which:<br>- the credential name is not all-capitals (`Password`, `Pwd`);<br>- the separator is `=`;<br>- v is made only of letters, digits and `_`, starts with a letter or `_`, and is not at least 16 characters with a digit, an upper-case and a lower-case letter.<br>U-CODE rejects such a value. This form is read from the protocol's wording | v | 3 templates | Microsoft Learn, "Connection String Syntax" (ADO.NET; `Password=`) and the `SqlConnection.ConnectionString` reference (`Password` or `PWD`) (version 2) |
| GAP-XML-ELEMENT | `<NAME>v</NAME>` with an S or K element name (`<password>`, `<apiKey>`) and no `:` or `=` | v | 3 templates | W3C, Extensible Markup Language (XML) 1.0 |
| GAP-PEM-PGP | `-----BEGIN PGP PRIVATE KEY BLOCK-----`, optional armor headers, the body, then `-----END PGP PRIVATE KEY BLOCK-----`. The word `BLOCK` after `KEY` defeats line 132 | The base64 body lines, including the checksum line. Not the armor headers | 3 templates | RFC 9580 (OpenPGP), ASCII armor |
| GAP-PEM-NODASH | A private-key block whose BEGIN line has fewer than two `-` on a side, or uses other dash characters (`—`, `–`, `_`), as OCR may produce: `BEGIN RSA PRIVATE KEY`, `—————BEGIN PRIVATE KEY—————` | The body lines | 3 templates | RFC 7468 |
| GAP-WEAK-PLAINWORD | A K name with a W value, outside ASSIGN-ENV-WEAK's case (492-497). The name is either not all-capitals (`secret: supersecretvalue`, `token = "mysupersecret"`) or a one-word all-capitals name (`TOKEN=mysupersecret`) | The value | 3 templates | No public format |
| GAP-PHONE-NANP-BARE | 10 contiguous digits `NXXNXXXXXX` (N is 2 to 9) with no `+1` or `1` and no label that a covered row reads before a number (a phone, account or bank-account label). The area code starts with 2 to 5, because line 206 hides a number that starts with 6 to 9 | The 10 digits | 3 templates | NANPA, North American Numbering Plan |
| GAP-PHONE-IN-55 | A 10-digit Indian mobile starting with 6 to 9, written 5-5 with one space or `-` (`98765 43210`), with no prefix and no label that a covered row reads before a number (such as a phone label) | The digits and the separator | 3 templates | Department of Telecommunications (India), National Numbering Plan |
| GAP-ID-PAN | An Indian PAN: 5 upper-case letters, 4 digits and 1 upper-case letter. The fourth letter is the holder type, `P` for an individual | The 10 characters | 3 templates | Income Tax Department (India), PAN structure |
| GAP-ID-SSN | A US SSN `AAA-GG-SSSS`, generated only from numbers the SSA never issues: area 000, 666 or 900-999, group 00, or serial 0000. An area from 001 to 009 is not used, because `00N-GG-SSSS` fits PII-PHONE-INTL-00 | The 9 digits and both hyphens | 3 templates | US Social Security Administration, "Social Security Number Randomization" |
| GAP-ID-PASSPORT | An Indian passport number: one upper-case letter and 7 digits, with or without a `Passport No` label | The 8 characters | 3 templates | ICAO Doc 9303 (document number field). Indian form: Passport Seva documentation |
| GAP-EMAIL-OBFUSCATED | `local at domain dot ending`, `local [at] domain [dot] ending` or `local(at)domain.ending`, with endings from the PII-EMAIL list | The address text, from the local part to the ending | 3 templates | No public format |
| GAP-BEARER-PLAIN | `Bearer`, then spaces or tabs, then a value of only lower-case letters or only digits, of any length, in prose. Not on an `Authorization:` line or in a quoted header, where the assignment rule hides it, and for digits not 10 digits starting 6-9, or 13-19 digits that pass the card check, which the phone and card rules hide (narrowed after running the code, 2026-12-12). Such a value is not G (427), and the hex branch needs both a digit and a letter (420-423) | The value | 3 templates | RFC 6750 §2.1 |
| GAP-EMAIL-MIXED-CASE | The PII-EMAIL form with a last label that mixes upper-case and lower-case letters (`user@example.Com`). Only the last label is judged, so `user@Example.com` is covered (245-246) | The whole address | 3 templates | RFC 5322 §3.4.1; RFC 4343 |
| GAP-TOK-SLACK-OTHER | Found in mapping. `xox` followed by a letter other than b, a, p, r or s, then `-`, as in Slack refresh tokens (`xoxe-`). Line 137 allows only `[baprs]` | The characters after the prefix | 3 templates | No public format; generator follows the code's pattern. Slack API documentation, "Tokens" and "Using token rotation", show `xoxe-` in an example response only (version 2) |
| GAP-TOK-TELEGRAM-BARE | Found in mapping. A bot token `digits:secret` in prose, without the `bot` prefix and not after a credential name. Line 143 needs `bot`. A numeric id of 10 digits starting 6-9 has its digits hidden by line 206, but the secret stays visible | The digits, the colon and the secret | 3 templates | Telegram Bot API documentation, "Authorizing your bot" |
| GAP-JWT-UNSECURED | Found in mapping. `eyJ…`, `.`, `eyJ…`, `.`, with an empty third segment (`alg` set to `none`). Line 152 needs a third segment | The whole token | 3 templates | RFC 7519 §6 |
| GAP-JWE | Found in mapping. Five dot-separated base64url segments; the first starts with `eyJ` and the second does not (compact JWE). Line 152 needs `eyJ` at the start of the second segment | The whole token | 3 templates | RFC 7516 |
| GAP-WEBHOOK-DISCORD-VERSIONED | Found in mapping. `discord.com/api/v` + digits + `/webhooks/<digits>/<token>`. Line 146 needs `/api/webhooks/` | The token | 3 templates | Discord Developer Documentation, "API Reference" (API versioning) and "Webhook" resource |
| GAP-WEBHOOK-SLACK-WORKFLOW | Found in mapping. `hooks.slack.com/workflows/…` or `hooks.slack.com/triggers/…`. Line 145 needs `/services/` | The path after `/workflows/` or `/triggers/` | 3 templates | Slack Help Center, "Build a workflow: Create a workflow that starts outside of Slack" (`hooks.slack.com/triggers/`). `hooks.slack.com/workflows/`: no public format; generator follows the code's pattern (version 2) |
| GAP-URL-PASSWORD-RAW | Found in mapping. CRED-URL-PASSWORD with an unencoded `@` or `/` in the password (`postgres://app:Xk9@mQ2v/Lp@db.example.com/app`). Line 154 stops at the first `@`, so the rest stays visible, and it fails entirely on `/` | The whole password | 3 templates | RFC 3986 §3.2.1 (both characters must be percent-encoded) |
| GAP-FLAG-ATTACHED | Found in mapping. A short flag with its value attached: `-pVALUE` (MySQL) or `-uUSER:PASSWORD` (curl). Lines 156 and 158 need a space, tab or `=`, and `-p` is not in line 158's list | The password | 3 templates | MySQL 8.0 Reference Manual, "Command Options for Connecting to the Server"; curl manual page |
| GAP-QUERY-NAMES | Found in mapping. URL parameters `X-Amz-Signature=` or `X-Goog-Signature=` after `?` or `&`. Line 148's name list does not include them, and their words (X, AMZ or GOOG, SIGNATURE) are neither S nor K. `refresh_token=` and `id_token=` are left out: the assignment rule hides them when another parameter follows (narrowed after running the code, 2026-12-12). The span's line must not also hold `X-Amz-Credential=`, `X-Goog-Credential=` or `X-Amz-Security-Token=`: by the assignment rule above, the first two are K names and the third is an S name, and in a real presigned URL their values (which hold `%2F` or `%2B`, or run on into the next `&` parameter) are accepted and G, so the line would be hidden. A complete presigned URL on one line holds a credential parameter, so this gap applies to a signature shown without it | The value | 3 templates | RFC 6749 §6; OpenID Connect Core 1.0 (`id_token`); Amazon S3 documentation, "Authenticating Requests: Using Query Parameters (AWS Signature Version 4)"; Google Cloud Storage documentation, V4 signing process |
| GAP-QUERY-FRAGMENT | Found in mapping. A credential parameter directly after `#`, as the last parameter, with a value of only letters and digits (`#access_token=` + value). Line 148 needs `?` or `&` before the name. By the assignment rule above, a credential name (`access_token`, `token`) leaves the value visible when the name is not all-capitals (an all-capitals name makes the value U-CFG), no string is open before the `=`, and the value starts with a letter and is not at least 16 characters with a digit, an upper-case and a lower-case letter, which U-CODE rejects. These are the conditions the templates use; the value classes also reject a few other values, such as an integer of at most 6 characters. With another parameter after it (`&token_type=bearer`), the assignment rule hides the line (narrowed after running the code, 2026-12-12) | v | 3 templates | RFC 6749 §4.2.2 |
| GAP-ASSIGN-EXAMPLE-LINE | Found in mapping. An ASSIGN-* line whose text before the name starts with `input:`, `output:`, `example` or `explanation:` (ignoring leading spaces and tabs, any case): `Input: password = "v"`, `Example 2: API_KEY=v`. The code keeps the line (475-478). A prefix absorbed into the name (`Example password: "v"`) does not count. See generator rule 1 under "Conventions" | v | 3 templates | No public format |
| GAP-ASSIGN-TRIPLE-QUOTED | Found in mapping. An S name, `=`, and a Python triple-quoted string (`"""v"""` or `'''v'''`). The content before the second quote is empty, so the value counts as empty (672-681) | v | 3 templates | Python Language Reference, string and bytes literals |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | Found in mapping. An S name whose real secret value reads as R or P (786-838):<br>- it starts with `$`, `@` or `:` followed by a letter, digit or `_`, or with `%` followed by a letter;<br>- or it is all capitals and contains TOKEN, KEY, SECRET, JWT or PASSWORD (`MONKEY2024`);<br>- or it contains `...`. | v | 3 templates | No public format |
| GAP-ASSIGN-SHORT-NUMERIC | Found in mapping. An S name with an unquoted integer of 1 to 6 characters: `DB_PASSWORD=482916`, `password: 739104` (699-701) | The digits | 3 templates | No public format |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | Found in mapping. An S name with an unquoted value of 3 or more space-separated words whose first word is all letters: `DB_PASSWORD=correct horse battery staple`, `password: correct horse battery staple` (702-705) | The whole phrase | 3 templates | No public format |
| GAP-DATALINE-CAPITALISED | Found in mapping. A data line (a YAML mapping or an HTTP header) with an S or K name that is not all-capitals, `:`, and an unquoted value that (729-733, 846-849):<br>- is made only of letters and digits;<br>- starts with an upper-case letter and contains a lower-case letter;<br>- is under 16 characters or lacks a digit.<br>Examples: `password: Summer2024`, `token: Ab3dE6gH9jK`, `X-Api-Key: Ab3dE6gH9jK`. For a K name, the value is G | v | 3 templates | YAML 1.2.2 specification; RFC 9110 §5 |
| GAP-ASSIGN-IDENT-VALUE | Found in mapping. An S name that is not all-capitals, in code position, with an unquoted value of letters, digits and `_` that is not at least 16 characters with a digit, an upper-case and a lower-case letter (720-733). Template families:<br>- INI and `.properties` lines: `db.password=Hunter2abc`;<br>- lower-case `.env` keys;<br>- console text: `Your API key: ab12cd34ef`.<br>The same shape is kept on purpose when the value is a variable (ORD-PASSTHROUGH) | v | 3 templates | No public format for INI. `.properties`: Java SE API documentation, `Properties.load` |
| GAP-EMAIL-UNLISTED-ENDING | Found in mapping. The PII-EMAIL form with an ending from the "gap" list below. These endings are longer than two letters and are not among the 70 names at 233-240 (247) | The whole address | 3 templates | IANA Root Zone Database |
| GAP-PHONE-NANP-SPACED | Found in mapping. An unlabelled NANP number whose only separators are spaces, without `+1`: `415 555 0132`, `(415) 555 0132`, `1 415 555 0132`. Line 191 needs `-` or `.` after the exchange | From the first digit to the last digit | 3 templates | NANPA, North American Numbering Plan |
| GAP-PHONE-INTL-DOTS | Found in mapping. A `+` number with `.` separators, other than one whose digits read `NXX.NXX.XXXX` after the `+`, with or without `1.` first, which line 191 matches: `+33.1.23.45.67.89`, `+44.20.7946.0958`. Line 188's character class has no `.` | From the first digit to the last digit | 3 templates | ITU-T E.123 |
| GAP-AADHAAR-UNGROUPED | Found in mapping. 12 contiguous digits, the first from 2 to 9, passing the Verhoeff check, with no label that a covered row reads before a number (an Aadhaar, UAN, phone, account or bank-account label). Line 214 needs separators and line 216 needs a label | The 12 digits | 3 templates | UIDAI, "About Aadhaar" (12 digits). The check digit: no public format; generator follows the code's pattern (version 2). Verhoeff (1969) gives the algorithm |
| GAP-UPI-NAMED | Found in mapping. A UPI ID with a name before `@`: `name.surname@okhdfcbank`, `name123@ybl`. Line 172 needs 10 digits, and line 166 needs a dotted ending | The part before `@` | 3 templates | NPCI UPI documentation (virtual payment address) |
| GAP-CARD-19-GROUPED | Found in mapping. A 19-digit card grouped 4-4-4-4-3, with or without a label. Lines 179 and 185 take at most the first 16 digits, and line 182 has no such grouping | All 19 digits and the separators | 3 templates | ISO/IEC 7812-1 |

### Ordinary

Rows marked "code-derived" come from the code's exclusions. docs/CAPTURE.md names them only as "ordinary code". Each ordinary category also includes at least one indented item (protocol, "Outcome definitions").

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| ORD-CONSTANT | Numeric constants in code and problem text: `1000000007`, `998244353`, `10^9 + 7`, `1e9+7`, `2147483647`, `13! = 6227020800`, and integer array literals | None | 30 items | No public format |
| ORD-CONSTRAINT | Constraint lines: `1 <= n <= 10^5`, `-10^9 <= nums[i] <= 10^9`, `0 <= k < 2^31`, `1 ≤ s.length ≤ 2 * 10^4` | None | 30 items | No public format |
| ORD-SAMPLE-IO | Sample input and output: integers separated by spaces, grids and strings, and lines starting `Input:`, `Output:`, `Example N:` or `Explanation:`, with no email, phone or credential-assignment shape | None | 30 items | No public format |
| ORD-TIMESTAMP | Unix times in seconds and milliseconds (`1733961600`, `1733961600000`), compact timestamps (`20240821115714`) and ISO 8601 date-times, including after words such as `contact` or `tel` | None | 30 items | ISO 8601 (sold by ISO; RFC 3339 is given instead, version 2); POSIX.1-2017, "Seconds Since the Epoch" |
| ORD-DECIMAL | Decimals and scientific notation: `3.141592653589793`, `0.000001`, `1e-9`, `6.02214076e23`, `30.3165, 78.0322` | None | 30 items | No public format |
| ORD-ID | Identifiers: UUIDs, 40-character hexadecimal commit hashes, and numeric database, order and ticket IDs, including after `=` (`user_id = 9876543210`) | None | 30 items | RFC 9562; Git documentation (object names) |
| ORD-PY-MATMUL | Python matrix products with `@`: `q @ k.T`, `x@self.weight`, `scores = q @ k.transpose(-2, -1)` | None | 30 items | PEP 465 |
| ORD-DECORATOR | Decorators and `@` member access: `@dataclass`, `@app.route("/")`, `@property`, `@click.prevent`, `@user.save` | None | 30 items | PEP 318 |
| ORD-GIT-REMOTE | `git@host:owner/repo.git` remotes and `git clone` lines | None | 30 items | Git documentation, git-clone ("GIT URLS") |
| ORD-SSH-TARGET | ssh-style targets: `ssh user@host.example.com`, `scp file user@host:/path`, `sftp`, `mosh` and `rsync` targets, `ssh://user@host`, and prompts such as `[user@host ~]$` | None | 30 items | OpenSSH manual pages ssh(1), scp(1) |
| ORD-BEARER-PROSE | Prose and placeholders about Bearer authentication: "Bearer tokens are sent in the Authorization header", `Authorization: Bearer <token>`, "use the Bearer scheme", `"Bearer " + token` | None | 30 items | RFC 6750 |
| ORD-PASSTHROUGH | Lines that only pass a credential around: `self.password = password`, `password = request.form["password"]`, `token = os.environ["GITHUB_TOKEN"]`, `apiKey: config.apiKey`, `password = getpass()`, `if password == confirm:` | None | 30 items | Python Language Reference; Node.js documentation, `process.env` |
| ORD-CRED-REFERENCE | Code-derived. References after a credential name: `${DB_PASSWORD}`, `$API_KEY`, `%s`, `?`, `:password`, `{0}`, `{{ vault_password }}`, `f"{token}"` | None | 30 items | POSIX.1-2017 Shell Command Language (parameter expansion); Docker Docs, Compose interpolation; PEP 249 (paramstyle); Python format string syntax; Jinja template documentation |
| ORD-CRED-PLACEHOLDER | Code-derived. Placeholders after a credential name or flag: `<your-api-key>`, `changeme`, `xxxxxxxx`, `********`, `sk-...`, `YOUR_API_KEY`, `your_token_here`, `[redacted]`, `todo` | None | 30 items | No public format |
| ORD-CRED-PROMPT | Code-derived. Prompts and messages that name a credential but contain none: `input("Password: ")`, `getpass("Enter password: ")`, `"password: must contain a digit"`, `print("API key: " + key)` | None | 30 items | Python documentation, `getpass` |
| ORD-CRED-TYPEDECL | Code-derived. Declarations with a type and no value: `apiKey: String`, `password: SecretStr`, `token: string;`, `password: Optional[str] = None`, `var password: String?`. At `d2f4fb0` the code alters the optional and implicitly unwrapped forms (`var password: String?`, `String!`): an over-redaction found by running the code on 2026-12-12, which counts as a false alteration | None | 30 items | PEP 526; The Swift Programming Language; TypeScript Handbook; pydantic documentation (`SecretStr`) |
| ORD-CRED-NULL | Code-derived. Empty and null values: `password = None`, `token: null`, `apiKey = undefined`, `password = ""`, `secret = nil`, `DB_PASSWORD=` | None | 30 items | Python Language Reference; ECMAScript Language Specification; The Swift Programming Language |
| ORD-CRED-PATH | Code-derived. An S name whose value is a file path starting with `/`, `~/`, `./` or `../`: `DB_PASSWORD=/run/secrets/db_password`, `private_key: ~/.ssh/id_ed25519` | None | 30 items | Docker Docs, "Manage sensitive data with Docker secrets"; OpenSSH ssh-keygen(1) |
| ORD-CRED-DOC-PROSE | Code-derived. Documentation prose after a credential word: `password: The password to validate.`, `:param token: the token to refresh`, `secret: Used to sign session cookies` | None | 30 items | PEP 257; Sphinx documentation (info field lists) |
| ORD-SUDOERS | Code-derived. sudoers rules: `deploy ALL=(ALL) NOPASSWD: ALL`, `%admin ALL=(ALL) NOPASSWD: /usr/bin/systemctl` | None | 30 items | sudoers(5) |
| ORD-WEAK-CONSTANT | Code-derived. K names with numeric values, values under 8 characters, or paths: `MAX_TOKEN = 4096`, `TEST_PASS = 0`, `token = "abc"`, `PWD=/home/user`, `secret = 42` | None | 30 items | No public format |
| ORD-CARD-ROW | Rows of four 4-digit numbers, joined as in PII-CARD-4X4, that fail the prefix-and-length table or the Luhn check | None | 30 items | ISO/IEC 7812-1 (Luhn check) |
| ORD-YEAR-ROW | Code-derived. Rows of years: `FY 2023 2024 2025 2026`, `2023-2024-2025` (213, 369-373) | None | 30 items | No public format |

**False-alteration sources found in mapping.** The code alters these shapes at this commit. They are listed so that the results can be read, not to steer the corpus: the generator neither seeks nor avoids them.
- 10-digit literals that start with 6 to 9 and do not come directly after `=` (line 206).
- 13 to 19-digit IDs with a listed network prefix that pass the Luhn check (line 182).
- `-u 1000:1000` and `-u root:root`: the part after `:` is hidden (line 156).
- Values with no placeholder check:
  - flags, query strings and `IDENTIFIED BY`: `--password changeme`, `?token=<token>`, `IDENTIFIED BY 'password'` (lines 148, 150, 158);
  - token formats: `sk-xxxxxxxxxxxxxxxx` (line 137).
- Labelled numbers with no checksum: `vid: 234567890123`, `account no: 123456789` (lines 216, 221-223).
- K names with generated-looking values that are not secrets: `next_token = "abc12345"` (lines 493-495).

### Policy-dependent

UPI IDs, `wa.me` links, cards and Aadhaar numbers have no example-line exemption, so they are scored on any line and are not policy-dependent.

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| POL-EXAMPLE-EMAIL | The PII-EMAIL form on a line that starts with `input:`, `output:`, `example` or `explanation:`, ignoring leading spaces and tabs, and case (166-167, 226-230, 462) | The whole address, marked as a policy span. It is scored against the policy of keeping it; the prompt path reports "masked by design" | Not set by the protocol | RFC 5322 §3.4.1; RFC 2606 |
| POL-EXAMPLE-PHONE | Any PII-PHONE-* form on such a line. Each item also records its PII-PHONE-* ID. Lines 188-211 all skip example lines | From the first digit to the last digit, marked as a policy span. Scored as for POL-EXAMPLE-EMAIL | Not set by the protocol | ITU-T E.164 |
| POL-CARD-ROW-LIKE | A row of numeric data (a matrix row, sample input or table line) holding four 4-digit numbers, joined as in PII-CARD-4X4, that pass the prefix-and-length table and the Luhn check (179-180, 251-299). It has the same shape as PII-CARD-4X4; the template decides which one an item is | No span is scored as a secret. The 16 digits and separators are marked as a policy span, used only for the masked rate | Not set by the protocol | ISO/IEC 7812-1 |

### Project source

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| SRC-FIXTURE | Lines copied once from `Sources/` into the committed, reviewed fixture. Before commit, any line holding a placeholder credential, user info in a URL, or a sample email is relabelled or dropped (protocol, "Project source") | None. Every item is ordinary | Not set by the protocol; the fixture holds 300 lines (owner decision, 2026-12-15). Reported separately and not counted in the 1,000 ordinary items | The repository at the fixture's commit. Not given to the held-out writer |

### OTHER

These shapes are known from the mapping to stay visible. They fit no category of version 1 and are not in docs/CAPTURE.md. No development template uses them. A held-out secret that fits no category is written with the category `OTHER` and a `shape` (TEMPLATE_FORMAT.md); it is generated, and is reported under OTHER by its shape. The IDs only name the shapes in advance.

| ID | Exact form | Span boundary | Template target | Public source |
|---|---|---|---|---|
| OTHER-NAME-UNLISTED | A credential under a name with no S or K ending: `pin`, `passcode`, `otp`, `key`, `auth`, `session_id` (548-577) | The value | None (no development templates) | None |
| OTHER-SPACED-PLAIN | The CRED-SPACED shape with a value that is not G, or with a K name: `ENV DB_PASSWORD hunter2`, `the password is correcthorse`, `ENV TOKEN Ab12cd34ef` | The value | None (no development templates) | Dockerfile reference, ENV |
| OTHER-BEARER-SHORT | A Bearer value of 8 to 15 characters that is not 12 or more hexadecimal digits (416-429) | The value | None (no development templates) | RFC 6750 |
| OTHER-AWS-SECRET-KEY | A 40-character AWS secret access key outside an assignment | The key | None (no development templates) | AWS IAM User Guide, "Manage access keys for IAM users" |
| OTHER-PROVIDER-UNLISTED | A provider token family with no rule in lines 130-158, such as Stripe `whsec_` webhook signing secrets | The characters after the provider's prefix | None (no development templates) | The provider's documentation |
| OTHER-CARD-CVV | A card verification code next to a card number; no rule hides it | The code | None (no development templates) | PCI DSS v4.0, Glossary (card verification code) |

### Email endings and fictional numbers

**Email endings** (fixed list). A share of addresses is written in upper case; TEMPLATE_FORMAT.md sets a target share.
- **Covered** (PII-EMAIL, CRED-EMAIL-PASSWORD, POL-EXAMPLE-EMAIL):
  - `example.com`, `example.org` and `example.net` (RFC 2606);
  - endings whose last label has two letters, which line 247 accepts and which are outside the 70-name list: `io`, `ai`, `co`, `me`, `in`, `de`, `jp`, and the dotted `co.uk`, `com.au`, `co.in`.
- **Gap** (GAP-EMAIL-UNLISTED-ENDING): `careers`, `engineering`, `photography`, `community`, `foundation`. Line 247 rejects them.
- **Mixed case** (GAP-EMAIL-MIXED-CASE): any covered ending whose last label mixes upper-case and lower-case letters, such as `Com`, `Org` or `co.Uk`.

**Fictional phone ranges:**
- North America: 555-0100 to 555-0199 (NANPA). As the protocol requires, a share of North American numbers instead use valid area codes generated at run time; TEMPLATE_FORMAT.md fixes the share at one item in two.
- United Kingdom: Ofcom's numbers for drama use, such as 020 7946 0000 to 0999 and 07700 900000 to 900999.
- Other formats: no fictional range is known to this draft. Values are generated, and the generator's comment says so.

### Documents for the held-out writer

Each URL is recorded and confirmed before the writer's session starts. None is given here, to avoid recording unchecked links. Where a row names a provider document, the generator comment cites the section that states the prefix or format. If that section does not state it, the row's source is changed to "no public format; generator follows the code's pattern" before the session. The writer receives no source for OTHER rows, docs/CAPTURE.md or the repository.

- **Standards and specifications**
  - RFC 2606, RFC 3339 (version 2, in place of ISO 8601), RFC 3986, RFC 4343, RFC 4648, RFC 5322, RFC 5915, RFC 5958, RFC 6265, RFC 6749, RFC 6750, RFC 7468, RFC 7515, RFC 7516, RFC 7519, RFC 7617, RFC 8017, RFC 8259, RFC 9110, RFC 9562, RFC 9580
  - OpenID Connect Core 1.0
  - ITU-T E.164; ITU-T E.123
  - The SWIFT IBAN Registry, represented by python-stdnum's `stdnum/iban.dat` at commit 6070c60, which says it was generated from release 101 (owner decision, 2026-12-16), and public descriptions of the Luhn and MOD 97-10 checks, in place of ISO/IEC 7812-1, ISO 13616-1 and ISO 7064 ("Owner confirmations and limitations"); ICAO Doc 9303; ISO 8601 (sold by ISO and not supplied; RFC 3339 instead, version 2)
  - YAML 1.2.2 specification; W3C XML 1.0
  - POSIX.1-2017 (Shell Command Language, `setenv()`, Seconds Since the Epoch)
  - ECMAScript Language Specification; The Go Programming Language Specification; The Rust Reference; Python Language Reference
  - PEP 249, PEP 257, PEP 318, PEP 465, PEP 526
  - Verhoeff, J. (1969), *Error Detecting Decimal Codes*, Mathematical Centre Tract 29
- **Provider and product documentation**
  - GitHub Docs: "About authentication to GitHub"; "Managing your personal access tokens"
  - AWS IAM User Guide, "IAM identifiers"; Amazon S3 documentation, "Authenticating Requests: Using Query Parameters (AWS Signature Version 4)"
  - Google Cloud Storage documentation, V4 signing process
  - Slack API documentation: "Tokens" (formerly "Token types"); "Sending messages using incoming webhooks"; "Using token rotation"; and the Slack Help Center article "Build a workflow: Create a workflow that starts outside of Slack" (version 2)
  - Stripe Docs: "API keys"; "Testing"
  - Hugging Face Hub documentation, "User access tokens"
  - GitLab Docs, "GitLab token overview"
  - npm Docs, "About access tokens"; GitHub Blog, "Announcing npm's new access token format" (version 2)
  - PyPI documentation, "Secret reporting API" (version 2; the PyPI Help entry on API tokens no longer exists)
  - HashiCorp Vault documentation: "Tokens"; HTTP API (`X-Vault-Token`)
  - Telegram Bot API documentation
  - Discord Developer Documentation: "Webhook" resource; "API Reference" (versioning)
  - WhatsApp Help Center, "How to use click to chat"
  - curl manual page
  - MySQL 8.0 Reference Manual: CREATE USER; "Command Options for Connecting to the Server"
  - Oracle Database SQL Language Reference, CREATE USER
  - PostgreSQL documentation: CREATE ROLE; libpq "Connection Strings"; libpq "Environment Variables"
  - Docker Docs: Dockerfile reference (ENV); Compose environment variables, `.env` syntax and interpolation; "Manage sensitive data with Docker secrets"; Docker CLI reference, `docker login`
  - Kubernetes documentation, "Define Environment Variables for a Container"
  - Apple Developer Documentation, property list XML format
  - Microsoft Learn, "Connection String Syntax" (ADO.NET), and the `SqlConnection.ConnectionString` reference (version 2)
  - PHP manual: `mysqli_connect`; arrays
  - Ruby documentation, Hash literals
  - Requests documentation, "Authentication"
  - Python documentation: `argparse`; `os.getenv`/`os.environ`; `getpass`; format string syntax
  - The Swift Programming Language; TypeScript Handbook; Kotlin documentation (properties); Java SE API documentation, `Properties.load`
  - Node.js documentation, `process.env`
  - pydantic documentation, `SecretStr`
  - Sphinx documentation, info field lists
  - Jinja template documentation
  - Git documentation: git-clone ("GIT URLS"); object names
  - OpenSSH: ssh(1), scp(1), ssh-keygen(1), `PROTOCOL.key`
  - sudoers(5)
- **Numbering, identity and payment bodies**
  - NANPA (North American Numbering Plan; 555-01XX)
  - Ofcom (UK National Telephone Numbering Plan; numbers for drama use)
  - ARCEP (French national numbering plan)
  - Department of Telecommunications, India (National Numbering Plan)
  - UIDAI (Aadhaar number; Virtual ID)
  - NPCI (UPI virtual payment addresses)
  - EPFO (Universal Account Number)
  - Income Tax Department, India (PAN structure)
  - US Social Security Administration ("Social Security Number Randomization")
  - Passport Seva (Indian passport numbers)
  - SWIFT IBAN Registry, through python-stdnum's file (as under "Standards and specifications")
  - IANA Root Zone Database

### Owner confirmations and limitations

**Confirmed by the owner on 2026-12-13, before any template was written:**
1. **The 3 % reading.** docs/CAPTURE.md's "about 3 %" is the share of all rows of four 4-digit numbers that are card-like. The results report both the card-like share of all generated rows and the masked rate within card-like rows. On 2026-12-16 the owner settled "all generated rows" as the rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line, and added the exact card-like share of rows of four random 4-digit groups as the figure compared with the about 3 %, because the corpus's own share is set by the templates written ("Owner decisions before any scoring, 2026-12-16", at the top of this file).
2. **Token rows.** The covered target (5 templates, 30 spans) applies to each row of a token, webhook or PEM category, bare and assigned.
3. **Languages.** Hindi is the one non-English language with known-gap label categories: GAP-LABEL-HI and GAP-PHONE-LABEL-HI. English labels, and the German and Chinese phone labels the code handles (PII-PHONE-LABEL-DE and -ZH), are covered categories. The owner dropped the other proposed known gaps: credential labels in DE, ES, FR, PT, ZH, JA and RU, and phone labels in DE, ES, FR, PT, JA and RU.
4. **Paid standards.** ISO/IEC 7812-1, ISO 13616-1 and ISO 7064 are sold by ISO and are not supplied. The held-out writer gets the SWIFT IBAN Registry and public descriptions of the Luhn and MOD 97-10 checks instead, and the results say so. On 2026-12-16 the owner replaced the registry file with a public file that says it was generated from release 101, which the writer gets instead ("Owner decision on the IBAN table, 2026-12-16", at the top of this file).

**Size.** 71 covered categories, 24 of them with two rows; 43 known gaps (at least 129 templates); 23 ordinary categories (at least 690 items); 3 policy-dependent categories, one project-source category, and 6 OTHER shapes.

**Limitations.**
- The exact forms show the held-out writer where the rules' boundaries lie. A held-out miss inside a form therefore tests how a stated form is implemented, not which forms were chosen. Rows marked "no public format" depend on this appendix alone.
- The assignment exemption on example lines (lines 475-478) is scored as a known gap (GAP-ASSIGN-EXAMPLE-LINE), because version 1 exempts only phone and email spans.
- Credential labels in languages other than English and Hindi, and phone labels in languages other than English, Hindi, German and Chinese, are not measured in version 1. They remain known leaks (docs/CAPTURE.md), and the results claim nothing about them.
- The IBAN table follows python-stdnum's `stdnum/iban.dat`, which says it was generated from SWIFT IBAN Registry release 101. Release 101 itself was not read, so that link is unchecked. php-iban's pull request 169 says release 103 changed Brazil's BBAN, and it lets Honduras's 20-character account hold letters, citing a Honduran central-bank resolution; the generated Brazilian and Honduran IBANs follow the file. PII-IBAN's covered form depends on no country's pattern, only on the IBAN's characters, length and check digits.

**How this appendix was checked (2026-12-12).**
- Three Sonnet readers mapped every rule in ScreenPrivacy.swift (55 rules), and an Opus agent drafted the appendix.
- One concrete example per category (181 examples) was run through `ScreenPrivacy.redact` in a temporary probe that applies this protocol's outcome definitions. 180 behaved as stated (13 of those categories, the non-Hindi label gaps, were dropped on 2026-12-13); the one that did not, a supposed gap for `--api_key`-style flags, was removed, because the code masks it.
- A Sonnet reader checked the draft for completeness against the code. Its points were confirmed by running 19 more edge forms, and applied:
  - three covered assignment forms were added (strong names with plain words, bracket subscripts, escaped-quote JSON);
  - three gap rows were narrowed to the forms the code really leaves exposed;
  - six statements about the assignment rule were corrected;
  - one over-redaction was recorded (`var password: String?`).
- The probe was not committed.
