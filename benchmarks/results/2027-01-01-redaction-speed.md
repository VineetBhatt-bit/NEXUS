# Screen redaction time on long lines (RED-SLOW-RUNS), 2027-01-01

Copyright (c) 2026 Vineet Bhatt.

**No corpus results.** This file records how long `ScreenPrivacy.redact` and its rules took on invented long lines
before and after one change to `Sources/NexusCapture/ScreenPrivacy.swift`, and the checks that the change leaves the
redaction's output unchanged. It is not a run of the redaction benchmark's protocol. The development corpus was used
only to check that the gate's reports did not change. No figure here is a privacy or coverage result.

The change was made in rounds on 2027-01-01 and finished on 2027-01-02. Every figure below was measured on the final
code, except the per-rule table under "Before", which comes from the first round's sweep of the same `47b1355` file,
and the figures said to come from earlier versions of the change.

## Setup

| | |
|---|---|
| Code | `47b1355` plus this uncommitted change, in a git worktree at `5178fef`, whose `ScreenPrivacy.swift` is byte-identical to `47b1355`'s. "Before" is that file, "after" the changed file. |
| Harness | a scratch Swift program, not committed. Both files were compiled into one binary as two renamed copies with their private members opened, so that each rule could be timed alone and every intermediate result compared, with `swiftc -O -wmo -swift-version 5`. |
| Build | optimized (`swiftc -O`, whole module) for every time below. The unit tests' growth ratios come from a debug build (`swift test`). |
| Timing | `DispatchTime`; the best of 3 runs of one call, or a single run when a run took over 0.2 s. Other work ran on the Mac during the sweep, so the sweep only screened and each shape it flagged was timed again alone. The final timing run had a one-minute load average of 2 to 4. |
| Mac | Mac16,8, Apple M4 Pro (8 performance and 4 efficiency cores), 24 GB |
| macOS | 27.4 (26D5036l) |
| Xcode, Swift | Xcode 27.3 (27C47); Apple Swift 6.4.4 |
| Shapes | 144,444 one-line texts, each repeated or filled to 12,000 and 48,000 UTF-16 units: a name (12 credential names), a separator (11) and one printable ASCII character as the repeated unit (12,540), or the name and separator once before a repeated character (12,540); the same with two characters for `pwd`, `PASSWORD` and `token` after `=` or `:` (54,150 each way); those with one of 8 characters at the line's end (no-break space, ideographic space, next line, line separator, zero-width space, combining acute accent, carriage return, space; 3,040); inside a string opened before the pairs (2,280); values that start or end with characters that are not ASCII, inside such a string and not (1,200); the first round's 176 units and 4,332 shapes of a keyword, a run and an end; and 36 shapes found during the work. |

## Before: rules whose time grew faster than the line

From the first round's sweep (2027-01-01, the same `47b1355` file and Mac), at 3,000 and 12,000 characters; a rule in
proportion to the length gives a ratio of about 4. The first seven rows time each rule alone. The last four time the
whole redaction and were found by reading the patterns for quantifiers that overlap and by timing more pair shapes.

| Rule | Shape | 3,000 | 12,000 | Ratio |
|---|---|---|---|---|
| Assignment pairs (`name = value`), checking each pair | `pwd:` repeated | 0.700 s | 11.32 s | 16.2 |
| Assignment pairs, the pattern alone | `a-` repeated | 0.181 s | 2.895 s | 16.0 |
| Spaced assignment (`ENV PASSWORD value`), the pattern | `a-` repeated | 0.0505 s | 0.802 s | 15.9 |
| Spaced assignment, checking each match | `a ` repeated | 0.0075 s | 0.0728 s | 9.7 |
| URL password (`scheme://user:pw@`) | `a-` repeated | 0.0314 s | 0.494 s | 15.7 |
| Connection-string password | `pwd=x;` repeated | 0.0025 s | 0.0242 s | 9.6 |
| Example-line check of the phone and email rules | `01 ` repeated | 0.0007 s | 0.0094 s | 14.5 |
| PEM block, spaces after `BEGIN` or `END` | `-----BEGIN`, spaces, `x` | 0.0724 s | 1.126 s | 15.5 |
| Dashless key BEGIN line, spaces after the label | `BEGIN RSA PRIVATE KEY`, spaces, `x` | 0.0456 s | 0.726 s | 15.9 |
| Placeholder check (`MY_API_KEY`) | `PASSWORD=`, `KEY` repeated, `!` | 0.129 s | 2.063 s | 16.0 |
| Pairs with nothing between them whose values are code | `password=a(` repeated | 0.150 s | 2.345 s | 15.7 |

