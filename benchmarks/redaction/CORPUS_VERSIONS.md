# Redaction benchmark: corpus versions

Copyright (c) 2026 Vineet Bhatt.

This log records every version of the development corpus (PROTOCOL.md, "The corpus"; owner decision, 2026-12-16). A new corpus version begins whenever a generated item or a fixture line changes, through a change to the templates, the project-source fixture or the generator, and whenever the corpus-hash serialisation changes (TEMPLATE_FORMAT.md, "Corpus hash"). Each entry gives the version's number, its date, the commit that recorded it, the reason and what changed, the development corpus hash, and the results that had been seen when it was recorded. Recording a version here does not change the protocol. `CorpusVersionTests` asserts the current version's hash and checks that this log records it in the version's row; for corpus version 1 it also checks PROTOCOL.md, whose paragraph on that version stays as history.

| Version | Date | Commit | Reason and what changed | Development corpus hash | Results already seen |
|---|---|---|---|---|---|
| 1 | 2026-12-16 | 549a392 | The first corpus version: 1,008 development templates, which make 5,769 items, and the 300-line project-source fixture, with the development seed 5240278010183294023 (PROTOCOL.md, "Corpus version 1, 2026-12-16") | `4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb` | No scored results. Only the temporary text-path probes, run under the trial seeds 1 to 3 before the hash was recorded (PROTOCOL.md, 2026-12-15 and "Corpus version 1, 2026-12-16") |
