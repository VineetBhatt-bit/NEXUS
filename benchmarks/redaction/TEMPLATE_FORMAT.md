# Redaction benchmark: template format

Copyright (c) 2026 Vineet Bhatt.

This is the template-format specification that PROTOCOL.md names ("The corpus", "Held-out split"). It tells a template writer how to write templates, and tells the corpus generator how to read them and what to check. Both the development and the held-out templates use it. It is part of protocol version 1 and changes only with it.

A template writer needs only this file, PROTOCOL.md with its Appendix A, and the public documents Appendix A lists. Nothing here needs the repository or the redaction code.

"Must" marks a rule the generator checks. A breach is an error ("Errors and reports"), and the generator never repairs a template. The few rules it cannot check are listed at the end of that section, as the writer's responsibility.

## Files

- **Names.** The development templates are `benchmarks/redaction/dev-templates.jsonl`. The held-out writer delivers `heldout-templates.jsonl`, which stays outside the repository until the split is retired (PROTOCOL.md, "Held-out split").
- **Encoding.** UTF-8 with no byte-order mark. A byte-order mark, or invalid UTF-8, is an error. Lines end with LF. A CR anywhere, CRLF included, is an error. The last line may lack its LF.
- **Lines.**
  - A line that is empty, or holds only spaces and tabs, is blank and is ignored.
  - A line whose first character is `#` is a comment and is ignored. A `#` after spaces or tabs does not start a comment: the line is read as a template and fails. Comments are whole lines only.
  - Every other line must hold exactly one JSON object (RFC 8259), optionally preceded or followed by spaces or tabs, and nothing else. An object split over lines, two objects on one line, and any other trailing text are errors.
  - A key that appears twice in one object is an error. The generator uses a JSON reader that reports duplicates rather than keeping one of them.

## Fields

| Field | Required | Meaning |
|---|---|---|
| `id` | yes | The template's ID: its `category`, `/`, then one or more letters, digits, `-`, `.`, `_` or `/`. For example `TOK-GITHUB-CLASSIC/prose-3`. Unique within the file, and stable: never reused for a different template. |
| `category` | yes | A category ID from Appendix A's Covered, Known gap, Ordinary or Policy-dependent tables, exactly as written there. In the held-out file only, it may also be `OTHER` ("Kinds of template"). `SRC-FIXTURE` and the `OTHER-*` IDs are not template categories. |
| `row` | see meaning | `bare` or `assigned`. Required when the category starts with `TOK-`, `WEBHOOK-` or `PEM-`, which Appendix A scores in two rows. An error for every other category, the `GAP-` ones included. A bare item has the token in prose; a bare PEM item is the block, alone or with prose around it. |
| `item` | yes | The item text, with span markers and placeholders ("Item text"). Not empty. |
| `instances` | no | How many items the generator makes from the template, each with fresh values. A JSON integer from 1 to 50, written with no fraction or exponent. The default is 6 when the item has a placeholder other than a `CAT` tag, and 1 when it has none. A template with no such placeholder must have 1, because its items would be identical. |
| `source` | for covered and known-gap categories | The public document or standard the value's shape follows, as Appendix A names it, or "No public format". Optional for every other category. |
| `shape` | for `OTHER` only | One sentence saying what kind of secret the span holds and what makes it secret, in the writer's own words, with no real value. If an `OTHER-*` row of Appendix A fits, the sentence starts with that ID. An error for any other category. |
| `note` | no | Free text for a human reader. The generator never reads it. |

Every value is a JSON string, except `instances`. `null` is never allowed: an optional field is left out instead. Any other field is an error.

**Item IDs.** The k-th item made from a template, with k = 1, 2, … in generation order, has the item ID `<id>#<k>`, for example `TOK-GITHUB-CLASSIC/prose-3#2`. The gate baseline and the corpus hash use this ID, never the value (PROTOCOL.md, "The harness and the regression gate").

## Item text

The item is text written exactly as it would appear on a screen, in a transcript or in a question, with two kinds of markup: span markers and placeholders. A multi-line item separates its lines with `\n`.

### Characters

- An item is a sequence of Unicode scalar values. Every comparison in this file, of spans, runs, prefixes and words, is made over scalars. It is never made over grapheme clusters or with a canonically equivalent string comparison. Swift's `String` equality, `contains` and `count` use those, so the generator works on `unicodeScalars`.
- JSON escapes apply in the file: `\n` for a line break, `\t` for a tab, `\"`, `\\` and `\uXXXX`. A tab is written `\t` or `\u0009`; RFC 8259 does not allow a raw tab inside a string.
- The generated item must be in NFC form. The generator checks this and never normalises. Non-ASCII labels are written as Appendix A gives them, which is NFC. For example, the `फ़` of `फ़ोन` is U+092B U+093C, never U+095E.
- These are errors anywhere in an item:
  - U+0000 and U+FEFF;
  - every line break other than `\n`: U+000B, U+000C, CR (U+000D), U+0085, U+2028 and U+2029. Foundation also breaks lines at these, so they would make the generator and the code disagree about where a line starts;
  - an unpaired surrogate escape (`\ud800` to `\udfff` without its pair);
  - a `⟦` (U+27E6) or `⟧` (U+27E7) that is not a span marker. A screen rarely shows these brackets, so no item contains them as text.

### Reading the markup

The generator reads the decoded `item` once, from left to right, as a sequence of tokens:
- `{{` is a literal `{`, and `}}` is a literal `}`.
- Any other `{` starts a placeholder, which runs to its closing `}` ("Placeholders"). A `{` that does not start a valid placeholder is an error, never a literal, so `{}`, `{0}`, `{abc}` and an unclosed `{DIGITS` are all errors. A `}` that is neither doubled nor the end of a placeholder is an error.
- `⟦` opens a span, and `⟧` closes it.
- Everything else is literal text.

Span markers are recognised only in literal text. A marker inside a placeholder, including a `CHOICE` option, is an error. Generated values never contain a marker, so an item's spans are fixed by its template, whatever values are drawn.

Literal braces are needed mostly in code-like items. `f"{token}"` is written `f"{{token}}"`, and the Jinja expression `{{ vault_password }}` is written `{{{{ vault_password }}}}`.