The later rounds found more shapes by timing pair shapes and by sweeps of the shapes above: a connection-string `{`
that no `}` closes, values whose code-or-secret checks read the whole value, a no-break space at the line's end, values
that start with a character that is not ASCII, inside a string or not, and a character that is not ASCII at the end of
values that are paths or references. All of them are in the table under "After", with the whole redaction's time
before and after.

Two rules took time growing exponentially, not with the square. The Bearer rule's camel-case check tried every way of
splitting a run of capitals or digits into words:

| `Bearer` value | Before | After |
|---|---|---|
| 20 capitals and `a` | 0.030 s | 0.0001 s |
| 24 capitals and `a` | 0.311 s | 0.0001 s |
| 26 capitals and `a` | 0.954 s | 0.0001 s |
| `Abcdefgh`, 14 digits and `a` | 0.131 s | 0.0000 s |
| `Abcdefgh`, 16 digits and `a` | 0.905 s | 0.0000 s |
| `Abcdefgh`, 18 digits and `a` | 5.977 s | 0.0001 s |
| `AAAAaa` 6 times, then `Aa` (45 characters) | 0.0045 s | 0.0001 s |
| 48,000 capitals and `a` | not timed | 0.063 s |

The email pattern went back into the domain's labels when the address's ending failed, and each label doubled the
time. The differential check found it when a generated string did not finish:

| Text | Before | After |
|---|---|---|
| `x@`, 19 labels `ab.`, then `1` | 0.074 s | 0.0000 s |
| `x@`, 21 labels `ab.`, then `1` | 0.296 s | 0.0001 s |
| `x@`, 23 labels `ab.`, then `1` | 1.174 s | 0.0001 s |
| `x@`, 24 labels `ab.`, then `1` | 2.336 s | 0.0001 s |

## The change

- **Lines read once.** Each match needed its line from `NSString.getLineStart`, which reads the whole line. The
  line table finds every line once, and each line's example-prefix check is made once.
- **Runs of names.** The assignment, spaced-assignment and URL-password patterns tried a run of names joined by `.` or
  `-` from each name, and each try read the rest of the run. Every start in a run reaches the same end, so when the
  first start fails, they all fail. Each pattern now takes the name possessively and has an alternative without groups
  that takes the run, or, in the assignment pattern, the part of it before the letters at its end, which can still
  start a two-word name (`api key`). A match without the groups is skipped.
- **Pairs.** The assignment rule copied the rest of the line for every pair and read it several times. Now:
  - the value's range is found without copying;
  - a line already hidden is not checked again;
  - the text before a pair (example prefix, open quote, start of a YAML or header line) is read once a line;
  - a weak name (`token`, `pwd`) whose value has no number and not both cases, read from per-character facts that
    hold for any script, is skipped;
  - for ASCII values, only the part that `classify` reads is copied: the value is cut where `classify` stops, between
    two ASCII characters, worked out step by step as `classify` reads (trimming, a type annotation after `:`, a quoted
    value, a scheme word, the token, and the word count when the token is all letters);
  - a token that `classify` calls code whatever else it holds is recognized from tables without being read: a bracket,
    `&`, a reference (`$x`, `@x`, `:x`, `%s`) or a path.
- **Whole-value checks from tables.** When `classify` would read 64 or more characters of an ASCII value, the checks
  it makes on the whole token or quoted text (a reference such as `$(`, `\(`, `{{`, `{}` or `{1}`, a placeholder such
  as `your-`, `...` or `<…>`, a dotted reference, an identifier, a type name, letters, digits, case and spaces) and the
  closing quote are answered from next-position tables built once for the text (`ValueTables`), so a value is not
  copied or read again for each pair on its line.
- **The end of the line.** Whitespace that `classify` trims from a value's end, such as a no-break space at the end of
  the line, is no longer read. One such character sent every value on the line back to the slow path.
