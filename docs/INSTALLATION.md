# Install NEXUS AI on macOS

The app targets macOS 14 or newer. The development DMG contains an ad-hoc-signed local build. A Developer ID–signed, notarized public installer has not been released.

## Build from source

Install Xcode and its command-line tools. In a checkout of the project run:

```sh
./scripts/swift.sh test
./scripts/build-app.sh release
open "dist/NEXUS AI.app"
```

To create a local installer, run `./scripts/package-dmg.sh`. Verify the adjacent checksum from inside `dist` using `shasum -a 256 -c *.dmg.sha256`. Open the DMG and drag NEXUS AI to Applications. If macOS declines to run a downloaded development build, build from the reviewed source locally or use a future notarized distribution.

## First session

1. Start Ollama with an installed chat model. In **Models**, refresh the inventory. NEXUS only queries the loopback service, 127.0.0.1, on port 11434, or on the port chosen under **Models** › **Ollama connection** when Ollama listens on another one. There is no setting for a host. To attach a reviewed image you need a vision model and an Ollama version that reports model capabilities in its model list. By Ollama's source code that is 0.30.0 or later; this is unverified, since Ollama's release notes and API reference do not say, and only 0.34.2 has been tried. With an older Ollama, text questions work but an image is refused ([INFERENCE.md](INFERENCE.md), "Local models").
2. Open **Live session**, type a question and choose **Generate answer**. Typed practice works with capture off.
3. For capture, obtain participant consent, enable the consent switch, then select the microphone or a window. Review the speech and screen context before including it. macOS manages permissions.
4. For coding, prepare the optional Linux verifier using the instructions in [VERIFICATION.md](VERIFICATION.md). Enter a problem, review the source and expected outputs, then choose **Run isolated tests**.
5. Enable encrypted history in **Privacy** if you want to keep answers between launches. Configure cloud access separately in **API configuration**.

## Removing NEXUS AI completely

These steps were written on 2026-12-30 by reading the code at commit `e275f92`. **They have not yet been followed in a temporary macOS account, so they are not verified** (release criterion 13 in [DEVELOPMENT_ROADMAP.md](../DEVELOPMENT_ROADMAP.md)). No command below was run while writing them. "Delete everything" has not yet been checked on screen either ([ON_SCREEN_CHECKS.md](ON_SCREEN_CHECKS.md), Part 9), and its name and wording are provisional until the owner approves them.

Erase saved data first, then remove the app. Moving the app to the Trash removes only the app. It leaves behind:

| What | Where | Removed by "Delete everything" |
|---|---|---|
| Saved answers and the confirmed profile, encrypted | `~/Library/Application Support/dev.vineetbhatt.nexusai/sessions.sqlite`, with any SQLite `-journal`, `-wal` or `-shm` file beside it | Yes. The folder itself stays, empty; erasing creates it if it is missing. |
| The vault's encryption key | Login keychain, service `dev.vineetbhatt.nexusai`, account `vault-key-v1` | Yes |
| API keys for cloud providers | Login keychain, service `dev.vineetbhatt.nexusai`, one item per endpoint, accounts starting `cloud-` | Yes, for every endpoint |
| Provider and inference settings | Preferences domain `dev.vineetbhatt.nexusai`, keys `endpoint`, `cloudModel`, `localModel`, `localContextTokens`, `localOutputTokens`, `cloudPromptTokens` and `ollamaPort` | Yes |
| Whether and for how long answers are saved, and two vault flags | The same domain, keys `saveHistory`, `retention`, `hasVault` and `eraseIncomplete` | No. `hasVault` is set to false. |
| Keyboard shortcuts you changed in Settings (read from the code, not checked on screen) | The same domain, keys `shortcut.ask`, `shortcut.microphone`, `shortcut.screen` and `shortcut.endSession`, each written only once you change or clear that shortcut | No. "Reset to Defaults" in Settings removes them. |
| Anything macOS itself saved in that domain, such as window positions | The same domain | No |
| Microphone, speech recognition, and screen and system audio recording permissions | macOS's privacy database, for the bundle ID `dev.vineetbhatt.nexusai` | No |
| The verifier's image IDs, if you built the verifier | `~/Library/Application Support/NEXUS AI Verifier/` (`core.id`, `full.id`) | No |
| The verifier images and VM, if you set them up | Images `nexus-verifier:core-1` and `nexus-verifier:1` in the Colima profile `nexus`, or in the other daemon you named in `NEXUS_VERIFY_FALLBACK_SOCKET` | No |
| Local models | Ollama's own storage | No. They belong to Ollama. |
| Earlier copies in backups | Time Machine backups and snapshots made earlier, of the history and of your login keychain | No |
| Text you copied from the app | The clipboard | No |

The app's code writes nothing else. Its network connections keep no cache, cookies or stored credentials, and it writes no log file. macOS may still create files of its own named after the bundle ID; part 4 below looks for them.

### 1. Erase saved data in the app

1. Open NEXUS AI. In **Privacy**, untick **Save completed answers in encrypted history**. "Delete everything" keeps that choice, and while it is ticked, the next launch creates a new, empty vault and a new key. This is read from the code (`Workspace.bootstrap`) and has not been seen on screen.
2. Click **Delete everything…**, read the question, and click **Delete everything**. It ends the session, returns the provider and inference settings to their defaults, deletes every API key NEXUS AI stored in your login keychain, for any endpoint, and deletes the saved answers, the profile, the job description and their encryption key.
3. Read the message at the bottom of the page. "Everything was deleted from this Mac: …" means every step worked. If it starts "Not everything was deleted.", it names the step that failed: choose **Delete everything…** again, or finish with part 2.
4. Quit NEXUS AI (Command-Q), and do not open it again.