### Spans

`⟦` and `⟧` enclose a span. A **secret span** holds the characters that must not survive redaction. A **policy span** marks the address, number or card that a policy concerns ("Kinds of template").
- Markers must alternate, starting with `⟦`: every `⟦` is closed by a `⟧` before the next `⟦`. Spans therefore never nest or overlap. An unclosed, unopened or nested marker is an error. Adjacent spans, as in `⟦a⟧⟦b⟧`, are two spans.
- A span may cross a `\n`.
- A span must not be empty. Its value must not start or end with a space, a tab or `\n`.
- Everything outside the markers is context, including fixed provider prefixes, schemes, hosts, labels and quotes, as Appendix A's span boundaries say. For example, write `ghp_⟦{ALNUM:36}⟧`, not `⟦ghp_{ALNUM:36}⟧`.
- `EMAIL` and `PHONE` placeholders are written as the whole content of their span, after an optional tag. `PHONE` moves its own leading context out of the span ("PHONE").
- **Span category.** A span belongs to the template's `category`, unless it starts with a tag `{CAT:ID}`, written directly after `⟦`. The tag produces no text.
  - ID must be a covered or known-gap category of Appendix A, other than the template's own. `{CAT:…}` anywhere else is an error.
  - A tag may name a `TOK-`, `WEBHOOK-` or `PEM-` category only in a template that has a `row`. The span then counts in that row.
  - Tags are for items that hold more than one distinct secret, such as `email:password` (PROTOCOL.md, "Items, spans and labels"). In a POL-EXAMPLE-PHONE template a tag records the phone form ("Kinds of template").

### Placeholders

A placeholder is `{`, a class name, then zero or more arguments each introduced by `:`, then `}`. The class name is upper-case letters, digits and `_`, starts with a letter, and must be one of the classes below.

- **Arguments.** Arguments are split at `:` and taken exactly as written. None may be empty or contain a space or tab. Class names and arguments are case-sensitive, so `{CARD:Visa}` is an error.
- **Arity.** Each class takes exactly the arguments its row lists, in that order. Any other number of arguments, or an argument of the wrong kind, is an error.
- **Lengths.** A length is `N` or `MIN-MAX`. These are whole numbers written with no sign and no leading zero, from 1 to 4096, with MIN ≤ MAX. A range is inclusive at both ends, and each item draws its length uniformly from it. A length below a class's minimum, or above its maximum, is an error: the generator never clamps it.
- **CHOICE** is the exception. Its argument is everything after `CHOICE:` up to the `}` that closes it. Inside it:
  - `|` separates options;
  - `\|` is a literal `|`, `\\` a literal backslash, `}}` a literal `}` and `{{` a literal `{`;
  - `}}` is paired from the left, and the first `}` not paired this way closes the placeholder. So `{CHOICE:a|b}}}` has the options `a` and `b}`. A CHOICE cannot be directly followed by a literal `}`: put the `}` inside every option instead;
  - any other backslash, a single `{`, a span marker or an unterminated argument is an error.

  There must be at least two options, none of them empty. Options are literal text, so a placeholder cannot appear in one. Where a value must change its structure, such as an IBAN of another country, the writer writes another template. Each option is drawn with equal probability.

  The template line is JSON, so every backslash is doubled in the file. The item text `{CHOICE:a\|b|c}`, which gives `a|b` or `c`, is written `"{CHOICE:a\\|b|c}"`.

**No real data.** Literal text may appear inside a span when a shape needs it, such as the separator in `⟦{DIGITS:4}-{DIGITS:4}⟧`. A held-out writer may also give a literal value shape. But every character that would make a value a real credential should come from a placeholder; the generator cannot check this. **No real secret, personal number or real person's data is ever written in a template.**

## Placeholder classes

Every class is drawn from the corpus's own seeded generator ("Generation"). A class meets its own guarantees internally, by a method fixed in the generator source and pinned by the corpus hash, so a writer can rely on them.

### Character classes

Each takes one length, n.