- **Values with other characters.** A long value that the ASCII reading cannot place is cut after its first 16, 64 or
  256 characters, at the first place where an ASCII character that is not whitespace is followed by another ASCII
  character, which is always a character boundary; the last window is searched to the value's end, so that a pair
  whose next ASCII characters are far away is still cut, at the next name at the latest. The cut is used only when a
  check that follows `classify` step by step finds that the kind cannot change after it:
  - outside a string: the type annotation after `:`, a quote, a scheme word, the token and the word count, or a token
    whose start (a path or a reference) or a bracket in it already makes the value code;
  - when the separator is inside a string: a closing quote inside the part, three or more words (a message), or a
    reference; and for a weak name, whitespace other than a space, which keeps the value from looking generated, so
    that the pair is no credential whatever the kind.
- **Connection-string `{…}` values.** The pattern matched `\{[^}\n]*\}` and read to the line's end for every `{` that
  no `}` closed. It now matches the `{` alone, and a scan finds the `}`, remembering a stretch found to hold none, so
  that no `{` in it is read again.
- **Email domains.** Each label of the domain is an atomic group. In a match every label is the whole run of letters,
  digits and `-` before its dot, so the matches are the same, and the pattern no longer goes back into the labels when
  the ending fails.
- **The word before a spaced name** (`API` in `Your API key is …`) is read from a window ending at the name, not from
  the line's start, and only when the value looks generated and the name alone is not strong.
- **Possessive quantifiers** where two quantifiers could share characters and no split could change the match: the
  whitespace after `BEGIN` and `END` in the PEM pattern, the spaces after the label and after each dash in the dashless
  key BEGIN line, the runs in the camel-case check, and the placeholder check written as a whole-text test followed by
  a search for the word.

## After

- **Sweep, 144,444 shapes, whole redaction,** at 12,000 and 48,000 characters. Other work ran on the Mac (load average
  about 13 to 33), so 372 shapes were flagged for a ratio over 8 or more than 0.25 s at 48,000 characters; none took
  more than 0.25 s at 12,000. Each was timed again alone (one-minute load average 3.7), the best of 5 runs at 12,000,
  48,000 and 96,000 characters. 364 were within both limits. 8 took 0.25 to 0.34 s at 48,000 characters, with ratios of
  4.0 to 4.1 from 12,000 to 48,000 and about 2.0 from 48,000 to 96,000, so their time grows in proportion to the line;
  timed once more, 7 of them were again over 0.25 s ("Still slower" below). Among the 364, the largest ratio from
  12,000 to 48,000 characters was 4.1, the largest from 48,000 to 96,000 2.09, and the longest time at 48,000
  characters 0.247 s. The sweep did not include the shapes found afterwards that still grow with the square of
  the line's length ("Still slower").
- Sweeps of earlier versions of the change found what the last fixes are for: 11 shapes of pairs whose values are paths
  or references, repeated, then a combining acute accent (3.5 to 7.7 s at 12,000 characters), and, among the 1,200
  shapes added last, pairs whose values start with characters that are not ASCII, most of them inside a string (2.3 to
  7.4 s at 12,000 characters). Timing earlier versions found two more: a pair inside a string whose value starts with `é`
  (`x = "password: é(…`, 35 s at 48,000 characters) and pairs whose next ASCII characters are more than 512 characters
  away (2.1 s).
- **Each rule alone** was timed in the first round, on its code, for 176 shapes; it was not repeated on the final code.

The whole redaction, before at 3,000 and 12,000 characters and after at 3,000, 12,000 and 48,000 (one-minute load
average 2 to 4):

