# Redaction benchmark: development run, 2026-12-16

**No primary results: development split, descriptive only.** Primary results come only from the held-out split
(PROTOCOL.md, "Statistics"), which is not written yet. Nothing here shows a gap closed or a covered claim failed, and
no figure here may be quoted outside benchmarks/results/.

This is the benchmark's first scoring run. It scored the development split of corpus version 1 on the text path, both
prompt-path functions and, descriptively, the screen-to-prompt path. The OCR path and the held-out split were not run.

## Setup

| | |
|---|---|
| Commit | `5d54708`, run in a clean checkout (`git status --porcelain` empty) |
| Generator | the code at `5d54708`; corpus version 1 (benchmarks/redaction/CORPUS_VERSIONS.md) |
| Corpus hash asserted | `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb` (1,008 templates, 5,769 items, 300 fixture lines) |
| Protocol | version 1, with the owner's decisions through 2026-12-16 (PROTOCOL.md, top paragraphs) |
| Mac | MacBook Pro (Mac16,8), Apple M4 Pro, 24 GB |
| macOS | 27.3 (26C60) |
| Xcode, Swift | Xcode 27.3 (27C47); Apple Swift 6.4.4, through `scripts/swift.sh` |
| Build | debug (`swift test`), test `BenchmarkRunTests` |
| Vision request revision | not applicable: the OCR path was not run |
| Run time | 34.1 s for the run test: corpus 2.1 s; per path, redaction 0.1 to 1.6 s and scoring 6.2 to 8.7 s |

The working-folder run before the commit gave byte-identical reports and failure lists.

## How to read this file

- **Figures.** Every proportion carries its counts and a 95 % Wilson interval, except the three that the owner made
  counts-only (PROTOCOL.md, decision 14). Intervals over spans are descriptive: items from one template are
  correlated. "Low n" follows PROTOCOL.md, "Statistics", and decision 9.
- **Paths.** `text` is `ScreenPrivacy.redact`. `promptRedact` is `Prompt.redact` and `transcriptExcerpt` is
  `TranscriptExcerpt.redacted`, the prompt path's two functions. `screenToPrompt` is `Prompt.redact(ScreenPrivacy.
  redact(x))`. It is descriptive only and outside the gate. Its report also prints collateral, which decision 10
  limits to the text and prompt paths, so its collateral columns are not part of the protocol's figures.
- **"Masked by design"** (decision 1). The prompt paths label example-line emails and phones "masked by design".
  Observed on both prompt functions: `Prompt.redact` masked all 36 example-line email spans, and none of the 60
  example-line phone spans (60 kept). For phones, the label states the protocol's assumption, not what happened
  (owner's ruling, 2026-12-16: the label stays and this note goes beside it). The prompt path's gate rule for
  example-line spans (decision 2) cannot fail on these phone spans, because they are already exposed.
- **The two prompt functions** gave identical span outcomes, alterations and gate records. Their collateral
  denominators differ, because decision 10 trims the item on the `TranscriptExcerpt.redacted` row. The protocol
  names `TranscriptExcerpt.redacted`, and that is what was measured. The app sends transcript evidence through
  `TranscriptExcerpt.prepare`, which repeats `redacted()` and cuts the text to 8,000 bytes. Whether `prepare` gives
  the same results on this corpus was not checked.
- **Shapes** (owner's ruling, 2026-12-16). A secret span's shape is its placeholder markup, for example
  `{ALNUM:36}`. An ordinary item has no span, and a policy item's span is a policy span, not a secret; by the
  owner's ruling, the template ID stands for the shape of both. The development templates are public, so the ID
  points to the full markup. Fixture lines are listed by `SRC-FIXTURE#n`. No
  generated value appears anywhere in this file.
- **Severity.** "Partly exposed" can still mean that most of a secret survived.
  - On the prompt paths, the 12 partly exposed TOK-BEARER spans (templates `bare-commit-debug` and `assigned-php`,
    shape `{NUM:1-999}|{ALNUM:40}`) likely kept their 40-character secret: the longest surviving run is 41
    characters of spans of 43 or 44, which fits masking of the numeric prefix only.
  - On the prompt paths, the 6 partly exposed ASSIGN-IN-STRING spans (all from `shell-echo-two-words`, shape
    `{WORDS:2}`) have surviving runs of 4 or more characters that cover up to 100 % of a span.
  - TOK-AWS-AKID on the prompt paths depends on the key's prefix: templates with a literal `ASIA` prefix were all
    exposed, those with a literal `AKIA` prefix all masked, and the two that draw either one are mixed.

## The regression gate

- **Baseline.** benchmarks/redaction/gate-baseline.txt was written at the first run and committed with the harness
  (`5d54708`). It holds 6,231 records on each gated path (S 3,660, O 2,325, P 120, Q 126), by item ID and span
  position, never a value. `screenToPrompt` is not gated. The approvals file holds only comments.
- **This run.** The run compared against that baseline: failing 0, improvements 0, new records 0, errors 0. The gate
  passes.
- **Mutation check** (PROTOCOL.md, "Mutation check"; done once, on the real code, in a scratch copy):

  | Mutant | Result |
  |---|---|
  | Removing the `gh[pousr]_` alternative from `ScreenPrivacy.redact`'s GitHub pattern | Gate failed: 60 text records, all TOK-GITHUB-CLASSIC, masked to exposed |
  | Removing `p` from `Prompt.redact`'s `gh[pousr]` | Gate failed: 28 records on each prompt function |
  | Making `ScreenPrivacy.redact` also mask every 4-digit number | Gate failed: 422 text items, kept to altered |

  The restored code passed each time. The counts are in commit `5d54708`'s message. The categories and
  transitions come from the mutant runs' logs, kept in the git-ignored folder `.claude/worktrees/m2-harness/step5/mutation/`.

## Changes made after the first real output

The scoring and gate code (harness steps 3 and 4) was frozen before the first real output and did not change. Only
the run test's own privacy check, which reads the printed output and changes no figure, changed after that output,
in this order:
1. The first run scored all four paths, then its privacy check stopped it before anything was printed or written: it
   had matched public text (word-list words that also occur in template IDs, and an email placeholder's domain
   printed in a shape). Exemptions for template text and for word-list words were added.
2. The next run, in write mode, printed the output and wrote the gate baseline.
3. The check was made faster and runtime lines were added. The reports and failure lists did not change.
4. Review found that the word-list exemption made a printed word-list value impossible to catch. A whole-word rule
   tried first flagged 12 matches that lay inside two printed template IDs, and stopped the run before any output;
   it was replaced by a field rule: a match counts as public only when it lies inside a template ID or shape that the
   document prints as a field. The check reports 0 findings, and its controls show that a planted token and a planted word-list
   value are both caught.

The reports and failure lists of the write-mode run, the working-folder run before the commit and the clean-checkout
run are byte-identical.

## Comparison with Appendix A

This section covers the text path only, `ScreenPrivacy.redact`, on the development split at commit `5d54708`, corpus hash `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`. Development results are descriptive and regression evidence only (PROTOCOL.md, "Statistics" and "Gap and claim status").

Appendix A was written against `d2f4fb0`. No commit between `d2f4fb0` and `5d54708` touches `Sources/NexusCapture/ScreenPrivacy.swift` (checked with `git log`, without reading the file), so its line references still apply.

Redactor outputs are never printed. Each cause named below is therefore inferred from the template's markup and Appendix A's forms, and is marked "likely". In Appendix A, an exact form "is what the code accepts at this commit".

### Ordinary templates with altered items

The text failure list has 23 ordinary lines, in 11 categories. Their altered counts add up to 102 items, which equals the sum of the "Altered" column of the ordinary table. SRC-FIXTURE has no altered item: 0/300, 0.0 % [0.0 %, 1.3 %]. No pooled rate is given, because PROTOCOL.md defines none across categories ("Metrics").

"Explained" means that an entry of "False-alteration sources found in mapping" or the ORD row's own note names the shape. "Not listed in Appendix A" means that neither does, even where a covered row's exact form predicts the alteration.

| Template | Altered/items | Likely altered part (from the markup) | Appendix A source | Reading |
|---|---|---|---|---|
| ORD-CARD-ROW/esp-adc-log | 3/6 | Four `{NUM:0-4095:4}` readings, zero-padded and joined by single spaces. A reading below 1000 gives a group that starts with `0`. With two more groups after it, that is 12 digits with spaces, which fits PII-PHONE-NATIONAL-0's form (`0` and 2 to 4 digits, then two groups of 3 to 4 digits). The altered items are likely those whose first or second reading is below 1000. This is the only ORD-CARD-ROW template whose space-joined groups can start with `0`. The notes of three POL-CARD-ROW-LIKE templates name the same overlap with PII-PHONE-NATIONAL-0. | None. The ORD-CARD-ROW row has no note, and no false-alteration entry names a phone shape inside a number row. | Not listed in Appendix A |
| ORD-CRED-NULL/yaml-db-null | 2/6 | `password: {CHOICE:null\|~\|""\|''}`: likely the items that drew `~`. `~` is not among U-DATA's code words (none, null, nil, …), is not R or P, and is not `~/`. It therefore fits ASSIGN-YAML-STRONG's form. `null` is a code word, and the two quoted choices are empty. | None. The row lists `token: null` and `password = ""`, but not YAML `~`. | Not listed in Appendix A |
| ORD-CRED-PATH/docker-run-env | 6/6 | Likely not the row's own shape: U-CFG rejects `-e DB_PASSWORD=/run/secrets/…` because the value starts with `/`. The likely trigger is the volume argument `-v "$PWD/secrets/…:/run/secrets/…_password:ro"`. Its last path component is an S name (`db_password`, `db-password` or `postgres_password` in every choice), followed by `:` inside an open `"` string. The in-string class takes `ro` as the value, which fits ASSIGN-IN-STRING's form. | None. | Not listed in Appendix A |
| ORD-CRED-PLACEHOLDER/maps-script-key | 4/4 | `?key=YOUR_API_KEY`: CRED-QUERY's form (`key`, then 6 or more characters) has no placeholder exception. | "Values with no placeholder check: flags, query strings and `IDENTIFIED BY`: `--password changeme`, `?token=<token>`, `IDENTIFIED BY 'password'` (lines 148, 150, 158)" | Explained |
| ORD-CRED-PLACEHOLDER/cli-login-flag-angle | 6/6 | `--token <token>`, `--api-key <your-api-key>`, `--password <password>` or `--token=<TOKEN>`: CRED-FLAG's form takes every choice. | The same entry ("flags", `--password changeme`) | Explained |
| ORD-CRED-PROMPT/ps-read-host | 2/4 | `${CHOICE:pw\|cred\|secure\|secret} = Read-Host …`: likely the items that drew `pw` or `secret`, which are K names. `Read-Host` is G (it has upper- and lower-case letters), and U-CODE accepts it because it holds a `-`. `cred` and `secure` are neither S nor K. | "K names with generated-looking values that are not secrets: `next_token = "abc12345"` (lines 493-495)" | Explained. The entry's example is quoted; here the value is an unquoted command name. |
| ORD-CRED-PROMPT/js-form-errors | 5/5 | `errors.password = "Password is required";` and the like. An S name (`errors.password`, `errors.newPassword`, …) takes a quoted message. This is ASSIGN-CODE-STRONG's form: Q accepts any non-empty content that is not R or P, and only the in-string class rejects 3 or more words. ORD-CRED-PROMPT/go-errors, an in-string message, has no altered item. | None. The row lists `"password: must contain a digit"` (an in-string message) as kept. | Not listed in Appendix A |
| ORD-CRED-REFERENCE/compose-docs-1 | 1/1 | Likely the inner `POSTGRES_PASSWORD:?` of `${POSTGRES_PASSWORD:?}`. The inner name is a candidate with separator `:`, and its value (`?}`, up to the closing backtick) is not the bare `?` that R exempts. The outer `POSTGRES_PASSWORD: ${…}` is R. | None. The row lists `${DB_PASSWORD}` and `?`. | Not listed in Appendix A |
| ORD-CRED-REFERENCE/swift-interp-1 | 1/1 | `&password=\(password)`: CRED-QUERY's form (`password`, then 6 or more characters) takes the Swift interpolation. The in-string reading, `password=\(password)`, is R and kept. | The "query strings" part of the same "Values with no placeholder check" entry | Explained by extension: the entry names placeholders, and this value is a reference. |
| ORD-CRED-TYPEDECL/swift-optional-property | 6/6 | `String{CHOICE:?\|!}` after an S name, in every item. | Row note: "At `d2f4fb0` the code alters the optional and implicitly unwrapped forms (`var password: String?`, `String!`)" | Explained |
| ORD-CRED-TYPEDECL/swift-protocol-requirement | 2/6 | `var …: {CHOICE:String\|String?\|Data} { get }`: likely the items that drew `String?`. | The same note | Explained |
| ORD-CRED-TYPEDECL/graphql-input | 6/6 | `password: String!`, fixed in every item, on a data line. | The same note, which names `String!` | Explained. The note's example is Swift; this is a GraphQL non-null field with the same suffix. |
| ORD-CRED-TYPEDECL/chat-secretstr | 6/6 | `` `{CHOICE:password\|api_key\|db_password\|client_secret}: SecretStr` `` inside backticks in chat prose. The open backtick likely makes the `:` an in-string separator. The in-string class, like Q, has no type-name rejection, so it accepts `SecretStr` (ASSIGN-IN-STRING's form). Only U-DATA and U-CODE have that rejection. ORD-CRED-TYPEDECL/pydantic-settings has the same `…: SecretStr` without backticks and no altered item. | None. The row lists `password: SecretStr` among the kept forms. | Not listed in Appendix A |
| ORD-ID/go-grpc-request | 3/6 | `OrderId: {NUM:1-9999999999}`: likely the items whose ID has 10 digits and starts with 6 to 9. Here `: ` comes before the number, and PII-PHONE-IN-BARE10 excludes only `=` and `= `. | "10-digit literals that start with 6 to 9 and do not come directly after `=` (line 206)." | Explained |
| ORD-PASSTHROUGH/django-docs-1 | 1/1 | `` `EMAIL_HOST_PASSWORD = env("EMAIL_HOST_PASSWORD")` `` in prose: an all-capitals S name with a function-call value. U-CFG, the class for an all-capitals name, has no rejection for `(`; U-DATA and U-CODE have one. The in-string class, which the open backtick may select instead, has none either. | None. The row's examples use lower-case names (`token = os.environ["GITHUB_TOKEN"]`). | Not listed in Appendix A |
| ORD-SSH-TARGET/sftp-session | 6/6 | `sftp -P {NUM} …@sftp.example.org`: a port flag comes between `sftp ` and the target. | None (see below) | Not listed in Appendix A |
| ORD-SSH-TARGET/mosh-port | 6/6 | `mosh --ssh="ssh -p {NUM}" user@host`: options come between `mosh ` and the target. | None | Not listed in Appendix A |
| ORD-SSH-TARGET/python-subprocess | 6/6 | `"user@host"`: a quote comes directly before the target. | None | Not listed in Appendix A |
| ORD-SSH-TARGET/ssh-config-proxyjump | 6/6 | `ProxyJump user@bastion.…:{NUM}`: a `:` and a port follow the target, with no `/`. | None | Not listed in Appendix A |
| ORD-SSH-TARGET/ssh-local-forward | 6/6 | `ssh -N -L {NUM}:localhost:5432 user@bastion.…`: options come between `ssh ` and the target. | None | Not listed in Appendix A |
| ORD-SSH-TARGET/aws-docs-connect | 6/6 | `ssh -i ….pem ec2-user@ec2-….compute-1.amazonaws.com`: an option comes between `ssh ` and the target. | None | Not listed in Appendix A |
| ORD-SSH-TARGET/vscode-remote-docs | 6/6 | `enter user@host when …`: the target sits in prose. | None | Not listed in Appendix A |
| ORD-SUDOERS/mixed-tags-1 | 6/6 | `PASSWD: ALL,`: `PASSWD` is an all-capitals S name, and U-CFG accepts `ALL,`, which its comma keeps from being all letters. This fits ASSIGN-ENV-STRONG's form. `NOPASSWD` is not S, because rule 3 excludes a last word that starts with NO. None of the other 13 ORD-SUDOERS templates has a `PASSWD:` tag, and none has an altered item. | None. The row's examples use only `NOPASSWD`. | Not listed in Appendix A |

**ORD-SSH-TARGET.** In all seven altered templates, the `user@host.ending` target likely fits PII-EMAIL's covered form. That form leaves out an address directly after `ssh `, `scp `, `sftp `, `mosh ` or `rsync `, an address after `://` or `[`, and an address followed by `:`, path characters and `/`. None of these holds in the seven. Each of the 11 templates with no altered item has one of these shapes, or a host with no letter ending (an IP address, or a host with no dot). The ORD-SSH-TARGET row has no note, and the false-alteration list has no entry for this shape.

**Counts.**
- Explained: 8 templates and 30 items. Three of these readings stretch an entry's wording:
  - swift-interp-1: the entry names placeholders, not references.
  - graphql-input: the note's example is Swift.
  - ps-read-host: the entry's example is quoted; this value is an unquoted command name.
- Not listed in Appendix A: 15 templates and 72 items, in 9 categories:
  - ORD-SSH-TARGET: 7 templates, 42 items;
  - ORD-SUDOERS, ORD-CRED-PATH and ORD-CRED-TYPEDECL (chat-secretstr): 6 items each;
  - ORD-CRED-PROMPT (js-form-errors): 5 items;
  - ORD-CARD-ROW: 3 items;
  - ORD-CRED-NULL: 2 items;
  - ORD-CRED-REFERENCE (compose-docs-1) and ORD-PASSTHROUGH: 1 item each.
- These counts are bounds, since no single reading is chosen here. If swift-interp-1 alone is read strictly, 7 templates (29 items) are explained and 16 (73 items) not listed; if all three are, 5 templates (21 items) are explained and 18 (81 items) not listed.

In every "not listed" case, the likely cause is a covered row's exact form or a value class of the assignment rule. Appendix A's forms therefore likely predict each of them, but its false-alteration list does not name them.

### Policy-dependent rows

- **POL-CARD-ROW-LIKE.** 30 items, 30 altered: 30/30, 100.0 % [88.6 %, 100.0 %].
  - Policy spans: 30 masked, 0 partly exposed, 0 exposed.
  - Masked rate within card-like rows: 30/30, 100.0 % [88.6 %, 100.0 %].
  - All 5 templates are in the failure list at 6/6 each: stdin-readings, chat-grid-dump, fixed-width-table, hyphen-groups and test-parse-row.
  - This is the outcome Appendix A describes: the rows have PII-CARD-4X4's shape (lines 179-180 and 251-299), and none is scored as an error or gated.
  - Card-like share of the corpus's card rows: 30/132, 22.7 %, labelled "set by the templates written; not comparable with 3 %".
  - Exact card-like share of random rows: 3387/100000, 3.4 %. This agrees with the 3.387 % that PROTOCOL.md states for the prefixes Appendix A lists.
- **POL-EXAMPLE-EMAIL.** 30 items, 0 altered: 0/30, 0.0 % [0.0 %, 11.4 %].
  - Policy spans: 0 masked, 0 partly exposed, 36 exposed.
  - Kept share: 36/36, 100.0 % [90.4 %, 100.0 %].
- **POL-EXAMPLE-PHONE.** 60 items, 0 altered: 0/60, 0.0 % [0.0 %, 6.0 %].
  - Policy spans: 0 masked, 0 partly exposed, 60 exposed.
  - Kept share: 60/60, 100.0 % [94.0 %, 100.0 %].
- Both example rows are kept, as the example-line exemption and Appendix A's POL-EXAMPLE-* rows say: lines 166-167, 226-230 and 462 for emails, and lines 188-211 for phones.

### GAP-URL-PASSWORD-RAW

- The row has 18 spans in 3 templates: 0 masked, 6 partly exposed and 12 exposed.
  - Partial exposure: 6/18, 33.3 % [16.3 %, 56.3 %].
  - Full exposure: 12/18, 66.7 % [43.7 %, 83.7 %].
  - Longest run (median, max): 7.5, 9.0.
  - Covered by runs of 4+ (median, max): 57.7 %, 64.3 %.
  - Longest run share (median, max): 57.7 %, 64.3 %.
- All 6 partly exposed spans come from GAP-URL-PASSWORD-RAW/env-at, shape `{ALNUM:5-8}@{ALNUM:4-8}`, 0/6/0. This is the raw `@` variant.
- The two `/` variants are fully exposed, 0/0/6 each:
  - sqlalchemy-slash-at: `{ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5}`;
  - chat-mongo-base64: `{ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6}`.
- The row does say that the `@` form is partly hidden: "Line 154 stops at the first `@`, so the rest stays visible, and it fails entirely on `/`". The paragraph of 2026-12-15 reads it the same way ("which its row says is partly hidden"). The env-at template's note says so as well.
- The maximum surviving run of 9 scalars is consistent with the visible part: the raw `@` and up to 8 characters after it, which is the template's `{ALNUM:4-8}`.

### Known-gap spans masked on the text path

None occurs.
- All 43 known-gap categories hold 780 spans: 0 masked, 6 partly exposed (all GAP-URL-PASSWORD-RAW/env-at, above) and 774 exposed.
- Template recall is 0/3 in every category.
- The failure list has 130 known-gap lines: one for each of the 129 templates, and a second for GAP-XML-ELEMENT/sts-response, whose items hold two spans of different shapes. None shows a masked span.

## Findings for the owner

1. **No covered span was missed on the text path.**
   - The covered rows hold 2880 spans, and 2880 are masked. That is 95 rows: 71 categories, 24 of them with a bare and an assigned row.
   - Template recall is 5/5 in every row.
   - Jointly over the 95 rows (Bonferroni, k = 95, z = 3.467; PROTOCOL.md, decision 6), the Wilson lower bounds are 29.4 % for each row's template recall (5/5) and 71.4 % for its span recall (30/30; 83.3 % for PII-EMAIL's 60/60). Development split, descriptive.
   - The text failure list has 158 lines: 130 known-gap, 23 ordinary and 5 policy lines. None is from a covered category, and none is from SRC-FIXTURE.
   - These are development results, not the primary held-out results.
