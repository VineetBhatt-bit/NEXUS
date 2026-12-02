# Privacy and network behavior

The app starts with capture off. A user selects an audio source or a window/display. macOS mediates microphone, speech and screen access. Screen OCR and speech recognition use on-device frameworks. Recognized entities and credential patterns can be masked, but OCR can misread or miss sensitive information. Review every attachment and the image preview.

**Local inference.** Desktop requests go to the loopback Ollama endpoint. Eligible installed local models are used. Cloud-backed aliases are excluded. The app does not install model weights. No analytics or third-party telemetry service is configured.

**Cloud inference.** Users choose an HTTPS endpoint and model, opt in for the current session and choose permitted context sources. A hosted provider receives the prompt and permitted data and can retain them under its policies. Typed sensitive text is part of the question. Ending the session withdraws cloud consent. Raw recording is not uploaded by the capture pipeline.

**Storage.** History is opt-in. An answer to a spoken question is saved under the question the user reviewed, with masked text still masked; the transcript itself is not saved. Confirmed profile text and saved answers are encrypted in SQLite; record identifiers and timestamps are visible locally. Keychain holds the vault key and destination-specific API keys. The ad-hoc development build uses the login Keychain. Retention is applied when the vault is reloaded. Deleting data on this Mac cannot recall provider-side copies or invalidate all earlier backups. The privacy and API settings expose local deletion and credential removal.

**Verification.** The optional client sends code and test input to a local Docker socket. Cases execute in a Linux VM in restricted containers. Before running, it checks that the dedicated VM shares no host folder, and each result names any shared folder with the home folder written as `~`. Building the image and installing system dependencies use external repositories. Expected outputs are compared on the Mac. The DMG contains no personal profile, recording, model weights, runner image or API key.
