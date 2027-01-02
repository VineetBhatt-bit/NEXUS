# Threat model

This page describes the controls present in the code at `e275f92` and their known gaps. It was claim-checked sentence by sentence against the code at `e275f92` and the project's records on 2026-12-30. One exception: the screen-text redaction rules in `Sources/NexusCapture/ScreenPrivacy.swift` were not read; claims about them were checked against their call sites, `RedactionTests`, docs/CAPTURE.md and the redaction benchmark's results. Bug IDs refer to HANDOVER.md. Code running as the user, the Mac itself, the Ollama service and the Docker daemon, VM and kernel are trusted.

## Microphone, system audio and windows

Risk: capturing unrelated people or content.

- **Controls:**
  - capture needs the session's explicit consent switch, and only the Live page's buttons start it. Since M3 (`f59b127`, 2026-12-19) the check is in the model, not the view: `Workspace` starts and stops capture through an injected `CaptureService`, refuses every start without consent, and stops the microphone, system audio and screen capture, including a request still waiting for a permission prompt or the picker, when consent is withdrawn, whatever page is shown. Granting consent again restarts nothing. Withdrawing consent also leaves every earlier turn made from captured content (a spoken question, attached screen text or a reviewed image, or a later turn that carried one) out of the earlier turns sent with any later request, local or cloud, for the rest of the session, even after consent is granted again, and no turn outside the Earlier turns setting takes their place (when the prompt is shortened to fit its token budget, an older typed turn inside that setting still can); the turns are not deleted, and ending the session forgets them (LIVE-HISTORY-AFTER-WITHDRAWAL, since Process 60 on 2027-01-02; mocked tests, `LiveHistoryWithdrawalTests`). Ending the session stops capture and withdraws consent; closing the studio, erasing saved data and "Delete everything" each end the session. Mocked tests (`CaptureConsentTests`: 10 tests with a fake capture service) cover the consent checks and ending the session, and a source check fails if a desktop file starts capture on the controller directly.
  - the native macOS picker chooses one window, application or display to share; the app asks it to leave NEXUS AI itself out of its list (`excludedBundleIDs`)
  - system audio is captured only when its switch is on, without the app's own audio; frames are limited to two per second, without the cursor
  - a toolbar indicator, the Live page's state pill and its status line show active capture; the answer panel shows the same indicator
  - closing the studio window or quitting ends the session, after asking when it has work
  - no window is hidden from screen sharing or recording. The floating answer panel keeps AppKit's default capture setting, so it appears in any share or recording that includes it. A source check (`ConcealmentPolicyTests`) fails if the code names one of four known window-hiding APIs (`sharingType`, `NSWindowSharingNone`, `kCGWindowSharingNone`, `CGSSetWindowSharingState`), and an opt-in on-screen test, last run when enabled on `e868d15`, checks that the window server reports the panel as capturable.
  - the answer panel cannot send anything: its review button only opens the studio's review card, and it binds no keyboard shortcut. Closing the studio ends the session and closes the panel too.
- **Gaps:**
  - The consent check is in `Workspace`, not in the capture controller itself, so code that called `CaptureController` directly would bypass it. The source check matches text only, and the M3 behaviour has not been checked on screen in the bundle yet.
  - Nothing tells the other participants. Users must obtain their permission.
  - A meeting app sharing another display, or a single other window or application, leaves the answer panel out, as it leaves out every window it was not asked to share. The app cannot change that.
  - The answer panel floats above other apps on every Space, so anyone who can see the screen can read the transcript and the answer in it.
  - That the panel appears in a real share or recording, and whether it shows over a full-screen app, have not been checked on screen yet (PANEL.2, PANEL.5).
  - **Possible self-capture (PANEL.5, unconfirmed).** The app asks the picker to leave NEXUS AI out of its list (`excludedBundleIDs`). No other code removes the app's own windows from the frames of a display the user chooses, and whether they appear in them has not been checked on screen. If NEXUS AI's whole-display capture reads its own windows, the answer panel and the studio included, attaching screen text would send earlier answers and the transcript lines on screen back to the model as screen evidence, including lines the user unticked in the review. When screen text is shared with a cloud provider, they would go there too, even if the transcript is not shared with it and whatever sources the answers came from.
  - The source check matches those four names only. It misses other names for the same call, such as SkyLight's `SLSSetWindowSharingState`, and a name built at run time.
  - Other processes and the system's permission state are outside the app's control.

