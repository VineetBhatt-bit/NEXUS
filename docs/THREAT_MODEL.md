# Threat model

This page describes the controls present in the code on 2026-12-03 and their known gaps. Bug IDs refer to HANDOVER.md. Code running as the user, the Mac itself, the Ollama service and the Docker daemon, VM and kernel are trusted.

## Microphone, system audio and windows

Risk: capturing unrelated people or content.

- **Controls:**
  - capture needs an explicit consent toggle, and only the Live page's buttons start it
  - the native macOS picker chooses what is shared
  - a toolbar indicator and per-source status show active capture
  - closing the studio window or quitting ends the session, after asking when it has work
- **Gaps:**
  - The consent check is in the view, not in the capture controller.
  - Nothing tells the other participants. Users must obtain their permission.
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
  - The transcript filter does not hide secrets said aloud ("the password is …"), names or spoken numbers. The review card says so, and the user has to untick those lines. The question line is always sent as transcribed: to leave it out, the user makes another line the question and unticks it, or discards the review. The card has not been checked on screen yet (DESK-R1).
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
  - Erasing saved data leaves the API keys and the provider settings in place.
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