| Shape | Before, 3,000 | Before, 12,000 | After, 3,000 | After, 12,000 | After, 48,000 |
|---|---|---|---|---|---|
| `pwd:` repeated | 0.760 s | 11.97 s | 0.0026 s | 0.010 s | 0.040 s |
| `pwd=` repeated | 0.698 s | 10.97 s | 0.0039 s | 0.015 s | 0.058 s |
| `token=é` repeated | 1.045 s | 16.61 s | 0.0034 s | 0.013 s | 0.052 s |
| `password=` repeated | 0.317 s | 4.998 s | 0.0027 s | 0.011 s | 0.041 s |
| `a-` repeated | 0.280 s | 4.465 s | 0.0017 s | 0.0064 s | 0.027 s |
| `a.b` repeated | 0.187 s | 2.977 s | 0.0015 s | 0.0058 s | 0.023 s |
| `apiKey=<` repeated | 0.204 s | 3.102 s | 0.0019 s | 0.0075 s | 0.030 s |
| `password=a(` repeated | 0.144 s | 2.294 s | 0.0031 s | 0.012 s | 0.049 s |
| `pwd=x;` repeated | 0.072 s | 1.083 s | 0.0037 s | 0.014 s | 0.057 s |
| `Pwd=x;Server=y;` repeated | 0.031 s | 0.463 s | 0.0031 s | 0.012 s | 0.050 s |
| `-----BEGIN`, spaces, `x` | 0.070 s | 1.101 s | 0.0009 s | 0.0037 s | 0.015 s |
| `PASSWORD=`, `KEY` repeated, `!` | 0.128 s | 1.989 s | 0.0026 s | 0.010 s | 0.039 s |
| `x@`, `a-` repeated, `a!` | 0.283 s | 4.458 s | 0.0017 s | 0.0066 s | 0.027 s |
| `pwd={` repeated | 0.405 s | 6.380 s | 0.0022 s | 0.0087 s | 0.034 s |
| `PASSWORD=$(` repeated | 0.057 s | 0.888 s | 0.0024 s | 0.009 s | 0.037 s |
| `PASSWORD=\(` repeated | 0.077 s | 1.207 s | 0.0025 s | 0.010 s | 0.040 s |
| `PASSWORD:${` repeated | 0.053 s | 0.835 s | 0.0020 s | 0.0075 s | 0.029 s |
| `password=your-` repeated | 0.112 s | 1.761 s | 0.0023 s | 0.0093 s | 0.037 s |
| `PASSWORD=<a>` repeated | 0.101 s | 1.585 s | 0.0024 s | 0.0091 s | 0.036 s |
| `password=a...` repeated | 0.103 s | 1.619 s | 0.0022 s | 0.0083 s | 0.032 s |
| `PASSWORD=a{1}` repeated | 0.084 s | 1.319 s | 0.0029 s | 0.012 s | 0.045 s |
| `PASSWORD=a{}` repeated | 0.081 s | 1.273 s | 0.0028 s | 0.011 s | 0.044 s |
| `PASSWORD=a${` repeated | 0.041 s | 0.635 s | 0.0024 s | 0.010 s | 0.038 s |
| `"`, then `password=a ` repeated | 0.100 s | 1.539 s | 0.0034 s | 0.013 s | 0.053 s |
| `x = "`, then `password=a ` repeated | 0.098 s | 1.518 s | 0.0034 s | 0.013 s | 0.054 s |
| `password=a(` repeated, then a no-break space | 0.141 s | 2.210 s | 0.0049 s | 0.020 s | 0.078 s |
| `password=é(` repeated | 0.291 s | 4.546 s | 0.0070 s | 0.028 s | 0.109 s |
| `Pwd=é;Server=y;` repeated | 0.145 s | 2.261 s | 0.0071 s | 0.028 s | 0.114 s |
| `password=é ` repeated | 0.196 s | 3.110 s | 0.0089 s | 0.035 s | 0.138 s |
| `Pwd:é;Server:y;` repeated | 0.188 s | 2.950 s | 0.0070 s | 0.027 s | 0.107 s |
| `password:é ` repeated | 0.258 s | 4.061 s | 0.0083 s | 0.033 s | 0.133 s |
| `Secret=é ` repeated | 0.239 s | 3.741 s | 0.0080 s | 0.032 s | 0.126 s |
| `token=日本(` repeated | 0.366 s | 5.731 s | 0.0026 s | 0.011 s | 0.042 s |
| `PASSWORD=/` repeated, then a combining acute accent | 0.303 s | 4.790 s | 0.0073 s | 0.028 s | 0.110 s |
| `PASSWORD:$` repeated, then a combining acute accent | 0.298 s | 4.683 s | 0.0068 s | 0.026 s | 0.103 s |
| `password=$a` repeated, then `é` | 0.212 s | 3.325 s | 0.0062 s | 0.024 s | 0.096 s |
| `password=`, `é(` 300 times, repeated | 0.010 s | 0.108 s | 0.0047 s | 0.017 s | 0.067 s |
| `password=é(`, `é` 600 times, repeated | 0.010 s | 0.114 s | 0.0042 s | 0.015 s | 0.062 s |
| `x = "`, then `password: é(` repeated | 0.188 s | 2.966 s | 0.0075 s | 0.030 s | 0.119 s |
| `x = '`, then `Pwd:é;Server:y;` repeated | 0.177 s | 2.775 s | 0.0028 s | 0.011 s | 0.043 s |
| `x = "`, then `password=$a` and a combining acute accent repeated | 0.207 s | 3.222 s | 0.0071 s | 0.028 s | 0.112 s |
| `x = "`, then `Pwd=a` no-break space `b` repeated | 0.342 s | 5.365 s | 0.0090 s | 0.035 s | 0.142 s |
| `x = "`, then `Pwd: ` and a combining acute accent repeated | 0.584 s | 9.294 s | 0.011 s | 0.040 s | 0.159 s |
| `Pwd: ` and a combining acute accent repeated | 0.502 s | 8.044 s | 0.019 s | 0.075 s | 0.303 s |
| `password: a` no-break space `b` repeated | 0.077 s | 3.340 s | 0.018 s | 0.076 s | 0.309 s |
| `PASSWORD: a` no-break space `b` repeated | 0.077 s | 3.375 s | 0.018 s | 0.077 s | 0.313 s |
| `pwd: é;Server=y;` repeated | 0.181 s | 2.853 s | 0.016 s | 0.065 s | 0.265 s |
| `Pwd: é` repeated | 0.470 s | 7.360 s | 0.015 s | 0.060 s | 0.242 s |
| `Pwd: é;Server=y;` repeated | 0.181 s | 2.846 s | 0.016 s | 0.066 s | 0.265 s |
| `Pwd = ` and a combining acute accent repeated | 0.194 s | 5.387 s | 0.018 s | 0.070 s | 0.286 s |
| `x@`, `ab.` repeated, `1` | not timed | not timed | 0.0017 s | 0.0072 s | 0.030 s |

