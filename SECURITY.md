# Reporting a security issue

Checked sentence by sentence, the withdrawal draft included, against the code at `7cdd6e3` (the commit before this check) and the project's records on 2027-01-01. The repository's GitHub settings and GitHub's own pages were not checked online.

Use the repository's **Security → Report a vulnerability** if private vulnerability reporting is enabled. Whether it is enabled has not been confirmed, and the repository names no other private channel. If the button is missing, ask the repository owner for a private channel through a contact on their GitHub profile, if it lists one. In that first message, say only that you have a security report, not its details. Keep sensitive details, actual session data and credentials out of public issues.

Provide the commit, macOS version, affected workflow, observed impact and a minimal synthetic example. Every build so far reports version 1.0.0 (1), so the version does not tell builds apart. A built app names its commit in `Contents/Resources/SOURCE.txt`, and a disk image in its own `SOURCE.txt`. The maintainer will coordinate investigation and disclosure. No build has been tagged or published, so no version is supported: every build is a development build. No support period or response time is promised.

What the code does, in short (the threat model lists the known gaps):
- Capture starts only when the user starts it, while the session's consent switch is on. Turning the switch off stops all capture.
- A cloud request is sent only with the session's cloud consent and a sharing switch on for each source it attaches. Both are read when the request starts. Cloud inference is tested with mocks only: no real provider has been called.
- Saved answers, the profile and a saved job description are encrypted with AES-GCM, under a 256-bit key kept in the login keychain. API keys are stored only in the Keychain.
- The app runs generated or typed code only through the verifier, in Linux containers with no network, a read-only root file system, no capabilities, an unprivileged user, and CPU, memory, process and file-size limits. Before a run in the dedicated Colima VM, the verifier checks that the VM shares no host folder, and stops if it does or cannot tell. For a fallback Docker daemon that a developer names, shared folders are reported but do not stop a run.
- Builds are signed ad hoc with the hardened runtime. They are not sandboxed, and their only entitlement is microphone input. There is no Developer ID, so no build is notarised.

The maintainer must review untrusted inputs, changes to data flows and packaging. There is no build provenance yet. Consult [the threat model](docs/THREAT_MODEL.md) and [privacy behavior](PRIVACY.md).

## Withdrawing a release

**Draft, pending the owner's approval.** Written on 2026-12-30 for release criterion 20 in [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md). It has not been dry-run, and no build has been published, so none of its steps has been tried.

**Who decides.** The owner decides whether a published build is withdrawn, and when its details are disclosed ([GOVERNANCE.md](GOVERNANCE.md)). Anyone may propose a withdrawal through a private report, as described above. No maintainer or agent edits a release, deletes an asset, publishes an advisory or pushes to the website without the owner's explicit approval of that step.

**When.** A published build, whether a release or a development pre-release, is withdrawn when it has:
- a privacy or security defect that puts users' data or Macs at risk. Examples: capture that starts without consent; data sent to a cloud provider without the session's consent or outside the sharing the user allowed; saved data that others can read, or that is lost; generated code that runs outside its container; a feature that hides the app from screen sharing, recording or proctoring.
- a licence problem. Examples: its corresponding source is not available as AGPL-3.0-only requires; it contains something that may not be distributed as shipped; it uses a mark without the right to.
- a false claim in its release notes, README.md or the website that misleads users about privacy, safety or what was tested.
- an image that is not what its notes say, for example one whose SHA-256 or `SOURCE.txt` does not match its tag.

A defect that needs a fix but puts no one at risk waits for the next build, with a line in its notes' Known issues.

**Steps.** Do them in this order, and record each in HANDOVER.md as it is done.
1. **Record the decision** in HANDOVER.md: the date, the owner's words, the affected builds (tag, commit, and each image's SHA-256), the reason, and how it was reported.
2. **Stop new downloads.** GitHub has no "withdrawn" state, so:
   - Edit the release. Its title starts with "Withdrawn:", its notes start with the notice of step 4, and it is marked as a pre-release, so it is no longer shown as the latest release.
   - Delete its assets: the DMG and its `.sha256` file. Never replace an asset under the same tag. A fixed build gets a new tag and its own release, because each image must be built from its tagged commit (criterion 17).
   - With the GitHub CLI signed in by the owner, for example: `gh release edit <tag> --prerelease --title "Withdrawn: <title>" --notes-file <notice.md>`, then `gh release delete-asset <tag> <asset>` for each asset. These commands have not been run against a release.
   - Keep the tag. People who already have the build are owed its corresponding source under AGPL-3.0-only, and the tag is part of the record. Only if the source itself may not be distributed does the owner decide, with counsel, what to remove.
3. **Update the website.** The site is published from the `gh-pages` branch, which is a `git subtree split --prefix site` of `main` (HANDOVER.md, "The download page").
   - On `main`, revert the commit that linked the build in the "Development builds" card (`git revert <commit>`), or change the card to say that the build is withdrawn, with a link to the notice. Commit and push.
   - Then publish `gh-pages` again: `git push origin "$(git subtree split --prefix site main)":refs/heads/gh-pages`. The revert is a new commit, so this push is a fast-forward.
   - Never reset or force-push `gh-pages` (CLAUDE.md, "Hard rules").
4. **Publish a notice**: a GitHub security advisory for a privacy or security defect (Security → Advisories → New draft security advisory), or an issue for a licence problem or a false claim. The notice:
   - names the affected builds and their SHA-256;
   - says in plain words what the harm is and who is affected;
   - says what users should do: stop using the build and quit it; if stored data or API keys could be exposed, use "Delete everything" or follow docs/INSTALLATION.md, "Removing NEXUS AI completely", and revoke any API key they stored, with its provider; install the fixed build, if there is one, and check its SHA-256;
   - says what is not known.

   If full technical details would help an attacker before users can act, the notice first gives the affected builds and what to do, and the details follow when the owner decides (GOVERNANCE.md).
5. **Update the documents** that point to the build: its release notes in docs/releases/ (a "Withdrawn" line at the top, with the date and a link to the notice), README.md, PROJECT_STATUS.md and HANDOVER.md.
6. **Keep the record.** Do not delete the release page, the tag, the notes or the notice. HANDOVER.md keeps the withdrawal, with links to the notice and to the website commits, and says which steps were not done and why.
7. **Afterwards**, the fix gets a regression test, and the next release meets the release criteria again.

**Not yet tried.** Criterion 20 asks for a dry run of the website step on a branch that is not published. It has not been done. A dry run would change the card on a local branch, run `git subtree split --prefix site <branch>`, check with `git merge-base --is-ancestor origin/gh-pages <split commit>` that publishing it would be a fast-forward, and push nothing.
