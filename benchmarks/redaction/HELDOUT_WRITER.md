# Held-out writer record

Copyright (c) 2026 Vineet Bhatt.

This file records how the held-out split of the redaction benchmark is written (PROTOCOL.md, "Held-out split"). It is
committed before anything is written or generated, and a dated line is added at the end of each later step, so
`git log` shows the order. It names no held-out template and holds no held-out text.

## Decisions

The owner decided on 2026-12-12 that an agent session writes the split (PROTOCOL.md, "Decisions for the owner", item
1). The owner settled the rest on 2026-12-18, before any template was written:

- **Model.** Claude Opus 5.5 (`claude-opus-5-5`), training cutoff June 2026 as its vendor states it (not checked).
  That is before this repository's first commit (`0a26599`, 2026-11-29), so the model is not known to have seen the
  rules or the development split in training. The first commit is an import of earlier work, so parts of the rules may
  be older than it, and when the repository became public is not recorded here. The model shares a model family with
  agents that wrote the rules and drafted Appendix A (PROTOCOL.md, Appendix A, "How this appendix was checked"). Any
  helper the writer starts uses the same model.
- **Isolation.** The writer works in a separate standard macOS account, in a folder that holds only the files listed
  under "What the writer gets", with no access to the owner's account (whose home folder is set to mode 700) and no
  shell, web or connector tools. Step 4 records the account, the folder, its settings and a probe showing every
  forbidden route refused. The only place outside its folder that the writer may read or write is the exchange
  folder `/Users/Shared/nexus-heldout-exchange/`: it writes each delivery there with its own file tools and reads the
  check's report there.
- **Checks.** The owner runs the held-out check (`HeldOutCheckRunTests`) on each delivery from Terminal in the owner's
  account, while no agent session runs there. The check's report goes to the exchange folder for the writer; agents see
  counts only.
- **Seed.** `4382014342385616698`: the first 8 bytes, read big-endian, of the SHA-256 of the UTF-8 text
  `nexus-redaction-held-out-seed-v1` (digest
  `3cd00ad3d68fc73ae49f9bd4301ad0d109688746b31066b0817e7505a2424585`). The same rule gives the development seed
  `5240278010183294023` from `nexus-redaction-development-seed-v1`. It is fixed in this file's first commit, before
  any delivery is generated.
- **Writer fixes.** The run log's "Writer fixes before the hash" counts the templates added, removed or changed between
  the first delivery and the final one, as the check counts them with `NEXUS_BENCH_HELDOUT_CHECK_PREVIOUS` set to the
  first delivery. The owner keeps the first delivery unchanged for this. The number of delivery rounds is recorded
  beside it here.
- **Generator commit.** The run log records the commit at which the hash is computed, in a clean checkout. A generator
  change that alters any held-out item retires the split (PROTOCOL.md, "Tied to the generator").
- **Transcript.** The writer's session transcript, with any helper's, is kept by the owner outside the repository with
  the templates (PROTOCOL.md, "Held-out split": "its transcript kept"). Where it is kept is recorded here at step 7;
  whether it is published with the templates when the split is retired is the owner's decision.

## What the writer gets

- `PROTOCOL.md`, version 2, as at commit `6a7c62c` (SHA-256 `2b540e8d5bf17a7e2f4d8da4e3465cffb7fb243518a89044a756ba580e021964`).
- `TEMPLATE_FORMAT.md`, as at commit `549a392` (SHA-256 `d974f5298508fbc56cf798da07f7f5b56eca39fe3c97e80d231d2bda3c913de3`).
- `BRIEF.md`, a byte-for-byte copy of benchmarks/redaction/HELDOUT_BRIEF.md (SHA-256
  `6a5bec6ce42f661599168dc6f188eb46451122b11920521469deaf3b8f36b2f6`). The writer's session opens with the message
  "Read BRIEF.md and do the task."
- The documents benchmarks/redaction/HELDOUT_SOURCES.md marks "confirmed", each saved as a file in `sources/` as its
  publisher served it on 2026-12-18, and `SOURCES.md`, a list of each file's name, document, URL and SHA-256 and
  nothing else. Two exceptions:
  - AWS's S3 pages on query-parameter authentication (S3-PRESIGN) are built by script, so a saved copy holds no
    content, and AWS's S3 API Reference PDF does not contain that section. They are not supplied; GAP-QUERY-NAMES also
    cites RFC 6749, OpenID Connect Core and Google Cloud Storage's V4 signing pages, which are supplied.
  - The Swift book's web pages are built by script too, so the writer gets the book's source chapter "The Basics" from
    the swiftlang/swift-book repository at commit 16a2a4caa408c86fc85bde1e1dfff4745b6e454c instead.
- `.claude/settings.json`, the folder's permission settings (step 4).

Every file of the writer's folder, 124 in all, is listed with its SHA-256 in
benchmarks/redaction/HELDOUT_WRITER_FILES.sha256.
- `iban.dat`: python-stdnum's `stdnum/iban.dat` at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff.

`BRIEF.md` and `SOURCES.md` are additions to the folder's contents that PROTOCOL.md lists ("Where it is written").
The writer creates `heldout-templates.jsonl` and `NOTES.md` there. It is not given the repository, docs/CAPTURE.md, any source file, any results file, the development templates
or the documents HELDOUT_SOURCES.md marks "not obtained" or "sold".

## Known limits of what the writer reads

- Appendix A gives every category's exact form and cites the lines of the redaction code it was mapped from. The
  writer therefore sees where the rules' boundaries lie (PROTOCOL.md, Appendix A, "Limitations").
- PROTOCOL.md also gives the writer facts from development work:
  - the earlier probe figures in "Why" (leak lines caught, ordinary lines changed);
  - that temporary probes of the development split found every template inside its form, apart from the partial
    exposure GAP-URL-PASSWORD-RAW's row describes, and that the ordinary items' outcomes were seen;
  - Appendix A's list of false-alteration sources found in mapping;
  - the development seed, size and hash, and the names and commits of the development results files (version 2).

  These are aggregate figures and facts from mapping the code, not failures of individual templates, but they come
  from development, and the held-out results cannot rule out their influence.

## Steps

| Step | Date | What |
|---|---|---|
| 3 | 2026-12-18 | This record, the seed and the brief, committed before anything is written. |
| 4 | 2026-12-18 | The owner approved the downloads. The writer's folder was prepared in `/Users/Shared/nexus-heldout-staging/writer-folder/`: 119 documents and `iban.dat` (49 MB), the protocol files, the brief, `SOURCES.md` and the settings, listed in HELDOUT_WRITER_FILES.sha256. The account, the exchange folder and the isolation probe follow. |
