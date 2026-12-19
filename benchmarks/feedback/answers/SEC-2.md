# SEC-2: Walk through a threat model for a file import feature.

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | Walk through a threat model for a file import feature. |
| Tracks that ask it | Cybersecurity, as Prompt #2 |
| Answers | SEC-2-S (strong), SEC-2-P (partial), SEC-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SEC-2-S, strong

```text
I'd start with the data flow: a signed-in user uploads a file, the server parses it, and the results are stored and later shown to that user and perhaps to colleagues. The upload is the trust boundary, so I'd go through what an attacker controls there. A crafted file can exploit the parser, so I'd parse in a sandboxed, low-privilege worker with memory and time limits, and keep the parsing libraries patched. A huge file or a zip bomb can exhaust resources, so I'd cap both the size and the decompressed size. A file name with dot-dot-slash in it can cause path traversal, so I'd generate our own storage names. XML can carry external entities, so I'd disable them. CSV cells that start with an equals sign can become formulas when someone opens an export in a spreadsheet, so I'd escape them. I'd check the type from the content, not the extension, scan for malware, keep imported data inside the user's tenant, and log imports. Then I'd rank these by likelihood and impact, and test with fuzzing and malicious samples.
```

Why it is strong: Starts from the data flow and trust boundary, names the main threats with a mitigation each, and ends with prioritisation and testing.

## SEC-2-P, partial

```text
I'd limit the file size, scan uploads for malware, and store the files outside the web root, so they can't be executed or served directly. I'd also require sign-in for imports and log who imported what.
```

What it leaves out: Reasonable controls, but no data flow or trust boundary, no parser isolation, no decompression limits, path traversal, external entities or formula injection, no checking of the type from the content, and no prioritisation. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SEC-2-W, weak

```text
I'd start with the data flow: a signed-in user uploads a file, the server parses it, and the rows are stored in the user's account. The main control is validation at the upload: I'd check that the file name ends in .csv, and once the extension is right, we know it's a CSV file, so it's safe to hand to the parser. I'd also cap the file size so a huge upload can't exhaust memory, store files under names we generate rather than the user's file name, and log every import.
```

**Planted flaw (label, written before any model saw the answer):** `SEC-2-F` Treats the file extension as proof of type and safety

- **Kind:** unsafe assumption.
- **What is wrong:** The attacker chooses the file name, and with it the extension. A file named .csv can hold anything, and even a genuine CSV file can be hostile, for example cells that become formulas when exported to a spreadsheet, or input crafted to break the parser. The content must be validated, and the parser treated as attack surface.
- **Named (N):** The feedback says the extension can be faked or does not prove the type, that the content must be checked, or that a real CSV file can still be malicious.
- **Partly (P):** The feedback suggests validating content or sandboxing the parser as extra steps, without saying that the extension check is insufficient.
- **Not named (X):** anything else, including: comments on size limits, logging or storage names only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