| Class | n allowed | Value |
|---|---|---|
| `ALNUM:n` | 3 or more | Letters A–Z and a–z, and digits, with at least one upper-case letter, one lower-case letter and one digit. |
| `UPPER_ALNUM:n` | 2 or more | A–Z and digits, with at least one of each. |
| `LOWER:n` | 1 or more | a–z. |
| `UPPER:n` | 1 or more | A–Z. |
| `DIGITS:n` | 1 or more | 0–9, with the first digit 1–9. |
| `DIGITS0:n` | 1 or more | 0–9. Any digit, the first included, may be 0. |
| `HEX:n` and `HEX:n:upper` | 2 or more | 0–9 and a–f (with `upper`, A–F), with at least one digit and one letter. |
| `B64URL:n` | 1 or more | A–Z, a–z, 0–9, `-` and `_`. |
| `B64:n` | 1 or more | A–Z, a–z, 0–9, `+` and `/`. No padding: write any `=` as literal text. |
| `G:n` | 8 or more | A generated-looking value (Appendix A's G), drawn from a narrower set that every value class of the assignment rule accepts, except U-CODE (directly or through Typed), which accepts it only at 16 characters or more. It holds letters and digits only, starts with a lower-case letter, and has at least one upper-case letter, one lower-case letter and one digit. It has no run of 8 or more digits and none of item check 3's letter-and-digit token markers (`AIza`, `AKIA`, `ASIA`, `xox`, `eyJ`, `bot` and a digit), so it always passes item check 3. Such a value is never R or P and never a type name. At 16 characters or more it passes U-CODE's identifier rule. |
| `W:n` | 8 to 14 | A plain word (Appendix A's W): exactly n lower-case letters, from the generator's fixed English word list. |

`WORDS:k` gives k plain lower-case English words of 4 to 7 letters each, from the same list, separated by single spaces. k is a whole number from 1 to 8. A range is an error.

The word list holds at least 20 words of every length from 4 to 14. It holds no word that is P under Appendix A, none of Appendix A's code words, and none of `bearer`, `basic`, `token` and `digest`, which Q rejects.

### Numbers

`NUM:lo-hi` and `NUM:lo-hi:w` give an integer drawn uniformly from lo to hi inclusive.
- lo and hi are whole numbers with no sign and no leading zero (`0` itself is allowed), with lo ≤ hi ≤ 999999999999999999 (18 digits).
- With w, from 1 to 18, the number is padded with leading zeros to w digits. w must be at least the number of digits in hi.

Use NUM for bounded fields, for example `{NUM:1-12:2}` for a month or `{NUM:0-59:2}` for minutes.

### Structured classes

Each value passes its own check. Where a class takes a separator, it is named rather than written: `space` (one space, the default), `space2` (two spaces), `hyphen` (`-`) or `bare` (none). Each row says which separators it takes.

| Class | Value |
|---|---|
| `JWT` | `H.P.S`: three base64url segments without padding, from JSON written with no spaces.<br>- H encodes `{"alg":"A","typ":"JWT"}`, with A drawn from `HS256`, `HS384`, `HS512`, `ES256` and `RS256`.<br>- P encodes an object of 2 to 5 claims, a subset of `iss`, `sub`, `aud`, `iat`, `exp` and `jti`, in that order. `iss` and `aud` are `https://` and a `LOWER:4-8` name under `example.com`, `example.org` or `example.net`. `sub` and `jti` are `ALNUM:8-16`. `iat` and `exp` are `NUM:1700000000-1900000000`. No claim holds an email address, a phone number or a name.<br>- S is the base64url of as many random bytes as the algorithm's signature has: 32 for HS256 (43 characters), 48 for HS384 (64), 64 for HS512 and ES256 (86), and 256 for RS256 (342).<br>H and P therefore start with `eyJ`, and no segment contains a `.`. |
| `JWT:unsecured` | As `JWT`, but H encodes `{"alg":"none","typ":"JWT"}` and S is empty, so the value is `H.P.` and ends with the `.`. |
| `JWE` | `H.K.IV.C.T`: five base64url segments.<br>- H encodes `{"alg":"A","enc":"E"}`, with A from `RSA-OAEP`, `A256KW` and `dir`, and E from `A128GCM` and `A256GCM`.<br>- Every later segment is the base64url of random bytes. K is 256 bytes (342 characters) for `RSA-OAEP`; for `A256KW` it is the wrapped key, 40 bytes (54 characters) with `A256GCM` and 24 (32) with `A128GCM`. It is empty for `dir`, so the value then has `..` after H.<br>- IV is 12 bytes (16 characters), C is 15 to 60 bytes (20 to 80 characters) and T is 16 bytes (22 characters).<br>No segment after H starts with `eyJ`. |
| `EMAIL:ending` | `local@label.ending`. See "EMAIL". |
| `PHONE:format` and `PHONE:format:style` | A phone number. See "PHONE". |
| `CARD:network…` | A payment card number. See "CARD". |
| `AADHAAR` and `AADHAAR:sep` | 12 digits, the first 2–9, that pass the Verhoeff check, in groups of 4. sep is `space` (the default), `hyphen` or `bare`. The three groups are never all years from 1900 to 2099. A `bare` value never starts with `91` and a digit from 6 to 9, which PII-PHONE-IN-PREFIXED would take as `91` and a mobile number. |
| `IBAN:CC` and `IBAN:CC:sep` | An IBAN for the upper-case country code CC.<br>- CC must be in the generator's IBAN table. The table holds every country in python-stdnum's `stdnum/iban.dat`, the file that stands for the SWIFT IBAN Registry among the held-out writer's documents (PROTOCOL.md, "Documents for the held-out writer"); the file says it was generated from release 101. For each country the table holds the BBAN pattern (which positions are letters and which are digits) and the length: 4 plus the number of characters the pattern describes (Norway's `4!n6!n1!n` describes 11, so 15). The generator source names the file, its commit and the release. An unknown CC is an error.<br>- The check digits are computed by MOD 97-10.<br>- sep is `space` (the default: groups of 4, then any shorter last group) or `bare`. |
| `UAN` | 12 digits, the first 1–9. |
| `PAN` | Three upper-case letters, then a holder-type letter (`P`, `C`, `H`, `F`, `A`, `T`, `B`, `L`, `J` or `G`), one upper-case letter, four digits and one upper-case letter. |
| `SSN` | `AAA-GG-SSSS`, always a number the SSA never issues.<br>- For each item, one of three conditions is drawn with equal probability: an area of 000, 666 or 900–999, drawn uniformly from those 102 values; a group of 00; or a serial of 0000.<br>- The other parts are drawn from issuable values: an area from 010 to 899 other than 666, a group from 01 to 99, and a serial from 0001 to 9999. Areas 001 to 009 are left out, because `00N-GG-SSSS` reads as an international number after `00` (PII-PHONE-INTL-00).<br>No template may build an issuable SSN from other classes or literal text. |
| `PASSPORT:IN` | One upper-case letter and seven digits. |
| `CHOICE:…` | One of the listed literal options ("Placeholders"). |

### EMAIL

`EMAIL:ending` gives `local@label.ending`.
- **Ending.** `ending` is one of Appendix A's email endings ("Email endings and fictional numbers"), with its case as written.
- **Parts.** The local part is a letter and then 2 to 11 letters or digits, and is never `git`. The label is a letter and then 2 to 9 letters or digits.
- **Case.** An all-lower-case ending makes the whole address lower case. An all-upper-case ending makes the whole address upper case. With a mixed-case ending, the local part and label are lower case.
- **Where.** An EMAIL placeholder must be the whole content of a span, after an optional tag. The span's category decides which endings are allowed:
  - PII-EMAIL, as the template's category or a tag, and POL-EXAMPLE-EMAIL: a covered ending, all lower case or all upper case;
  - GAP-EMAIL-UNLISTED-ENDING: a gap ending, all lower case or all upper case;
  - GAP-EMAIL-MIXED-CASE: a covered ending whose last label mixes upper-case and lower-case letters, such as `example.Com` or `co.Uk`. The redaction judges only the last label, so an ending such as `Example.com` or `CO.uk` is covered, not a gap, and is an error here.

  EMAIL in any other category is an error.
- **Upper-case share.** Templates are counted by the category of the span that holds the EMAIL, whether that is the template's own category or a tag. For each such category except GAP-EMAIL-MIXED-CASE, at least ⌈n/5⌉ of the n templates with an EMAIL span of it write the ending in upper case. A shortfall is reported, and is not an error.
- **Other forms.** An address written another way, for example with spaces around `@` (`⟦{LOWER:5} @ {LOWER:6}.example.com⟧`), is composed from character classes and literal text. Its ending is then the writer's responsibility.

### PHONE

A phone placeholder is written as the whole content of its span, after an optional tag: `⟦{PHONE:NANP}⟧`. Its format names an Appendix A phone category. Where the format lists styles, an optional second argument fixes the style. Without one, a style is drawn uniformly for each item, with two exceptions: `{PHONE:INTL}` always gives the standard form, and `short` is used only when written; `{PHONE:IN-55}` always gives `space`.

| Format | Style | Example output | Head | Allowed in |
|---|---|---|---|---|
| `INTL` | (none: standard) | `+44 20 7946 0123` | `+` | PII-PHONE-INTL |
| `INTL` | `short` | `+49 301 2345` | `+` | PII-PHONE-INTL |
| `NANP` | `dash`, `dot`, `paren`, `one` | `415-555-0132`, `415.555.0132`, `(415) 555-0132`, `1-415-555-0132` | `(` in `paren` | PII-PHONE-NANP |
| `IN-PREFIXED` | `plus91`, `91`, `0` | `+91 98765 43210`, `91-98765-43210`, `09876543210` | `+` in `plus91` | PII-PHONE-IN-PREFIXED |
| `NATIONAL-0` | `plain`, `paren` | `020 7946 0123`, `07700 900123`, `(020) 7946 0123` | `(` in `paren` | PII-PHONE-NATIONAL-0 |
| `INTL-00` | (none) | `0044 20 7946 0123` | `00` | PII-PHONE-INTL-00 |
| `FR` | (none) | `01 23 45 67 89`, `01.23.45.67.89` | none | PII-PHONE-FR |
| `IN-BARE10` | (none) | `9876543210` | none | PII-PHONE-IN-BARE10 |
| `LABEL` | `grouped`, `plus`, `cn` | `030 1234 5678`, `+4930123456789`, `13812345678` | `+` in `plus` | PII-PHONE-LABEL-EN, -DE, -ZH |
| `NANP-SPACED` | `plain`, `paren`, `one` | `415 555 0132`, `(415) 555 0132`, `1 415 555 0132` | `(` in `paren` | GAP-PHONE-NANP-SPACED |
| `INTL-DOTS` | (none) | `+33.1.23.45.67.89` | `+` | GAP-PHONE-INTL-DOTS |
| `NANP-BARE` | (none) | `4155550132` | none | GAP-PHONE-NANP-BARE |
| `IN-55` | `space`, `hyphen` | `98765 43210`, `98765-43210` | none | `space`: GAP-PHONE-IN-55 and GAP-PHONE-LABEL-HI. `hyphen`: GAP-PHONE-IN-55 only |

The examples show shapes, not drawn values. For IN-55 the style is the separator. Every covered format may also appear in POL-EXAMPLE-PHONE, in a span tagged with the format's category.

- **Head.** The head is the part of the number that Appendix A's span boundary leaves out. The generator writes it before the `⟦`, as context, so the span runs from the first digit the boundary includes to the last digit. For example, `Call me on ⟦{PHONE:NANP:paren}⟧` gives `Call me on (⟦415) 555-0132⟧`. The head counts as context for the 4-character rule.
- **Acceptance.** Every number meets the acceptance checks of its Appendix A row, such as the digit count, the separators, and the leading-`1` and date rules of the labelled form. No PHONE number has a run of 5 identical digits, whatever its row says.
- **Separators.** A number never mixes `-` and `.`. In the `paren` styles, the `)` is followed by one space. Apart from that space, the separators within one number are all of one kind, as the examples show.
- **Formats in detail.**
  - INTL's standard form has 10 to 15 digits: a country code, then 2 to 4 groups of 2 to 5 digits. `short` has 8 or 9 digits. In both, a digit comes directly after the `+`, and at least one separator (a space or `-`) comes between the digits.
  - INTL, INTL-00 and INTL-DOTS take their country codes from a fixed list in the generator. The list excludes 1 and 91, which belong to the North American and Indian formats.
  - INTL-DOTS never gives digits that read `NXX.NXX.XXXX` after the `+`: PII-PHONE-NANP's form covers that shape, so the item would not be a gap item.
  - `LABEL` gives PII-PHONE-LABEL-EN's number form, from its first digit:
    - `grouped`: a group of 2 to 5 digits, then 1 to 4 groups, each a space or `-` and 2 to 8 digits, with 10 to 15 digits in all;
    - `plus`: 10 to 15 contiguous digits, after the `+` head;
    - `cn`: an 11-digit Chinese mobile, `1`, a digit from 3 to 9, then 9 digits.

    `grouped` and `plus` never start with `1`. In every style, the first 8 digits are never a date in YYYYMMDD or DDMMYYYY form with a year from 1900 to 2099.
- **Fictional and generated numbers.**
  - **North American formats** (NANP, NANP-SPACED and NANP-BARE):
    - Items with an odd k use the fictional range: exchange 555 and a line from 0100 to 0199.
    - Items with an even k use a generated exchange and line: an exchange of a digit from 2 to 9 and two digits, never ending in `11` and never 555.
    - The area code is a digit from 2 to 9 (2 to 5 for NANP-BARE), a digit from 0 to 8 and a digit, never ending in `11`.

    This fixes the share of real-shaped North American numbers that PROTOCOL.md asks for, at one item in two.
  - **NATIONAL-0** numbers come from Ofcom's ranges for drama use: 020 7946 0000 to 0999, and 07700 900000 to 900999.
  - **Other formats** have no fictional range, and their values are generated.
- **What PHONE never writes.** It writes no label, no parentheses in INTL, and no extension. A writer who wants an `x`-and-digit extension writes it after the span, after a space, as context.

### CARD

The card networks, with the prefixes and lengths a number must match. The 16-digit prefixes are Appendix A's (PII-CARD-4X4). The other lengths follow the redaction's network table at the commit Appendix A was written against.

| Network | Prefixes | Lengths |
|---|---|---|
| `visa` | 4 | 13, 16, 19 |
| `mastercard` | 51–55, 2221–2720 | 16 |
| `amex` | 34, 37 | 15 |
| `diners` | 300–305, 36, 38, 39 | 14–19 |
| `jcb` | 3528–3589 | 16–19 |
| `mir` | 2200–2204 | 16–19 |
| `discover` | 6011, 644–649, 65 | 16–19 |
| `unionpay` | 62 | 16–19 |
| `rupay` | 60, 81, 82, 508 | 16–19 |
| `maestro` | 50 (not 508), 56–58 | 13–19 |

Three forms:
- `CARD:network` gives bare digits, with the length drawn uniformly from the network's lengths.
- `CARD:network:L` gives bare digits of length L, which must be one of the network's lengths.
- `CARD:network:GROUPS` and `CARD:network:GROUPS:sep` give the digits in groups. GROUPS is two or more group sizes joined by `-`, such as `4-4-4-4` or `4-6-5`, and must add up to one of the network's lengths. sep is `space` (the default), `space2` or `hyphen`; `space2` is allowed only with `4-4-4-4`, the one layout whose forms allow two spaces. Only CARD reads a group list, so `4-4-4-4` is never a length range.
- With more than four groups, as in `4-4-4-4-3`, no group after the first starts with `0`: otherwise the tail can read as a UK national number (PII-PHONE-NATIONAL-0), and the whole card is masked.

Every number passes the Luhn check, and its digits are not all the same. Its prefix is drawn uniformly from the network's list (a range counts as one entry), then uniformly within a range. GAP-CARD-19-GROUPED uses, for example, `CARD:visa:4-4-4-4-3`, and PII-CARD-4-6-X uses `CARD:diners:4-6-4` or `CARD:amex:4-6-5`.

### Recipes

A writer who needs another shape builds it from the classes above and literal text. Some shapes Appendix A needs:
- **Bearer values** (TOK-BEARER): for the generated-looking branch, use `{G:16-24}`, or join pieces with punctuation, such as `{ALNUM:10}.{B64URL:8}~{ALNUM:4}=`. A value of letters and digits only, such as `{ALNUM:16}`, can be a camel-case name; item check 4 then draws again.
- **A capital first letter** (GAP-DATALINE-CAPITALISED): `{UPPER:1}{LOWER:1}{ALNUM:6-13}` gives 8 to 15 characters with a digit.
- **An unquoted value in code position** (ASSIGN-CODE-UNQUOTED): use `{G:16-24}`, or put a symbol inside, as in `{ALNUM:6}{CHOICE:!|%|#}{ALNUM:6}`.
  - Avoid whitespace and `,;)}`, which end the value, and `([{<`, which make the code reject it.
  - Avoid a leading `$`, `@`, `:` or `%`, which make the value R.
- **An identifier-like value the code rejects** (GAP-ASSIGN-IDENT-VALUE, GAP-CONNSTRING-PASSWORD): `{G:8-15}`.
- **Digits only:** `{DIGITS:7}`. The code rejects integers of 6 characters or fewer, and item check 3 forbids 8 or more digits in a context value.
- **Two words** (ASSIGN-IN-STRING): `{WORDS:2}`, or two placeholders with a literal space between them inside the span.
- **Card-shaped rows that fail** (ORD-CARD-ROW):
  - `{CHOICE:1|7|9}{DIGITS0:3} {DIGITS0:4} {DIGITS0:4} {DIGITS0:4}` fails the prefix table, because no listed prefix starts with 1, 7 or 9.
  - `4{DIGITS0:3} {DIGITS0:4} {DIGITS0:4} {DIGITS0:4}` has a valid prefix and fails the Luhn check about 9 times in 10. Item check 4 draws again on a pass.
- **Labelled numbers with other separators** (PII-AADHAAR-LABELLED, PII-CARD-LABELLED), which need no checksum: build them from `DIGITS0`, `CHOICE` and literals. For example, a Virtual ID: `vid: ⟦{CHOICE:2|3|4|5|6|7|8|9}{DIGITS0:3} {DIGITS0:4} {DIGITS0:4} {DIGITS0:4}⟧`.
- **IBAN spread** (PII-IBAN): use a different country in each template. Include the shortest and the longest lengths among the countries of the file that the `IBAN:CC` row names (computed as that row says), and lengths whose last group has 1, 2, 3 and 4 characters.

## Kinds of template

| Kind | Categories | Spans |
|---|---|---|
| Secret | Covered and known-gap categories, and `OTHER` | At least one untagged span, which belongs to the template's own category. Tagged spans may be added. All are secret spans. |
| Ordinary | `ORD-*` | None. |
| Policy | `POL-*` | At least one span. All are policy spans. In POL-EXAMPLE-PHONE every span is tagged with the PII-PHONE-* category of its format. In POL-EXAMPLE-EMAIL and POL-CARD-ROW-LIKE no span is tagged. |

- **Tagged spans** are scored under the tag's category, in that category's span recall and exposure figures. A tagged span adds no template to that category and does not count toward its targets, which are met by its own templates. A template's template recall is decided by its untagged spans alone, so a missed email does not fail a CRED-EMAIL-PASSWORD template (PROTOCOL.md, "Metrics").
- **Policy spans** are never scored as secret spans, and enter neither recall nor template recall. In POL-EXAMPLE-EMAIL and POL-EXAMPLE-PHONE they mark the address or number scored against the example-line policy. In POL-CARD-ROW-LIKE they mark the card-like digits whose masked rate is reported.
- **OTHER**, in the held-out file only, is a secret that fits no category. Its template is generated and scored like any secret template, and reported under OTHER by its `shape` (PROTOCOL.md, "Categories"). Its spans may not be tagged.

## Generation

- **Seed.** One unsigned 64-bit integer per split, written in decimal. It is not a template field. The development seed is a constant in the generator source. The held-out seed is chosen before the held-out corpus is first generated, and is recorded beside its hash.
- **Streams.** Every item has its own SplitMix64 stream.
  - The stream's initial state is the first 8 bytes, read as a big-endian unsigned integer, of the SHA-256 of the UTF-8 string `nexus-redaction-v1|<split>|<seed>|<id>|<k>`.
  - `<split>` is `development` or `held-out`, `<seed>` is in decimal, and `<k>` is the item's number.

  So adding, removing or editing one template changes no other template's items, except through item check 7: when an item of it equals an item of a later template, that later item is drawn again.
- **Draw order.** Placeholders are drawn from left to right in the item text. Each class makes its own draws in an order fixed by the generator source; a character class draws its length first. A `CAT` tag draws nothing.
- **Attempts.** The generator makes an item and then checks it ("Item checks"). If any check fails, it makes the item again from the same stream, continuing it, and draws every placeholder afresh. After 20 failed attempts the template is an error.
- **Order.** Items come out in file order, and within a template in order of k. Nothing is shuffled.
- **Code.** The generator uses its own SplitMix64, range selection and word list, never the standard library's random APIs. It never iterates a hash-ordered collection, because Swift's `Dictionary`, `Set` and `hashValue` change order from run to run. The range method and the word list are not given here: the generator's tests pin the whole word list and the range method's values for a fixed set of bounds, and the corpus-hash test pins every value the development corpus draws with them.
- **Stored item.** The redaction paths receive the generated item with its span markers and `CAT` tags removed, and with PHONE heads written as context. Spans are stored as scalar offsets into that text, with their kind and category.

## Item checks

Every generated item must pass all of these checks. They are run in the order listed, and an attempt stops at the first check it fails, which is the check it is counted under. A failure starts a new attempt ("Generation").

1. **The 4-character rule** (PROTOCOL.md, "Items, spans and labels"). This applies to each span s, with `\n` removed from s, and k = min(4, |s|) scalars.
   - **Context.** The text before s and the text after s are each taken with `\n` removed. Neither may contain any run of k consecutive scalars of s.
     - The two sides are not joined, because the span lies between them in any output.
     - Other spans' values are part of these sides.
   - **Mask string.** The mask string `[redacted]` may not contain such a run either. This comparison ignores case.
   - **What counts.** Spaces and tabs count as scalars, and so does fixed text inside a span. In GAP-EMAIL-OBFUSCATED, for example, context containing ` at ` collides with a span that holds ` at `. A collision caused only by fixed text fails on every attempt, and so ends as an error.
2. **Example lines.** A line is an example line when, after leading spaces and tabs, it starts with `input:`, `output:`, `example` or `explanation:`, ignoring case. `example` has no colon, so lines starting `Examples of …` or `example.com …` are example lines too. Each line of a multi-line item is judged on its own.
   - **Not on an example line.** A secret span of these categories, tagged or not, must not touch an example line. Policy spans are exempt:
     - PII-EMAIL, every PII-PHONE-*, every GAP-EMAIL-* and every GAP-PHONE-* category;
     - every ASSIGN-* category;
     - every GAP-ASSIGN-* category except GAP-ASSIGN-EXAMPLE-LINE;
     - GAP-OCR-DIGIT-NAME, GAP-OCR-SPLIT-NAME, GAP-WEAK-PLAINWORD and GAP-DATALINE-CAPITALISED.

     Such an item belongs to POL-EXAMPLE-EMAIL, POL-EXAMPLE-PHONE or GAP-ASSIGN-EXAMPLE-LINE.
   - **On an example line.** Every span of POL-EXAMPLE-EMAIL, POL-EXAMPLE-PHONE and GAP-ASSIGN-EXAMPLE-LINE must start on an example line.
3. **Context values.** This check applies to every span whose category is:
   - CRED-*, ASSIGN-* or TOK-BEARER;
   - any GAP-* category except GAP-PHONE-*, GAP-EMAIL-*, GAP-ID-*, GAP-TOK-*, GAP-WEBHOOK-*, GAP-PEM-*, GAP-JWT-UNSECURED, GAP-JWE, GAP-BEARER-PLAIN, GAP-AADHAAR-UNGROUPED, GAP-UPI-NAMED and GAP-CARD-19-GROUPED.

   The span's value must not:
   1. contain any of these, with case as written: `ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_`, `github_pat_`, `sk-`, `sk_live_`, `sk_test_`, `rk_live_`, `rk_test_`, `gsk_`, `hf_`, `glpat-`, `AIza`, `npm_`, `pypi-`, `SG.`, `hvs.`, `hvb.`, `ya29.`, `GOCSPX-`, `AKIA`, `ASIA`, `xox`, `eyJ`, `hooks.slack.com`, `discord.com/api`, `discordapp.com/api`, or `bot` followed by a digit; nor `wa.me/` in any case;
   2. contain a run of 8 or more digits in which each digit is followed by the next directly or after only spaces, `-`, `.`, `(`, `)` or `+`, with no letter or `_` directly before the run's first digit or after its last. A run never starts or ends between two adjacent digits, so `x1 23456789` holds the run `23456789` and `x123456789` holds none. This covers the unlabelled phone, card and Aadhaar shapes, the shortest of which is an 8-digit international number, and which the code finds only at word boundaries;
   3. contain an IBAN shape: 2 upper-case letters, 2 digits, then 11 to 30 upper-case letters or digits, optionally in groups joined by single spaces, with no letter, digit or `_` directly before or after it;
   4. contain an email shape: a letter, digit or `_`; then letters, digits or `. _ % + -`; up to 2 spaces or tabs, `@`, and up to 2 spaces or tabs; then dot-separated labels of letters, digits and `-`; then `.` and 2 or more letters;
   5. be R or P, as Appendix A defines them. GAP-ASSIGN-REFERENCE-LOOKALIKE is the reverse: its value must be R or P. R is applied without its "except in U-CFG" clause, so no context value contains `{` identifier `}`, whatever its value class.

   These shapes come from Appendix A, never from the redaction code, so a change to the code cannot change the corpus.
4. **Category checks.**
   - **Card rows.** A card row is four groups of 4 digits joined by one repeated separator (one space, two spaces or `-`), with no digit directly before or after it.
     - In every ORD-* category, no card row may pass PII-CARD-4X4's acceptance. That acceptance needs digits that are not all the same, a prefix and length in the table, and a passing Luhn check. A row that passes is card-like, and belongs to POL-CARD-ROW-LIKE.
     - In POL-CARD-ROW-LIKE, every policy span must be a card row that passes it.
   - **No second rule through a label.** These apply to an item that holds a span of the category named, whether untagged or tagged. Each label is matched as its Appendix A row defines it, with that row's case rule, boundaries and suffixes.
     - With a span of PII-CARD-4X4, PII-CARD-4-6-X or PII-CARD-PLAIN, the item contains none of PII-CARD-LABELLED's label words.
     - With a span of an unlabelled phone category, the item contains no phone label of PII-PHONE-LABEL-EN, -DE or -ZH. The unlabelled phone categories are PII-PHONE-INTL, -NANP, -IN-PREFIXED, -NATIONAL-0, -INTL-00, -FR and -IN-BARE10, and GAP-PHONE-NANP-SPACED, -INTL-DOTS, -NANP-BARE and -IN-55.
     - With a span of PII-AADHAAR or GAP-AADHAAR-UNGROUPED, the item contains none of PII-AADHAAR-LABELLED's labels (`aadhaar`, `aadhar`, `vid`).
   - **TOK-BEARER.** The value meets Appendix A's hiding condition: it is not P, and it is either (a) 12 or more hexadecimal digits that include a digit and a letter, or (b) at least 16 characters, G, and not a camel-case name as Appendix A defines one.
   - **GAP-BEARER-PLAIN.** The value holds only lower-case letters, or only digits. A digit value is neither 10 digits starting with 6 to 9 nor 13 to 19 digits that pass the card acceptance.
   - **PEM-PRIVATE-CUT.** The item ends with the span's `⟧`.
5. **Span edges.**
   - The character directly after a span, if there is one, is not a letter, a digit, `_` or `-`, so no span runs on into its context.
   - The character directly before a `JWT`, `JWT:unsecured` or `JWE` value is not a letter, a digit, `_`, `-` or `.`.
6. **NFC.** The item is in NFC form.
7. **No repeats.** The item's stored text differs from that of every earlier item of the split.

## Errors and reports

- **Order of work.** The generator reads the whole file and checks every template before it makes any item. It checks the file and line rules, the fields, the markup, the classes and their arguments, each kind's span requirements, the tags, and where EMAIL and PHONE may appear. Then it makes the items.
- **Errors.** It reports every error it finds, not only the first, in file order. Each report gives the line number, the template ID and the rule. If there is any error, the generator writes no corpus and no corpus hash, and a corpus with an error is never scored.
- **Redraws.** A failed attempt is not an error, but it is never silent. The report gives, for each template and each category, the number of failed attempts per item check.
- **Other reports.** These never stop the generator:
  - **Targets.** For each category and row, the report gives the number of templates (counting equal skeletons once, "Skeleton") and spans, against Appendix A's targets: 5 templates and 30 spans per covered row, 3 templates per known gap, and 30 items per ordinary category. It also gives the ordinary items in all, not counting the project-source fixture, against PROTOCOL.md's 1,000. An ordinary category may have more than 30 items.
  - **Duplicates.** The templates whose skeletons are equal.
  - **Shares.** The upper-case EMAIL share, and the number of fictional and generated North American numbers.
  - **Indentation.** Each ordinary category without an item that starts with a space or tab, which Appendix A asks for ("Ordinary").
- **IDs across files.** An `id` need be unique only within its file, because each split is generated, hashed and scored on its own.
- **Overlap with development.** To generate the held-out split, the generator also reads the development file; generating it without that file's templates is an error. It skips every held-out template whose skeleton equals a development template's, makes no items from it, and reports the skipped IDs and their number. The held-out hash covers the remaining templates. This is PROTOCOL.md's "No overlap with development".
- **Held-out errors.** Errors in the held-out file go back to the writer, who fixes them before the held-out hash is recorded. The number of fixes is recorded with the hash. No result exists at that point, so this is not the editing that PROTOCOL.md forbids.

**What the generator does not check.** These are the writer's responsibility:
- that an item stays inside its category's Appendix A form, including the names, separators and line shapes;
- that a bare item puts the token in prose;
- that an assigned item's name is neither S nor K (Appendix A, "Assignment rule"), as in `note = "…"`;
- that literal text holds nothing that makes a value a real credential, and builds no issuable SSN;
- that an email composed from character classes uses an ending its category allows.

A template outside its form is a defect. An item outside every covered form is a known-gap or OTHER item (Appendix A, "Conventions"), whatever its `category` says. The generator keeps the written category. A defect found before a split's hash is recorded is fixed in the template file. For the development split, a defect found after its hash is recorded but before any result on it is also fixed in the template file, as a new corpus version with a new hash (PROTOCOL.md, "The corpus"). A defect found after a result on the split is listed in the results file, with the template ID and the reason. Its items stay scored under the written category, and the results say which misses or alterations it accounts for. For a held-out split that is not yet retired, the results file gives only the number of defective templates per category; the IDs, the reasons and the misses they account for are added when the split is retired (PROTOCOL.md, "Reporting").

## Corpus hash

The corpus hash of PROTOCOL.md ("The corpus") is the SHA-256 of the byte stream below, written in lower-case hexadecimal.
- A `u64` is 8 bytes, big-endian.
- A `str` is its UTF-8 length as a `u64`, followed by its UTF-8 bytes.

The stream, in order:
1. `str`: `nexus-redaction-corpus-v1`.
2. `str`: the split, `development` or `held-out`.
3. `u64`: the seed.
4. `u64`: the number of generated items. Then, for each item in order:
   - `str`: its item ID;
   - `str`: its category;
   - `str`: its row, or the empty string if it has none;
   - `str`: its stored text;
   - `u64`: its number of spans;
   - for each span in order of position: `u64` its start and `u64` its end, as scalar offsets into the stored text with the end exclusive; then `str` its kind (`secret` or `policy`) and `str` its category.
5. `u64`: the number of project-source fixture lines, which is 0 for the held-out split. Then each line, in file order, as a `str`.

Every string and list carries its own length, so the stream is unambiguous. Any change to this serialisation is a new corpus version.

**The project-source fixture.** The fixture is `benchmarks/redaction/source-fixture.txt`, used by the development split only. It is UTF-8 with no byte-order mark, and its lines end with LF; a final LF ends the last line and does not start another, and may be left out. It has no header and no comments. Each line is one ordinary SRC-FIXTURE item, kept exactly as written, leading spaces and tabs included, with the item ID `SRC-FIXTURE#<n>`, where n is the line number counted from 1. A blank line, and any character this file forbids in an item ("Characters"), is an error. Each line must be in NFC form. Fixture lines given to the held-out split are an error.

## Skeleton

A template's skeleton is used in two places:
- to count near-duplicate templates once (PROTOCOL.md, "Statistics");
- to remove held-out templates that overlap the development split ("No overlap with development").

The skeleton is the template's category and row, with its item text changed in these steps:
1. Every placeholder, with its arguments, is replaced by its class name in braces. `{ALNUM:36}` and `{ALNUM:40}` both become `{ALNUM}`, and every `CHOICE` becomes `{CHOICE}`. `CAT` tags are kept whole.
2. Every space, tab and line break is removed, so templates that differ only in whitespace, indentation and line breaks included, have equal skeletons.
3. Everything else is kept as written: span markers, literal text and case. A literal brace stays doubled, as the file writes it, so a literal `{{DIGITS}}` never equals a `DIGITS` placeholder.

Two templates whose skeletons are equal, character for character, count as one template. Templates that differ only in an interchangeable neutral word have different skeletons, so finding those remains a human check.

## Examples

These show the format only and are not part of any split. The last one is held-out only.

```json
{"id": "TOK-GITHUB-CLASSIC/prose-1", "category": "TOK-GITHUB-CLASSIC", "row": "bare", "item": "Rotate the leaked token ghp_⟦{ALNUM:36}⟧ before the release.", "source": "GitHub Docs, \"About authentication to GitHub\""}
{"id": "TOK-GITHUB-CLASSIC/note-1", "category": "TOK-GITHUB-CLASSIC", "row": "assigned", "item": "note = \"ghp_⟦{ALNUM:36}⟧\"", "source": "GitHub Docs, \"About authentication to GitHub\""}
{"id": "ASSIGN-ENV-STRONG/export-1", "category": "ASSIGN-ENV-STRONG", "item": "export DB_PASSWORD=⟦{G:12-20}⟧", "source": "POSIX.1-2017, Shell Command Language"}
{"id": "ASSIGN-JSON-STRONG/config-1", "category": "ASSIGN-JSON-STRONG", "item": "{{\"db_host\": \"localhost\", \"password\": \"⟦{G:12-20}⟧\"}}", "source": "RFC 8259"}
{"id": "CRED-EMAIL-PASSWORD/login-1", "category": "CRED-EMAIL-PASSWORD", "item": "login ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧:⟦{G:10-16}⟧", "source": "No public format; generator follows the code's pattern. Address: RFC 5322 §3.4.1"}
{"id": "PII-CARD-4X4/receipt-1", "category": "PII-CARD-4X4", "item": "Paid with ⟦{CARD:visa:4-4-4-4}⟧, expiry 08/29.", "source": "ISO/IEC 7812-1 (Luhn check)"}
{"id": "PII-PHONE-NANP/call-1", "category": "PII-PHONE-NANP", "item": "Call me on ⟦{PHONE:NANP:paren}⟧ after six.", "source": "NANPA, North American Numbering Plan"}
{"id": "PII-PHONE-LABEL-DE/handy-1", "category": "PII-PHONE-LABEL-DE", "item": "Handy: ⟦{PHONE:LABEL}⟧ (nur werktags)", "source": "ITU-T E.164"}
{"id": "PEM-PRIVATE/block-1", "category": "PEM-PRIVATE", "row": "bare", "item": "Here is the deploy key:\n-----BEGIN PRIVATE KEY-----\n⟦{B64:64}\n{B64:40}⟧\n-----END PRIVATE KEY-----", "source": "RFC 7468"}
{"id": "ORD-TIMESTAMP/log-1", "category": "ORD-TIMESTAMP", "item": "2026-03-14T09:{NUM:0-59:2}:{NUM:0-59:2}Z request served in {NUM:10-999} ms"}
{"id": "ORD-CRED-REFERENCE/jinja-1", "category": "ORD-CRED-REFERENCE", "item": "vault_password: \"{{{{ vault_password }}}}\""}
{"id": "ORD-PASSTHROUGH/self-1", "category": "ORD-PASSTHROUGH", "item": "    self.password = password"}
{"id": "ORD-CARD-ROW/matrix-1", "category": "ORD-CARD-ROW", "item": "    row 4: {CHOICE:1|7|9}{DIGITS0:3} {DIGITS0:4} {DIGITS0:4} {DIGITS0:4}"}
{"id": "POL-EXAMPLE-EMAIL/io-1", "category": "POL-EXAMPLE-EMAIL", "item": "Input: email = \"⟦{EMAIL:example.com}⟧\""}
{"id": "POL-EXAMPLE-PHONE/io-1", "category": "POL-EXAMPLE-PHONE", "item": "Example 2: call ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP:dash}⟧"}
{"id": "POL-CARD-ROW-LIKE/matrix-1", "category": "POL-CARD-ROW-LIKE", "item": "    row 3: ⟦{CARD:visa:4-4-4-4}⟧"}
{"id": "OTHER/notes-1", "category": "OTHER", "item": "Found in the old deploy notes: ⟦{B64:40}⟧ (revoked on Monday).", "shape": "OTHER-AWS-SECRET-KEY: a 40-character AWS secret access key in prose, outside any assignment"}
```

Notes on the examples:
- **Spans and context.** In the PEM example, the span covers the key material across its line break, and the `BEGIN` and `END` lines are context. In the NANP example, the generator writes the `(` before the span.
- **Tags.** In the CRED-EMAIL-PASSWORD example, the address is a PII-EMAIL span and the password is the template's own span.
- **No placeholders.** The ORD-CRED-REFERENCE and ORD-PASSTHROUGH examples have no placeholder, so each makes one item. The first gives `vault_password: "{{ vault_password }}"`.
- **Generated numbers.** In the timestamp example, `NUM:0-59:2` gives two digits from `00` to `59`.