If the app cannot be opened, skip part 1: part 2 removes the same items by hand.

### 2. Remove what the app leaves behind

Run these in Terminal, in the macOS account that used NEXUS AI, with the app quit.

1. The vault folder. If you skipped part 1, this deletes your saved history and profile for good:
   ```sh
   rm -rf "$HOME/Library/Application Support/dev.vineetbhatt.nexusai"
   ```
2. The Keychain items. Each run deletes one item. Run it again until it reports that the item could not be found:
   ```sh
   security delete-generic-password -s dev.vineetbhatt.nexusai
   ```
   macOS may show its own dialog before it deletes an item the app created. Instead of the command, you can open Keychain Access, search for `dev.vineetbhatt.nexusai` and delete each item it lists.
3. The preferences. This removes the whole domain, including anything macOS saved in it. Run it with the app quit, so the app cannot write the values back:
   ```sh
   defaults delete dev.vineetbhatt.nexusai
   ```
   If it reports that the domain does not exist, there was nothing to remove.
4. The permissions. This resets every privacy decision for the app:
   ```sh
   tccutil reset All dev.vineetbhatt.nexusai
   ```
   To reset them one by one instead:
   ```sh
   tccutil reset Microphone dev.vineetbhatt.nexusai
   tccutil reset SpeechRecognition dev.vineetbhatt.nexusai
   tccutil reset ScreenCapture dev.vineetbhatt.nexusai
   tccutil reset AudioCapture dev.vineetbhatt.nexusai
   ```
   The app takes system audio from the screen stream, so a separate system-audio decision may never have been recorded, and a macOS version that does not know the `AudioCapture` service may report an error for that line. Afterwards, open System Settings → Privacy & Security and look at Microphone, Speech Recognition, and Screen & System Audio Recording. If NEXUS AI is still listed, select it and remove it with the minus button.
5. The verifier, only if you set it up as [VERIFICATION.md](VERIFICATION.md) describes:
   - To delete the whole `nexus` VM with its images, if you use it for nothing else:
     ```sh
     colima delete --profile nexus --data
     ```
     It asks before deleting. `--data` asks it to delete the container runtime's data as well, where the images are kept: Colima's help lists it as the option that deletes that data. Whether the images survive a delete without it was not checked.
   - To keep the VM and delete only the images, start the VM and run:
     ```sh
     docker --host "unix://$HOME/.colima/nexus/docker.sock" image rm nexus-verifier:1 nexus-verifier:core-1
     ```
     If you built the images in another daemon through `NEXUS_VERIFY_FALLBACK_SOCKET`, put that socket's path after `unix://` instead. That daemon's `docker builder prune` removes all of its unused build cache, not only NEXUS AI's.
   - Then delete the image IDs that the build script recorded:
     ```sh
     rm -rf "$HOME/Library/Application Support/NEXUS AI Verifier"
     ```
   - Colima, Lima and the Docker CLI are separate tools. If you installed them only for NEXUS AI, uninstall them the way you installed them.
6. Ollama's models belong to Ollama. NEXUS AI never downloads or deletes a model. To remove one you no longer want, list them with `ollama list` and remove one with `ollama rm <model>`. To remove Ollama itself, follow Ollama's own instructions.

### 3. Remove the app

Drag **NEXUS AI** from Applications, or wherever you put it, to the Trash, and empty the Trash. Delete the DMG and its `.sha256` file too. If you built from source, the checkout and its `dist/` folder are yours to delete.

### 4. Check what macOS kept

macOS may create its own files named after the bundle ID. List any in the usual places with:

```sh
find "$HOME/Library/Caches" "$HOME/Library/HTTPStorages" "$HOME/Library/Preferences" \
    "$HOME/Library/Saved Application State" -maxdepth 1 -name 'dev.vineetbhatt.nexusai*' 2>/dev/null
```

Read the paths it prints, then delete them. If the app ever crashed, macOS kept crash reports in `~/Library/Logs/DiagnosticReports`, named after the app's executable, `NexusDesktop`.

### 5. Backups, API keys and the clipboard

- Time Machine backups and snapshots made earlier may still hold copies of the history and of your login keychain, which holds the vault key and any API keys. Removing them is done in Time Machine, and cannot be undone.
- Deleting an API key from this Mac does not revoke it. If you stored one, revoke it with its provider if you no longer use it there.
- Anything you copied from the app stays on the clipboard until you copy something else.

### Checking that nothing remains

Each of these commands should report that nothing was found:

```sh
ls "$HOME/Library/Application Support/dev.vineetbhatt.nexusai"
ls "$HOME/Library/Application Support/NEXUS AI Verifier"
security find-generic-password -s dev.vineetbhatt.nexusai
defaults read dev.vineetbhatt.nexusai
```

`security find-generic-password` prints an item's attributes, never its secret. If you used the verifier, `colima list` should show no `nexus` row. In System Settings → Privacy & Security, NEXUS AI should be missing from Microphone, Speech Recognition, and Screen & System Audio Recording. Before a release, these steps have to be followed in a temporary account and nothing may remain (criterion 13). Until that is done, treat them as unverified.

## Distribution builds

Use a Developer ID Application identity in the login keychain. Set `NEXUS_DEVELOPER_ID` to the identity name and `NEXUS_NOTARY_PROFILE` to an existing notarytool keychain profile before running the DMG script. The script signs the final bundle and DMG, submits the DMG, staples the ticket and checks Gatekeeper. Apple credentials, agreements, trademark clearance, the owner's release authorization, and validation on a separate Mac remain distribution gates.