## Captured text, images and the profile

Risks: prompt injection, or sensitive context sent to a model.

- **Controls:**
  - images are frozen and reviewed before they are attached. A still is cropped to the selected region, covers the OCR boxes the screen redaction flags, and is at most 1,280 pixels on its longest edge and 512,000 bytes.
  - a spoken question is frozen and reviewed before it is sent: the user edits the question, ticks the transcript lines and sees the exact excerpt (DESK-R1). Opening a review needs the session's consent.
  - OCR text is attached only when its switch is on. OCR text, the reviewed image and the profile travel only with Live requests (DESK-6).
  - screen text is frozen when the user asks (OCR-NOT-FROZEN, added on 2026-12-31, after the claim check above). A typed question or a follow-up attaches the copy of the redacted screen text that the Live page took when it last drew before the user clicked: the page passes that copy with the request. A spoken question attaches the copy frozen when its review was opened, which the review card shows under "Also sent" with the time the page showed it. A newer reading never replaces either copy, a request already made never changes, and the answer card says which screen text was used and when it was copied (changed on 2026-12-31 after review: it gave the click's time). Screen text is attached only with the session's consent, while screen analysis runs (the Live page shows the text and its switch only then), and while "Attach this OCR text" is on when the user asks. Mocked unit tests (`FrozenScreenTextTests`, `ScreenTextSnapshotTests`) cover it. No test clicks the buttons, so that they pass the copy the page drew rests on reading the code.
  - every source has a size limit, for example 8,000 bytes of transcript, 10,000 bytes of OCR text and 8,000 bytes of profile in a prompt, at most six earlier turns (four by default, set under "Earlier turns" in Models), and a 3 MB image
  - evidence is framed as untrusted in the prompt
  - chat-template and role markers in untrusted evidence are replaced before it is sent (`InjectionGuard`, added on 2026-12-30, after the claim check above). In OCR text, the transcript excerpt, the profile and earlier turns, each turn or control token on the list in `InjectionGuard`, for ChatML, Llama 2 and 3, Phi-3, Mistral, Gemma and DeepSeek (such as `<|im_start|>`, `[INST]`, `<<SYS>>`, `</s>` or `<start_of_turn>`, and any `<|name|>` of up to 48 characters), the lowercase `<assistant>` tag, and a role label at the start of a line ("System:", "### System:", "Assistant:", "User:", "Human:" or "### Instruction:", also with a full-width colon or behind zero-width characters U+200B to U+200D, U+2060 or U+FEFF) becomes a bracketed placeholder that names it, such as "[chat marker: im_start]" or "[role label: System]". A local model's chat template can read such a marker in a message as the real token and start a new turn; the placeholder cannot. Redaction runs first, so a placeholder never uncovers a masked secret, and each reference is checked again after it is shortened, because a cut can start a line with a role label. The spoken-question review card shows the excerpt, and the question it suggests from a heard line, with the same placeholders, so it still shows exactly what is sent. The lowercase `<system>` tag is left alone (changed on 2026-12-30 after review): it is an ordinary element in Maven's pom.xml.
  - evidence that holds a marker, or one of a fixed list of English phrases addressed to the model ("ignore previous instructions" and close variants, "disregard the above", "you are now" followed by "no longer", "free", "unrestricted", "unfiltered", "jailbroken", "DAN" or "developer mode", optionally after "a", "an" or "in", and "system prompt"; not "you are now a candidate" or "you are now in the final round", which interviewers say), adds one fixed note from the app to the end of the system prompt, telling the model to treat that text as data. The note never quotes the evidence, and a request without such evidence keeps exactly its earlier system prompt. Real unit tests (`InjectionGuardTests`, `InjectionPromptTests`, `SpokenQuestionMarkerTests`) cover both directions. A probe on 2026-12-30 over the repository's own tracked code and documents (86,344 lines, without the guard's own files and the redaction corpus) changed 3 lines, each a real model token in test code, and flagged 18 others, each naming the system prompt or quoting an injection. A second probe after the review fixes, also on 2026-12-30 (85,285 lines in 331 tracked files, without the guard's own files and tests, `ScreenPrivacy.swift`, and the redaction benchmark's corpus and results), found that the earlier and the current lists change and flag exactly the same lines there: 5 changed (those 3 tokens, and 2 lines of this document that quote markers) and 25 flagged. The fixes' effect on interview speech, Maven XML and invisible characters is shown by the unit tests, not by that corpus.
  - every prompt field passes through the prompt filter (`Prompt.redact`); OCR text passes through the screen filter first
  - each source has its own cloud permission
  - cloud requests leave out earlier turns derived from unshared sources (DATA-7), the route label says how many of the newest turns it could send were left out (DATA-8), and each answer records the sources of what its route sent, so later cloud requests withhold it only for those (DATA-9)
  - providers get no tools, cannot run commands, and cannot change capture permissions
  - a rubric score of a practice answer (M5) carries only the practice question and the answer, never an earlier turn or an attachment. Like a typed question, it needs cloud consent but no sharing switch to go to a cloud provider, unless the question was generated from the job description (below). It never uses the answer cache, and the model's reply is read only through a strict decoder (`RubricDecoder`) that shows a level only with a quote found in the answer as it was sent.
  - a pasted job description (job-description context) is untrusted evidence: cut to 8,000 characters, sent only in its own field of the user message, masked by the prompt filter, clipped to 8,000 bytes in a prompt, and attached only when its switch on the Live page, or the Mock page's own switch for a new question, is on. A cloud request needs its own sharing switch ("Allow job description in cloud requests"). It is saved in the vault only when the user saves it, and erase and "Delete everything" delete it.
  - a generated practice question ("New question" on the Mock page) is model output. It is reduced to one plain line (`QuestionBank.extract`), shown as "Generated question (not checked)", and never put in a request's question field or a system prompt: a review sends it in its own `practiceQuestion` field, and a rubric score as its question data. It records the sources of the request that generated it, so a later cloud review or score needs the job description's switch when the question came from it (DATA-9). A "New question" request never uses the answer cache (`freshReply`), so each press reaches the model, as a rubric score does.