## Still slower

Two kinds of shape remain slower than the rest, both timed on the final code.

**In proportion to the length, but slower.** Eight shapes of the sweep took more than 0.25 s at 48,000 characters
when timed alone, seven of them again when timed once more (0.24 to 0.34 s in the runs above), though their time grows
in proportion to the line's length: many pairs with a separator of `: `, `=` or ` = ` whose values hold a character
that is not ASCII, such as `password: a` no-break space `b` and `Pwd: ` with a combining accent repeated (0.31 s; the
last rows of the table above). Each pair's value is cut after its first 16 to 64 characters and the cut is classified,
and that fixed cost for each pair, not the line's length, makes them slower than the ASCII shapes: the assignment rule
takes 0.22 to 0.29 s of the time. Making them faster would mean making `classify` itself cheaper for each call, a
separate change. A reviewer found one more of this kind: `password=a` no-break space `b ` repeated, timed here at
0.075 s at 12,000 characters, 0.152 s at 24,000 and 0.310 s at 48,000.

**Still growing with the square of the line's length.** Two reviewers of the change found these shapes, or their
families, after the sweep, and the sweep's 144,444 shapes did not include them: in none of its shapes is a pair
repeated whose value is quoted and starts with a character that is not ASCII, or whose value holds such a character
together with `...`, `…`, `your-`, `your_`, `${`, `{{`, `{0}` or `<…>`. They were timed alone on 2027-01-02, whole redaction, in the same optimized harness, one run for each size.
The first run started at a one-minute load average of 1.0 and ended at about 5, when other work started on the Mac. A
second run, at a load average of 4 to 9, timed the old code and the new at 12,000 characters, and timed again the last
two rows, whose first timings were uneven (3.82, 12.08 and 47.22 s; 4.55, 12.36 and 39.67 s). Each doubling of the
line took 3.8 to 4.4 times as long, and 48,000 characters 14.8 to 16.7 times as long as 12,000:

