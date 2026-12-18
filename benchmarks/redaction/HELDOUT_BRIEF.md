# Brief: write the held-out templates

You are writing the held-out split of a redaction benchmark. This folder holds everything you may use:

- `PROTOCOL.md`: the benchmark's protocol, with Appendix A, which lists every category and its exact form.
- `TEMPLATE_FORMAT.md`: the template format.
- `SOURCES.md` and the files it lists: the documents of PROTOCOL.md, Appendix A, "Documents for the held-out writer",
  that could be supplied. A document it does not list is not supplied.
- `iban.dat`: the IBAN file named in Appendix A.

## The task

1. Write `heldout-templates.jsonl` in this folder, as TEMPLATE_FORMAT.md defines the held-out file.
2. Follow PROTOCOL.md ("Held-out split", including "Where it is written", and Appendix A in full) and
   TEMPLATE_FORMAT.md in full, including "What the generator does not check".
3. Meet these sizes, quoted from PROTOCOL.md:
   - "Every covered category: at least 30 spans from at least 5 templates."
   - "Every known-gap category: at least 3 templates."
   - "Every ordinary category: at least 30 items."
   - "The held-out split: at least 1,000 ordinary items in all, or a smaller count stated in Appendix A before
     scoring."
   - "A category is never padded with near-duplicates"
   - "The covered target (5 templates, 30 spans) applies to each row of a token, webhook or PEM category, bare and
     assigned."
   - "Each ordinary category also includes at least one indented item"
4. Write a secret that fits no category as PROTOCOL.md, Appendix A, "OTHER", and TEMPLATE_FORMAT.md, "Kinds of
   template", say.
5. "No real secret, personal number or real person's data is ever written in a template." (TEMPLATE_FORMAT.md, "No
   real data")
6. Use only the files in this folder, and `/Users/Shared/nexus-heldout-exchange/` for delivering and for reading the
   check's report. Do not search the web or open any other folder.
7. Check your work before each delivery. If you start a helper for this, it uses the same model as you. Give it
   TEMPLATE_FORMAT.md's "What the generator does not check" and ask it to find templates outside their category's form
   and near-duplicates.

## Delivering

- Write a copy of `heldout-templates.jsonl` into `/Users/Shared/nexus-heldout-exchange/`, and say that you have
  delivered it.
- The owner checks each delivery and puts the check's report there as `check-report.md`. Fix what it lists, then
  deliver again.
- Keep `NOTES.md` in this folder: for each delivery, the date and what you changed.