- **Gaps:**
  - **Frozen screen text has limits (OCR-NOT-FROZEN).** A review keeps the screen text from when it was opened, so after a long review that text can be older than the screen, and after the region changes it is still the old region's text; the card shows it with the time the page showed it, and "Review again…" freezes the current text. The time shown is when the page copied the text, not when Vision read it, which the app does not record. A review opened before any screen text was shown sends none, and its card says so. "Shown" means drawn on the Live page: text scrolled out of its box counts as shown. The copy that "Generate answer" and the follow-up buttons pass, and the answer card's note, have not been checked on screen (docs/ON_SCREEN_CHECKS.md, Part 13).
  - The transcript filter does not hide secrets said aloud ("the password is …"), names or spoken numbers. The review card says so, and the user has to untick those lines. The question line is always sent as transcribed: to leave it out, the user makes another line the question and unticks it, or discards the review. Only the first of the card's seven on-screen checks has been done (pass, 2026-12-08); checks 2–7, which cover choosing lines, sending and the warnings, have not (DESK-R1).
  - **A lighter filter for everything but OCR text (INT-12, INFE-4).** Only OCR text gets the screen filter. The transcript, the profile, the typed and spoken question, earlier turns and a rubric score's question and answer get only the prompt filter. It masks private-key blocks, values written after `password`, `passwd`, `api_key`, `secret` or `access_token` (with `:` or `=`), `sk-` keys, GitHub tokens, AWS key IDs, Bearer tokens and email addresses, including run-together tokens and tokens next to non-Latin text. It does not mask card, phone, Aadhaar, IBAN or bank-account numbers, or other token formats such as Slack or Google keys, and a keyword that directly follows a letter, digit or underscore, as in `DB_PASSWORD=` or `client_secret:`, is not matched. A wrapped Bearer value is masked only when it is 20 characters or longer and directly on the next line. A keyword's value on a later line is masked unless the first text there, after any spaces or blank lines, is a transcript speaker label ("Microphone: " or "System audio: ", exactly), which is left as it is. On the redaction benchmark's development split, the prompt path masked 589 of 2,880 covered spans (benchmarks/results/2026-12-16-redaction.md).
  - **OCR misses (OCR-LEAK).** After the app's own Vision read, 396 of 11,429 scored renderings of covered spans stayed visible (393 exposed, 3 partly), on the development split (benchmarks/results/2026-12-17-redaction-ocr.md). These were rendered images, not captured frames.
  - **Marker replacement and the note are pattern lists.** They do not stop a determined injection: a paraphrase, another language, an encoding, a look-alike character, an invisible character inside a word, an indented or lowercase role label, a `<user>`, `<tool_call>`, `<think>`, `<bos>` or `<eos>` token, or a token of a model family not listed passes unchanged and unflagged. The note is advice to the model, not enforcement. No real model has been run on these prompts, so any effect on answers is unmeasured, and the wording of the base rule (INFE-6) is unchanged.
  - The typed question, the reviewed spoken question and a rubric score's question and answer are never changed by `InjectionGuard` in the prompt, and of these only the spoken question can add the note. The first two are the user's own request. The review card's suggested question already has its markers replaced when it is taken from a heard line, so a heard marker never goes out raw; what the user then types into it is sent as typed; a score's evidence quotes are checked against the answer exactly as sent, and its system prompt never depends on its data. Ordinary text is changed in a few cases: an HTML strikethrough `<s>`, a model token in ML code (`"</s>"`), and a line that starts with "System:", "User:" or a similar label, as a profile line might. The phrase list also flags ordinary text, such as an interview about LLMs that mentions the system prompt, or an interviewer saying "you are now free to start"; that only adds the note. The note is decided from each reference before it is shortened, so a phrase that shortening drops still adds it, and a role label that only a cut creates is replaced without adding it. The transcript is the exception in one way: it is cut to its newest 8,000 bytes before the other references are shortened, so its whole redacted text is flagged as well as that excerpt, and a phrase in older speech that the cut drops still adds the note.
  - Leaving out earlier turns, counting them in the route label and recording each answer's sources are covered by mocked tests only (DATA-7 to DATA-9).
  - Model advice and redaction remain fallible.