| Shape | After, 12,000 | After, 24,000 | After, 48,000 | Second run at 12,000: before, after |
|---|---|---|---|---|
| `Pwd="é;` repeated | 0.984 s | 3.774 s | 14.85 s | 2.864 s, 1.216 s |
| `Pwd='é;` repeated | 0.973 s | 3.817 s | 15.15 s | 2.791 s, 1.104 s |
| `Pwd="é,` repeated | 0.997 s | 3.881 s | 15.32 s | 2.767 s, 1.088 s |
| `Pwd="é;x` repeated | 0.890 s | 3.409 s | 13.34 s | 2.413 s, 0.951 s |
| `Pwd="é` repeated | 1.187 s | 4.556 s | 17.99 s | 3.229 s, 1.269 s |
| `password=é...` repeated | 2.283 s | 8.806 s | 34.61 s | 3.171 s, 2.444 s |
| `PASSWORD=é${` repeated | 1.791 s | 6.840 s | 26.90 s | 2.766 s, 1.912 s |
| `token=éA1...` repeated | 2.490 s | 9.613 s | 37.86 s | 3.470 s, 2.641 s |
| `PASSWORD=<é>` repeated | 2.447 s | 9.491 s | 37.23 s | 3.429 s, 2.568 s |
| `password=your-é` repeated | 2.464 s | 9.578 s | 37.54 s | 3.224 s, 2.589 s |
| `x = "`, then `password:é...` repeated | 1.691 s | 6.511 s | 25.86 s | 2.604 s, 1.766 s |
| `x = "`, then `password:é…` repeated | 2.324 s | 8.840 s | 35.08 s | 3.380 s, 2.386 s |
| `DB_PASSWORD=é{{` repeated | 1.532 s | 5.950 s | 23.11 s | 2.249 s, 1.553 s |
| `API_KEY=é{0}` repeated | 2.057 s | 7.879 s | 31.20 s | 2.973 s, 2.065 s |
| `password=éx...y` repeated | 2.073 s | 7.984 s | 31.04 s | 2.747 s, 2.101 s |
| `password=...é` repeated | 2.388 s | 9.155 s | 39.91 s | 3.175 s, 2.415 s |
| `password=é…` repeated (second run) | 3.130 s | 12.35 s | 49.97 s | 4.027 s, 3.102 s |
| `password=your_é` repeated (second run) | 2.941 s | 11.48 s | 43.46 s | 3.295 s, 2.570 s |

They form two groups, all pairs whose values hold a character that is not ASCII:

- a weak name (`Pwd`) whose value is quoted (the first five rows);
- a value whose token runs on and holds `...` or `…`, starts with `your-` or `your_`, or, after an upper-case name
  (`PASSWORD`, `DB_PASSWORD`, `API_KEY`), holds `${`, `{{` or `{0}` or is written `<…>`.

The assignment rule takes nearly all the time: at 12,000 characters, 1.22 s of 1.39 s for `Pwd="é;` and 2.44 s of
2.47 s for `password=é...`. One reviewer traced it to the window check, which decides only when the token ends inside
the cut, starts as code, or holds a bracket or `&`. For these values it decides at no window, so each pair's value is
copied and classified to the line's end. That reading was not checked further here. The change made these shapes 1.25
to 2.55 times faster at 12,000 characters but left them growing with the square; it does not fix them. The old and new
code gave the same output on each of them at 2,000 characters, except the two after `x = "`, which were not compared.

Shapes of the same families timed alongside grew in proportion to the length: `password=é` followed by `$(`, `\(`,
`{}` or `{{` repeated, with a lower-case name, and `password=your<é` repeated, each about 0.09 s at 48,000 characters,
and `password=your é` repeated, 0.244 s.

What was not measured: texts of many lines, lines that mix many different shapes, characters other than the ones
named here, and other values that hold a character that is not ASCII together with something that makes the token
code wherever it stands.

## The output did not change