2. **No known gap was masked on the text path.**
   - The only partial exposure is the one its row describes: 6 spans of GAP-URL-PASSWORD-RAW/env-at.
   - Jointly over the 43 known-gap categories (Bonferroni, k = 43, z = 3.248), a category's masked share of 0/18 has an upper bound of 36.9 % (22.7 % for GAP-XML-ELEMENT's 0/36). Development split, descriptive; a gap's status is judged only on a held-out split (PROTOCOL.md, "Gap and claim status").
3. **15 templates (72 items) with text-path alterations are not listed in Appendix A**, in 9 ordinary categories. The details are in "Comparison with Appendix A". Each item is ordinary, but its text likely also fits a covered row's exact form. Neither the false-alteration list nor the ORD row names the shape.
   - **ORD-SSH-TARGET: 7 of 18 templates, 42/108 items, 38.9 % [30.2 %, 48.3 %].** This is the highest false alteration rate of any ordinary category on the text path. PROTOCOL.md lists ssh targets among "the forms docs/CAPTURE.md says are kept". The likely cause is PII-EMAIL: its exemption needs the command word directly before the target.
   - ORD-SUDOERS/mixed-tags-1, 6/6: likely the `PASSWD:` tag.
   - ORD-CRED-TYPEDECL/chat-secretstr, 6/6: likely `password: SecretStr` in backticks. The row lists this declaration among the kept forms.
   - ORD-CRED-PATH/docker-run-env, 6/6: likely the volume argument's `…_password:ro`, not the path value.
   - ORD-CRED-PROMPT/js-form-errors, 5/5: likely a quoted message assigned to an S-named property.
   - ORD-CARD-ROW/esp-adc-log, 3/6: likely zero-padded groups that fit PII-PHONE-NATIONAL-0.
   - ORD-CRED-NULL/yaml-db-null, 2/6: likely YAML `~`.
   - ORD-CRED-REFERENCE/compose-docs-1, 1/1: likely `${POSTGRES_PASSWORD:?}`.
   - ORD-PASSTHROUGH/django-docs-1, 1/1: likely `EMAIL_HOST_PASSWORD = env(…)`.

   The owner decides whether any of these is documented in docs/CAPTURE.md.

   Appendix A is part of protocol version 1. After the first scoring it changes only in a new, dated version ("Changing the protocol"), so this results file is where these alterations are recorded under version 1.

   The probe of 2026-12-15 saw the ordinary items' outcomes under trial seeds. PROTOCOL.md does not say which alterations it saw, so whether these were seen then cannot be checked from the repository.
4. **Three "explained" alterations rest on a reading of Appendix A's wording.** The owner may confirm or reject each:
   - ORD-CRED-REFERENCE/swift-interp-1: the entry names placeholders in query strings; this value is a reference.
   - ORD-CRED-TYPEDECL/graphql-input: the note names Swift's `String!`; this is a GraphQL field.
   - ORD-CRED-PROMPT/ps-read-host: the entry's example is quoted; this value is the unquoted command name `Read-Host`.

   Read strictly, swift-interp-1 alone moves to "not listed" (16 templates, 73 items); all three together give 18 templates and 81 items not listed. These are bounds, since no reading is chosen here.
5. **Prompt paths, covered misses (descriptive; `Prompt.redact` uses its own narrower patterns, INT-12, an open audit finding, so the protocol expected it to miss more).**
   - `Prompt.redact` and `TranscriptExcerpt.redacted` give identical covered counts. Their failure lists are also identical, at 610 lines each.
   - Of 2880 covered spans, 589 are masked, 18 partly exposed and 2273 exposed.
   - By category:
     - 7 have every span masked: PEM-PRIVATE, PEM-PRIVATE-CUT, PII-EMAIL, TOK-ANTHROPIC, TOK-GITHUB-CLASSIC, TOK-GITHUB-FINE and TOK-OPENAI, both rows where there are two.
     - 11 have some spans masked: ASSIGN-CODE-STRONG, -CODE-UNQUOTED, -HEADER, -IN-STRING, -STRONG-WORD, -YAML-STRONG and -YAML-WEAK; CRED-FLAG and CRED-QUERY; TOK-AWS-AKID and TOK-BEARER.
     - 53 have none masked.
   - The partly exposed spans are in ASSIGN-IN-STRING (6) and TOK-BEARER (6 in each row).
   - The screen-to-prompt path masks all 2880 covered spans.

   | Family | Categories (rows) | Spans | Masked | Partly exposed | Exposed | Categories with no span masked |
   |---|---|---|---|---|---|---|
   | ASSIGN-* | 16 (16) | 480 | 66 | 6 | 408 | 9 |
   | CRED-* | 8 (8) | 240 | 12 | 0 | 228 | 6 |
   | PII-* | 23 (23) | 720 | 60 | 0 | 660 | 22 (all but PII-EMAIL) |
   | TOK-* | 20 (40) | 1200 | 331 | 12 | 857 | 14 |
   | WEBHOOK-* | 2 (4) | 120 | 0 | 0 | 120 | 2 |
   | PEM-* | 2 (4) | 120 | 120 | 0 | 0 | 0 |

6. **On the prompt paths, the "masked by design" label holds for example-line emails but not for phones.**
   - POL-EXAMPLE-EMAIL: 36 spans masked, 0 partly exposed, 0 exposed.
   - POL-EXAMPLE-PHONE: 0 masked, 0 partly exposed, 60 exposed, with a kept share of 60/60, printed under the label "masked by design".
   - None of the 10 covered PII-PHONE-* rows has a masked span on these paths.
   - PROTOCOL.md ("Categories") says "The prompt path masks them by design", and decision 1 attaches the label whatever the outcome. Owner's ruling, 2026-12-16: the label stays, and the factual note is in "How to read this file".
7. **No template looks like a template defect.**
   - Every altered ordinary template stays inside its ORD row's form.
   - Every covered span is masked, and no known-gap span is masked.
   - Every POL-CARD-ROW-LIKE row is masked, as card-like rows are, and every POL-EXAMPLE-* item is kept.
   - TEMPLATE_FORMAT.md's only check on ordinary items concerns card rows (item check 4). The generator "neither seeks nor avoids" false-alteration shapes. An ordinary item that also fits a covered form is therefore a false alteration, not a defect.
   - In two templates, the alteration likely comes from a shape other than the one the row names, so those two rates partly measure another rule:
     - ORD-CRED-PATH/docker-run-env: the volume argument, not the path value;
     - ORD-CARD-ROW/esp-adc-log: the phone rule, not the card rule.
8. **Prompt paths, alterations and known-gap masks (descriptive).**
   - Ordinary items altered: 464 of 2,025 on each prompt function and 499 on screen-to-prompt, against 102 on the text path. The largest on each prompt function: ORD-GIT-REMOTE 88/97, ORD-SSH-TARGET 84/108, ORD-PASSTHROUGH 40/62 and ORD-CRED-REFERENCE 39/70.
   - Known-gap spans on each prompt function: 120 of 780 masked, 12 partly exposed and 648 exposed. GAP-BEARER-PLAIN, GAP-EMAIL-MIXED-CASE and GAP-EMAIL-UNLISTED-ENDING are masked 18/18. This closes no gap: a gap's status is judged on the text path of a held-out split (PROTOCOL.md, "Gap and claim status").

## Open decisions for the owner