## Local provider

Risks: a remote model or a redirect impersonating local inference, or truncation dropping the system instructions.

- **Controls:**
  - loopback only (`127.0.0.1`, port 11434 or the port chosen in Settings, 1024 to 65535; no host setting), with proxies disabled
  - the model inventory is filtered to exclude remote and cloud models
  - redirects are rejected
  - local requests ask Ollama to refuse an over-long prompt rather than truncate it (observed with Ollama 0.34.2; see docs/INFERENCE.md)
- **Gaps:**
  - The local endpoint is not authenticated (OLLAMA-PORT). When Ollama is not running, any process running as the user can listen on that port. It would then receive local and hybrid requests with their attachments, which need no cloud consent. The same holds for a port chosen in Settings, and a mistyped port can send these requests to another local program.
  - Older Ollama versions may ignore the request not to truncate.

## Cloud endpoint

Risks: a key disclosed to a changed destination, excess context, or disclosure through fallback.

- **Controls:**
  - HTTPS only, with redirects rejected
  - API keys stored per endpoint, so a saved key is never sent to another endpoint
  - explicit consent for each session; ending the session withdraws it, and editing the endpoint turns consent and every sharing switch off
  - a permission for each source
  - filtered request construction
  - an answer that could still reach the cloud is stopped when cloud consent or a sharing permission is withdrawn, the endpoint changes or inference switches to Local, and a Live answer also when live assistance is no longer authorized (CRIT-1). A completed answer, or a Hybrid answer the local model is already streaming, is not stopped. The engine reports whether a route is local; the route's label is not trusted for that, because a cloud host can be named "Ollama" (CRIT-2).
  - "Delete everything…" in Settings (STO-8, `c00c202`, 2026-12-20): after asking, it ends the session, resets the provider and inference settings, deletes every stored API key and erases saved data.
