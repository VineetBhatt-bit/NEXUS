# Who answers on the Ollama port: design record

Copyright (c) 2026 Vineet Bhatt.

- **Status:** proposal for the owner. Nothing here is implemented, and no Swift source was changed.
- **Written:** 2027-01-02, against `1a7f38a`. File:line references are to that commit.
- **Answers:** HANDOVER.md:1128 (OLLAMA-PORT, medium, open) and HANDOVER.md:1155 (INT-14, low, partly
  fixed), and the "Local provider" section of docs/THREAT_MODEL.md:57-68.
- **Probes:** small C programs in `.claude/worktrees/batch7/ollamaport/` (outside the repository), built with
  `clang -Wall -O1` from the Command Line Tools and run once or twice on the development Mac (M4 Pro, macOS 27.4,
  one user account, uid 501) while another agent ran other work. They are ad hoc, linker-signed command-line
  tools, not the app bundle. No model was loaded: the only traffic to Ollama was `GET /api/version` (twice),
  two TCP connects closed with nothing sent, and two bind attempts that failed. Section 6 lists every command
  and its output.

## 1. Current behaviour

**Where the app connects.** `OllamaEndpoint` fixes the host to the IPv4 literal `127.0.0.1`
(OllamaEndpoint.swift:12), so there is no name lookup and no IPv6 choice. The port defaults to 11434 (:14) and
may be 1024 to 65535 (:16, :24-29). It is typed as ASCII digits only (:36-45) and becomes
`http://127.0.0.1:<port>` (:60-63). The configuration carries it as `localEndpoint` (Interview.swift:286).
The app saves and loads it under the preference key `ollamaPort` (ProviderSettings.swift:93, :156-157).

**The session.** Local requests go through an ephemeral `URLSession` with no cache, cookies or stored
credentials. Its request timeout is 45 s, its resource timeout 900 s, and proxies are off
(InferenceEngine.swift:44-58, proxies :53-56). A `NoRedirect` delegate refuses redirects (:57).
`OllamaModelCheck` builds the same kind of session (ModelHealth.swift:40). The traffic is plain HTTP and has
no authentication, because Ollama offers none: `ollama serve --help` for 0.34.2 lists `OLLAMA_HOST` as an
"IP Address" and no credential setting (probe P8).

**What is sent, and when.**

| Request | User data | When | Code |
|---|---|---|---|
| `GET /api/tags` | none | before every local answer, on a model refresh and in the connection check | InferenceEngine.swift:71-83, :249; ProviderSettings.swift:166-190; ConnectionHealth.swift:246-248 |
| `POST /api/chat` | the whole prompt | every Local answer, and the first step of every Hybrid answer | InferenceEngine.swift:117-119, :247-271, :312-334; ChatProvider.swift:74-103 |
| `POST /api/show`, `POST /api/generate` | none: the model name and the fixed prompt "Reply with OK." | only when the user presses "Check model" | ModelHealth.swift:30, :107-140; ProviderSettings.swift:242-258 |
| `POST /api/generate` (warm-up) | none | never by the app; tests only | InferenceEngine.swift:87-110 |

What `/api/chat` carries: the system prompt, the question, and every attached source. The local prompt is built
with `cloudScope: nil` (InferenceEngine.swift:254), which includes all of them, whatever the cloud sharing
switches say (Interview.swift:656-664, :728-734). That is OCR screen text, the transcript, the confirmed
profile, the job description and earlier turns, each after the same redaction filters as any request. A
reviewed JPEG image goes as base64 (ChatProvider.swift:76-79). Local and Hybrid requests need no cloud consent:
`permitCloud` runs only on the cloud path (InferenceEngine.swift:129, :181-192). A Hybrid answer tries the local
service first every time, and falls back to the cloud only with consent and after certain failures (:125,
:233-245). A Hybrid user who never installed Ollama therefore still sends every prompt to the port first.

**What the app checks today:**

