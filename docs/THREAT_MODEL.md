# Threat model

This page describes the controls present in the code on 2026-12-08 and their known gaps, with two later updates: the capture-consent entries for `f59b127` (2026-12-19) and the erase entry for `c00c202` (2026-12-20). It has not been claim-checked against later code. Bug IDs refer to HANDOVER.md. Code running as the user, the Mac itself, the Ollama service and the Docker daemon, VM and kernel are trusted.

## Microphone, system audio and windows

Risk: capturing unrelated people or content.

- **Controls:**
  - capture needs the session's explicit consent switch, and only the Live page's buttons start it. Since M3 (2026-12-19) the check is in the model, not the view: `Workspace` starts and stops capture through an injected `CaptureService`, refuses every start without consent, and stops the microphone, system audio and screen capture, including a request still waiting for a permission prompt or the picker, when consent is withdrawn, whatever page is shown. Granting consent again restarts nothing. Mocked tests (`CaptureConsentTests`, with a fake capture service) cover this, and a source check fails if a desktop file starts capture on the controller directly.
  - the native macOS picker chooses what is shared
  - a toolbar indicator and per-source status show active capture
  - closing the studio window or quitting ends the session, after asking when it has work
  - no window is hidden from screen sharing or recording. The floating answer panel keeps AppKit's default capture setting, so it appears in any share or recording that includes it. A source check (`ConcealmentPolicyTests`) fails if the code names one of four known window-hiding APIs (`sharingType`, `NSWindowSharingNone`, `kCGWindowSharingNone`, `CGSSetWindowSharingState`), and an opt-in on-screen test checks that the window server reports the panel as capturable.
  - the answer panel cannot send anything: its review button only opens the studio's review card, and it binds no keyboard shortcut. Closing the studio ends the session and closes the panel too.
- **Gaps:**
  - The consent check is in `Workspace`, not in the capture controller itself, so code that called `CaptureController` directly would bypass it. The source check matches text only, and the M3 behaviour has not been checked on screen in the bundle yet.
  - Nothing tells the other participants. Users must obtain their permission.
  - A meeting app sharing another display, or a single other window or application, leaves the answer panel out, as it leaves out every window it was not asked to share. The app cannot change that.
  - The answer panel floats above other apps on every Space, so anyone who can see the screen can read the transcript and the answer in it.
  - That the panel appears in a real share or recording, whether it shows over a full-screen app, and whether NEXUS AI's own whole-display capture reads the text of its own windows, the panel included, have not been checked on screen yet. If the capture reads them, attaching screen text would send earlier answers and the transcript lines on screen back to the model as screen evidence, including lines the user unticked in the review. When screen text is shared with a cloud provider, they would go there too, even if the transcript is not shared with it and whatever sources the answers came from.
  - The source check matches those four names only. It misses other names for the same call, such as SkyLight's `SLSSetWindowSharingState`, and a name built at run time.
  - Other processes and the system's permission state are outside the app's control.

## Captured text, images and the profile

Risks: prompt injection, or sensitive context sent to a model.

- **Controls:**
  - images are frozen and reviewed before they are attached
  - a spoken question is frozen and reviewed before it is sent: the user edits the question, ticks the transcript lines and sees the exact excerpt (DESK-R1)
  - OCR text is attached only when its switch is on
  - every source has a size limit
  - evidence is framed as untrusted in the prompt
  - each source has its own cloud permission
  - cloud requests leave out earlier turns derived from unshared sources (DATA-7), the route label says how many of the newest four were left out (DATA-8), and each answer records the sources of what its route sent, so later cloud requests withhold it only for those (DATA-9)
  - providers get no tools, cannot run commands, and cannot change capture permissions