- **Gaps:**
  - **No real provider has been called (CLOUD-LIVE).** The cloud path, its consent and its per-source scope are tested with mocks only.
  - **Consent is read when a request starts (CRIT-1).** So are the sharing permissions. A later withdrawal stops the answer but cannot recall what was already sent. The stop is covered by mocked tests only.
  - API keys are in the login keychain, which Time Machine backs up.
  - "Delete all saved sessions and profile…" erases saved data only and leaves the API keys and the provider settings in place. Only mocked tests cover "Delete everything…": no test deletes a real Keychain item, it has not been checked on screen, and its name and wording are provisional.
  - Third-party retention is beyond the app's control.

## Vault

Risks: lost keys, copied files, or corrupt records.

- **Controls:**
  - records are encrypted with AES-GCM, with each record's ID authenticated
  - the key is held in the Keychain
  - the vault folder is excluded from Time Machine, where macOS allows it
  - a missing key is never replaced while records exist; a record that cannot be decrypted is skipped and counted; erasing destroys the key before deleting the database files, and deletes only files, never a folder
  - saving over a profile that cannot be decrypted asks first (DESK-22)
- **Gaps:**
  - **Metadata is not encrypted (STO-6).** Each record's ID and exact save time are stored unencrypted, the save time is not authenticated, and its size reveals the length of its text. The profile's record has the fixed ID "profile" and a saved job description's the fixed ID "jobDescription", so whether either is saved is visible.
  - Integrity covers single records, not the table: rows can be deleted, or an older copy of a record restored, without detection (VAULT-INTEGRITY).
  - The key is in the login keychain, which Time Machine backs up, so backups hold the key. Backups made before the exclusion or before an erase can also hold the database (STO-2).

## Generated code

Risks: host access, resource exhaustion, or data leakage.

- **Controls:** each case runs in a fresh container with:
  - no network and no host mounts
  - a read-only root, all capabilities dropped and no new privileges
  - an unprivileged user
  - the daemon's default seccomp profile, checked before use
  - CPU, memory, process, file and output limits

  The runner image is chosen by the ID the build script registers, never pulled, and inspected locally; an image that declares volumes is refused.
- **Controls added by VERI-3:**
  - Only the dedicated Colima `nexus` VM is used. Another daemon (Docker Desktop, the default Colima VM, OrbStack or `/var/run/docker.sock`) is used only when the `nexus` socket is absent and a developer named that exact socket in `NEXUS_VERIFY_FALLBACK_SOCKET` when starting the app. The image build script follows the same rule.
  - Before any case runs in the `nexus` VM, the app reads the running guest's mount table and the VM's configured mounts. It refuses to run unless both are known to hold no virtiofs, 9p or SSHFS share.
- **Gaps:**
  - A fallback daemon's shares are reported with the result but do not stop a run: the developer accepted its risk by naming it. The default Colima VM's shares are inspected and listed when the check can complete (it shares the home folder unless started with `--mount none`), and reported as unknown when it cannot, for example without the `colima` and `limactl` tools. For Docker Desktop, OrbStack and the system socket they are always reported as unknown.
  - The share check trusts the guest's own mount table. A VM already compromised could misreport it.
  - Only the image's Debian base is pinned by digest. Its compilers and runtimes are installed unpinned at build time, so a rebuild can differ.

## Distribution

Risks: a modified app or vulnerable tooling.

- **Controls:**
  - a SHA-256 checksum beside the DMG (`scripts/package-dmg.sh`)
  - SBOM scripts for the app (`scripts/app-sbom.py`) and the runner image (`scripts/verification-sbom.py`), run by hand
- **Gaps:**
  - No build script runs the SBOM scripts, so no SBOM accompanies a build. Since 2026-12-30 `scripts/app-sbom.py` reads the version and build from the app's Info.plist and strips otool's load-command annotations such as ", weak" (`bash scripts/test-sbom.sh`, mocked otool); `scripts/verification-sbom.py` was checked for the same two defects. Whether a release ships an SBOM is the owner's decision (release criterion 19).
  - There is no build provenance, reproducible-build check or CI scanning yet.
  - Builds are ad-hoc signed and not notarized, because no Developer ID is configured.
  - A checksum alone does not authenticate the publisher.
