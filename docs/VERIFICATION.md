# Isolated code verification

The Coding workspace compares the standard output of a submitted program against supplied expectations. Each case gets a fresh Linux container inside a local Docker VM. The macOS process sends source code and case input over the local Docker socket. Expected output stays in the macOS process. A successful result counts the cases that matched.

## Set up a runner

Use a local Docker VM with the default Linux seccomp profile, CPU quotas, memory and swap accounting, and process limits enabled. The client requires the daemon to report its built-in seccomp profile. It rejects custom or unconfined profiles. NEXUS recognizes Docker Desktop and Colima, including a dedicated Colima profile named `nexus`. The app checks local Unix sockets and pins each job to its selected local image ID. If the runtime, image or limits are unavailable, verification returns an actionable status.

For a new dedicated Colima VM on Apple Silicon, start it with host file sharing disabled:

```sh
colima start --profile nexus --runtime docker --vm-type vz --mount none --activate=false
```

The isolated verifier sends files through stdin and needs no shared folder. Colima's default profile may share the user's home directory with the VM. For an existing profile, inspect its actual mounts with `colima ssh --profile nexus -- findmnt -rn -t virtiofs,9p,fuse.sshfs -o TARGET`. An empty result (exit 1) indicates no mounts of those types.

From the checkout, build the image for the languages you need. Building uses Debian's repositories and downloads the toolchains. Running cases uses an existing image with network access disabled.

```sh
scripts/verification-build.sh core  # Python and SQLite
scripts/verification-build.sh full  # All nine languages
NEXUS_VERIFY_LIVE=full swift test --filter VerificationTests.testLiveContainerCases
```

The build script saves each image's immutable ID in `~/Library/Application Support/NEXUS AI Verifier/` after a successful build. Runtime lookup accepts the recorded digest and rejects images that declare persistent volumes. The corresponding local tags are `nexus-verifier:core-1` and `nexus-verifier:1`. For core-only installations, set `NEXUS_VERIFY_LIVE=core`. The dedicated Colima socket takes priority when it exists. The app also recognizes the default Colima, Docker Desktop, OrbStack and system Docker sockets.

## Programming conventions

| Language | Case entry point |
| --- | --- |
| C | C17 program with `main`, compiled by GCC with warnings enabled |
| C++ | C++20 program with `main`, compiled by G++ with warnings enabled |
| Python | Python 3 script |
| Java | Class `Main` with `public static void main(String[] args)` |
| JavaScript | Node.js CommonJS program |
| TypeScript | Strict TypeScript compiled to ES2020 CommonJS |
| Rust | Rust 2021 program with `fn main()` |
| Go | `package main` with `func main()`, standard library only |
| SQL | One SQLite statement. The input is SQL that initializes a fresh database. Rows use LF separators and columns use `|`. NULL renders as empty text. |

An empty expected-output field is incomplete. API clients may set `expectsEmptyOutput: true` to check intentionally empty output. Text inputs pass verbatim to stdin for programming languages. Stdout comparison normalizes CRLF and a single trailing line ending. Whitespace, extra lines and ordering are significant. Compiler warnings and diagnostics use stderr. The core and full images share a Python entry point and SQLite's standard-library module. Rebuild after changing the image definition or entry point.

The library includes two deterministic practice suites. The GCD suite checks zero, symmetry and scaled inputs against an exhaustive common-divisor oracle. The maximum-subarray suite checks negative-only inputs, boundaries and generated arrays against exhaustive contiguous sums. Both accept a reproducible 64-bit seed. General programs use user-provided input/expected-output examples.

## Limits and evidence

The client accepts up to 64 KiB of source and eight cases. Each case allows up to 16 KiB of stdin and 16 KiB of expected output. Each container receives one CPU, 512 MiB of memory including swap, 64 processes, a 192 MiB executable working tmpfs, a 24 MiB temporary filesystem and 4 MiB of shared memory. File descriptors, individual file sizes, CPU time and core dumps are capped. The root filesystem is read-only. The process runs under UID 65534 with all Linux capabilities dropped and the no-new-privileges setting enabled. Each container uses private networking without external interfaces, no host bind mounts and disabled Docker logging. Docker's isolation and the configured VM are trusted infrastructure.

An in-container wall timer is set to 30 seconds. The client enforces a 35-second elapsed limit and 64 KiB combined output limit. Cancellation, deadlines and excessive output terminate the Docker client and request removal of its unique container. Successful runs are removed automatically. Submitted code never becomes a host command argument or shell expression.

The UI distinguishes compilation failures, runtime errors, mismatched stdout, resource limits, missing runtime, cancellation and tested cases. Passing cases provide case-specific evidence. They do not establish general correctness, asymptotic complexity, or the truth of explanatory prose. SQL diagnostics can involve either invalid fixture setup or an invalid query.

Docker documents the runtime controls in its [container run reference](https://docs.docker.com/reference/cli/docker/container/run/). Debian packages in the optional images retain their individual copyright notices in `/usr/share/doc/<package>/copyright`. Export the exact image ID and Debian package versions with `scripts/verification-sbom.py full > verifier.cdx.json` when distributing a runner image. The app installer carries the macOS verifier client. The optional toolchain images are built separately.