- **Gaps:**
  - OCR text is not frozen. Each request attaches what the region reads at that moment.
  - The transcript filter does not hide secrets said aloud ("the password is …"), names or spoken numbers. The review card says so, and the user has to untick those lines. The question line is always sent as transcribed: to leave it out, the user makes another line the question and unticks it, or discards the review. Only the first of the card's seven on-screen checks has been done (pass, 2026-12-08); checks 2–7, which cover choosing lines, sending and the warnings, have not (DESK-R1).
  - Only OCR text gets the full redaction. The transcript, profile, question and earlier turns get a lighter filter (INFE-4). It masks common credential formats and email addresses, including run-together tokens and tokens next to non-Latin text. A wrapped Bearer value is masked only when it is 20 characters or longer and directly on the next line. A keyword's value on a later line is masked unless the first text there, after any spaces or blank lines, is a transcript speaker label ("Microphone: " or "System audio: ", exactly), which is left as it is.
  - Leaving out earlier turns, counting them in the route label and recording each answer's sources are covered by mocked tests only (DATA-7 to DATA-9).
  - Model advice and redaction remain fallible.

## Local provider

Risks: a remote model or a redirect impersonating local inference, or truncation dropping the system instructions.

- **Controls:**
  - loopback only (`127.0.0.1:11434`), with proxies disabled
  - the model inventory is filtered to exclude remote and cloud models
  - redirects are rejected
  - local requests ask Ollama to refuse an over-long prompt rather than truncate it (observed with Ollama 0.34.2; see docs/INFERENCE.md)
- **Gaps:**
  - The local endpoint is not authenticated. When Ollama is not running, any process running as the user can listen on that port. It would then receive local and hybrid requests with their attachments, which need no cloud consent.
  - Older Ollama versions may ignore the request not to truncate.

## Cloud endpoint

Risks: a key disclosed to a changed destination, excess context, or disclosure through fallback.

- **Controls:**
  - HTTPS only
  - API keys stored per endpoint
  - explicit consent for each session
  - a permission for each source
  - filtered request construction
  - an answer that could still reach the cloud is stopped when cloud consent or a sharing permission is withdrawn, the endpoint changes or inference switches to Local, and a Live answer also when live assistance is no longer authorized (CRIT-1). A completed answer, or a Hybrid answer the local model is already streaming, is not stopped. The engine reports whether a route is local; the route's label is not trusted for that, because a cloud host can be named "Ollama" (CRIT-2).
- **Gaps:**
  - Consent and sharing permissions are read when a request starts. A later withdrawal stops the answer but cannot recall what was already sent (CRIT-1). The stop is covered by mocked tests only.
  - API keys are in the login keychain, which Time Machine backs up.
  - "Delete all saved sessions and profile…" erases saved data only and leaves the API keys and the provider settings in place. Since `c00c202` (STO-8, 2026-12-20), "Delete everything…" in Settings removes them too: after asking, it resets the provider and inference settings, deletes every stored API key and erases saved data. Only mocked tests cover it: no test deletes a real Keychain item, it has not been checked on screen, and its name and wording are provisional.
  - Third-party retention is beyond the app's control.

## Vault

Risks: lost keys, copied files, or corrupt records.

- **Controls:**
  - records are encrypted with AES-GCM, with each record's ID authenticated
  - the key is held in the Keychain
  - the vault folder is excluded from Time Machine
  - recovery and deletion are bounded
  - saving over a profile that cannot be decrypted asks first (DESK-22)
- **Gaps:**
  - Each record's ID and exact save time are stored unencrypted, and its size reveals the length of its text.
  - Integrity covers single records, not the table: rows can be deleted, or an older copy of a record restored, without detection.
  - The key is in the login keychain, which Time Machine backs up, so backups hold the key. Backups made before the exclusion or before an erase can also hold the database (STO-2).

## Generated code

Risks: host access, resource exhaustion, or data leakage.

- **Controls:** each case runs in a fresh container with:
  - no network and no host mounts
  - a read-only root and all capabilities dropped
  - an unprivileged user
  - the daemon's default seccomp profile, checked before use
  - CPU, memory, process, file and output limits

  The runner image is pinned by ID and inspected locally.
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
  - SBOM scripts for the app and the runner image
- **Gaps:**
  - There is no build provenance, reproducible-build check or CI scanning yet.
  - Builds are ad-hoc signed and not notarized, because no Developer ID is configured.
  - A checksum alone does not authenticate the publisher.