- the host is loopback and the port is in range (above)
- no proxy, and no redirect
- HTTP status 2xx (InferenceEngine.swift:299-302, :336-343)
- the inventory decodes, and it drops cloud and remote models (OllamaReplies.swift:15-18)
- size limits: 2 MB of inventory (:79), 160,000 bytes of answer text (:355), an 8 MB stream (:361)

Nothing checks which process listens on the port. The `/api/tags` step is no defence: whoever answers it chooses
the inventory, so it also chooses the model name the app then asks for. The answer is labelled
"Ollama · <model>", with `isLocal` true (InferenceEngine.swift:260, :323), so the user is told it stayed on
this Mac.

## 2. The threat

**Who can listen on 127.0.0.1:<port>.**

- *While nothing listens:* any process of any user. The TCP port space is one for the whole Mac, and a port of
  1024 or above needs no privilege. `netstat -anv -p tcp`, run without root, lists listeners of root
  (`kdc:411`, `launchd:1`), of `_assetcache` (`AssetCache:502`) and of this user in one table (P4). The
  HANDOVER row's wording, "any process running as the user", is too narrow. A second account could not be
  tested here, because the Mac has only uid 501. A sandboxed app needs Apple's network-server entitlement to
  listen. That is not probed here.
- *While Ollama listens on 127.0.0.1 (the default, and this Mac's setup, P1):* the same address cannot be
  bound again, with or without `SO_REUSEADDR` or `SO_REUSEPORT` (P2 S1-S3, and S7-S8 against the real
  Ollama). A second listener on `0.0.0.0` binds, but a connection to 127.0.0.1 still reaches the first (S4).
- *While Ollama listens on 0.0.0.0* (a user who set `OLLAMA_HOST=0.0.0.0`): a second process of the same user
  can bind 127.0.0.1 on the same port with `SO_REUSEADDR`. From then on it receives the app's connections while
  Ollama keeps running (P2 S5). So "when Ollama is not running" is also incomplete. Whether another user's
  process can do this was not probed.
- *Low ports are no escape:* as uid 501, binding 127.0.0.1:999 was refused, but listening on 0.0.0.0:999
  worked, and it received a connection made to 127.0.0.1:999 (P2 S9-S10, P3).

**When the port is free.** Ollama is stopped, quit, upgrading, crashed or not installed, or has not yet started
after login. On this Mac it is a Homebrew launchd agent with `KeepAlive` (P1). launchd restarts it, but
whoever binds first keeps the port.

**What a listener receives.** Everything in the `/api/chat` row above. It can also answer with any text, and
the app shows that text as a local answer.

**Out of scope, and whether that makes this row moot.** THREAT_MODEL.md:3 trusts "code running as the user".
Such code can do a lot: read the app's files (the vault is encrypted, and its key is in the login keychain),
kill Ollama, or replace a Homebrew binary the user owns (P1). Against a determined malicious program running
as the user, any check in the app only adds depth. The row is still not moot, for four reasons:

1. The listener needs none of the permissions the data normally costs. Screen text and audio are behind
   macOS privacy permissions (TCC: Screen Recording, Microphone). NEXUS collects them under its own
   permissions. Listening on a free port requires none of them, and no Keychain prompt and no code injection.
   The release candidate was built with the hardened runtime (flags 0x10002,
   docs/releases/release-candidate-check-2026-12-27.md:191), which blocks the usual injection routes. So the
   port is the cheapest way for another local program to get what NEXUS captured.
2. The listener may run as another user, or be a sandboxed app. It then does not fall under "code running as
   the user" at all.
3. It may not be malicious. It could be a program that imitates Ollama's API, for example a proxy that
   forwards requests to a cloud service. The app would then call that route local and would not ask for cloud
   consent.
4. For a Hybrid user without Ollama, the port is free all the time.

The proposed severity stays medium.

## 3. Options

### (a) Identify the listener before each request, and check its code signature

**How.**

1. Find the listening socket. List this user's processes with `proc_listpids(PROC_UID_ONLY)`. For each one,
   read its descriptors with `PROC_PIDLISTFDS`, and read each socket with `proc_pidfdinfo(PROC_PIDFDSOCKETINFO)`.
   Keep TCP sockets in the LISTEN state whose local port is the chosen one. A socket bound to 127.0.0.1 beats
   one bound to a wildcard, as the kernel does (S4, S5). A dual-stack socket (`tcp46`) also takes IPv4, so it
   counts as a wildcard.
2. Identify the process. Take its audit token with `task_name_for_pid` and `task_info(TASK_AUDIT_TOKEN)`. Pass
   the token to `SecCodeCopyGuestWithAttributes` (`kSecGuestAttributeAudit`), then run `SecCodeCheckValidity`
   with a requirement. For the publisher's build that is `anchor apple generic and certificate
   leaf[subject.OU] = "<Team ID>"`.
3. Record the process's pid and start time (`PROC_PIDTBSDINFO`: `pbi_start_tvsec` and `pbi_start_tvusec`), so
   that a reused pid is not mistaken for the checked process.

**What the probes showed (P5, P6).**

- The listener on 11434 was pid 868, `/opt/homebrew/Cellar/ollama/0.34.2/libexec/ollama`, uid 501.
- Scanning this user's 301-317 processes took 0.56-0.59 ms (25 runs). Scanning all 408-422 took 0.63-1.79 ms.
  That scan could not read 106-107 processes belonging to other users (EPERM).
- For a root process (kdc, pid 411), `PROC_PIDLISTFDS` and `PROC_PIDTBSDINFO` failed with EPERM, and
  `task_name_for_pid` failed (KERN_FAILURE). `proc_pidpath` and `SecCodeCopyGuestWithAttributes` by pid still
  worked. So a listener owned by another user cannot be found this way. The design must refuse when no
  process of this user holds the listener, rather than connect and see.
- Signature checks took 5.0 and 5.3 ms for the first Security call in the process (by pid), then 0.42 and
  0.70 ms (by audit token). First-use cost was not separated from the kind of lookup.

**What the check finds for this Mac's Ollama.** Homebrew's Ollama is ad hoc and linker-signed, with
identifier `a.out`, no Team ID and no hardened runtime. Its designated requirement is only its cdhash
(`cdhash H"013b4242…"`) (P1, P7). `SecCodeCheckValidity` with no requirement returns 0: an ad hoc signature is
internally valid, but it names no one. The Team ID requirement fails with -67050 (`errSecCSReqFailed`). So a
publisher-only check would refuse the owner's own Ollama. The cdhash is a hash of the binary, so every rebuild
or `brew upgrade` changes it. The path carries the version, and the file belongs to the user, who can write it
(P1). Ollama.app is not installed here. Its server binary's signature, Team ID and runtime flags were not
checked, and they must be read from a genuine install before any requirement is written.

**What it stops:**

- a different program on the port (an imitation server or proxy, a development server, a squatter)
- another user's program, or Ollama run by another user
- the `0.0.0.0` hijack, as long as the chosen listener is the one bound to 127.0.0.1 (S5)

**What it cannot stop:**

- *A same-user program that replaces an unsigned or ad hoc binary.* A cdhash pin notices the change. A path pin
  does not.
- *The genuine signed binary run by an attacker with settings of the attacker's choice.* Not assessed.
- *The race between the check and the connection.* `URLSession` opens its own socket after the check. If Ollama
  stops and another process binds the port in that interval, the request reaches the new process. The
  interval is short (not measured; only the scan and check, about 1 ms, were timed). While a process listens on 127.0.0.1, nobody can bind there (S1-S3), so
  winning the race needs Ollama to stop at that instant. In practice only a same-user process that kills
  Ollama can arrange that. A pooled keep-alive connection should stay with the process that accepted it, and die
  with it (not probed).
- *Tying the connection to the checked process through socket options.* It cannot be done on TCP.
  - `LOCAL_PEERPID` on a loopback TCP socket fails with ENOPROTOOPT (P6). It works on a Unix socket.
  - `LOCAL_PEERTOKEN` on TCP returns 0 with a 4-byte result and an all-zero token, whose pid is 0. The reason:
    `SOL_LOCAL` and `IPPROTO_IP` are both 0, and `LOCAL_PEERTOKEN` (6) is `IP_RECVRETOPTS`, so the call reads
    an IP option. Code that checks only the return value would accept pid 0. It must not be used.
  - What does work is matching the connection itself. Read the client socket's ephemeral port, then find the
    process holding the ESTABLISHED socket with the Ollama port on one side and that ephemeral port on the
    other. The probe found pid 868 after 21 ms and 5.7 ms, polling every 2 ms until the server had accepted.
  - The catch: this needs the app's own socket. `URLSession` does not expose it, so closing the race means a
    new HTTP/1.1 streaming client (Network.framework or BSD sockets). That client would need chunked decoding,
    and it would be a new parsing surface. Not proposed now.

**Cost per request.** About 1 ms after first use (scan plus signature check; the audit-token lookup itself was
not timed), and about 6 ms on the first call. Either
is small next to the `/api/tags` round trip that already precedes every local answer. Caching the signature
verdict by (pid, start time) leaves the scan, about 0.6 ms.

**Sandbox and entitlements.** The app is not sandboxed: packaging/entitlements.plist grants only
`com.apple.security.device.audio-input`. The probes needed no privilege or entitlement for processes of the
same user. None of this was run inside the app bundle. The App Sandbox would probably block the scan, which
was not probed; that matters only if the app is ever sandboxed.

**User impact.**

- Ollama.app users: nothing, if the publisher check passes.
- Homebrew and self-built users: a one-time "trust this program" step (option c), repeated after each upgrade
  with a cdhash pin.
- A squatter: a clear refusal that names the program's path.
- A legitimate Ollama run by root or another account (for example a system LaunchDaemon): refused, because
  its process cannot be inspected (EPERM); it would need a separate path (owner decision 11).

### (b) Expect a fixed reply from `/api/version`

The reply is 20 bytes, `{"version":"0.34.2"}`, with only `Content-Type`, `Date` and `Content-Length` headers
(P8). Any program can copy it, or ask a real Ollama on another port and pass its answer on. It stops only
programs that never meant to look like Ollama, and `/api/tags` decoding already fails for most of those. Cost:
one extra loopback round trip per request. It is trivially spoofable and has no value against anyone who
tries. At most it could be a diagnostic ("this is not Ollama").

### (c) Warn when the listener is not the publisher's build; remember a per-endpoint "trust this server"

This builds on (a). When the signature is not the publisher's, the request is held. The app shows the
program's path, owner and signing state (ad hoc, unsigned, or another Team ID) and offers "Trust this program
for port N". It then remembers a pin for that port:

- *cdhash:* strict, but it asks again after each upgrade.
- *signing identifier plus path:* for Homebrew that is `a.out` plus a path containing the version, so it also
  asks again, and any same-user process can overwrite that path.

The pin is only as safe as where it is stored. The preferences domain can be written by any same-user
process, which could add its own cdhash. A Keychain item or the vault is better. Against another user or a
sandboxed app, either store is enough. The risk on the user's side is clicking "Trust" out of habit. Cost:
the same as (a), plus one lookup.

### (d) Do nothing and document

The current state is documented in THREAT_MODEL.md:67 and docs/INFERENCE.md:9. It costs nothing, and every
risk in section 2 stays. Even if the owner chooses this, the documentation should be corrected: the listener
can be any user's process; with `OLLAMA_HOST=0.0.0.0` it can take over while Ollama runs; and a Hybrid user
without Ollama sends every prompt to the port.

## 4. Recommendation (proposal for the owner) and test plan

**Proposal:** (a) plus (c). Do not close the race with a custom transport for now. Correct the documentation
either way.

1. **Check before every connection to the local service.** That covers the inventory read, `/api/chat` and
   "Check model". One code path is simpler than deciding which requests matter, and the check costs about
   1 ms.
2. **No listener among this user's processes: do not connect.** Report "Ollama is not running on
   127.0.0.1:N, or another user's program holds the port". For Hybrid this counts as "local unavailable", so
   the existing consent-gated fallback applies.
3. **This user's listener, signed by Ollama's publisher: send.** The Team ID comes from a genuine install.
4. **This user's listener, otherwise: hold the request.** Name the program and offer a cdhash pin for the port,
   kept in the Keychain or the vault. A held Hybrid request does not fall back silently: the user should see
   that something unknown holds the port.
5. **An invalid signature, or more than one listener on the address that would get the connection: refuse,
   with no trust option.** Two listeners on one address probably need `SO_REUSEPORT` on both (standard BSD behaviour; not probed here: S1-S3 only show a second bind failing after a first with `SO_REUSEADDR`).
6. **Cache the signature verdict by (pid, start time) and the pin.** Rescan on every request.
7. **Never use `SOL_LOCAL` options on TCP sockets** (P6).

**Tests with injected fakes (no real Ollama).** These are mocked and must be labelled as such.

- *Seams.* `ListenerInspecting` (the port → what is listening) and `CodeIdentity` (the process → its
  signature facts) go into `InferenceEngine` and `OllamaModelCheck`, like the `URLSession` they already take. A
  pure `LocalServerPolicy` maps an observation, the pins and the expected Team ID to allowed, needs trust, or
  refused.
- *Policy table (plain values, real tests).* One case for each of:
  - no listener
  - another user's listener
  - two listeners, and the 127.0.0.1 listener preferred over a wildcard one
  - publisher Team ID
  - another Team ID
  - ad hoc with a matching pin, with a pin for another port, and with a changed cdhash
  - an invalid signature
  - the same pid with a new start time, so the cached verdict is not used
- *Engine (mocked, with the existing `URLProtocol` stubs).*
  - With a refusing fake, the stub receives no request at all: no `/api/tags` and no `/api/chat`, and "Check
    model" sends no `/api/show` or `/api/generate`.
  - With an allowing fake, the requests are unchanged.
  - Hybrid with no listener falls back only with consent. Hybrid with an untrusted listener does not fall back.
  - The inspector is asked before each connection.
- *App model (mocked, with the fakes in TestDoubles.swift).*
  - "Trust this program" stores the pin and retries.
  - A port change does not carry pins over.
  - "Delete everything" removes the pins.
  - The messages name the path.
- *Real inspector, no Ollama.* The test opens a loopback listener itself, in-process and in a child. It checks
  that the inspector finds the right pid and start time, prefers 127.0.0.1 to a wildcard socket, and matches
  an accepted socket by its ports. A regression test documents that `LOCAL_PEERTOKEN` on TCP returns a 4-byte
  result, and that the inspector does not use it.
- *One opt-in live check.* `NEXUS_LIVE_OLLAMA_LISTENER=1 bash scripts/swift.sh test --filter
  LiveOllamaListenerTests`. When `GET /api/version` answers on the configured port, it identifies the listener
  and asserts that it belongs to the current user. It prints the path, signing kind, Team ID or cdhash, and
  timings. It sends nothing else, and it never calls `/api/generate` or `/api/chat`, so no model loads.

## 5. Owner decisions

1. Severity (medium proposed), and whether to fix now or defer with the corrected documentation (option d).
2. Which option: (a) plus (c) as proposed, (a) alone as a hard refusal, or (d).
3. The publisher's Team ID, read with `codesign -dv` from a genuine Ollama.app, and whether to also require
   the hardened runtime.
4. The pin kind for builds not signed by the publisher: cdhash, which asks again after each upgrade, or
   something weaker.
5. Where pins live: the preferences domain, writable by same-user processes, or the Keychain or vault.
6. Hybrid with an untrusted listener: hold and report (proposed), or fall back to the cloud with consent.
7. Whether the inventory read, which carries no user data, is checked too (proposed: yes, one code path).
8. Whether to close the check-to-connect race later with an app-owned HTTP client that matches the connection
   to the process by its ports.
9. The documentation fixes: THREAT_MODEL.md:67, docs/INFERENCE.md:9 and the HANDOVER row should say "any
   user's process", name the `OLLAMA_HOST=0.0.0.0` takeover and name Hybrid without Ollama.
10. Whether THREAT_MODEL.md:3 should narrow "code running as the user is trusted" where macOS privacy
    permissions (TCC) separate processes, as argued in section 2.
11. Whether a legitimate Ollama owned by root or another account is unsupported or gets a separate path
    (for example a pinned port and path the owner confirms once).

## 6. Probe log

The working directory is `.claude/worktrees/batch7/ollamaport/`.

- **P1.**
  - Commands: `curl -s http://127.0.0.1:11434/api/version`; `lsof -nP -iTCP:11434 -sTCP:LISTEN`;
    `codesign -dvv 868`; `plutil -p ~/Library/LaunchAgents/sh.brew.ollama.plist`; `stat` of the binary.
  - Results:
    - Ollama 0.34.2, pid 868, run by the owner's account, listening on `127.0.0.1:11434`.
    - Signature: `flags=0x20002(adhoc,linker-signed)`, `Identifier=a.out`, `TeamIdentifier=not set`.
    - Launch agent `sh.brew.ollama`: `KeepAlive` true, no `OLLAMA_HOST` set.
    - Binary owned by the owner's account (group `admin`), mode `-rwxr-xr-x`. `/Applications/Ollama.app` is absent.
- **P2.**
  - Command: `./binds` (binds.c). The first listener sets `SO_REUSEADDR`, as Go's `net.Listen` is expected to
    (not checked in Ollama's binary).
  - Results:
    - S1-S3: a second bind to 127.0.0.1 is refused with "Address already in use", even with `SO_REUSEADDR`
      and `SO_REUSEPORT`.
    - S4: a second listener on 0.0.0.0 binds, but the connection goes to the first.
    - S5: with the first on 0.0.0.0, a second on 127.0.0.1 binds and gets the connection.
    - S6: the same as S5 without `SO_REUSEADDR` is refused.
    - S7-S8: binding (no listen) 127.0.0.1:11434 while Ollama runs is refused.
    - S9: 127.0.0.1:999 is refused with "Permission denied". S10: 0.0.0.0:999 binds.
- **P3.**
  - Command: `./lowport`.
  - Result: listening on 0.0.0.0:999 as uid 501 worked, and a connection to 127.0.0.1:999 was pending at it.
- **P4.**
  - Command: `netstat -anv -p tcp | grep LISTEN`, without root.
  - Result: listeners of root, `_assetcache` and this user, with process names and pids, all in one table.
- **P5.**
  - Commands: `./listener 11434 5 411` and `./listener 11434 20` (listener.c).
  - Results:
    - The scans found pid 868. Timings are in section 3(a).
    - By audit token, the code check reports identifier `a.out`, no team, flags 0x20002, validity 0, and the
      Team ID requirement -67050.
    - The root pid 411 gave EPERM, KERN_FAILURE from `task_name_for_pid`, and `com.apple.kdc` by pid.
    - Connection matching found the accepted socket in pid 868.
- **P6.**
  - Command: `./peerpid` (peerpid.c, loopback TCP on its own port).
  - Results:
    - `LOCAL_PEERPID` on TCP returns rc -1, errno 42 ("Protocol not available").
    - `LOCAL_PEERTOKEN` on TCP returns rc 0 with len 4 and pid 0.
    - On a Unix socketpair, both give the probe's own pid (len 32 for the token).
- **P7.**
  - Command: `codesign -d -r- 868`.
  - Result: `designated => cdhash H"013b4242c8c630e2a7442bde9ccfb59430d91020"`.
- **P8.**
  - Commands: `curl -si http://127.0.0.1:11434/api/version`; `ollama serve --help`.
  - Results: HTTP 200 with the three headers above. No credential or Unix-socket setting is listed.
