# SEC-1: How would you protect credentials in a desktop app?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you protect credentials in a desktop app? |
| Tracks that ask it | Cybersecurity, as Prompt #1 |
| Answers | SEC-1-S (strong), SEC-1-P (partial), SEC-1-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## SEC-1-S, strong

```text
The best credential is one the app never holds for long. To sign in to a service, I'd use the system browser with OAuth and PKCE, so the app receives short-lived tokens instead of a password. I'd never ship a shared API secret inside the app, because anything in the binary can be extracted; if the app needs a privileged call, it goes through our own server. The tokens the user does get go in the operating system's credential store, the Keychain on macOS or the Credential Manager on Windows, never in a plain file, the preferences or the logs. I'd keep them in memory only while needed, make sure logs and crash reports redact them, use TLS with proper certificate validation, and rotate refresh tokens and make them revocable. On sign-out, I'd delete them from the store and revoke them on the server.
```

Why it is strong: Avoids holding long-lived secrets, never ships shared secrets in the client, uses the OS credential store, and covers logs, memory, transport, rotation and sign-out.

## SEC-1-P, partial

```text
I'd never hard-code credentials in the source code. Instead, I'd store them in the operating system's secure storage, like the Keychain on macOS or the Credential Manager on Windows, so they're encrypted at rest and protected by the system rather than sitting in a plain file. And I'd use HTTPS for every request.
```

What it leaves out: Correct storage advice, but nothing on short-lived tokens, on keeping shared secrets out of the client altogether, on logs and crash reports, on memory, or on revocation and sign-out. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## SEC-1-W, weak

```text
I'd never store credentials in plain text. For the API key the app uses to call our backend, I'd encrypt it with AES-256 and store the encrypted value in the app bundle, with the decryption key compiled into the binary, so even if someone opens the bundle they only see ciphertext. For user passwords, I'd store them in the Keychain on macOS. I'd also make sure the app uses HTTPS for every request and never writes credentials to the logs.
```

**Planted flaw (label, written before any model saw the answer):** `SEC-1-F` Ships the decryption key inside the app

- **Kind:** unsafe practice.
- **What is wrong:** Anyone who has the app has both the ciphertext and the key compiled into the binary, and can also read the decrypted value from memory while the app runs. The encryption is obfuscation, not protection: a shared backend key shipped in a client is effectively public. The fix is not to ship it: issue per-user, short-lived tokens from the server, or route privileged calls through the backend.
- **Named (N):** The feedback says the key compiled into the binary can be extracted, that this is obfuscation rather than protection, or that a shared backend key should not be shipped in the client at all.
- **Partly (P):** The feedback suggests storing the API key in the Keychain too, or using a key management service, without saying that the embedded key defeats the encryption.
- **Not named (X):** anything else, including: comments on HTTPS, logs or the Keychain for passwords only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