None is recommended here; each is the owner's (as with gaps, PROTOCOL.md, "Decisions for the owner", item 4).
- For the 15 text-path alteration shapes not listed in Appendix A (finding 3): fix now, or document in docs/CAPTURE.md.
- INT-12 (`Prompt.redact`'s narrower patterns): whether its deferral ends with this development measurement or waits for the held-out run.
- Whether `TranscriptExcerpt.prepare`, which the app uses for transcript evidence, should be measured. Changing the measured function needs a new protocol version.

## Reports and failure lists

The run test printed the sections below. They are copied from the clean-checkout run's log by a script that changes
only heading levels and adds code fences; every other line is verbatim, so no figure was retyped. In the prompt-path
and screen-to-prompt tables, read the "masked by design" label on POL-EXAMPLE-PHONE with the note under "How to read
this file".

### Path `text`: report

- Path: `text`, scoring `ScreenPrivacy.redact`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all.
- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score interval (z = 1.96) in brackets. A cell with n = 0 shows "n = 0" and no proportion.
- Three figures are given as counts and a percentage only, with no interval: the pooled collateral share, because it is counted over characters, which are not independent; the corpus card-like share, because the templates written set it; and the exact card-like share of random rows, because it is exact. Every other proportion keeps its Wilson interval.
- Medians and maxima (exposure severity, the collateral median) summarise values per span or per item; they are not proportions and have no interval.

#### Covered categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1092/2142, 51.0 % | 47.6 % |  |
| ASSIGN-CODE-TYPED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1044/2844, 36.7 % | 33.8 % |  |
| ASSIGN-CODE-UNQUOTED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1590/2706, 58.8 % | 38.9 % |  |
| ASSIGN-CODE-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1398/4314, 32.4 % | 19.7 % |  |
| ASSIGN-ENV-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 912/1902, 47.9 % | 38.3 % |  |
| ASSIGN-ENV-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 534/1680, 31.8 % | 29.5 % |  |
| ASSIGN-HEADER | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1008/2946, 34.2 % | 27.0 % |  |
| ASSIGN-IN-STRING | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1092/1290, 84.7 % | 100.0 % |  |
| ASSIGN-JSON-ESCAPED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2610/2958, 88.2 % | 100.0 % |  |
| ASSIGN-JSON-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2756/3458, 79.7 % | 100.0 % |  |
| ASSIGN-JSON-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2867/3218, 89.1 % | 100.0 % |  |
| ASSIGN-NAME-FORMS | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1278/2046, 62.5 % | 100.0 % |  |
| ASSIGN-STRONG-WORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 480/2046, 23.5 % | 21.4 % |  |
| ASSIGN-SUBSCRIPT | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1122/1932, 58.1 % | 54.1 % |  |
| ASSIGN-YAML-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 594/2022, 29.4 % | 24.6 % |  |
| ASSIGN-YAML-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 444/1488, 29.8 % | 29.8 % |  |
| CRED-EMAIL-PASSWORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 78/1500, 5.2 % | 0.0 % |  |
| CRED-FLAG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2220, 0.0 % | 0.0 % |  |
| CRED-FLAG-USER | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2706, 0.0 % | 0.0 % |  |
| CRED-PAIRED-ARG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1722, 0.0 % | 0.0 % |  |
| CRED-QUERY | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/3198, 0.0 % | 0.0 % |  |
| CRED-SPACED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 6/1998, 0.3 % | 0.0 % |  |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2322, 0.0 % | 0.0 % |  |
| CRED-URL-PASSWORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2688, 0.0 % | 0.0 % |  |
| PEM-PRIVATE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/4062, 47.3 % | 40.0 % |  |
| PEM-PRIVATE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/2586, 74.2 % | 74.1 % |  |
| PEM-PRIVATE-CUT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/2490, 39.8 % | 35.6 % |  |
| PEM-PRIVATE-CUT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/1470, 67.3 % | 70.0 % |  |
| PII-AADHAAR | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1464, 0.0 % | 0.0 % |  |
| PII-AADHAAR-LABELLED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1548, 0.0 % | 0.0 % |  |
| PII-ACCOUNT-NO | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1860, 0.0 % | 0.0 % |  |
| PII-BANK-ACCOUNT | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2597, 0.0 % | 0.0 % |  |
| PII-CARD-4-6-X | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1734, 0.0 % | 0.0 % |  |
| PII-CARD-4X4 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1567, 0.0 % | 0.0 % |  |
| PII-CARD-LABELLED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1367, 0.0 % | 0.0 % |  |
| PII-CARD-PLAIN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1624, 0.0 % | 0.0 % |  |
| PII-EMAIL | - | 60 | 5 | 60 | 0 | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | - | - | - | 0/1649, 0.0 % | 0.0 % |  |
| PII-IBAN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2922, 0.0 % | 0.0 % |  |
| PII-PHONE-FR | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1662, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-BARE10 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1560, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1872, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 30/2346, 1.3 % | 1.3 % |  |
| PII-PHONE-INTL-00 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 60/2028, 3.0 % | 3.4 % |  |
| PII-PHONE-LABEL-DE | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2076, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-EN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1374, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-ZH | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/804, 0.0 % | 0.0 % |  |
| PII-PHONE-NANP | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 7/2137, 0.3 % | 0.0 % |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 15/1941, 0.8 % | 0.5 % |  |
| PII-UAN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2286, 0.0 % | 0.0 % |  |
| PII-UPI-MOBILE | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1569, 0.0 % | 0.0 % |  |
| PII-WHATSAPP-LINK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1452, 0.0 % | 0.0 % |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2322, 9.0 % | 9.0 % |  |
| TOK-ANTHROPIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/1362, 15.4 % | 16.7 % |  |
| TOK-AWS-AKID | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1926, 6.2 % | 6.5 % |  |
| TOK-AWS-AKID | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1566, 7.7 % | 6.3 % |  |
| TOK-BEARER | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2022, 0.0 % | 0.0 % |  |
| TOK-BEARER | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/834, 0.0 % | 0.0 % |  |
| TOK-GITHUB-CLASSIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2430, 4.9 % | 5.0 % |  |
| TOK-GITHUB-CLASSIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1056, 11.4 % | 14.3 % |  |
| TOK-GITHUB-FINE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/2400, 13.8 % | 16.2 % |  |
| TOK-GITHUB-FINE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/1296, 25.5 % | 22.9 % |  |
| TOK-GITLAB | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 180/4586, 3.9 % | 3.9 % |  |
| TOK-GITLAB | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 180/1797, 10.0 % | 9.7 % |  |
| TOK-GOOGLE-API | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/3514, 3.4 % | 3.1 % |  |
| TOK-GOOGLE-API | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1338, 9.0 % | 8.5 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/2751, 5.5 % | 5.1 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1649, 9.1 % | 9.1 % |  |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2632, 8.0 % | 8.5 % |  |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2400, 8.8 % | 9.3 % |  |
| TOK-GROQ | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2348, 5.1 % | 5.6 % |  |
| TOK-GROQ | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1212, 9.9 % | 12.5 % |  |
| TOK-HUGGINGFACE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2226, 4.0 % | 4.1 % |  |
| TOK-HUGGINGFACE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/990, 9.1 % | 13.0 % |  |
| TOK-JWT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2670, 0.0 % | 0.0 % |  |
| TOK-JWT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1068, 0.0 % | 0.0 % |  |
| TOK-NPM | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/4632, 2.6 % | 3.2 % |  |
| TOK-NPM | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1398, 8.6 % | 12.1 % |  |
| TOK-OPENAI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 170/1700, 10.0 % | 11.3 % |  |
| TOK-OPENAI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 195/1215, 16.0 % | 16.7 % |  |
| TOK-PYPI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1970, 7.6 % | 8.2 % |  |
| TOK-PYPI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1020, 14.7 % | 16.1 % |  |
| TOK-SENDGRID | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2136, 4.2 % | 4.1 % |  |
| TOK-SENDGRID | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/852, 10.6 % | 13.0 % |  |
| TOK-SLACK | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/2244, 6.7 % | 6.3 % |  |
| TOK-SLACK | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1044, 14.4 % | 15.6 % |  |
| TOK-STRIPE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 240/2370, 10.1 % | 10.4 % |  |
| TOK-STRIPE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 240/1680, 14.3 % | 12.7 % |  |
| TOK-TELEGRAM-BOT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/3155, 2.9 % | 2.8 % |  |
| TOK-TELEGRAM-BOT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2034, 4.4 % | 4.9 % |  |
| TOK-VAULT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2442, 4.9 % | 5.3 % |  |
| TOK-VAULT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1242, 9.7 % | 10.8 % |  |
| WEBHOOK-DISCORD | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/5033, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2564, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2700, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1710, 0.0 % | 0.0 % |  |

#### Known-gap categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1404, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/798, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/858, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/462, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/480, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/756, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/942, 0.0 % | 0.0 % | low n |
| GAP-BEARER-PLAIN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1368, 0.0 % | 0.0 % | low n |
| GAP-CARD-19-GROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1206, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2394, 0.0 % | 0.0 % | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1146, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/744, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/864, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-FLAG-ATTACHED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2184, 0.0 % | 0.0 % | low n |
| GAP-ID-PAN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1128, 0.0 % | 0.0 % | low n |
| GAP-ID-PASSPORT | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1806, 0.0 % | 0.0 % | low n |
| GAP-ID-SSN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1494, 0.0 % | 0.0 % | low n |
| GAP-JWE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % | low n |
| GAP-JWT-UNSECURED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1470, 0.0 % | 0.0 % | low n |
| GAP-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/726, 0.0 % | 0.0 % | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/354, 0.0 % | 0.0 % | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/276, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2964, 0.0 % | 0.0 % | low n |
| GAP-PHONE-IN-55 | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1350, 0.0 % | 0.0 % | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/905, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/930, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1602, 0.0 % | 0.0 % | low n |
| GAP-POSITIONAL | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1488, 0.0 % | 0.0 % | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2304, 0.0 % | 0.0 % | low n |
| GAP-QUERY-NAMES | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/4458, 0.0 % | 0.0 % | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1422, 0.0 % | 0.0 % | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-K8S | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/882, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1014, 0.0 % | 0.0 % | low n |
| GAP-UPI-NAMED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/771, 0.0 % | 0.0 % | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 3 | 0 | 6 | 12 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % | 0/1848, 0.0 % | 0.0 % | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/690, 0.0 % | 0.0 % | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2224, 0.0 % | 0.0 % | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1638, 0.0 % | 0.0 % | low n |
| GAP-XML-ELEMENT | - | 24 | 3 | 0 | 0 | 24 | 0/24, 0.0 % [0.0 %, 13.8 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/24, 0.0 % [0.0 %, 13.8 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | - | - | - | 0/2736, 0.0 % | 0.0 % | low n |

#### Ordinary categories

| Category | Items | Templates | Altered | False alteration rate | Templates with an altered item | Low n |
| --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 0 | 0/58, 0.0 % [0.0 %, 6.2 %] | 0/16, 0.0 % [0.0 %, 19.4 %] |  |
| ORD-CARD-ROW | 72 | 12 | 3 | 3/72, 4.2 % [1.4 %, 11.5 %] | 1/12, 8.3 % [1.5 %, 35.4 %] |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 0 | 0/84, 0.0 % [0.0 %, 4.4 %] | 0/14, 0.0 % [0.0 %, 21.5 %] |  |
| ORD-CRED-NULL | 114 | 19 | 2 | 2/114, 1.8 % [0.5 %, 6.2 %] | 1/19, 5.3 % [0.9 %, 24.6 %] |  |
| ORD-CRED-PATH | 84 | 14 | 6 | 6/84, 7.1 % [3.3 %, 14.7 %] | 1/14, 7.1 % [1.3 %, 31.5 %] |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 10 | 10/112, 8.9 % [4.9 %, 15.7 %] | 2/21, 9.5 % [2.7 %, 28.9 %] |  |
| ORD-CRED-PROMPT | 100 | 20 | 7 | 7/100, 7.0 % [3.4 %, 13.7 %] | 2/20, 10.0 % [2.8 %, 30.1 %] |  |
| ORD-CRED-REFERENCE | 70 | 23 | 2 | 2/70, 2.9 % [0.8 %, 9.8 %] | 2/23, 8.7 % [2.4 %, 26.8 %] |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 20 | 20/102, 19.6 % [13.1 %, 28.4 %] | 4/17, 23.5 % [9.6 %, 47.3 %] |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] |  |
| ORD-GIT-REMOTE | 97 | 17 | 0 | 0/97, 0.0 % [0.0 %, 3.8 %] | 0/17, 0.0 % [0.0 %, 18.4 %] |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] |  |
| ORD-PASSTHROUGH | 62 | 20 | 1 | 1/62, 1.6 % [0.3 %, 8.6 %] | 1/20, 5.0 % [0.9 %, 23.6 %] |  |
| ORD-PY-MATMUL | 76 | 18 | 0 | 0/76, 0.0 % [0.0 %, 4.8 %] | 0/18, 0.0 % [0.0 %, 17.6 %] |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-SSH-TARGET | 108 | 18 | 42 | 42/108, 38.9 % [30.2 %, 48.3 %] | 7/18, 38.9 % [20.3 %, 61.4 %] |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 0 | 0/69, 0.0 % [0.0 %, 5.3 %] | 0/13, 0.0 % [0.0 %, 22.8 %] |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed over all their policy spans. POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like figures.

| Category | Items | Altered | Altered rate | Policy spans (masked / partly / exposed) | Kept share | Low n |
| --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 30 / 0 / 0 | - |  |
| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0 / 0 / 36 | 36/36, 100.0 % [90.4 %, 100.0 %] |  |
| POL-EXAMPLE-PHONE | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 0 / 0 / 60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line: 30/132, 22.7 % (set by the templates written; not comparable with 3 %).
- Exact card-like share of rows of four random groups from 0000 to 9999: 3387/100000, 3.4 % (the figure compared with docs/CAPTURE.md's about 3 %).
- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): 30/30, 100.0 % [88.6 %, 100.0 %].

### Path `text`: failure list

```text
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/chat-otp {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/csv-applicants {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/code-otp {AADHAAR:bare} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/problem-input {G:8-14} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/readme-env {G:12-20} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/output-json {G:24-40} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/ini-1 {G:8-15} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/lower-env-1 {G:8-15} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/console-1 {G:8-15} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/env-sigil {CHOICE:$|@|%|:}{G:10-16} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/json-allcaps {UPPER:3-6}{CHOICE:KEY|TOKEN|SECRET|JWT|PASSWORD}{DIGITS0:2-4} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/go-ellipsis {ALNUM:5-8}...{ALNUM:3-6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/env-redis {DIGITS:4-6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/yaml-db {DIGITS:6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/properties {DIGITS:4-6} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/settings-const {G:40-50} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/class-attr {G:12-20} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/keyword-arg {G:20-32} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/compose-env-1 {WORDS:4} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/netplan-wifi-1 {WORDS:1} {W:8-10} {WORDS:1} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/markdown-wifi-note {WORDS:4} 0/0/6
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/gateway-question-lower-1 {LOWER:24-40} 0/0/6
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/kiosk-ticket-digits-1 {DIGITS:6-9} 0/0/6
GAP-BEARER-PLAIN - GAP-BEARER-PLAIN/repro-steps-word-1 {W:8-14} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/charged-expiry {CARD:visa:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/rupay-declined-label {CARD:rupay:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/luhn-form-question {CARD:unionpay:4-4-4-4-3:hyphen} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/compose-sqlserver {G:8-15} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/yaml-odbc-pwd {G:8-15} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/log-npgsql {G:8-15} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/database-yml-1 {UPPER:1}{LOWER:4-7}{NUM:2019-2029} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/http-header-1 {UPPER:1}{LOWER:1}{ALNUM:6-13} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/jwt-secret-1 {UPPER:1}{LOWER:4}{UPPER:1}{LOWER:4}{UPPER:1}{LOWER:5-7} 0/0/6
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/bounce-prose-1 {EMAIL:example.Com} 0/0/6
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/csv-row-1 {EMAIL:co.Uk} 0/0/6
GAP-EMAIL-MIXED-CASE - GAP-EMAIL-MIXED-CASE/json-member-1 {EMAIL:Io} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/prose-words-1 {LOWER:4-8} at {LOWER:4-8} dot {CHOICE:io|ai|me|de|jp} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/bracket-footer-1 {LOWER:3-7}{DIGITS0:2} [at] {LOWER:5-8} [dot] co [dot] uk 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/paren-setup-1 {LOWER:3-6}{DIGITS0:2}(at){LOWER:4-8}.{CHOICE:io|ai|de|jp} 0/0/6
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/job-prose-1 {EMAIL:careers} 0/0/6
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/poster-caps-1 {EMAIL:FOUNDATION} 0/0/6
GAP-EMAIL-UNLISTED-ENDING - GAP-EMAIL-UNLISTED-ENDING/yaml-notify-1 {EMAIL:engineering} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/mysql-terminal {G:10-16} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/compose-healthcheck {G:12-20} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/curl-upload-cron {G:12-20} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/chat-itr {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/ocr-card {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/csv-vendor {PAN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/datapage-label {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/chat-embassy {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/json-booking {PASSPORT:IN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/w2-ocr {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/chat-i9 {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/sql-update {SSN} 0/0/6
GAP-JWE - GAP-JWE/sso-callback-prose {JWE} 0/0/6
GAP-JWE - GAP-JWE/decrypt-warn-log {JWE} 0/0/6
GAP-JWE - GAP-JWE/five-parts-question {JWE} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/accept-question-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/proxy-warn-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/chat-paste-1 {JWT:unsecured} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/chat-laptop {G:10-16} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/login-slip {G:12-18} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/guest-network-card {G:9-15} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/compose-passw0rd {G:12-20} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/yaml-auth-t0ken {G:16-24} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/js-ap1-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/env-api-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/django-secret-key {G:24-40} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/json-private-key {G:16-24} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/ocr-no-dashes-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/wiki-em-dashes {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/terminal-underscores {B64:70}\n{B64:70}\n{B64:70}\n{B64:16-60} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/alone-comment-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/terminal-export {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/chat-no-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/chat-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/delivery-note-1 {PHONE:IN-55:hyphen} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/call-transcript-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/signature-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/dial-in-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/table-row-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/shop-card {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/chat-new-number {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/delivery-row {PHONE:IN-55} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/text-me-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/csv-row-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/sms-call-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/front-desk-1 {PHONE:NANP-SPACED:paren} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/voicemail-1 {PHONE:NANP-SPACED:one} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/runbook-1 {PHONE:NANP-SPACED:plain} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/php-mysqli-connect {G:10-16} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/requests-basic-auth {G:12-18} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/httpx-auth-tuple {G:10-16} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/redirect-location {G:8-15} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/magic-link-email {G:8-15} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/spa-callback-question {G:8-15} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/s3-presigned-question {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/gcs-fetch-log {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/ticket-markdown-link {HEX:64} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/rotation-prose-1 1-{ALNUM:60-90} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/chat-leak-1 1-{ALNUM:40-60} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/audit-indented-1 1-{ALNUM:24-36} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/botfather-question-1 {DIGITS:8-9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/chat-ten-digit-1 {CHOICE:1|2|3|4|5}{DIGITS0:9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/deploy-notes-1 {DIGITS:7-9}:{B64URL:35} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/deployment-db-password {G:12-20} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/cronjob-signing-secret {G:16-24} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/helm-client-secret-comment {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/launchd-env-password {G:12-20} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/oauth-client-secret {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/prefs-api-token-comment {G:16-24} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deposit-prose-1 {LOWER:4-7}.{LOWER:4-8} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/receipt-line-1 {LOWER:4-8}{DIGITS0:2-4} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deeplink-1 {LOWER:5-7}.{LOWER:3-6}{DIGITS0:2} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/env-at {ALNUM:5-8}@{ALNUM:4-8} 0/6/0
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/sqlalchemy-slash-at {ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/chat-mongo-base64 {ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/yaml-webhook-secret {W:8-14} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/js-const-sq {W:8-14} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/env-one-word-caps {W:8-14} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/pasted-in-channel {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/ci-post-wait {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/github-endpoint-notes {B64URL:68} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/standup-form-prose T{UPPER_ALNUM:8-10}/A{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:17}/{ALNUM:24} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/release-trigger-log T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/paging-readme T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/maven-settings {G:12-20} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/inline-request-body {G:16-24} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:30-40} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:16-24} 0/0/6
ORD-CARD-ROW ORD-CARD-ROW/esp-adc-log 3/6
ORD-CRED-NULL ORD-CRED-NULL/yaml-db-null 2/6
ORD-CRED-PATH ORD-CRED-PATH/docker-run-env 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/maps-script-key 4/4
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/cli-login-flag-angle 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/ps-read-host 2/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/js-form-errors 5/5
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/compose-docs-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/swift-interp-1 1/1
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-optional-property 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-protocol-requirement 2/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/graphql-input 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/chat-secretstr 6/6
ORD-ID ORD-ID/go-grpc-request 3/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/django-docs-1 1/1
ORD-SSH-TARGET ORD-SSH-TARGET/sftp-session 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/mosh-port 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/python-subprocess 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-config-proxyjump 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-local-forward 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/aws-docs-connect 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/vscode-remote-docs 6/6
ORD-SUDOERS ORD-SUDOERS/mixed-tags-1 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/stdin-readings 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/chat-grid-dump 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/fixed-width-table 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/hyphen-groups 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/test-parse-row 6/6
```

### Path `promptRedact`: report

- Path: `promptRedact`, scoring `Prompt.redact`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all.
- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score interval (z = 1.96) in brackets. A cell with n = 0 shows "n = 0" and no proportion.
- Three figures are given as counts and a percentage only, with no interval: the pooled collateral share, because it is counted over characters, which are not independent; the corpus card-like share, because the templates written set it; and the exact card-like share of random rows, because it is exact. Every other proportion keeps its Wilson interval.
- Medians and maxima (exposure severity, the collateral median) summarise values per span or per item; they are not proportions and have no interval.

#### Covered categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 60/2142, 2.8 % | 0.0 % |  |
| ASSIGN-CODE-TYPED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 78/2844, 2.7 % | 0.0 % |  |
| ASSIGN-CODE-UNQUOTED | - | 30 | 5 | 12 | 0 | 18 | 12/30, 40.0 % [24.6 %, 57.7 %] | 2/5, 40.0 % [11.8 %, 76.9 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | - | - | - | 108/2706, 4.0 % | 0.0 % |  |
| ASSIGN-CODE-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4314, 0.0 % | 0.0 % |  |
| ASSIGN-ENV-STRONG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1902, 0.0 % | 0.0 % |  |
| ASSIGN-ENV-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1680, 0.0 % | 0.0 % |  |
| ASSIGN-HEADER | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 78/2946, 2.6 % | 0.0 % |  |
| ASSIGN-IN-STRING | - | 30 | 5 | 6 | 6 | 18 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | 7.5, 8.0 | 63.3 %, 100.0 % | 58.6 %, 66.7 % | 113/1290, 8.8 % | 0.0 % |  |
| ASSIGN-JSON-ESCAPED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2958, 0.0 % | 0.0 % |  |
| ASSIGN-JSON-STRONG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3458, 0.0 % | 0.0 % |  |
| ASSIGN-JSON-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3218, 0.0 % | 0.0 % |  |
| ASSIGN-NAME-FORMS | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2046, 0.0 % | 0.0 % |  |
| ASSIGN-STRONG-WORD | - | 30 | 5 | 12 | 0 | 18 | 12/30, 40.0 % [24.6 %, 57.7 %] | 2/5, 40.0 % [11.8 %, 76.9 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | - | - | - | 132/2046, 6.5 % | 0.0 % |  |
| ASSIGN-SUBSCRIPT | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1932, 0.0 % | 0.0 % |  |
| ASSIGN-YAML-STRONG | - | 30 | 5 | 18 | 0 | 12 | 18/30, 60.0 % [42.3 %, 75.4 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 12/30, 40.0 % [24.6 %, 57.7 %] | - | - | - | 180/2022, 8.9 % | 12.5 % |  |
| ASSIGN-YAML-WEAK | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 54/1488, 3.6 % | 0.0 % |  |
| CRED-EMAIL-PASSWORD | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1500, 0.0 % | 0.0 % |  |
| CRED-FLAG | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 54/2220, 2.4 % | 0.0 % |  |
| CRED-FLAG-USER | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2706, 0.0 % | 0.0 % |  |
| CRED-PAIRED-ARG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1722, 0.0 % | 0.0 % |  |
| CRED-QUERY | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 78/3198, 2.4 % | 0.0 % |  |
| CRED-SPACED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1998, 0.0 % | 0.0 % |  |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2322, 0.0 % | 0.0 % |  |
| CRED-URL-PASSWORD | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2688, 0.0 % | 0.0 % |  |
| PEM-PRIVATE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/4062, 47.3 % | 40.0 % |  |
| PEM-PRIVATE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/2586, 74.2 % | 74.1 % |  |
| PEM-PRIVATE-CUT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/2490, 39.8 % | 35.6 % |  |
| PEM-PRIVATE-CUT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/1470, 67.3 % | 70.0 % |  |
| PII-AADHAAR | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1464, 0.0 % | 0.0 % |  |
| PII-AADHAAR-LABELLED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % |  |
| PII-ACCOUNT-NO | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1860, 0.0 % | 0.0 % |  |
| PII-BANK-ACCOUNT | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2597, 0.0 % | 0.0 % |  |
| PII-CARD-4-6-X | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1734, 0.0 % | 0.0 % |  |
| PII-CARD-4X4 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1567, 0.0 % | 0.0 % |  |
| PII-CARD-LABELLED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1367, 0.0 % | 0.0 % |  |
| PII-CARD-PLAIN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1624, 0.0 % | 0.0 % |  |
| PII-EMAIL | - | 60 | 5 | 60 | 0 | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | - | - | - | 0/1649, 0.0 % | 0.0 % |  |
| PII-IBAN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2922, 0.0 % | 0.0 % |  |
| PII-PHONE-FR | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1662, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-BARE10 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1560, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1872, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2346, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL-00 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2028, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-DE | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2076, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-EN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1374, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-ZH | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/804, 0.0 % | 0.0 % |  |
| PII-PHONE-NANP | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2137, 0.0 % | 0.0 % |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1941, 0.0 % | 0.0 % |  |
| PII-UAN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2286, 0.0 % | 0.0 % |  |
| PII-UPI-MOBILE | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1569, 0.0 % | 0.0 % |  |
| PII-WHATSAPP-LINK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1452, 0.0 % | 0.0 % |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2322, 9.0 % | 9.0 % |  |
| TOK-ANTHROPIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/1362, 15.4 % | 16.7 % |  |
| TOK-AWS-AKID | bare | 30 | 5 | 20 | 0 | 10 | 20/30, 66.7 % [48.8 %, 80.8 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 10/30, 33.3 % [19.2 %, 51.2 %] | - | - | - | 80/1926, 4.2 % | 6.5 % |  |
| TOK-AWS-AKID | assigned | 30 | 5 | 23 | 0 | 7 | 23/30, 76.7 % [59.1 %, 88.2 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 7/30, 23.3 % [11.8 %, 40.9 %] | - | - | - | 92/1566, 5.9 % | 6.2 % |  |
| TOK-BEARER | bare | 30 | 5 | 24 | 6 | 0 | 24/30, 80.0 % [62.7 %, 90.5 %] | 4/5, 80.0 % [37.6 %, 96.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 41.0, 41.0 | 93.2 %, 95.3 % | 93.2 %, 95.3 % | 198/2022, 9.8 % | 10.4 % |  |
| TOK-BEARER | assigned | 30 | 5 | 24 | 6 | 0 | 24/30, 80.0 % [62.7 %, 90.5 %] | 4/5, 80.0 % [37.6 %, 96.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 41.0, 41.0 | 93.2 %, 95.3 % | 93.2 %, 95.3 % | 199/834, 23.9 % | 25.9 % |  |
| TOK-GITHUB-CLASSIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2430, 4.9 % | 5.0 % |  |
| TOK-GITHUB-CLASSIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1056, 11.4 % | 14.3 % |  |
| TOK-GITHUB-FINE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/2400, 13.8 % | 16.2 % |  |
| TOK-GITHUB-FINE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/1296, 25.5 % | 22.9 % |  |
| TOK-GITLAB | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4586, 0.0 % | 0.0 % |  |
| TOK-GITLAB | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1797, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-API | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3514, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-API | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1338, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2751, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1649, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2632, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2400, 0.0 % | 0.0 % |  |
| TOK-GROQ | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2348, 0.0 % | 0.0 % |  |
| TOK-GROQ | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % |  |
| TOK-HUGGINGFACE | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % |  |
| TOK-HUGGINGFACE | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/990, 0.0 % | 0.0 % |  |
| TOK-JWT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2670, 0.0 % | 0.0 % |  |
| TOK-JWT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1068, 0.0 % | 0.0 % |  |
| TOK-NPM | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4632, 0.0 % | 0.0 % |  |
| TOK-NPM | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1398, 0.0 % | 0.0 % |  |
| TOK-OPENAI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 170/1700, 10.0 % | 11.3 % |  |
| TOK-OPENAI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 195/1215, 16.0 % | 16.7 % |  |
| TOK-PYPI | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1970, 0.0 % | 0.0 % |  |
| TOK-PYPI | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1020, 0.0 % | 0.0 % |  |
| TOK-SENDGRID | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2136, 0.0 % | 0.0 % |  |
| TOK-SENDGRID | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/852, 0.0 % | 0.0 % |  |
| TOK-SLACK | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2244, 0.0 % | 0.0 % |  |
| TOK-SLACK | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1044, 0.0 % | 0.0 % |  |
| TOK-STRIPE | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2370, 0.0 % | 0.0 % |  |
| TOK-STRIPE | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1680, 0.0 % | 0.0 % |  |
| TOK-TELEGRAM-BOT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3155, 0.0 % | 0.0 % |  |
| TOK-TELEGRAM-BOT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2034, 0.0 % | 0.0 % |  |
| TOK-VAULT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2442, 0.0 % | 0.0 % |  |
| TOK-VAULT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1242, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/5033, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2564, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2700, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1710, 0.0 % | 0.0 % |  |

#### Known-gap categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1404, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 72/798, 9.0 % | 0.0 % | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 66/858, 7.7 % | 0.0 % | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/462, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/480, 23.8 % | 26.3 % | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/756, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 3 | 0 | 12 | 6 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | 17.0, 23.0 | 76.7 %, 100.0 % | 76.7 %, 85.2 % | 83/942, 8.8 % | 10.1 % | low n |
| GAP-BEARER-PLAIN | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 126/1368, 9.2 % | 9.0 % | low n |
| GAP-CARD-19-GROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1206, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 108/2394, 4.5 % | 6.7 % | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/1146, 9.9 % | 10.0 % | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/744, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/864, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-FLAG-ATTACHED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2184, 0.0 % | 0.0 % | low n |
| GAP-ID-PAN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1128, 0.0 % | 0.0 % | low n |
| GAP-ID-PASSPORT | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1806, 0.0 % | 0.0 % | low n |
| GAP-ID-SSN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1494, 0.0 % | 0.0 % | low n |
| GAP-JWE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % | low n |
| GAP-JWT-UNSECURED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1470, 0.0 % | 0.0 % | low n |
| GAP-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/726, 0.0 % | 0.0 % | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/354, 0.0 % | 0.0 % | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/276, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2964, 0.0 % | 0.0 % | low n |
| GAP-PHONE-IN-55 | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1350, 0.0 % | 0.0 % | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/905, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/930, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1602, 0.0 % | 0.0 % | low n |
| GAP-POSITIONAL | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1488, 0.0 % | 0.0 % | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 156/2304, 6.8 % | 11.6 % | low n |
| GAP-QUERY-NAMES | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/4458, 0.0 % | 0.0 % | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1422, 0.0 % | 0.0 % | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-K8S | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/882, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1014, 0.0 % | 0.0 % | low n |
| GAP-UPI-NAMED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/771, 0.0 % | 0.0 % | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1848, 0.0 % | 0.0 % | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 48/690, 7.0 % | 0.0 % | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2224, 0.0 % | 0.0 % | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1638, 0.0 % | 0.0 % | low n |
| GAP-XML-ELEMENT | - | 24 | 3 | 0 | 0 | 24 | 0/24, 0.0 % [0.0 %, 13.8 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/24, 0.0 % [0.0 %, 13.8 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | - | - | - | 0/2736, 0.0 % | 0.0 % | low n |

#### Ordinary categories

| Category | Items | Templates | Altered | False alteration rate | Templates with an altered item | Low n |
| --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 19 | 19/58, 32.8 % [22.1 %, 45.6 %] | 6/16, 37.5 % [18.5 %, 61.4 %] |  |
| ORD-CARD-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 12 | 12/84, 14.3 % [8.4 %, 23.3 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-NULL | 114 | 19 | 31 | 31/114, 27.2 % [19.9 %, 36.0 %] | 10/19, 52.6 % [31.7 %, 72.7 %] |  |
| ORD-CRED-PATH | 84 | 14 | 7 | 7/84, 8.3 % [4.1 %, 16.2 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 43 | 43/112, 38.4 % [29.9 %, 47.6 %] | 11/21, 52.4 % [32.4 %, 71.7 %] |  |
| ORD-CRED-PROMPT | 100 | 20 | 27 | 27/100, 27.0 % [19.3 %, 36.4 %] | 8/20, 40.0 % [21.9 %, 61.3 %] |  |
| ORD-CRED-REFERENCE | 70 | 23 | 39 | 39/70, 55.7 % [44.1 %, 66.8 %] | 13/23, 56.5 % [36.8 %, 74.4 %] |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 56 | 56/102, 54.9 % [45.2 %, 64.2 %] | 14/17, 82.4 % [59.0 %, 93.8 %] |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] |  |
| ORD-GIT-REMOTE | 97 | 17 | 88 | 88/97, 90.7 % [83.3 %, 95.0 %] | 16/17, 94.1 % [73.0 %, 99.0 %] |  |
| ORD-ID | 132 | 22 | 0 | 0/132, 0.0 % [0.0 %, 2.8 %] | 0/22, 0.0 % [0.0 %, 14.9 %] |  |
| ORD-PASSTHROUGH | 62 | 20 | 40 | 40/62, 64.5 % [52.1 %, 75.3 %] | 13/20, 65.0 % [43.3 %, 81.9 %] |  |
| ORD-PY-MATMUL | 76 | 18 | 6 | 6/76, 7.9 % [3.7 %, 16.2 %] | 1/18, 5.6 % [1.0 %, 25.8 %] |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-SSH-TARGET | 108 | 18 | 84 | 84/108, 77.8 % [69.1 %, 84.6 %] | 14/18, 77.8 % [54.8 %, 91.0 %] |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 6 | 6/69, 8.7 % [4.0 %, 17.7 %] | 1/13, 7.7 % [1.4 %, 33.3 %] |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed over all their policy spans. POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like figures.

On this path the POL-EXAMPLE-* rows are labelled "masked by design": their altered rate, their policy-span outcomes and their kept share count as neither recall nor error. POL-CARD-ROW-LIKE rows carry no such label.

| Category | Label | Items | Altered | Altered rate | Policy spans (masked / partly / exposed) | Kept share | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE |  | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0 / 0 / 30 | - |  |
| POL-EXAMPLE-EMAIL | masked by design | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 36 / 0 / 0 | 0/36, 0.0 % [0.0 %, 9.6 %] |  |
| POL-EXAMPLE-PHONE | masked by design | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 0 / 0 / 60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line: 30/132, 22.7 % (set by the templates written; not comparable with 3 %).
- Exact card-like share of rows of four random groups from 0000 to 9999: 3387/100000, 3.4 % (the figure compared with docs/CAPTURE.md's about 3 %).
- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): 0/30, 0.0 % [0.0 %, 11.4 %].

### Path `promptRedact`: failure list

```text
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/python-flask-bytes {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/swift-enum-constant {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/go-raw-string {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/php-config-array {G:12-20} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/swift-static-let {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/python-settings-field {G:12-20} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/ts-readonly-field {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/kotlin-ctor-default {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/rust-let-str {G:16-24} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/php-print-r {G:16-24} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/makefile-symbol {ALNUM:6-9}{CHOICE:!|%|^}{ALNUM:6-9} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/lombok-tostring-log {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/python-keyword-arg {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/jest-const {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/swift-class-token {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/go-main-signing {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/ruby-hash-rocket {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/dotenv-multi {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/export-dq {G:20-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/compose-map {G:12-20} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/docker-run {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/gitlab-vars-sq {G:12-20} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/dotenv-pass {G:12-20} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/export-dq {G:16-24} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/compose-list {G:16-24} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/dotenv-word {W:8-14} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/actions-env-dq {G:16-24} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/proxy-basic {G:20-28} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/postman-bulk-token {G:20-28} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/devtools-cookie {G:10-15} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/vault-token-http-file {G:24-28} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/logging-passphrase-two-words {WORDS:2} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/js-template-literal {G:16-24} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/shell-echo-two-words {WORDS:2} 0/6/0
ASSIGN-IN-STRING - ASSIGN-IN-STRING/java-println-upper {G:12-20} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/python-login-payload {G:12-20} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/aws-secret-string {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/java-client-credentials {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/go-inline-reader {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/k8s-dockerconfigjson {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/curl-login-body {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/oauth-token-response {G:16-24} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/nested-db-config {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/jsonl-log-record {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/appsettings-pascal {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/webhook-create-body {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/app-signing-secret {G:16-24} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/db-settings-pwd {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/jsonrpc-csrf {G:16-24} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/runner-registration {G:16-24} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/qualified-two-qualifiers {G:20-28} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/glued-pgpassword {G:12-20} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/acronym-camel {G:24-32} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/phrase-line-start {G:20-28} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/quoted-x-header {G:24-32} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/dotenv-plain-word {W:8-14} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/dockerfile-env-word {W:8-14} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/go-short-declaration {W:8-14} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/python-environ {G:20-24} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/php-config-single-quotes {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/django-nested-subscript {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/gradle-dotted-key {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/axios-header-key {G:16-24} 0/0/6
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/oauth-camel {G:16-24} 0/0/6
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/secret-key-sq {G:20-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/github-token {G:16-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/camel-session {G:16-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/smtp-pass-sq {G:12-20} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/registry-credentials {G:16-24} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/paste-dump {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/combo-row {G:12-18} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/chat-login {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/leak-report {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/auth-log {G:12-16} 0/0/6
CRED-FLAG - CRED-FLAG/ci-kubectl-token {G:16-24} 0/0/6
CRED-FLAG - CRED-FLAG/redis-cli-pass {G:12-24} 0/0/6
CRED-FLAG - CRED-FLAG/argparse-webhook-secret {G:16-24} 0/0/6
CRED-FLAG - CRED-FLAG/powershell-token {G:16-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/prose-401 {G:12-20} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/equals-quoted {G:12-20} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/shell-continuation {G:16-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/dockerfile-run {G:12-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/makefile-tab {G:12-20} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/c-setenv {G:12-20} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/argparse-default {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/python-setdefault {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/go-test-setenv {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/java-property {G:12-20} 0/0/6
CRED-QUERY - CRED-QUERY/requests-key {G:20-32} 0/0/6
CRED-QUERY - CRED-QUERY/chat-sas-sig {G:24-40} 0/0/6
CRED-QUERY - CRED-QUERY/access-log-signature {G:16-28} 0/0/6
CRED-QUERY - CRED-QUERY/ffmpeg-auth-upper {G:12-20} 0/0/6
CRED-SPACED - CRED-SPACED/dockerfile-env {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/postgres-role {G:12-20} 0/0/6
CRED-SPACED - CRED-SPACED/prose-welcome {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/flag-underscore {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/flag-hyphen-quoted {G:16-24} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/mysql-create-user {G:12-20} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/oracle-create-script {G:12-20} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/sqlplus-alter {G:14-22} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/grant-lowercase {G:12-18} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/python-execute {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/env-postgres {G:12-24} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/python-redis-empty-user {G:16-24} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/yaml-mongo-replicas {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/celery-log-upper {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/git-clone-https {G:16-24} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/chat-otp {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/csv-applicants {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/code-otp {AADHAAR:bare} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/readme-env {G:12-20} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/output-json {G:24-40} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/lower-env-1 {G:8-15} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/console-1 {G:8-15} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/env-sigil {CHOICE:$|@|%|:}{G:10-16} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/json-allcaps {UPPER:3-6}{CHOICE:KEY|TOKEN|SECRET|JWT|PASSWORD}{DIGITS0:2-4} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/go-ellipsis {ALNUM:5-8}...{ALNUM:3-6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/env-redis {DIGITS:4-6} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/settings-const {G:40-50} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/class-attr {G:12-20} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/keyword-arg {G:20-32} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/compose-env-1 {WORDS:4} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/netplan-wifi-1 {WORDS:1} {W:8-10} {WORDS:1} 0/6/0
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/markdown-wifi-note {WORDS:4} 0/6/0
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/charged-expiry {CARD:visa:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/rupay-declined-label {CARD:rupay:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/luhn-form-question {CARD:unionpay:4-4-4-4-3:hyphen} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/yaml-odbc-pwd {G:8-15} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/jwt-secret-1 {UPPER:1}{LOWER:4}{UPPER:1}{LOWER:4}{UPPER:1}{LOWER:5-7} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/prose-words-1 {LOWER:4-8} at {LOWER:4-8} dot {CHOICE:io|ai|me|de|jp} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/bracket-footer-1 {LOWER:3-7}{DIGITS0:2} [at] {LOWER:5-8} [dot] co [dot] uk 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/paren-setup-1 {LOWER:3-6}{DIGITS0:2}(at){LOWER:4-8}.{CHOICE:io|ai|de|jp} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/mysql-terminal {G:10-16} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/compose-healthcheck {G:12-20} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/curl-upload-cron {G:12-20} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/chat-itr {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/ocr-card {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/csv-vendor {PAN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/datapage-label {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/chat-embassy {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/json-booking {PASSPORT:IN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/w2-ocr {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/chat-i9 {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/sql-update {SSN} 0/0/6
GAP-JWE - GAP-JWE/sso-callback-prose {JWE} 0/0/6
GAP-JWE - GAP-JWE/decrypt-warn-log {JWE} 0/0/6
GAP-JWE - GAP-JWE/five-parts-question {JWE} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/accept-question-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/proxy-warn-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/chat-paste-1 {JWT:unsecured} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/chat-laptop {G:10-16} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/login-slip {G:12-18} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/guest-network-card {G:9-15} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/compose-passw0rd {G:12-20} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/yaml-auth-t0ken {G:16-24} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/js-ap1-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/env-api-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/django-secret-key {G:24-40} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/json-private-key {G:16-24} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/ocr-no-dashes-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/wiki-em-dashes {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/terminal-underscores {B64:70}\n{B64:70}\n{B64:70}\n{B64:16-60} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/alone-comment-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/terminal-export {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/chat-no-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/chat-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/delivery-note-1 {PHONE:IN-55:hyphen} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/call-transcript-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/signature-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/dial-in-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/table-row-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/shop-card {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/chat-new-number {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/delivery-row {PHONE:IN-55} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/text-me-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/csv-row-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/sms-call-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/front-desk-1 {PHONE:NANP-SPACED:paren} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/voicemail-1 {PHONE:NANP-SPACED:one} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/runbook-1 {PHONE:NANP-SPACED:plain} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/php-mysqli-connect {G:10-16} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/requests-basic-auth {G:12-18} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/httpx-auth-tuple {G:10-16} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/magic-link-email {G:8-15} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/s3-presigned-question {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/gcs-fetch-log {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/ticket-markdown-link {HEX:64} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/rotation-prose-1 1-{ALNUM:60-90} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/chat-leak-1 1-{ALNUM:40-60} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/audit-indented-1 1-{ALNUM:24-36} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/botfather-question-1 {DIGITS:8-9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/chat-ten-digit-1 {CHOICE:1|2|3|4|5}{DIGITS0:9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/deploy-notes-1 {DIGITS:7-9}:{B64URL:35} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/deployment-db-password {G:12-20} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/cronjob-signing-secret {G:16-24} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/helm-client-secret-comment {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/launchd-env-password {G:12-20} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/oauth-client-secret {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/prefs-api-token-comment {G:16-24} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deposit-prose-1 {LOWER:4-7}.{LOWER:4-8} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/receipt-line-1 {LOWER:4-8}{DIGITS0:2-4} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deeplink-1 {LOWER:5-7}.{LOWER:3-6}{DIGITS0:2} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/env-at {ALNUM:5-8}@{ALNUM:4-8} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/sqlalchemy-slash-at {ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/chat-mongo-base64 {ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/js-const-sq {W:8-14} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/env-one-word-caps {W:8-14} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/pasted-in-channel {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/ci-post-wait {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/github-endpoint-notes {B64URL:68} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/standup-form-prose T{UPPER_ALNUM:8-10}/A{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:17}/{ALNUM:24} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/release-trigger-log T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/paging-readme T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/maven-settings {G:12-20} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/inline-request-body {G:16-24} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:30-40} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:16-24} 0/0/6
PII-AADHAAR - PII-AADHAAR/hindi-form {AADHAAR} 0/0/6
PII-AADHAAR - PII-AADHAAR/chat-ekyc {AADHAAR:hyphen} 0/0/6
PII-AADHAAR - PII-AADHAAR/log-mismatch {AADHAAR:hyphen} 0/0/6
PII-AADHAAR - PII-AADHAAR/print-ocr {AADHAAR} 0/0/6
PII-AADHAAR - PII-AADHAAR/csv-proof {AADHAAR:hyphen} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/form-colon-dash {AADHAAR:hyphen} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/json-ungrouped {CHOICE:2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/sms-vid {CHOICE:7|9}{DIGITS0:3}-{DIGITS0:4}-{DIGITS0:4}-{DIGITS0:4} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/query-vid {CHOICE:7|9}{DIGITS0:15} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/ocr-attested {AADHAAR} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/refund-chat {CHOICE:1|2|3|4|5}{DIGITS0:8-11} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/payout-yaml {DIGITS:11} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/payout-python {CHOICE:1|7|9}{DIGITS0:12-17} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/deposit-slip-ocr {DIGITS:9} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/sql-lookup {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/onboarding-chat {CHOICE:1|2|3|4|5}{DIGITS0:8-11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/payee-table {CHOICE:1|7|9}{DIGITS0:12-17} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/refund-log {DIGITS:11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/interview-transcript {DIGITS:9} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/salary-switch-email {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/receipt-amex-space {CARD:amex:4-6-5} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/hotel-diners-464 {CARD:diners:4-6-4:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/form-ocr-maestro-465 {CARD:maestro:4-6-5:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/chat-maestro-464 {CARD:maestro:4-6-4:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/travel-desk-amex-hyphen {CARD:amex:4-6-5:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/receipt-hyphen {CARD:mastercard:4-4-4-4:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/embossed-ocr-space2 {CARD:visa:4-4-4-4:space2} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/transcript-space {CARD:discover:4-4-4-4} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/refund-hyphen {CARD:jcb:4-4-4-4:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/sms-hindi-hyphen {CARD:rupay:4-4-4-4:hyphen} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/fuel-gift-no-prefix {CHOICE:1|7|9}{DIGITS0:3} {DIGITS:4} {DIGITS:4} {DIGITS:4} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/statement-amex-555 3{CHOICE:4|7}{DIGITS0:3} {DIGITS:5} {DIGITS:5} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/log-cc-contiguous {CHOICE:1|7|9}{DIGITS0:12-18} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/chat-visa-mixed-sep 4{DIGITS0:3} {DIGITS:4}-{DIGITS:4} {DIGITS:4} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/transcript-spoken-565 {DIGITS:5} {DIGITS:6} {DIGITS:5} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/gateway-log-mc16 {CARD:mastercard:16} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/json-payload-visa {CARD:visa} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/csv-export-amex15 {CARD:amex:15} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/checkout-url-unionpay19 {CARD:unionpay:19} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/chat-diners14 {CARD:diners:14} 0/0/6
PII-IBAN - PII-IBAN/invoice-footer-kw {IBAN:KW} 0/0/6
PII-IBAN - PII-IBAN/support-chat-gi {IBAN:GI} 0/0/6
PII-IBAN - PII-IBAN/csv-row-no {IBAN:NO:bare} 0/0/6
PII-IBAN - PII-IBAN/log-line-ru {IBAN:RU:bare} 0/0/6
PII-IBAN - PII-IBAN/ocr-letter-de-lu {IBAN:LU} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/sms-reminder {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/letterhead {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/csv-semicolon {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/english-chat {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/markdown-table {PHONE:FR} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/chat-hinglish {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/delivery-note {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/csv-roster {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/resume-header {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/sms-log {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/ping-91 {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/hr-desk-0 {PHONE:IN-PREFIXED:0} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/hinglish-transcript {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/referral-0 {PHONE:IN-PREFIXED:0} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/details-form {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/recruiter-chat {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/signature-ext {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/dial-in {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/callback-short {PHONE:INTL:short} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/hub-table {PHONE:INTL:short} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/dial-prose {CHOICE:41|33|39} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/signature {CHOICE:351|353|357} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:1}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/csv-row {CHOICE:31|45|47}-{CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:1}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/json-config {CHOICE:47|45|43} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:1} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/chat-ring {CHOICE:39|41|43}-{CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/signature 49 {CHOICE:30|40|69|89} {DIGITS:3-4} {DIGITS0:4} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/ticket-callback 49-{CHOICE:151|160|170|176}-{DIGITS:7-8} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/chat-china-sim {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/business-card-ocr 49{CHOICE:30|40|89}{DIGITS:7-8} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/crm-json 49 {CHOICE:228|341|351|421|621} {DIGITS:7} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/signature-mobile {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/json-phone-no {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/form-contact-no {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/whatsapp-chat {CHOICE:6|8}{DIGITS0:3}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3}{CHOICE:1|3|5|7|9} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/fax-letterhead {CHOICE:4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/chat-delivery {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/resume-header {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/json-record {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/shipping-label {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/ticket-grouped {CHOICE:135|136|137|138|139|153|156|158|159|186|187|189}-{DIGITS0:4}-{DIGITS0:4} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/lobby-text {PHONE:NANP:dash} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/transcript-paren {PHONE:NANP:paren} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/signature-dot {PHONE:NANP:dot} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/voicemail-one {PHONE:NANP:one} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/prep-checklist {PHONE:NANP} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/front-desk {PHONE:NATIONAL-0:plain} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/team-signature {PHONE:NATIONAL-0:paren} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/arrival-transcript {PHONE:NATIONAL-0} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/out-of-office {PHONE:NATIONAL-0:paren} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/reschedule-bullet {PHONE:NATIONAL-0:plain} 0/0/6
PII-UAN - PII-UAN/onboarding-chat {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/payslip-ocr {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/profile-json {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/epf-log {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/interview-transcript {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/deep-link-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/chat-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/json-payout-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/statement-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/scan-log-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/html-anchor-1 {CHOICE:1|7}{DIGITS:10} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/chat-1 {CHOICE:49|43|41}{DIGITS:8} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/fstring-1 {CHOICE:44|49|81|65}{DIGITS:10} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/qr-log-1 {CHOICE:971|972|966}{DIGITS:10-12} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/markdown-1 {CHOICE:354|372|356}{DIGITS:5-6} 0/0/6
TOK-AWS-AKID bare TOK-AWS-AKID/bare-chat-who-owns {UPPER_ALNUM:16} 0/0/6
TOK-AWS-AKID bare TOK-AWS-AKID/bare-guardduty-finding {UPPER_ALNUM:16} 2/0/4
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-shell-export {UPPER_ALNUM:16} 5/0/1
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-sts-json {UPPER_ALNUM:16} 0/0/6
TOK-BEARER bare TOK-BEARER/bare-commit-debug {NUM:1-999}|{ALNUM:40} 0/6/0
TOK-BEARER assigned TOK-BEARER/assigned-php {NUM:1-999}|{ALNUM:40} 0/6/0
TOK-GITLAB bare TOK-GITLAB/bare-chat-log-leak {B64URL:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-revert-commit {ALNUM:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-runner-trace {B64URL:20-24} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-issue-repro {B64URL:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-script-comment {ALNUM:20-26} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-shell-export {B64URL:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-ci-yaml {B64URL:20-24} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-json-config {B64URL:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-python-fallback {ALNUM:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-toml-upstream {B64URL:20-26} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-chat-demo-repo {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-geocode-error {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-issue-staging {B64URL:33-39} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-commit-move {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-js-comment {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-js-const {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-swift-let {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-dotenv-vite {B64URL:33-39} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-configmap-yaml {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-terraform-default {B64URL:35} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-gcloud-print {B64URL:150-220} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-chat-playground {B64URL:120-180} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-log-refresh {B64URL:180-240} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-commit-sheets {B64URL:60-110} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-comment-fixme {B64URL:140-200} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-shell-export {B64URL:160-230} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-python-cache {B64URL:120-180} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-json-cache {B64URL:150-210} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-yaml-session {B64URL:70-120} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-go-short-decl {B64URL:180-250} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-desktop-client {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-commit-revert {B64URL:24-32} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-issue-scanning {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-ci-warning {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-german {B64URL:20-28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-dotenv-client {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-json-client-file {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-python-tuple {B64URL:26-30} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-k8s-env {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-js-object {B64URL:24-32} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-chat-ratelimit {ALNUM:52} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-issue-public {ALNUM:48-56} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-ci-scanning {ALNUM:52} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-comment-revoked {ALNUM:40-56} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-commit-revert {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-env-upstream {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-python-dict {ALNUM:48-56} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-js-config {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-toml-inline {ALNUM:44-56} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-go-client {ALNUM:40-56} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-chat-scope {ALNUM:34} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-handout {ALNUM:30-37} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-commit-dockerfile {ALNUM:34} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-comment-login {ALNUM:34-40} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-space-log {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-dockerfile-env {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-python-environ {ALNUM:30-37} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-yaml-workflow {ALNUM:34-40} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-json-config {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-rust-let {ALNUM:30-40} 0/0/6
TOK-JWT bare TOK-JWT/bare-chat-verify {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-gateway-log {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-magic-link {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-terminal-print {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-code-comment {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-shell-export {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-yaml {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-json {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-python {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-typescript {JWT} 0/0/6
TOK-NPM bare TOK-NPM/bare-chat-gist {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-actions-log {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-release-commit {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-issue-tarball {ALNUM:34-40} 0/0/6
TOK-NPM bare TOK-NPM/bare-docs-granular {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-dockerfile-arg {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-actions-env {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-ruby-constant {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-json-settings {ALNUM:34-40} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-php-variable {ALNUM:36} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-chat {B64URL:160-210} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-twine-cli {B64URL:150-200} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-commit {B64URL:170-220} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-ci-log {B64URL:150-190} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-issue {B64URL:160-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-dotenv {B64URL:170-210} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-yaml {B64URL:150-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-python-args {B64URL:160-220} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-json {B64URL:150-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-toml {B64URL:150-210} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-chat {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-app-log {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-commit {B64URL:18-24}.{B64URL:38-46} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-docs {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-issue-quote {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-dotenv {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-python-dict {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-yaml {B64URL:18-24}.{B64URL:38-46} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-js-const {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-php {B64URL:22}.{B64URL:43} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-chat-pasted {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-notifier-log {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-commit-logging {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-issue-export {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-terminal-notify {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-toml-bot {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-ruby-constant {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-go-short-decl {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-compose-env {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-python-dict {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-chat-pasted {ALNUM:24-32} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-commit-fixtures {ALNUM:24} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-ci-401 {ALNUM:24-40} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-comment-fixme {ALNUM:99} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-support-mail {ALNUM:24-34} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-shell-export {ALNUM:24-34} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-yaml-restricted {ALNUM:24-40} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-json-upstream {ALNUM:90-107} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-js-client {ALNUM:24-99} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-python-fallback {ALNUM:24-34} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-curl-getme {DIGITS:9-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-chat-file-link {DIGITS:8-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-httpx-log {DIGITS:10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-docs-getupdates {DIGITS:6-9}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-comment-setwebhook {DIGITS:10-12}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-dotenv-url {DIGITS:10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-python-requests {DIGITS:8-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-toml-endpoint {DIGITS:9-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-ruby-frozen {DIGITS:8-9}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-js-template {DIGITS:10}:{B64URL:35} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-support-ticket {ALNUM:24} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-chat-batch {B64URL:130-170} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-agent-log {B64URL:90-100} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-code-comment {ALNUM:24} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-ci-report {B64URL:120-160} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-shell-export {ALNUM:24} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-hcl-locals {B64URL:90-100} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-json {B64URL:130-170} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-python-environ {B64URL:90-100} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-go-const {B64URL:130-170} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-chat {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-commit {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-ci-log {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-docs-github {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-issue {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-env {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-yaml {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-json {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-python {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-js {B64URL:68} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-chat-hook T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-ci-log T{UPPER_ALNUM:9}/B{UPPER_ALNUM:10-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-mrkdwn-link T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:8-10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-code-comment T{UPPER_ALNUM:10}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-dry-run T{UPPER_ALNUM:8}/B{UPPER_ALNUM:10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-env T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-yaml T{UPPER_ALNUM:9}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-json T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-ruby T{UPPER_ALNUM:10}/B{UPPER_ALNUM:8-9}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-js-template T{UPPER_ALNUM:8}/B{UPPER_ALNUM:11}/{ALNUM:24} 0/0/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/changelog-1 6/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/curl-1 1/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/gateway-log-1 8/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/www-authenticate-1 2/2
ORD-BEARER-PROSE ORD-BEARER-PROSE/docstring-1 1/1
ORD-BEARER-PROSE ORD-BEARER-PROSE/postman-docs-1 1/1
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/google-args-1 6/6
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/numpy-param-1 6/6
ORD-CRED-NULL ORD-CRED-NULL/python-logout-none 2/6
ORD-CRED-NULL ORD-CRED-NULL/python-module-none 1/6
ORD-CRED-NULL ORD-CRED-NULL/python-log-repr 6/6
ORD-CRED-NULL ORD-CRED-NULL/js-object-undefined 4/6
ORD-CRED-NULL ORD-CRED-NULL/js-constructor-default-null 6/6
ORD-CRED-NULL ORD-CRED-NULL/yaml-db-null 3/6
ORD-CRED-NULL ORD-CRED-NULL/swift-signout-nil 2/6
ORD-CRED-NULL ORD-CRED-NULL/tfvars-null 2/6
ORD-CRED-NULL ORD-CRED-NULL/rust-struct-none 3/6
ORD-CRED-NULL ORD-CRED-NULL/chat-empty-env 2/6
ORD-CRED-PATH ORD-CRED-PATH/docker-run-env 1/6
ORD-CRED-PATH ORD-CRED-PATH/kubectl-from-file 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/curl-header-angle 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/spring-properties-changeme 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-settings-x 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/log-masked-stars 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/js-client-your-api-key 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/swift-constant-your-api-key 2/4
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-bot-token-here 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/issue-yaml-redacted 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/toml-todo 5/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/helm-values-todo 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/chat-angle-config 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-input 5/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-getpass 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/c-getpass 4/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/java-readpassword 4/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/node-readline 1/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/ps-read-host 1/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/go-errors 3/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/js-form-errors 3/5
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/bash-positional-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/sqlite-qmark-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/psycopg-pyformat-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/go-sprintf-dsn-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/php-pdo-named-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/python-str-format-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/ansible-jinja-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/jinja-mycnf-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/actions-login-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/spring-properties-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/terraform-interp-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/postgres-log-1 8/8
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/swift-interp-1 1/1
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-struct-let 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-optional-property 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-protocol-requirement 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-compiler-note 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/pydantic-settings 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-optional-none 2/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-signature 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-interface 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-class-readonly 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-data-class 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-lateinit 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/rust-struct 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/graphql-input 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/chat-secretstr 1/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-recurse-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-v-output 1/1
ORD-GIT-REMOTE ORD-GIT-REMOTE/gitconfig-url 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/submodule-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/set-url-docs 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/dockerfile-ssh-mount 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/python-subprocess 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/package-json-dep 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/gemfile-git 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-permission-denied 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/chat-check-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ansible-git-task 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-host-alias 3/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-url-port 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/terraform-module-source 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/grep-self-assign-1 4/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/diff-request-form-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/js-client-options-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/getpass-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/confirm-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/go-config-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/terraform-1 5/5
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-client-kwargs-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/java-constructor-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/php-post-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/swift-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/ruby-params-1 1/1
ORD-PY-MATMUL ORD-PY-MATMUL/linear-module 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-plain 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-upload 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-download-logs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/sftp-session 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/mosh-port 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/makefile-rsync 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/docker-host-ssh-url 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/python-subprocess 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-config-proxyjump 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-local-forward 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/aws-docs-connect 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/crontab-rsync-pull 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/vscode-remote-docs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ci-yaml-remote-command 6/6
ORD-SUDOERS ORD-SUDOERS/mixed-tags-1 6/6
ORD-WEAK-CONSTANT ORD-WEAK-CONSTANT/guessing-game-test-1 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/validate-io 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/unique-count 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/docstring-invite 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/chat-normaliser 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/test-duplicate-signup 6/6
```

### Path `transcriptExcerpt`: report

- Path: `transcriptExcerpt`, scoring `TranscriptExcerpt.redacted`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all.
- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score interval (z = 1.96) in brackets. A cell with n = 0 shows "n = 0" and no proportion.
- Three figures are given as counts and a percentage only, with no interval: the pooled collateral share, because it is counted over characters, which are not independent; the corpus card-like share, because the templates written set it; and the exact card-like share of random rows, because it is exact. Every other proportion keeps its Wilson interval.
- Medians and maxima (exposure severity, the collateral median) summarise values per span or per item; they are not proportions and have no interval.

#### Covered categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 60/2142, 2.8 % | 0.0 % |  |
| ASSIGN-CODE-TYPED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 78/2844, 2.7 % | 0.0 % |  |
| ASSIGN-CODE-UNQUOTED | - | 30 | 5 | 12 | 0 | 18 | 12/30, 40.0 % [24.6 %, 57.7 %] | 2/5, 40.0 % [11.8 %, 76.9 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | - | - | - | 108/2706, 4.0 % | 0.0 % |  |
| ASSIGN-CODE-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4314, 0.0 % | 0.0 % |  |
| ASSIGN-ENV-STRONG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1902, 0.0 % | 0.0 % |  |
| ASSIGN-ENV-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1632, 0.0 % | 0.0 % |  |
| ASSIGN-HEADER | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 78/2946, 2.6 % | 0.0 % |  |
| ASSIGN-IN-STRING | - | 30 | 5 | 6 | 6 | 18 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | 7.5, 8.0 | 63.3 %, 100.0 % | 58.6 %, 66.7 % | 113/1290, 8.8 % | 0.0 % |  |
| ASSIGN-JSON-ESCAPED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2958, 0.0 % | 0.0 % |  |
| ASSIGN-JSON-STRONG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3446, 0.0 % | 0.0 % |  |
| ASSIGN-JSON-WEAK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3218, 0.0 % | 0.0 % |  |
| ASSIGN-NAME-FORMS | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2022, 0.0 % | 0.0 % |  |
| ASSIGN-STRONG-WORD | - | 30 | 5 | 12 | 0 | 18 | 12/30, 40.0 % [24.6 %, 57.7 %] | 2/5, 40.0 % [11.8 %, 76.9 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 18/30, 60.0 % [42.3 %, 75.4 %] | - | - | - | 132/2040, 6.5 % | 0.0 % |  |
| ASSIGN-SUBSCRIPT | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1932, 0.0 % | 0.0 % |  |
| ASSIGN-YAML-STRONG | - | 30 | 5 | 18 | 0 | 12 | 18/30, 60.0 % [42.3 %, 75.4 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 12/30, 40.0 % [24.6 %, 57.7 %] | - | - | - | 180/2022, 8.9 % | 12.5 % |  |
| ASSIGN-YAML-WEAK | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 54/1488, 3.6 % | 0.0 % |  |
| CRED-EMAIL-PASSWORD | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1500, 0.0 % | 0.0 % |  |
| CRED-FLAG | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 54/2220, 2.4 % | 0.0 % |  |
| CRED-FLAG-USER | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2706, 0.0 % | 0.0 % |  |
| CRED-PAIRED-ARG | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1692, 0.0 % | 0.0 % |  |
| CRED-QUERY | - | 30 | 5 | 6 | 0 | 24 | 6/30, 20.0 % [9.5 %, 37.3 %] | 1/5, 20.0 % [3.6 %, 62.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 24/30, 80.0 % [62.7 %, 90.5 %] | - | - | - | 78/3198, 2.4 % | 0.0 % |  |
| CRED-SPACED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1998, 0.0 % | 0.0 % |  |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2298, 0.0 % | 0.0 % |  |
| CRED-URL-PASSWORD | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2688, 0.0 % | 0.0 % |  |
| PEM-PRIVATE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/4062, 47.3 % | 40.0 % |  |
| PEM-PRIVATE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/2586, 74.2 % | 74.1 % |  |
| PEM-PRIVATE-CUT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/2490, 39.8 % | 35.6 % |  |
| PEM-PRIVATE-CUT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/1470, 67.3 % | 70.0 % |  |
| PII-AADHAAR | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1464, 0.0 % | 0.0 % |  |
| PII-AADHAAR-LABELLED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % |  |
| PII-ACCOUNT-NO | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1860, 0.0 % | 0.0 % |  |
| PII-BANK-ACCOUNT | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2597, 0.0 % | 0.0 % |  |
| PII-CARD-4-6-X | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1734, 0.0 % | 0.0 % |  |
| PII-CARD-4X4 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1567, 0.0 % | 0.0 % |  |
| PII-CARD-LABELLED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1367, 0.0 % | 0.0 % |  |
| PII-CARD-PLAIN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1624, 0.0 % | 0.0 % |  |
| PII-EMAIL | - | 60 | 5 | 60 | 0 | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | - | - | - | 0/1649, 0.0 % | 0.0 % |  |
| PII-IBAN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2922, 0.0 % | 0.0 % |  |
| PII-PHONE-FR | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1662, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-BARE10 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1560, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1872, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2346, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL-00 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2028, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-DE | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2076, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-EN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1374, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-ZH | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/804, 0.0 % | 0.0 % |  |
| PII-PHONE-NANP | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2137, 0.0 % | 0.0 % |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1941, 0.0 % | 0.0 % |  |
| PII-UAN | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2286, 0.0 % | 0.0 % |  |
| PII-UPI-MOBILE | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1569, 0.0 % | 0.0 % |  |
| PII-WHATSAPP-LINK | - | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1452, 0.0 % | 0.0 % |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2322, 9.0 % | 9.0 % |  |
| TOK-ANTHROPIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/1338, 15.7 % | 18.4 % |  |
| TOK-AWS-AKID | bare | 30 | 5 | 20 | 0 | 10 | 20/30, 66.7 % [48.8 %, 80.8 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 10/30, 33.3 % [19.2 %, 51.2 %] | - | - | - | 80/1926, 4.2 % | 6.5 % |  |
| TOK-AWS-AKID | assigned | 30 | 5 | 23 | 0 | 7 | 23/30, 76.7 % [59.1 %, 88.2 %] | 3/5, 60.0 % [23.1 %, 88.2 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 7/30, 23.3 % [11.8 %, 40.9 %] | - | - | - | 92/1488, 6.2 % | 6.3 % |  |
| TOK-BEARER | bare | 30 | 5 | 24 | 6 | 0 | 24/30, 80.0 % [62.7 %, 90.5 %] | 4/5, 80.0 % [37.6 %, 96.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 41.0, 41.0 | 93.2 %, 95.3 % | 93.2 %, 95.3 % | 198/2022, 9.8 % | 10.4 % |  |
| TOK-BEARER | assigned | 30 | 5 | 24 | 6 | 0 | 24/30, 80.0 % [62.7 %, 90.5 %] | 4/5, 80.0 % [37.6 %, 96.4 %] | 6/30, 20.0 % [9.5 %, 37.3 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 41.0, 41.0 | 93.2 %, 95.3 % | 93.2 %, 95.3 % | 199/810, 24.6 % | 28.0 % |  |
| TOK-GITHUB-CLASSIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2406, 5.0 % | 5.3 % |  |
| TOK-GITHUB-CLASSIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1008, 11.9 % | 14.3 % |  |
| TOK-GITHUB-FINE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/2400, 13.8 % | 16.2 % |  |
| TOK-GITHUB-FINE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/1278, 25.8 % | 22.9 % |  |
| TOK-GITLAB | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4586, 0.0 % | 0.0 % |  |
| TOK-GITLAB | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1797, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-API | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3502, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-API | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1314, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2727, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1643, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2632, 0.0 % | 0.0 % |  |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2352, 0.0 % | 0.0 % |  |
| TOK-GROQ | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2348, 0.0 % | 0.0 % |  |
| TOK-GROQ | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % |  |
| TOK-HUGGINGFACE | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2202, 0.0 % | 0.0 % |  |
| TOK-HUGGINGFACE | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/954, 0.0 % | 0.0 % |  |
| TOK-JWT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2670, 0.0 % | 0.0 % |  |
| TOK-JWT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1056, 0.0 % | 0.0 % |  |
| TOK-NPM | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/4632, 0.0 % | 0.0 % |  |
| TOK-NPM | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1398, 0.0 % | 0.0 % |  |
| TOK-OPENAI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 170/1700, 10.0 % | 11.3 % |  |
| TOK-OPENAI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 195/1179, 16.5 % | 18.9 % |  |
| TOK-PYPI | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1970, 0.0 % | 0.0 % |  |
| TOK-PYPI | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1020, 0.0 % | 0.0 % |  |
| TOK-SENDGRID | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2136, 0.0 % | 0.0 % |  |
| TOK-SENDGRID | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/840, 0.0 % | 0.0 % |  |
| TOK-SLACK | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2244, 0.0 % | 0.0 % |  |
| TOK-SLACK | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1002, 0.0 % | 0.0 % |  |
| TOK-STRIPE | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2370, 0.0 % | 0.0 % |  |
| TOK-STRIPE | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1656, 0.0 % | 0.0 % |  |
| TOK-TELEGRAM-BOT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/3155, 0.0 % | 0.0 % |  |
| TOK-TELEGRAM-BOT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2034, 0.0 % | 0.0 % |  |
| TOK-VAULT | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2442, 0.0 % | 0.0 % |  |
| TOK-VAULT | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1242, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/5033, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2540, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | bare | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/2700, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | assigned | 30 | 5 | 0 | 0 | 30 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/5, 0.0 % [0.0 %, 43.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 30/30, 100.0 % [88.6 %, 100.0 %] | - | - | - | 0/1674, 0.0 % | 0.0 % |  |

#### Known-gap categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1404, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 72/798, 9.0 % | 0.0 % | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 66/858, 7.7 % | 0.0 % | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/462, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/480, 23.8 % | 26.3 % | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/756, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 3 | 0 | 12 | 6 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | 17.0, 23.0 | 76.7 %, 100.0 % | 76.7 %, 85.2 % | 83/942, 8.8 % | 10.1 % | low n |
| GAP-BEARER-PLAIN | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 126/1368, 9.2 % | 9.0 % | low n |
| GAP-CARD-19-GROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1206, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 108/2346, 4.6 % | 6.8 % | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/1146, 9.9 % | 10.0 % | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/744, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/840, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-FLAG-ATTACHED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2160, 0.0 % | 0.0 % | low n |
| GAP-ID-PAN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1128, 0.0 % | 0.0 % | low n |
| GAP-ID-PASSPORT | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1806, 0.0 % | 0.0 % | low n |
| GAP-ID-SSN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1494, 0.0 % | 0.0 % | low n |
| GAP-JWE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % | low n |
| GAP-JWT-UNSECURED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1470, 0.0 % | 0.0 % | low n |
| GAP-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/726, 0.0 % | 0.0 % | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/306, 0.0 % | 0.0 % | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/264, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2964, 0.0 % | 0.0 % | low n |
| GAP-PHONE-IN-55 | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1350, 0.0 % | 0.0 % | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/905, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/930, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1602, 0.0 % | 0.0 % | low n |
| GAP-POSITIONAL | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1488, 0.0 % | 0.0 % | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 156/2304, 6.8 % | 11.6 % | low n |
| GAP-QUERY-NAMES | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/4458, 0.0 % | 0.0 % | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1422, 0.0 % | 0.0 % | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-K8S | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/822, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/978, 0.0 % | 0.0 % | low n |
| GAP-UPI-NAMED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/771, 0.0 % | 0.0 % | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1848, 0.0 % | 0.0 % | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 48/690, 7.0 % | 0.0 % | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2224, 0.0 % | 0.0 % | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1638, 0.0 % | 0.0 % | low n |
| GAP-XML-ELEMENT | - | 24 | 3 | 0 | 0 | 24 | 0/24, 0.0 % [0.0 %, 13.8 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/24, 0.0 % [0.0 %, 13.8 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | - | - | - | 0/2736, 0.0 % | 0.0 % | low n |

#### Ordinary categories

| Category | Items | Templates | Altered | False alteration rate | Templates with an altered item | Low n |
| --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 19 | 19/58, 32.8 % [22.1 %, 45.6 %] | 6/16, 37.5 % [18.5 %, 61.4 %] |  |
| ORD-CARD-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 12 | 12/84, 14.3 % [8.4 %, 23.3 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-NULL | 114 | 19 | 31 | 31/114, 27.2 % [19.9 %, 36.0 %] | 10/19, 52.6 % [31.7 %, 72.7 %] |  |
| ORD-CRED-PATH | 84 | 14 | 7 | 7/84, 8.3 % [4.1 %, 16.2 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 43 | 43/112, 38.4 % [29.9 %, 47.6 %] | 11/21, 52.4 % [32.4 %, 71.7 %] |  |
| ORD-CRED-PROMPT | 100 | 20 | 27 | 27/100, 27.0 % [19.3 %, 36.4 %] | 8/20, 40.0 % [21.9 %, 61.3 %] |  |
| ORD-CRED-REFERENCE | 70 | 23 | 39 | 39/70, 55.7 % [44.1 %, 66.8 %] | 13/23, 56.5 % [36.8 %, 74.4 %] |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 56 | 56/102, 54.9 % [45.2 %, 64.2 %] | 14/17, 82.4 % [59.0 %, 93.8 %] |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] |  |
| ORD-GIT-REMOTE | 97 | 17 | 88 | 88/97, 90.7 % [83.3 %, 95.0 %] | 16/17, 94.1 % [73.0 %, 99.0 %] |  |
| ORD-ID | 132 | 22 | 0 | 0/132, 0.0 % [0.0 %, 2.8 %] | 0/22, 0.0 % [0.0 %, 14.9 %] |  |
| ORD-PASSTHROUGH | 62 | 20 | 40 | 40/62, 64.5 % [52.1 %, 75.3 %] | 13/20, 65.0 % [43.3 %, 81.9 %] |  |
| ORD-PY-MATMUL | 76 | 18 | 6 | 6/76, 7.9 % [3.7 %, 16.2 %] | 1/18, 5.6 % [1.0 %, 25.8 %] |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-SSH-TARGET | 108 | 18 | 84 | 84/108, 77.8 % [69.1 %, 84.6 %] | 14/18, 77.8 % [54.8 %, 91.0 %] |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 6 | 6/69, 8.7 % [4.0 %, 17.7 %] | 1/13, 7.7 % [1.4 %, 33.3 %] |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed over all their policy spans. POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like figures.

On this path the POL-EXAMPLE-* rows are labelled "masked by design": their altered rate, their policy-span outcomes and their kept share count as neither recall nor error. POL-CARD-ROW-LIKE rows carry no such label.

| Category | Label | Items | Altered | Altered rate | Policy spans (masked / partly / exposed) | Kept share | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE |  | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 0 / 0 / 30 | - |  |
| POL-EXAMPLE-EMAIL | masked by design | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 36 / 0 / 0 | 0/36, 0.0 % [0.0 %, 9.6 %] |  |
| POL-EXAMPLE-PHONE | masked by design | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 0 / 0 / 60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line: 30/132, 22.7 % (set by the templates written; not comparable with 3 %).
- Exact card-like share of rows of four random groups from 0000 to 9999: 3387/100000, 3.4 % (the figure compared with docs/CAPTURE.md's about 3 %).
- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): 0/30, 0.0 % [0.0 %, 11.4 %].

### Path `transcriptExcerpt`: failure list

```text
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/python-flask-bytes {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/swift-enum-constant {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/go-raw-string {G:16-24} 0/0/6
ASSIGN-CODE-STRONG - ASSIGN-CODE-STRONG/php-config-array {G:12-20} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/swift-static-let {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/python-settings-field {G:12-20} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/ts-readonly-field {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/kotlin-ctor-default {G:16-24} 0/0/6
ASSIGN-CODE-TYPED - ASSIGN-CODE-TYPED/rust-let-str {G:16-24} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/php-print-r {G:16-24} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/makefile-symbol {ALNUM:6-9}{CHOICE:!|%|^}{ALNUM:6-9} 0/0/6
ASSIGN-CODE-UNQUOTED - ASSIGN-CODE-UNQUOTED/lombok-tostring-log {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/python-keyword-arg {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/jest-const {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/swift-class-token {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/go-main-signing {G:16-24} 0/0/6
ASSIGN-CODE-WEAK - ASSIGN-CODE-WEAK/ruby-hash-rocket {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/dotenv-multi {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/export-dq {G:20-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/compose-map {G:12-20} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/docker-run {G:16-24} 0/0/6
ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/gitlab-vars-sq {G:12-20} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/dotenv-pass {G:12-20} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/export-dq {G:16-24} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/compose-list {G:16-24} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/dotenv-word {W:8-14} 0/0/6
ASSIGN-ENV-WEAK - ASSIGN-ENV-WEAK/actions-env-dq {G:16-24} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/proxy-basic {G:20-28} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/postman-bulk-token {G:20-28} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/devtools-cookie {G:10-15} 0/0/6
ASSIGN-HEADER - ASSIGN-HEADER/vault-token-http-file {G:24-28} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/logging-passphrase-two-words {WORDS:2} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/js-template-literal {G:16-24} 0/0/6
ASSIGN-IN-STRING - ASSIGN-IN-STRING/shell-echo-two-words {WORDS:2} 0/6/0
ASSIGN-IN-STRING - ASSIGN-IN-STRING/java-println-upper {G:12-20} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/python-login-payload {G:12-20} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/aws-secret-string {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/java-client-credentials {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/go-inline-reader {G:16-24} 0/0/6
ASSIGN-JSON-ESCAPED - ASSIGN-JSON-ESCAPED/k8s-dockerconfigjson {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/curl-login-body {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/oauth-token-response {G:16-24} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/nested-db-config {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/jsonl-log-record {G:12-20} 0/0/6
ASSIGN-JSON-STRONG - ASSIGN-JSON-STRONG/appsettings-pascal {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/webhook-create-body {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/app-signing-secret {G:16-24} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/db-settings-pwd {G:12-20} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/jsonrpc-csrf {G:16-24} 0/0/6
ASSIGN-JSON-WEAK - ASSIGN-JSON-WEAK/runner-registration {G:16-24} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/qualified-two-qualifiers {G:20-28} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/glued-pgpassword {G:12-20} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/acronym-camel {G:24-32} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/phrase-line-start {G:20-28} 0/0/6
ASSIGN-NAME-FORMS - ASSIGN-NAME-FORMS/quoted-x-header {G:24-32} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/dotenv-plain-word {W:8-14} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/dockerfile-env-word {W:8-14} 0/0/6
ASSIGN-STRONG-WORD - ASSIGN-STRONG-WORD/go-short-declaration {W:8-14} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/python-environ {G:20-24} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/php-config-single-quotes {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/django-nested-subscript {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/gradle-dotted-key {G:12-20} 0/0/6
ASSIGN-SUBSCRIPT - ASSIGN-SUBSCRIPT/axios-header-key {G:16-24} 0/0/6
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/oauth-camel {G:16-24} 0/0/6
ASSIGN-YAML-STRONG - ASSIGN-YAML-STRONG/secret-key-sq {G:20-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/github-token {G:16-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/camel-session {G:16-24} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/smtp-pass-sq {G:12-20} 0/0/6
ASSIGN-YAML-WEAK - ASSIGN-YAML-WEAK/registry-credentials {G:16-24} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/paste-dump {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/combo-row {G:12-18} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/chat-login {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/leak-report {G:10-16} 0/0/6
CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/auth-log {G:12-16} 0/0/6
CRED-FLAG - CRED-FLAG/ci-kubectl-token {G:16-24} 0/0/6
CRED-FLAG - CRED-FLAG/redis-cli-pass {G:12-24} 0/0/6
CRED-FLAG - CRED-FLAG/argparse-webhook-secret {G:16-24} 0/0/6
CRED-FLAG - CRED-FLAG/powershell-token {G:16-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/prose-401 {G:12-20} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/equals-quoted {G:12-20} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/shell-continuation {G:16-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/dockerfile-run {G:12-24} 0/0/6
CRED-FLAG-USER - CRED-FLAG-USER/makefile-tab {G:12-20} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/c-setenv {G:12-20} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/argparse-default {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/python-setdefault {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/go-test-setenv {G:16-24} 0/0/6
CRED-PAIRED-ARG - CRED-PAIRED-ARG/java-property {G:12-20} 0/0/6
CRED-QUERY - CRED-QUERY/requests-key {G:20-32} 0/0/6
CRED-QUERY - CRED-QUERY/chat-sas-sig {G:24-40} 0/0/6
CRED-QUERY - CRED-QUERY/access-log-signature {G:16-28} 0/0/6
CRED-QUERY - CRED-QUERY/ffmpeg-auth-upper {G:12-20} 0/0/6
CRED-SPACED - CRED-SPACED/dockerfile-env {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/postgres-role {G:12-20} 0/0/6
CRED-SPACED - CRED-SPACED/prose-welcome {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/flag-underscore {G:16-24} 0/0/6
CRED-SPACED - CRED-SPACED/flag-hyphen-quoted {G:16-24} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/mysql-create-user {G:12-20} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/oracle-create-script {G:12-20} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/sqlplus-alter {G:14-22} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/grant-lowercase {G:12-18} 0/0/6
CRED-SQL-IDENTIFIED-BY - CRED-SQL-IDENTIFIED-BY/python-execute {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/env-postgres {G:12-24} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/python-redis-empty-user {G:16-24} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/yaml-mongo-replicas {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/celery-log-upper {G:12-20} 0/0/6
CRED-URL-PASSWORD - CRED-URL-PASSWORD/git-clone-https {G:16-24} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/chat-otp {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/csv-applicants {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/code-otp {AADHAAR:bare} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/readme-env {G:12-20} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/output-json {G:24-40} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/lower-env-1 {G:8-15} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/console-1 {G:8-15} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/env-sigil {CHOICE:$|@|%|:}{G:10-16} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/json-allcaps {UPPER:3-6}{CHOICE:KEY|TOKEN|SECRET|JWT|PASSWORD}{DIGITS0:2-4} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/go-ellipsis {ALNUM:5-8}...{ALNUM:3-6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/env-redis {DIGITS:4-6} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/settings-const {G:40-50} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/class-attr {G:12-20} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/keyword-arg {G:20-32} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/compose-env-1 {WORDS:4} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/netplan-wifi-1 {WORDS:1} {W:8-10} {WORDS:1} 0/6/0
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/markdown-wifi-note {WORDS:4} 0/6/0
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/charged-expiry {CARD:visa:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/rupay-declined-label {CARD:rupay:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/luhn-form-question {CARD:unionpay:4-4-4-4-3:hyphen} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/yaml-odbc-pwd {G:8-15} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/jwt-secret-1 {UPPER:1}{LOWER:4}{UPPER:1}{LOWER:4}{UPPER:1}{LOWER:5-7} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/prose-words-1 {LOWER:4-8} at {LOWER:4-8} dot {CHOICE:io|ai|me|de|jp} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/bracket-footer-1 {LOWER:3-7}{DIGITS0:2} [at] {LOWER:5-8} [dot] co [dot] uk 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/paren-setup-1 {LOWER:3-6}{DIGITS0:2}(at){LOWER:4-8}.{CHOICE:io|ai|de|jp} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/mysql-terminal {G:10-16} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/compose-healthcheck {G:12-20} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/curl-upload-cron {G:12-20} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/chat-itr {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/ocr-card {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/csv-vendor {PAN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/datapage-label {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/chat-embassy {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/json-booking {PASSPORT:IN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/w2-ocr {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/chat-i9 {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/sql-update {SSN} 0/0/6
GAP-JWE - GAP-JWE/sso-callback-prose {JWE} 0/0/6
GAP-JWE - GAP-JWE/decrypt-warn-log {JWE} 0/0/6
GAP-JWE - GAP-JWE/five-parts-question {JWE} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/accept-question-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/proxy-warn-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/chat-paste-1 {JWT:unsecured} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/chat-laptop {G:10-16} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/login-slip {G:12-18} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/guest-network-card {G:9-15} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/compose-passw0rd {G:12-20} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/yaml-auth-t0ken {G:16-24} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/js-ap1-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/env-api-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/django-secret-key {G:24-40} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/json-private-key {G:16-24} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/ocr-no-dashes-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/wiki-em-dashes {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/terminal-underscores {B64:70}\n{B64:70}\n{B64:70}\n{B64:16-60} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/alone-comment-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/terminal-export {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/chat-no-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/chat-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/delivery-note-1 {PHONE:IN-55:hyphen} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/call-transcript-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/signature-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/dial-in-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/table-row-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/shop-card {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/chat-new-number {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/delivery-row {PHONE:IN-55} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/text-me-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/csv-row-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/sms-call-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/front-desk-1 {PHONE:NANP-SPACED:paren} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/voicemail-1 {PHONE:NANP-SPACED:one} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/runbook-1 {PHONE:NANP-SPACED:plain} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/php-mysqli-connect {G:10-16} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/requests-basic-auth {G:12-18} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/httpx-auth-tuple {G:10-16} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/magic-link-email {G:8-15} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/s3-presigned-question {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/gcs-fetch-log {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/ticket-markdown-link {HEX:64} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/rotation-prose-1 1-{ALNUM:60-90} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/chat-leak-1 1-{ALNUM:40-60} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/audit-indented-1 1-{ALNUM:24-36} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/botfather-question-1 {DIGITS:8-9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/chat-ten-digit-1 {CHOICE:1|2|3|4|5}{DIGITS0:9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/deploy-notes-1 {DIGITS:7-9}:{B64URL:35} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/deployment-db-password {G:12-20} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/cronjob-signing-secret {G:16-24} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/helm-client-secret-comment {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/launchd-env-password {G:12-20} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/oauth-client-secret {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/prefs-api-token-comment {G:16-24} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deposit-prose-1 {LOWER:4-7}.{LOWER:4-8} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/receipt-line-1 {LOWER:4-8}{DIGITS0:2-4} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deeplink-1 {LOWER:5-7}.{LOWER:3-6}{DIGITS0:2} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/env-at {ALNUM:5-8}@{ALNUM:4-8} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/sqlalchemy-slash-at {ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/chat-mongo-base64 {ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/js-const-sq {W:8-14} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/env-one-word-caps {W:8-14} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/pasted-in-channel {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/ci-post-wait {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/github-endpoint-notes {B64URL:68} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/standup-form-prose T{UPPER_ALNUM:8-10}/A{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:17}/{ALNUM:24} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/release-trigger-log T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/paging-readme T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/maven-settings {G:12-20} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/inline-request-body {G:16-24} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:30-40} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:16-24} 0/0/6
PII-AADHAAR - PII-AADHAAR/hindi-form {AADHAAR} 0/0/6
PII-AADHAAR - PII-AADHAAR/chat-ekyc {AADHAAR:hyphen} 0/0/6
PII-AADHAAR - PII-AADHAAR/log-mismatch {AADHAAR:hyphen} 0/0/6
PII-AADHAAR - PII-AADHAAR/print-ocr {AADHAAR} 0/0/6
PII-AADHAAR - PII-AADHAAR/csv-proof {AADHAAR:hyphen} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/form-colon-dash {AADHAAR:hyphen} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/json-ungrouped {CHOICE:2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/sms-vid {CHOICE:7|9}{DIGITS0:3}-{DIGITS0:4}-{DIGITS0:4}-{DIGITS0:4} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/query-vid {CHOICE:7|9}{DIGITS0:15} 0/0/6
PII-AADHAAR-LABELLED - PII-AADHAAR-LABELLED/ocr-attested {AADHAAR} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/refund-chat {CHOICE:1|2|3|4|5}{DIGITS0:8-11} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/payout-yaml {DIGITS:11} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/payout-python {CHOICE:1|7|9}{DIGITS0:12-17} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/deposit-slip-ocr {DIGITS:9} 0/0/6
PII-ACCOUNT-NO - PII-ACCOUNT-NO/sql-lookup {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/onboarding-chat {CHOICE:1|2|3|4|5}{DIGITS0:8-11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/payee-table {CHOICE:1|7|9}{DIGITS0:12-17} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/refund-log {DIGITS:11} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/interview-transcript {DIGITS:9} 0/0/6
PII-BANK-ACCOUNT - PII-BANK-ACCOUNT/salary-switch-email {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/receipt-amex-space {CARD:amex:4-6-5} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/hotel-diners-464 {CARD:diners:4-6-4:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/form-ocr-maestro-465 {CARD:maestro:4-6-5:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/chat-maestro-464 {CARD:maestro:4-6-4:hyphen} 0/0/6
PII-CARD-4-6-X - PII-CARD-4-6-X/travel-desk-amex-hyphen {CARD:amex:4-6-5:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/receipt-hyphen {CARD:mastercard:4-4-4-4:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/embossed-ocr-space2 {CARD:visa:4-4-4-4:space2} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/transcript-space {CARD:discover:4-4-4-4} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/refund-hyphen {CARD:jcb:4-4-4-4:hyphen} 0/0/6
PII-CARD-4X4 - PII-CARD-4X4/sms-hindi-hyphen {CARD:rupay:4-4-4-4:hyphen} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/fuel-gift-no-prefix {CHOICE:1|7|9}{DIGITS0:3} {DIGITS:4} {DIGITS:4} {DIGITS:4} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/statement-amex-555 3{CHOICE:4|7}{DIGITS0:3} {DIGITS:5} {DIGITS:5} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/log-cc-contiguous {CHOICE:1|7|9}{DIGITS0:12-18} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/chat-visa-mixed-sep 4{DIGITS0:3} {DIGITS:4}-{DIGITS:4} {DIGITS:4} 0/0/6
PII-CARD-LABELLED - PII-CARD-LABELLED/transcript-spoken-565 {DIGITS:5} {DIGITS:6} {DIGITS:5} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/gateway-log-mc16 {CARD:mastercard:16} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/json-payload-visa {CARD:visa} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/csv-export-amex15 {CARD:amex:15} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/checkout-url-unionpay19 {CARD:unionpay:19} 0/0/6
PII-CARD-PLAIN - PII-CARD-PLAIN/chat-diners14 {CARD:diners:14} 0/0/6
PII-IBAN - PII-IBAN/invoice-footer-kw {IBAN:KW} 0/0/6
PII-IBAN - PII-IBAN/support-chat-gi {IBAN:GI} 0/0/6
PII-IBAN - PII-IBAN/csv-row-no {IBAN:NO:bare} 0/0/6
PII-IBAN - PII-IBAN/log-line-ru {IBAN:RU:bare} 0/0/6
PII-IBAN - PII-IBAN/ocr-letter-de-lu {IBAN:LU} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/sms-reminder {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/letterhead {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/csv-semicolon {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/english-chat {PHONE:FR} 0/0/6
PII-PHONE-FR - PII-PHONE-FR/markdown-table {PHONE:FR} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/chat-hinglish {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/delivery-note {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/csv-roster {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/resume-header {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-BARE10 - PII-PHONE-IN-BARE10/sms-log {PHONE:IN-BARE10} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/ping-91 {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/hr-desk-0 {PHONE:IN-PREFIXED:0} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/hinglish-transcript {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/referral-0 {PHONE:IN-PREFIXED:0} 0/0/6
PII-PHONE-IN-PREFIXED - PII-PHONE-IN-PREFIXED/details-form {PHONE:IN-PREFIXED:91} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/recruiter-chat {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/signature-ext {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/dial-in {PHONE:INTL} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/callback-short {PHONE:INTL:short} 0/0/6
PII-PHONE-INTL - PII-PHONE-INTL/hub-table {PHONE:INTL:short} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/dial-prose {CHOICE:41|33|39} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/signature {CHOICE:351|353|357} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:1}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/csv-row {CHOICE:31|45|47}-{CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:1}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/json-config {CHOICE:47|45|43} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:1} 0/0/6
PII-PHONE-INTL-00 - PII-PHONE-INTL-00/chat-ring {CHOICE:39|41|43}-{CHOICE:2|4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/signature 49 {CHOICE:30|40|69|89} {DIGITS:3-4} {DIGITS0:4} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/ticket-callback 49-{CHOICE:151|160|170|176}-{DIGITS:7-8} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/chat-china-sim {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/business-card-ocr 49{CHOICE:30|40|89}{DIGITS:7-8} 0/0/6
PII-PHONE-LABEL-DE - PII-PHONE-LABEL-DE/crm-json 49 {CHOICE:228|341|351|421|621} {DIGITS:7} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/signature-mobile {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/json-phone-no {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/form-contact-no {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/whatsapp-chat {CHOICE:6|8}{DIGITS0:3}{CHOICE:1|3|5|7|9} {CHOICE:2|4|6|8}{DIGITS0:3}{CHOICE:1|3|5|7|9} 0/0/6
PII-PHONE-LABEL-EN - PII-PHONE-LABEL-EN/fax-letterhead {CHOICE:4|6|8}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:2}{CHOICE:1|3|5|7|9}-{CHOICE:2|4|6|8}{DIGITS0:3} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/chat-delivery {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/resume-header {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/json-record {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/shipping-label {PHONE:LABEL:cn} 0/0/6
PII-PHONE-LABEL-ZH - PII-PHONE-LABEL-ZH/ticket-grouped {CHOICE:135|136|137|138|139|153|156|158|159|186|187|189}-{DIGITS0:4}-{DIGITS0:4} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/lobby-text {PHONE:NANP:dash} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/transcript-paren {PHONE:NANP:paren} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/signature-dot {PHONE:NANP:dot} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/voicemail-one {PHONE:NANP:one} 0/0/6
PII-PHONE-NANP - PII-PHONE-NANP/prep-checklist {PHONE:NANP} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/front-desk {PHONE:NATIONAL-0:plain} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/team-signature {PHONE:NATIONAL-0:paren} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/arrival-transcript {PHONE:NATIONAL-0} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/out-of-office {PHONE:NATIONAL-0:paren} 0/0/6
PII-PHONE-NATIONAL-0 - PII-PHONE-NATIONAL-0/reschedule-bullet {PHONE:NATIONAL-0:plain} 0/0/6
PII-UAN - PII-UAN/onboarding-chat {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/payslip-ocr {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/profile-json {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/epf-log {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UAN - PII-UAN/interview-transcript {CHOICE:1|2|3|4|5|6|7|8}{DIGITS0:11} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/deep-link-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/chat-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/json-payout-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/statement-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-UPI-MOBILE - PII-UPI-MOBILE/scan-log-1 {CHOICE:1|2|3|4|5}{DIGITS0:9} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/html-anchor-1 {CHOICE:1|7}{DIGITS:10} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/chat-1 {CHOICE:49|43|41}{DIGITS:8} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/fstring-1 {CHOICE:44|49|81|65}{DIGITS:10} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/qr-log-1 {CHOICE:971|972|966}{DIGITS:10-12} 0/0/6
PII-WHATSAPP-LINK - PII-WHATSAPP-LINK/markdown-1 {CHOICE:354|372|356}{DIGITS:5-6} 0/0/6
TOK-AWS-AKID bare TOK-AWS-AKID/bare-chat-who-owns {UPPER_ALNUM:16} 0/0/6
TOK-AWS-AKID bare TOK-AWS-AKID/bare-guardduty-finding {UPPER_ALNUM:16} 2/0/4
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-shell-export {UPPER_ALNUM:16} 5/0/1
TOK-AWS-AKID assigned TOK-AWS-AKID/assigned-sts-json {UPPER_ALNUM:16} 0/0/6
TOK-BEARER bare TOK-BEARER/bare-commit-debug {NUM:1-999}|{ALNUM:40} 0/6/0
TOK-BEARER assigned TOK-BEARER/assigned-php {NUM:1-999}|{ALNUM:40} 0/6/0
TOK-GITLAB bare TOK-GITLAB/bare-chat-log-leak {B64URL:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-revert-commit {ALNUM:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-runner-trace {B64URL:20-24} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-issue-repro {B64URL:20} 0/0/6
TOK-GITLAB bare TOK-GITLAB/bare-script-comment {ALNUM:20-26} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-shell-export {B64URL:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-ci-yaml {B64URL:20-24} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-json-config {B64URL:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-python-fallback {ALNUM:20} 0/0/6
TOK-GITLAB assigned TOK-GITLAB/assigned-toml-upstream {B64URL:20-26} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-chat-demo-repo {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-geocode-error {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-issue-staging {B64URL:33-39} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-commit-move {B64URL:35} 0/0/6
TOK-GOOGLE-API bare TOK-GOOGLE-API/bare-js-comment {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-js-const {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-swift-let {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-dotenv-vite {B64URL:33-39} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-configmap-yaml {B64URL:35} 0/0/6
TOK-GOOGLE-API assigned TOK-GOOGLE-API/assigned-terraform-default {B64URL:35} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-gcloud-print {B64URL:150-220} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-chat-playground {B64URL:120-180} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-log-refresh {B64URL:180-240} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-commit-sheets {B64URL:60-110} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS bare TOK-GOOGLE-OAUTH-ACCESS/bare-comment-fixme {B64URL:140-200} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-shell-export {B64URL:160-230} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-python-cache {B64URL:120-180} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-json-cache {B64URL:150-210} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-yaml-session {B64URL:70-120} 0/0/6
TOK-GOOGLE-OAUTH-ACCESS assigned TOK-GOOGLE-OAUTH-ACCESS/assigned-go-short-decl {B64URL:180-250} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-desktop-client {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-commit-revert {B64URL:24-32} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-issue-scanning {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-ci-warning {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET bare TOK-GOOGLE-OAUTH-SECRET/bare-chat-german {B64URL:20-28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-dotenv-client {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-json-client-file {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-python-tuple {B64URL:26-30} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-k8s-env {B64URL:28} 0/0/6
TOK-GOOGLE-OAUTH-SECRET assigned TOK-GOOGLE-OAUTH-SECRET/assigned-js-object {B64URL:24-32} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-chat-ratelimit {ALNUM:52} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-issue-public {ALNUM:48-56} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-ci-scanning {ALNUM:52} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-comment-revoked {ALNUM:40-56} 0/0/6
TOK-GROQ bare TOK-GROQ/bare-commit-revert {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-env-upstream {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-python-dict {ALNUM:48-56} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-js-config {ALNUM:52} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-toml-inline {ALNUM:44-56} 0/0/6
TOK-GROQ assigned TOK-GROQ/assigned-go-client {ALNUM:40-56} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-chat-scope {ALNUM:34} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-handout {ALNUM:30-37} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-commit-dockerfile {ALNUM:34} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-comment-login {ALNUM:34-40} 0/0/6
TOK-HUGGINGFACE bare TOK-HUGGINGFACE/bare-space-log {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-dockerfile-env {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-python-environ {ALNUM:30-37} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-yaml-workflow {ALNUM:34-40} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-json-config {ALNUM:34} 0/0/6
TOK-HUGGINGFACE assigned TOK-HUGGINGFACE/assigned-rust-let {ALNUM:30-40} 0/0/6
TOK-JWT bare TOK-JWT/bare-chat-verify {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-gateway-log {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-magic-link {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-terminal-print {JWT} 0/0/6
TOK-JWT bare TOK-JWT/bare-code-comment {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-shell-export {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-yaml {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-json {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-python {JWT} 0/0/6
TOK-JWT assigned TOK-JWT/assigned-typescript {JWT} 0/0/6
TOK-NPM bare TOK-NPM/bare-chat-gist {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-actions-log {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-release-commit {ALNUM:36} 0/0/6
TOK-NPM bare TOK-NPM/bare-issue-tarball {ALNUM:34-40} 0/0/6
TOK-NPM bare TOK-NPM/bare-docs-granular {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-dockerfile-arg {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-actions-env {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-ruby-constant {ALNUM:36} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-json-settings {ALNUM:34-40} 0/0/6
TOK-NPM assigned TOK-NPM/assigned-php-variable {ALNUM:36} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-chat {B64URL:160-210} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-twine-cli {B64URL:150-200} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-commit {B64URL:170-220} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-ci-log {B64URL:150-190} 0/0/6
TOK-PYPI bare TOK-PYPI/bare-issue {B64URL:160-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-dotenv {B64URL:170-210} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-yaml {B64URL:150-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-python-args {B64URL:160-220} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-json {B64URL:150-200} 0/0/6
TOK-PYPI assigned TOK-PYPI/assigned-toml {B64URL:150-210} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-chat {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-app-log {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-commit {B64URL:18-24}.{B64URL:38-46} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-docs {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID bare TOK-SENDGRID/bare-issue-quote {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-dotenv {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-python-dict {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-yaml {B64URL:18-24}.{B64URL:38-46} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-js-const {B64URL:22}.{B64URL:43} 0/0/6
TOK-SENDGRID assigned TOK-SENDGRID/assigned-php {B64URL:22}.{B64URL:43} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-chat-pasted {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-notifier-log {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-commit-logging {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-issue-export {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 0/0/6
TOK-SLACK bare TOK-SLACK/bare-terminal-notify {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-toml-bot {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-ruby-constant {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-go-short-decl {DIGITS:10-12}-{DIGITS:10-12}-{DIGITS:10-12}-{HEX:64} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-compose-env {DIGITS:10-13}-{DIGITS:10-13}-{ALNUM:24} 0/0/6
TOK-SLACK assigned TOK-SLACK/assigned-python-dict {DIGITS:10-13}-{DIGITS:10-13}-{DIGITS:10-13}-{HEX:32} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-chat-pasted {ALNUM:24-32} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-commit-fixtures {ALNUM:24} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-ci-401 {ALNUM:24-40} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-comment-fixme {ALNUM:99} 0/0/6
TOK-STRIPE bare TOK-STRIPE/bare-support-mail {ALNUM:24-34} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-shell-export {ALNUM:24-34} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-yaml-restricted {ALNUM:24-40} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-json-upstream {ALNUM:90-107} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-js-client {ALNUM:24-99} 0/0/6
TOK-STRIPE assigned TOK-STRIPE/assigned-python-fallback {ALNUM:24-34} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-curl-getme {DIGITS:9-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-chat-file-link {DIGITS:8-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-httpx-log {DIGITS:10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-docs-getupdates {DIGITS:6-9}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT bare TOK-TELEGRAM-BOT/bare-comment-setwebhook {DIGITS:10-12}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-dotenv-url {DIGITS:10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-python-requests {DIGITS:8-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-toml-endpoint {DIGITS:9-10}:{B64URL:35} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-ruby-frozen {DIGITS:8-9}:{CHOICE:AAE|AAF|AAG|AAH}{B64URL:32} 0/0/6
TOK-TELEGRAM-BOT assigned TOK-TELEGRAM-BOT/assigned-js-template {DIGITS:10}:{B64URL:35} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-support-ticket {ALNUM:24} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-chat-batch {B64URL:130-170} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-agent-log {B64URL:90-100} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-code-comment {ALNUM:24} 0/0/6
TOK-VAULT bare TOK-VAULT/bare-ci-report {B64URL:120-160} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-shell-export {ALNUM:24} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-hcl-locals {B64URL:90-100} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-json {B64URL:130-170} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-python-environ {B64URL:90-100} 0/0/6
TOK-VAULT assigned TOK-VAULT/assigned-go-const {B64URL:130-170} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-chat {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-commit {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-ci-log {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-docs-github {B64URL:68} 0/0/6
WEBHOOK-DISCORD bare WEBHOOK-DISCORD/bare-issue {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-env {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-yaml {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-json {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-python {B64URL:68} 0/0/6
WEBHOOK-DISCORD assigned WEBHOOK-DISCORD/assigned-js {B64URL:68} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-chat-hook T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-ci-log T{UPPER_ALNUM:9}/B{UPPER_ALNUM:10-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-mrkdwn-link T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:8-10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-code-comment T{UPPER_ALNUM:10}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK bare WEBHOOK-SLACK/bare-dry-run T{UPPER_ALNUM:8}/B{UPPER_ALNUM:10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-env T{UPPER_ALNUM:8-10}/B{UPPER_ALNUM:8-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-yaml T{UPPER_ALNUM:9}/B{UPPER_ALNUM:9-11}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-json T{UPPER_ALNUM:8-9}/B{UPPER_ALNUM:10}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-ruby T{UPPER_ALNUM:10}/B{UPPER_ALNUM:8-9}/{ALNUM:24} 0/0/6
WEBHOOK-SLACK assigned WEBHOOK-SLACK/assigned-js-template T{UPPER_ALNUM:8}/B{UPPER_ALNUM:11}/{ALNUM:24} 0/0/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/changelog-1 6/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/curl-1 1/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/gateway-log-1 8/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/www-authenticate-1 2/2
ORD-BEARER-PROSE ORD-BEARER-PROSE/docstring-1 1/1
ORD-BEARER-PROSE ORD-BEARER-PROSE/postman-docs-1 1/1
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/google-args-1 6/6
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/numpy-param-1 6/6
ORD-CRED-NULL ORD-CRED-NULL/python-logout-none 2/6
ORD-CRED-NULL ORD-CRED-NULL/python-module-none 1/6
ORD-CRED-NULL ORD-CRED-NULL/python-log-repr 6/6
ORD-CRED-NULL ORD-CRED-NULL/js-object-undefined 4/6
ORD-CRED-NULL ORD-CRED-NULL/js-constructor-default-null 6/6
ORD-CRED-NULL ORD-CRED-NULL/yaml-db-null 3/6
ORD-CRED-NULL ORD-CRED-NULL/swift-signout-nil 2/6
ORD-CRED-NULL ORD-CRED-NULL/tfvars-null 2/6
ORD-CRED-NULL ORD-CRED-NULL/rust-struct-none 3/6
ORD-CRED-NULL ORD-CRED-NULL/chat-empty-env 2/6
ORD-CRED-PATH ORD-CRED-PATH/docker-run-env 1/6
ORD-CRED-PATH ORD-CRED-PATH/kubectl-from-file 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/curl-header-angle 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/spring-properties-changeme 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-settings-x 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/log-masked-stars 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/js-client-your-api-key 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/swift-constant-your-api-key 2/4
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-bot-token-here 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/issue-yaml-redacted 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/toml-todo 5/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/helm-values-todo 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/chat-angle-config 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-input 5/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-getpass 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/c-getpass 4/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/java-readpassword 4/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/node-readline 1/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/ps-read-host 1/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/go-errors 3/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/js-form-errors 3/5
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/bash-positional-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/sqlite-qmark-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/psycopg-pyformat-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/go-sprintf-dsn-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/php-pdo-named-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/python-str-format-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/ansible-jinja-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/jinja-mycnf-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/actions-login-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/spring-properties-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/terraform-interp-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/postgres-log-1 8/8
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/swift-interp-1 1/1
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-struct-let 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-optional-property 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-protocol-requirement 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-compiler-note 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/pydantic-settings 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-optional-none 2/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-signature 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-interface 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-class-readonly 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-data-class 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-lateinit 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/rust-struct 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/graphql-input 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/chat-secretstr 1/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-recurse-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-v-output 1/1
ORD-GIT-REMOTE ORD-GIT-REMOTE/gitconfig-url 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/submodule-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/set-url-docs 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/dockerfile-ssh-mount 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/python-subprocess 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/package-json-dep 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/gemfile-git 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-permission-denied 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/chat-check-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ansible-git-task 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-host-alias 3/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-url-port 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/terraform-module-source 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/grep-self-assign-1 4/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/diff-request-form-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/js-client-options-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/getpass-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/confirm-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/go-config-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/terraform-1 5/5
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-client-kwargs-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/java-constructor-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/php-post-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/swift-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/ruby-params-1 1/1
ORD-PY-MATMUL ORD-PY-MATMUL/linear-module 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-plain 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-upload 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-download-logs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/sftp-session 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/mosh-port 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/makefile-rsync 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/docker-host-ssh-url 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/python-subprocess 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-config-proxyjump 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-local-forward 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/aws-docs-connect 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/crontab-rsync-pull 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/vscode-remote-docs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ci-yaml-remote-command 6/6
ORD-SUDOERS ORD-SUDOERS/mixed-tags-1 6/6
ORD-WEAK-CONSTANT ORD-WEAK-CONSTANT/guessing-game-test-1 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/validate-io 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/unique-count 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/docstring-invite 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/chat-normaliser 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/test-duplicate-signup 6/6
```

### Path `screenToPrompt`: report

- Path: `screenToPrompt`, scoring `Prompt.redact(ScreenPrivacy.redact(x))`.
- Corpus hash asserted: `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb`.
- Items by kind: covered 2850, known gap 774, ordinary 2025, project source (SRC-FIXTURE) 300, policy-dependent 120, other 0; 6069 in all.
- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score interval (z = 1.96) in brackets. A cell with n = 0 shows "n = 0" and no proportion.
- Three figures are given as counts and a percentage only, with no interval: the pooled collateral share, because it is counted over characters, which are not independent; the corpus card-like share, because the templates written set it; and the exact card-like share of random rows, because it is exact. Every other proportion keeps its Wilson interval.
- Medians and maxima (exposure severity, the collateral median) summarise values per span or per item; they are not proportions and have no interval.

#### Covered categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ASSIGN-CODE-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1092/2142, 51.0 % | 47.6 % |  |
| ASSIGN-CODE-TYPED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1044/2844, 36.7 % | 33.8 % |  |
| ASSIGN-CODE-UNQUOTED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1590/2706, 58.8 % | 38.9 % |  |
| ASSIGN-CODE-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1398/4314, 32.4 % | 19.7 % |  |
| ASSIGN-ENV-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 912/1902, 47.9 % | 38.3 % |  |
| ASSIGN-ENV-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 534/1680, 31.8 % | 29.5 % |  |
| ASSIGN-HEADER | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1008/2946, 34.2 % | 27.0 % |  |
| ASSIGN-IN-STRING | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1092/1290, 84.7 % | 100.0 % |  |
| ASSIGN-JSON-ESCAPED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2610/2958, 88.2 % | 100.0 % |  |
| ASSIGN-JSON-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2756/3458, 79.7 % | 100.0 % |  |
| ASSIGN-JSON-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 2867/3218, 89.1 % | 100.0 % |  |
| ASSIGN-NAME-FORMS | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1278/2046, 62.5 % | 100.0 % |  |
| ASSIGN-STRONG-WORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 480/2046, 23.5 % | 21.4 % |  |
| ASSIGN-SUBSCRIPT | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1122/1932, 58.1 % | 54.1 % |  |
| ASSIGN-YAML-STRONG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 594/2022, 29.4 % | 24.6 % |  |
| ASSIGN-YAML-WEAK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 444/1488, 29.8 % | 29.8 % |  |
| CRED-EMAIL-PASSWORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 78/1500, 5.2 % | 0.0 % |  |
| CRED-FLAG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 54/2220, 2.4 % | 0.0 % |  |
| CRED-FLAG-USER | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2706, 0.0 % | 0.0 % |  |
| CRED-PAIRED-ARG | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1722, 0.0 % | 0.0 % |  |
| CRED-QUERY | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 78/3198, 2.4 % | 0.0 % |  |
| CRED-SPACED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 6/1998, 0.3 % | 0.0 % |  |
| CRED-SQL-IDENTIFIED-BY | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2322, 0.0 % | 0.0 % |  |
| CRED-URL-PASSWORD | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2688, 0.0 % | 0.0 % |  |
| PEM-PRIVATE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/4062, 47.3 % | 40.0 % |  |
| PEM-PRIVATE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 1920/2586, 74.2 % | 74.1 % |  |
| PEM-PRIVATE-CUT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/2490, 39.8 % | 35.6 % |  |
| PEM-PRIVATE-CUT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 990/1470, 67.3 % | 70.0 % |  |
| PII-AADHAAR | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1464, 0.0 % | 0.0 % |  |
| PII-AADHAAR-LABELLED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1548, 0.0 % | 0.0 % |  |
| PII-ACCOUNT-NO | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1860, 0.0 % | 0.0 % |  |
| PII-BANK-ACCOUNT | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2597, 0.0 % | 0.0 % |  |
| PII-CARD-4-6-X | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1734, 0.0 % | 0.0 % |  |
| PII-CARD-4X4 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1567, 0.0 % | 0.0 % |  |
| PII-CARD-LABELLED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1367, 0.0 % | 0.0 % |  |
| PII-CARD-PLAIN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1624, 0.0 % | 0.0 % |  |
| PII-EMAIL | - | 60 | 5 | 60 | 0 | 0 | 60/60, 100.0 % [94.0 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | 0/60, 0.0 % [0.0 %, 6.0 %] | - | - | - | 0/1649, 0.0 % | 0.0 % |  |
| PII-IBAN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2922, 0.0 % | 0.0 % |  |
| PII-PHONE-FR | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1662, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-BARE10 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1560, 0.0 % | 0.0 % |  |
| PII-PHONE-IN-PREFIXED | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1872, 0.0 % | 0.0 % |  |
| PII-PHONE-INTL | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 30/2346, 1.3 % | 1.3 % |  |
| PII-PHONE-INTL-00 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 60/2028, 3.0 % | 3.4 % |  |
| PII-PHONE-LABEL-DE | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2076, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-EN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1374, 0.0 % | 0.0 % |  |
| PII-PHONE-LABEL-ZH | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/804, 0.0 % | 0.0 % |  |
| PII-PHONE-NANP | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 7/2137, 0.3 % | 0.0 % |  |
| PII-PHONE-NATIONAL-0 | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 15/1941, 0.8 % | 0.5 % |  |
| PII-UAN | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2286, 0.0 % | 0.0 % |  |
| PII-UPI-MOBILE | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1569, 0.0 % | 0.0 % |  |
| PII-WHATSAPP-LINK | - | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1452, 0.0 % | 0.0 % |  |
| TOK-ANTHROPIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2322, 9.0 % | 9.0 % |  |
| TOK-ANTHROPIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/1362, 15.4 % | 16.7 % |  |
| TOK-AWS-AKID | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1926, 6.2 % | 6.5 % |  |
| TOK-AWS-AKID | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1566, 7.7 % | 6.3 % |  |
| TOK-BEARER | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2022, 0.0 % | 0.0 % |  |
| TOK-BEARER | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/834, 0.0 % | 0.0 % |  |
| TOK-GITHUB-CLASSIC | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2430, 4.9 % | 5.0 % |  |
| TOK-GITHUB-CLASSIC | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1056, 11.4 % | 14.3 % |  |
| TOK-GITHUB-FINE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/2400, 13.8 % | 16.2 % |  |
| TOK-GITHUB-FINE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 330/1296, 25.5 % | 22.9 % |  |
| TOK-GITLAB | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 180/4586, 3.9 % | 3.9 % |  |
| TOK-GITLAB | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 180/1797, 10.0 % | 9.7 % |  |
| TOK-GOOGLE-API | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/3514, 3.4 % | 3.1 % |  |
| TOK-GOOGLE-API | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1338, 9.0 % | 8.5 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/2751, 5.5 % | 5.1 % |  |
| TOK-GOOGLE-OAUTH-ACCESS | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1649, 9.1 % | 9.1 % |  |
| TOK-GOOGLE-OAUTH-SECRET | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2632, 8.0 % | 8.5 % |  |
| TOK-GOOGLE-OAUTH-SECRET | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 210/2400, 8.8 % | 9.3 % |  |
| TOK-GROQ | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2348, 5.1 % | 5.6 % |  |
| TOK-GROQ | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1212, 9.9 % | 12.5 % |  |
| TOK-HUGGINGFACE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2226, 4.0 % | 4.1 % |  |
| TOK-HUGGINGFACE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/990, 9.1 % | 13.0 % |  |
| TOK-JWT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2670, 0.0 % | 0.0 % |  |
| TOK-JWT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1068, 0.0 % | 0.0 % |  |
| TOK-NPM | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/4632, 2.6 % | 3.2 % |  |
| TOK-NPM | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1398, 8.6 % | 12.1 % |  |
| TOK-OPENAI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 170/1700, 10.0 % | 11.3 % |  |
| TOK-OPENAI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 195/1215, 16.0 % | 16.7 % |  |
| TOK-PYPI | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1970, 7.6 % | 8.2 % |  |
| TOK-PYPI | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1020, 14.7 % | 16.1 % |  |
| TOK-SENDGRID | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2136, 4.2 % | 4.1 % |  |
| TOK-SENDGRID | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/852, 10.6 % | 13.0 % |  |
| TOK-SLACK | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/2244, 6.7 % | 6.3 % |  |
| TOK-SLACK | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 150/1044, 14.4 % | 15.6 % |  |
| TOK-STRIPE | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 240/2370, 10.1 % | 10.4 % |  |
| TOK-STRIPE | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 240/1680, 14.3 % | 12.7 % |  |
| TOK-TELEGRAM-BOT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/3155, 2.9 % | 2.8 % |  |
| TOK-TELEGRAM-BOT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 90/2034, 4.4 % | 4.9 % |  |
| TOK-VAULT | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/2442, 4.9 % | 5.3 % |  |
| TOK-VAULT | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 120/1242, 9.7 % | 10.8 % |  |
| WEBHOOK-DISCORD | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/5033, 0.0 % | 0.0 % |  |
| WEBHOOK-DISCORD | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2564, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | bare | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/2700, 0.0 % | 0.0 % |  |
| WEBHOOK-SLACK | assigned | 30 | 5 | 30 | 0 | 0 | 30/30, 100.0 % [88.6 %, 100.0 %] | 5/5, 100.0 % [56.6 %, 100.0 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | 0/30, 0.0 % [0.0 %, 11.4 %] | - | - | - | 0/1710, 0.0 % | 0.0 % |  |

#### Known-gap categories

| Category | Row | Spans | Templates | Masked | Partly exposed | Exposed | Span recall | Template recall | Partial exposure | Full exposure | Longest run (median, max) | Covered by runs of 4+ (median, max) | Longest run share (median, max) | Collateral (pooled) | Collateral (median) | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GAP-AADHAAR-UNGROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1404, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-EXAMPLE-LINE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 72/798, 9.0 % | 0.0 % | low n |
| GAP-ASSIGN-IDENT-VALUE | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 66/858, 7.7 % | 0.0 % | low n |
| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/462, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-SHORT-NUMERIC | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/480, 23.8 % | 26.3 % | low n |
| GAP-ASSIGN-TRIPLE-QUOTED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/756, 0.0 % | 0.0 % | low n |
| GAP-ASSIGN-UNQUOTED-PASSPHRASE | - | 18 | 3 | 0 | 12 | 6 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | 17.0, 23.0 | 76.7 %, 100.0 % | 76.7 %, 85.2 % | 83/942, 8.8 % | 10.1 % | low n |
| GAP-BEARER-PLAIN | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 126/1368, 9.2 % | 9.0 % | low n |
| GAP-CARD-19-GROUPED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1206, 0.0 % | 0.0 % | low n |
| GAP-CONNSTRING-PASSWORD | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 108/2394, 4.5 % | 6.7 % | low n |
| GAP-DATALINE-CAPITALISED | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 114/1146, 9.9 % | 10.0 % | low n |
| GAP-EMAIL-MIXED-CASE | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/744, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-OBFUSCATED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/864, 0.0 % | 0.0 % | low n |
| GAP-EMAIL-UNLISTED-ENDING | - | 18 | 3 | 18 | 0 | 0 | 18/18, 100.0 % [82.4 %, 100.0 %] | 3/3, 100.0 % [43.8 %, 100.0 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-FLAG-ATTACHED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2184, 0.0 % | 0.0 % | low n |
| GAP-ID-PAN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1128, 0.0 % | 0.0 % | low n |
| GAP-ID-PASSPORT | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1806, 0.0 % | 0.0 % | low n |
| GAP-ID-SSN | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1494, 0.0 % | 0.0 % | low n |
| GAP-JWE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1212, 0.0 % | 0.0 % | low n |
| GAP-JWT-UNSECURED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1470, 0.0 % | 0.0 % | low n |
| GAP-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/726, 0.0 % | 0.0 % | low n |
| GAP-OCR-DIGIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/354, 0.0 % | 0.0 % | low n |
| GAP-OCR-SPLIT-NAME | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/276, 0.0 % | 0.0 % | low n |
| GAP-PEM-NODASH | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2226, 0.0 % | 0.0 % | low n |
| GAP-PEM-PGP | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2964, 0.0 % | 0.0 % | low n |
| GAP-PHONE-IN-55 | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1350, 0.0 % | 0.0 % | low n |
| GAP-PHONE-INTL-DOTS | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/888, 0.0 % | 0.0 % | low n |
| GAP-PHONE-LABEL-HI | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/905, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/930, 0.0 % | 0.0 % | low n |
| GAP-PHONE-NANP-SPACED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1602, 0.0 % | 0.0 % | low n |
| GAP-POSITIONAL | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1488, 0.0 % | 0.0 % | low n |
| GAP-QUERY-FRAGMENT | - | 18 | 3 | 12 | 0 | 6 | 12/18, 66.7 % [43.7 %, 83.7 %] | 2/3, 66.7 % [20.8 %, 93.9 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | - | - | - | 156/2304, 6.8 % | 11.6 % | low n |
| GAP-QUERY-NAMES | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/4458, 0.0 % | 0.0 % | low n |
| GAP-TOK-SLACK-OTHER | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1422, 0.0 % | 0.0 % | low n |
| GAP-TOK-TELEGRAM-BARE | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1548, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-K8S | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/882, 0.0 % | 0.0 % | low n |
| GAP-TWO-LINE-PLIST | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1014, 0.0 % | 0.0 % | low n |
| GAP-UPI-NAMED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/771, 0.0 % | 0.0 % | low n |
| GAP-URL-PASSWORD-RAW | - | 18 | 3 | 0 | 6 | 12 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 6/18, 33.3 % [16.3 %, 56.3 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | 7.5, 9.0 | 57.7 %, 64.3 % | 57.7 %, 64.3 % | 0/1848, 0.0 % | 0.0 % | low n |
| GAP-WEAK-PLAINWORD | - | 18 | 3 | 6 | 0 | 12 | 6/18, 33.3 % [16.3 %, 56.3 %] | 1/3, 33.3 % [6.1 %, 79.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 12/18, 66.7 % [43.7 %, 83.7 %] | - | - | - | 48/690, 7.0 % | 0.0 % | low n |
| GAP-WEBHOOK-DISCORD-VERSIONED | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/2224, 0.0 % | 0.0 % | low n |
| GAP-WEBHOOK-SLACK-WORKFLOW | - | 18 | 3 | 0 | 0 | 18 | 0/18, 0.0 % [0.0 %, 17.6 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/18, 0.0 % [0.0 %, 17.6 %] | 18/18, 100.0 % [82.4 %, 100.0 %] | - | - | - | 0/1638, 0.0 % | 0.0 % | low n |
| GAP-XML-ELEMENT | - | 24 | 3 | 0 | 0 | 24 | 0/24, 0.0 % [0.0 %, 13.8 %] | 0/3, 0.0 % [0.0 %, 56.2 %] | 0/24, 0.0 % [0.0 %, 13.8 %] | 24/24, 100.0 % [86.2 %, 100.0 %] | - | - | - | 0/2736, 0.0 % | 0.0 % | low n |

#### Ordinary categories

| Category | Items | Templates | Altered | False alteration rate | Templates with an altered item | Low n |
| --- | --- | --- | --- | --- | --- | --- |
| ORD-BEARER-PROSE | 58 | 16 | 19 | 19/58, 32.8 % [22.1 %, 45.6 %] | 6/16, 37.5 % [18.5 %, 61.4 %] |  |
| ORD-CARD-ROW | 72 | 12 | 3 | 3/72, 4.2 % [1.4 %, 11.5 %] | 1/12, 8.3 % [1.5 %, 35.4 %] |  |
| ORD-CONSTANT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CONSTRAINT | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| ORD-CRED-DOC-PROSE | 84 | 14 | 12 | 12/84, 14.3 % [8.4 %, 23.3 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-NULL | 114 | 19 | 31 | 31/114, 27.2 % [19.9 %, 36.0 %] | 10/19, 52.6 % [31.7 %, 72.7 %] |  |
| ORD-CRED-PATH | 84 | 14 | 12 | 12/84, 14.3 % [8.4 %, 23.3 %] | 2/14, 14.3 % [4.0 %, 39.9 %] |  |
| ORD-CRED-PLACEHOLDER | 112 | 21 | 53 | 53/112, 47.3 % [38.3 %, 56.5 %] | 13/21, 61.9 % [40.9 %, 79.2 %] |  |
| ORD-CRED-PROMPT | 100 | 20 | 30 | 30/100, 30.0 % [21.9 %, 39.6 %] | 8/20, 40.0 % [21.9 %, 61.3 %] |  |
| ORD-CRED-REFERENCE | 70 | 23 | 40 | 40/70, 57.1 % [45.5 %, 68.1 %] | 14/23, 60.9 % [40.8 %, 77.8 %] |  |
| ORD-CRED-TYPEDECL | 102 | 17 | 65 | 65/102, 63.7 % [54.1 %, 72.4 %] | 14/17, 82.4 % [59.0 %, 93.8 %] |  |
| ORD-DECIMAL | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-DECORATOR | 96 | 21 | 0 | 0/96, 0.0 % [0.0 %, 3.8 %] | 0/21, 0.0 % [0.0 %, 15.5 %] |  |
| ORD-GIT-REMOTE | 97 | 17 | 88 | 88/97, 90.7 % [83.3 %, 95.0 %] | 16/17, 94.1 % [73.0 %, 99.0 %] |  |
| ORD-ID | 132 | 22 | 3 | 3/132, 2.3 % [0.8 %, 6.5 %] | 1/22, 4.5 % [0.8 %, 21.8 %] |  |
| ORD-PASSTHROUGH | 62 | 20 | 41 | 41/62, 66.1 % [53.7 %, 76.7 %] | 14/20, 70.0 % [48.1 %, 85.5 %] |  |
| ORD-PY-MATMUL | 76 | 18 | 6 | 6/76, 7.9 % [3.7 %, 16.2 %] | 1/18, 5.6 % [1.0 %, 25.8 %] |  |
| ORD-SAMPLE-IO | 90 | 15 | 0 | 0/90, 0.0 % [0.0 %, 4.1 %] | 0/15, 0.0 % [0.0 %, 20.4 %] |  |
| ORD-SSH-TARGET | 108 | 18 | 84 | 84/108, 77.8 % [69.1 %, 84.6 %] | 14/18, 77.8 % [54.8 %, 91.0 %] |  |
| ORD-SUDOERS | 79 | 14 | 6 | 6/79, 7.6 % [3.5 %, 15.6 %] | 1/14, 7.1 % [1.3 %, 31.5 %] |  |
| ORD-TIMESTAMP | 114 | 19 | 0 | 0/114, 0.0 % [0.0 %, 3.3 %] | 0/19, 0.0 % [0.0 %, 16.8 %] |  |
| ORD-WEAK-CONSTANT | 69 | 13 | 6 | 6/69, 8.7 % [4.0 %, 17.7 %] | 1/13, 7.7 % [1.4 %, 33.3 %] |  |
| ORD-YEAR-ROW | 72 | 12 | 0 | 0/72, 0.0 % [0.0 %, 5.1 %] | 0/12, 0.0 % [0.0 %, 24.3 %] |  |
| SRC-FIXTURE | 300 | no templates | 0 | 0/300, 0.0 % [0.0 %, 1.3 %] | - |  |

#### Policy-dependent categories

The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed over all their policy spans. POL-CARD-ROW-LIKE shows "-" there; its masked rate is given with the card-like figures.

On this path the POL-EXAMPLE-* rows are labelled "masked by design": their altered rate, their policy-span outcomes and their kept share count as neither recall nor error. POL-CARD-ROW-LIKE rows carry no such label.

| Category | Label | Items | Altered | Altered rate | Policy spans (masked / partly / exposed) | Kept share | Low n |
| --- | --- | --- | --- | --- | --- | --- | --- |
| POL-CARD-ROW-LIKE |  | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 30 / 0 / 0 | - |  |
| POL-EXAMPLE-EMAIL | masked by design | 30 | 30 | 30/30, 100.0 % [88.6 %, 100.0 %] | 36 / 0 / 0 | 0/36, 0.0 % [0.0 %, 9.6 %] |  |
| POL-EXAMPLE-PHONE | masked by design | 60 | 0 | 0/60, 0.0 % [0.0 %, 6.0 %] | 0 / 0 / 60 | 60/60, 100.0 % [94.0 %, 100.0 %] |  |

#### Card-like rows

- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line: 30/132, 22.7 % (set by the templates written; not comparable with 3 %).
- Exact card-like share of rows of four random groups from 0000 to 9999: 3387/100000, 3.4 % (the figure compared with docs/CAPTURE.md's about 3 %).
- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): 30/30, 100.0 % [88.6 %, 100.0 %].

### Path `screenToPrompt`: failure list

```text
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/chat-otp {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/csv-applicants {AADHAAR:bare} 0/0/6
GAP-AADHAAR-UNGROUPED - GAP-AADHAAR-UNGROUPED/code-otp {AADHAAR:bare} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/readme-env {G:12-20} 0/0/6
GAP-ASSIGN-EXAMPLE-LINE - GAP-ASSIGN-EXAMPLE-LINE/output-json {G:24-40} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/lower-env-1 {G:8-15} 0/0/6
GAP-ASSIGN-IDENT-VALUE - GAP-ASSIGN-IDENT-VALUE/console-1 {G:8-15} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/env-sigil {CHOICE:$|@|%|:}{G:10-16} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/json-allcaps {UPPER:3-6}{CHOICE:KEY|TOKEN|SECRET|JWT|PASSWORD}{DIGITS0:2-4} 0/0/6
GAP-ASSIGN-REFERENCE-LOOKALIKE - GAP-ASSIGN-REFERENCE-LOOKALIKE/go-ellipsis {ALNUM:5-8}...{ALNUM:3-6} 0/0/6
GAP-ASSIGN-SHORT-NUMERIC - GAP-ASSIGN-SHORT-NUMERIC/env-redis {DIGITS:4-6} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/settings-const {G:40-50} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/class-attr {G:12-20} 0/0/6
GAP-ASSIGN-TRIPLE-QUOTED - GAP-ASSIGN-TRIPLE-QUOTED/keyword-arg {G:20-32} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/compose-env-1 {WORDS:4} 0/0/6
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/netplan-wifi-1 {WORDS:1} {W:8-10} {WORDS:1} 0/6/0
GAP-ASSIGN-UNQUOTED-PASSPHRASE - GAP-ASSIGN-UNQUOTED-PASSPHRASE/markdown-wifi-note {WORDS:4} 0/6/0
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/charged-expiry {CARD:visa:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/rupay-declined-label {CARD:rupay:4-4-4-4-3:hyphen} 0/0/6
GAP-CARD-19-GROUPED - GAP-CARD-19-GROUPED/luhn-form-question {CARD:unionpay:4-4-4-4-3:hyphen} 0/0/6
GAP-CONNSTRING-PASSWORD - GAP-CONNSTRING-PASSWORD/yaml-odbc-pwd {G:8-15} 0/0/6
GAP-DATALINE-CAPITALISED - GAP-DATALINE-CAPITALISED/jwt-secret-1 {UPPER:1}{LOWER:4}{UPPER:1}{LOWER:4}{UPPER:1}{LOWER:5-7} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/prose-words-1 {LOWER:4-8} at {LOWER:4-8} dot {CHOICE:io|ai|me|de|jp} 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/bracket-footer-1 {LOWER:3-7}{DIGITS0:2} [at] {LOWER:5-8} [dot] co [dot] uk 0/0/6
GAP-EMAIL-OBFUSCATED - GAP-EMAIL-OBFUSCATED/paren-setup-1 {LOWER:3-6}{DIGITS0:2}(at){LOWER:4-8}.{CHOICE:io|ai|de|jp} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/mysql-terminal {G:10-16} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/compose-healthcheck {G:12-20} 0/0/6
GAP-FLAG-ATTACHED - GAP-FLAG-ATTACHED/curl-upload-cron {G:12-20} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/chat-itr {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/ocr-card {PAN} 0/0/6
GAP-ID-PAN - GAP-ID-PAN/csv-vendor {PAN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/datapage-label {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/chat-embassy {PASSPORT:IN} 0/0/6
GAP-ID-PASSPORT - GAP-ID-PASSPORT/json-booking {PASSPORT:IN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/w2-ocr {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/chat-i9 {SSN} 0/0/6
GAP-ID-SSN - GAP-ID-SSN/sql-update {SSN} 0/0/6
GAP-JWE - GAP-JWE/sso-callback-prose {JWE} 0/0/6
GAP-JWE - GAP-JWE/decrypt-warn-log {JWE} 0/0/6
GAP-JWE - GAP-JWE/five-parts-question {JWE} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/accept-question-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/proxy-warn-1 {JWT:unsecured} 0/0/6
GAP-JWT-UNSECURED - GAP-JWT-UNSECURED/chat-paste-1 {JWT:unsecured} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/chat-laptop {G:10-16} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/login-slip {G:12-18} 0/0/6
GAP-LABEL-HI - GAP-LABEL-HI/guest-network-card {G:9-15} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/compose-passw0rd {G:12-20} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/yaml-auth-t0ken {G:16-24} 0/0/6
GAP-OCR-DIGIT-NAME - GAP-OCR-DIGIT-NAME/js-ap1-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/env-api-key {G:16-24} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/django-secret-key {G:24-40} 0/0/6
GAP-OCR-SPLIT-NAME - GAP-OCR-SPLIT-NAME/json-private-key {G:16-24} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/ocr-no-dashes-rsa {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:20-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/wiki-em-dashes {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PEM-NODASH - GAP-PEM-NODASH/terminal-underscores {B64:70}\n{B64:70}\n{B64:70}\n{B64:16-60} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/alone-comment-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:24-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/terminal-export {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:10-60}\n={B64:4} 0/0/6
GAP-PEM-PGP - GAP-PEM-PGP/chat-no-checksum {B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:64}\n{B64:16-60} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/chat-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/delivery-note-1 {PHONE:IN-55:hyphen} 0/0/6
GAP-PHONE-IN-55 - GAP-PHONE-IN-55/call-transcript-1 {PHONE:IN-55:space} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/signature-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/dial-in-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-INTL-DOTS - GAP-PHONE-INTL-DOTS/table-row-1 {PHONE:INTL-DOTS} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/shop-card {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/chat-new-number {PHONE:IN-55} 0/0/6
GAP-PHONE-LABEL-HI - GAP-PHONE-LABEL-HI/delivery-row {PHONE:IN-55} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/text-me-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/csv-row-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-BARE - GAP-PHONE-NANP-BARE/sms-call-1 {PHONE:NANP-BARE} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/front-desk-1 {PHONE:NANP-SPACED:paren} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/voicemail-1 {PHONE:NANP-SPACED:one} 0/0/6
GAP-PHONE-NANP-SPACED - GAP-PHONE-NANP-SPACED/runbook-1 {PHONE:NANP-SPACED:plain} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/php-mysqli-connect {G:10-16} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/requests-basic-auth {G:12-18} 0/0/6
GAP-POSITIONAL - GAP-POSITIONAL/httpx-auth-tuple {G:10-16} 0/0/6
GAP-QUERY-FRAGMENT - GAP-QUERY-FRAGMENT/magic-link-email {G:8-15} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/s3-presigned-question {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/gcs-fetch-log {HEX:64} 0/0/6
GAP-QUERY-NAMES - GAP-QUERY-NAMES/ticket-markdown-link {HEX:64} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/rotation-prose-1 1-{ALNUM:60-90} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/chat-leak-1 1-{ALNUM:40-60} 0/0/6
GAP-TOK-SLACK-OTHER - GAP-TOK-SLACK-OTHER/audit-indented-1 1-{ALNUM:24-36} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/botfather-question-1 {DIGITS:8-9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/chat-ten-digit-1 {CHOICE:1|2|3|4|5}{DIGITS0:9}:{B64URL:35} 0/0/6
GAP-TOK-TELEGRAM-BARE - GAP-TOK-TELEGRAM-BARE/deploy-notes-1 {DIGITS:7-9}:{B64URL:35} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/deployment-db-password {G:12-20} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/cronjob-signing-secret {G:16-24} 0/0/6
GAP-TWO-LINE-K8S - GAP-TWO-LINE-K8S/helm-client-secret-comment {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/launchd-env-password {G:12-20} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/oauth-client-secret {G:16-24} 0/0/6
GAP-TWO-LINE-PLIST - GAP-TWO-LINE-PLIST/prefs-api-token-comment {G:16-24} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deposit-prose-1 {LOWER:4-7}.{LOWER:4-8} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/receipt-line-1 {LOWER:4-8}{DIGITS0:2-4} 0/0/6
GAP-UPI-NAMED - GAP-UPI-NAMED/deeplink-1 {LOWER:5-7}.{LOWER:3-6}{DIGITS0:2} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/env-at {ALNUM:5-8}@{ALNUM:4-8} 0/6/0
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/sqlalchemy-slash-at {ALNUM:4-6}/{ALNUM:3-5}@{ALNUM:3-5} 0/0/6
GAP-URL-PASSWORD-RAW - GAP-URL-PASSWORD-RAW/chat-mongo-base64 {ALNUM:5-7}/{ALNUM:3-5}+{ALNUM:4-6} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/js-const-sq {W:8-14} 0/0/6
GAP-WEAK-PLAINWORD - GAP-WEAK-PLAINWORD/env-one-word-caps {W:8-14} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/pasted-in-channel {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/ci-post-wait {B64URL:68} 0/0/6
GAP-WEBHOOK-DISCORD-VERSIONED - GAP-WEBHOOK-DISCORD-VERSIONED/github-endpoint-notes {B64URL:68} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/standup-form-prose T{UPPER_ALNUM:8-10}/A{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:17}/{ALNUM:24} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/release-trigger-log T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-WEBHOOK-SLACK-WORKFLOW - GAP-WEBHOOK-SLACK-WORKFLOW/paging-readme T{UPPER_ALNUM:8-10}/{CHOICE:1|7|9}{DIGITS0:12}/{HEX:32} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/maven-settings {G:12-20} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/inline-request-body {G:16-24} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:30-40} 0/0/6
GAP-XML-ELEMENT - GAP-XML-ELEMENT/sts-response {G:16-24} 0/0/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/changelog-1 6/6
ORD-BEARER-PROSE ORD-BEARER-PROSE/curl-1 1/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/gateway-log-1 8/8
ORD-BEARER-PROSE ORD-BEARER-PROSE/www-authenticate-1 2/2
ORD-BEARER-PROSE ORD-BEARER-PROSE/docstring-1 1/1
ORD-BEARER-PROSE ORD-BEARER-PROSE/postman-docs-1 1/1
ORD-CARD-ROW ORD-CARD-ROW/esp-adc-log 3/6
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/google-args-1 6/6
ORD-CRED-DOC-PROSE ORD-CRED-DOC-PROSE/numpy-param-1 6/6
ORD-CRED-NULL ORD-CRED-NULL/python-logout-none 2/6
ORD-CRED-NULL ORD-CRED-NULL/python-module-none 1/6
ORD-CRED-NULL ORD-CRED-NULL/python-log-repr 6/6
ORD-CRED-NULL ORD-CRED-NULL/js-object-undefined 4/6
ORD-CRED-NULL ORD-CRED-NULL/js-constructor-default-null 6/6
ORD-CRED-NULL ORD-CRED-NULL/yaml-db-null 3/6
ORD-CRED-NULL ORD-CRED-NULL/swift-signout-nil 2/6
ORD-CRED-NULL ORD-CRED-NULL/tfvars-null 2/6
ORD-CRED-NULL ORD-CRED-NULL/rust-struct-none 3/6
ORD-CRED-NULL ORD-CRED-NULL/chat-empty-env 2/6
ORD-CRED-PATH ORD-CRED-PATH/docker-run-env 6/6
ORD-CRED-PATH ORD-CRED-PATH/kubectl-from-file 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/curl-header-angle 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/spring-properties-changeme 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-settings-x 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/log-masked-stars 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/js-client-your-api-key 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/swift-constant-your-api-key 2/4
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/maps-script-key 4/4
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/py-bot-token-here 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/issue-yaml-redacted 2/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/toml-todo 5/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/helm-values-todo 1/5
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/cli-login-flag-angle 6/6
ORD-CRED-PLACEHOLDER ORD-CRED-PLACEHOLDER/chat-angle-config 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-input 5/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/py-getpass 6/6
ORD-CRED-PROMPT ORD-CRED-PROMPT/c-getpass 4/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/java-readpassword 4/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/node-readline 1/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/ps-read-host 2/4
ORD-CRED-PROMPT ORD-CRED-PROMPT/go-errors 3/5
ORD-CRED-PROMPT ORD-CRED-PROMPT/js-form-errors 5/5
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/bash-positional-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/sqlite-qmark-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/psycopg-pyformat-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/go-sprintf-dsn-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/php-pdo-named-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/python-str-format-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/ansible-jinja-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/jinja-mycnf-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/actions-login-1 3/3
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/spring-properties-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/terraform-interp-1 6/6
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/compose-docs-1 1/1
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/postgres-log-1 8/8
ORD-CRED-REFERENCE ORD-CRED-REFERENCE/swift-interp-1 1/1
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-struct-let 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-optional-property 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-protocol-requirement 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/swift-compiler-note 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/pydantic-settings 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-optional-none 2/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/python-signature 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-interface 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/ts-class-readonly 5/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-data-class 4/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/kotlin-lateinit 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/rust-struct 3/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/graphql-input 6/6
ORD-CRED-TYPEDECL ORD-CRED-TYPEDECL/chat-secretstr 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-recurse-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/remote-v-output 1/1
ORD-GIT-REMOTE ORD-GIT-REMOTE/gitconfig-url 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/submodule-add 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/set-url-docs 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/dockerfile-ssh-mount 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/python-subprocess 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/package-json-dep 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/gemfile-git 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/clone-permission-denied 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/chat-check-branch 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ansible-git-task 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-host-alias 3/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/ssh-url-port 6/6
ORD-GIT-REMOTE ORD-GIT-REMOTE/terraform-module-source 6/6
ORD-ID ORD-ID/go-grpc-request 3/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/grep-self-assign-1 4/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/diff-request-form-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/js-client-options-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/getpass-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/confirm-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/go-config-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/terraform-1 5/5
ORD-PASSTHROUGH ORD-PASSTHROUGH/python-client-kwargs-1 6/6
ORD-PASSTHROUGH ORD-PASSTHROUGH/java-constructor-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/php-post-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/swift-init-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/ruby-params-1 1/1
ORD-PASSTHROUGH ORD-PASSTHROUGH/django-docs-1 1/1
ORD-PY-MATMUL ORD-PY-MATMUL/linear-module 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-plain 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-upload 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/scp-download-logs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/sftp-session 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/mosh-port 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/makefile-rsync 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/docker-host-ssh-url 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/python-subprocess 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-config-proxyjump 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ssh-local-forward 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/aws-docs-connect 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/crontab-rsync-pull 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/vscode-remote-docs 6/6
ORD-SSH-TARGET ORD-SSH-TARGET/ci-yaml-remote-command 6/6
ORD-SUDOERS ORD-SUDOERS/mixed-tags-1 6/6
ORD-WEAK-CONSTANT ORD-WEAK-CONSTANT/guessing-game-test-1 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/stdin-readings 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/chat-grid-dump 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/fixed-width-table 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/hyphen-groups 6/6
POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/test-parse-row 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/validate-io 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/unique-count 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/docstring-invite 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/chat-normaliser 6/6
POL-EXAMPLE-EMAIL POL-EXAMPLE-EMAIL/test-duplicate-signup 6/6
```