- **Differential check** (scratch harness, not committed). Old and new code were run on generated strings and every
  result was compared: the match ranges of the URL-password, spaced-assignment and assignment patterns (value ranges
  included), the line table against `getLineStart` at every position, and, for every credential-named pair, the open
  quote, the example prefix, the start-of-line flag, the weak-name skip (it must never skip a credential), the kind
  `classify` gives to the cut value, or the kind worked out from tables, against the kind of the whole value, and the
  window check on its own for every pair (its cut, or its finding that the value is code or, for a weak name, no
  credential). Then the connection-string passwords and the hidden assignment lines each alone, and
  `sensitiveRanges` and `redact` as a whole.
  - Final code: 2,926,846 strings, 0 differences. Each generator is biased to one changed part, and each ran with
    the tables used from 64 characters, as shipped, and from 0 characters, so that short values take the table path
    too: long tokens and values after pairs 305,585 (tokens) and 306,450 (brackets, quotes and references); values that
    start with other characters 301,881; connection strings 303,997; assignment pairs 303,222; URL schemes 300,000;
    spaced names 304,208; line breaks and example lines 301,514; emails 300,000; and, in one run each, weak names in
    several scripts 99,989 (tables from 0 characters) and values in other scripts 100,000 (from 64). Strings with 18 or
    more capitals or digits in one run, or 14 or more domain labels in a row, were left out (69,154), because the old
    camel-case check and the old email pattern would not finish on them.
  - The email pattern alone: all 10,761,678 domains of up to 7 characters over `a`, `1`, `-`, `.`, `_`, `(`, `:`, `/`
    and a space after `x@` and after `a.b @ `, in each of the two runs, and 300,000 random strings, which were also
    compared whole; 0 differences.
  - 6,000 probes of the window check (values that decide a scheme word, a type annotation, a bracket or a word count
    only after the first window, with combining marks, characters equal to a quote or `;` under Unicode equivalence,
    and surrogate pairs), in each of the two runs: 0 differences.
  - Earlier rounds, on earlier versions of the change, found defects, all fixed before the final round, each with a
    unit test: a value cut just after a carriage return lost it to trimming; the code-token test read `=>` and a
    combining mark as `=>`, though they are one character; and the table path assumed that ICU's `$` matches before a
    final line break, which `range(of:options:)` does not.
- **The gate** (`RedactionBenchmarkTests.BenchmarkRunTests`, debug): its reports, failure lists, privacy line and gate
  output are byte-identical, run-time lines left out, to a run on `47b1355`'s `ScreenPrivacy.swift` (2,436 lines each).
  "The gate passes." The baseline was not rewritten.
- **Unit tests** (`RedactionTests`, real redaction, nothing mocked): 38 pass on the final code, 9 of them new in this
  change: seven that time long lines (names and pairs, whole-value checks, unclosed `{`s at 32,000 characters, runs
  after key words, values with other characters, a `Bearer` run, a domain of many labels) and the two lists of lines in
  both directions, secrets that must stay hidden and code that must stay as it is. In a run with little else on the Mac,
  the largest growth ratio was 4.17 against a limit of 8; with other work on the Mac it reached 6.01.
  On `47b1355`'s file all seven timing tests fail: names and pairs on 12 of its 14 shapes (`a ` and `9876543210 ` pass),
  whole-value checks on 23 of 23, values with other characters on 7 of 7, runs after key words on 5 of 5 (ratios 9.35 to
  23.41 against the limit of 8), unclosed `{`s on both shapes, and the `Bearer` and domain tests on their time limit of
  0.5 s (30 capitals 15.2 s, `Abcdefgh` and 18 digits 8.8 s; 25 labels 6.9 s and 7.2 s). Both lists in both directions
  pass on `47b1355`'s file, as their cases are the old behaviour, and so do the 29 tests that were there before.
- **Mutation check:** 28 mutants of the change, each run against `RedactionTests` with the final test file: 25 killed.
  Timed in the optimized harness, the performance mutants are slow again: tables off (`password=your-` at 48,000
  characters 28.8 s), the end-of-line clamp removed or off by one (`PASSWORD=$(` and a no-break space, 5.6 and 5.7 s
  against 0.068 s), no memory of an unclosed `{` (`pwd={` 0.039 s at 12,000 characters and 0.51 s at 48,000), labels not
  atomic (24 labels 1.27 s), the window check off (`password=é(` 57.7 s) or without its reference rule inside a string
  (34.9 s), and the old words guard put back (`Pwd: ` and a combining accent, 91.8 s). Three survive the unit tests:
  - the first domain label not atomic. It gave no difference on the differential runs and no slowdown (24 labels
    0.0001 s, 48,000 characters 0.032 s): only the repeated labels could be tried again, so it is equivalent;
  - a domain label allowed to end in `-`, which the email differential kills (10 differences), and
  - the window cut allowed after whitespace, which the differential of values with other characters kills (2
    differences: a scheme word after two spaces). No unit test has these two shapes.
