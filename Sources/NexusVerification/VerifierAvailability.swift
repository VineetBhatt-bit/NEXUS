// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Whether code verification could run now, for "Check connections" (connection health).
///
/// It takes the verifier's own first steps and stops there. It finds the Docker CLI and the
/// dedicated Colima `nexus` VM's socket as `CodeVerifier` does, runs the host-share check
/// (VERI-3), and asks the daemon for its limits and the registered verifier image, as a Python run
/// would. All of that only reads: it never starts, stops or changes the VM, never pulls or builds
/// an image, and never runs a container or any user code.
public enum VerifierAvailability {
    public enum State: Sendable, Equatable {
        /// A Python check would run: the VM shares no host folder (or a fallback daemon the
        /// developer allowed answered), the daemon enforces the runner's limits, and a verifier
        /// image is registered.
        case ready
        /// The Docker CLI or the VM's socket is absent.
        case missing
        /// The daemon was found but cannot be used now: it did not answer, its host shares could
        /// not be checked, the dedicated VM shares host folders (the verifier then refuses to run),
        /// or no verifier image is registered.
        case unreachable
    }

    public struct Status: Sendable, Equatable {
        public let state: State
        public let reason: String

        public init(state: State, reason: String) {
            self.state = state
            self.reason = reason
        }
    }

    /// What the image step said: the image a Python run would use was found, or why not.
    enum ImageCheck: Equatable {
        case registered
        case unavailable(String)
        case timedOut
    }

    /// The check, on the daemon `CodeVerifier` would use: the dedicated VM, or the one fallback
    /// socket named in NEXUS_VERIFY_FALLBACK_SOCKET when that VM is absent.
    public static func check() async -> Status {
        let fallback = ProcessInfo.processInfo.environment["NEXUS_VERIFY_FALLBACK_SOCKET"]
        return await check(DockerRuntime.locate(allowedFallbackSocket: fallback))
    }

    /// The check on `runtime`, or `missing` when there is none. The image step runs only when the
    /// verifier itself would reach it.
    static func check(_ runtime: (any VerificationRuntime)?) async -> Status {
        guard let runtime else {
            return decide(found: false, dedicated: true, shares: nil, image: nil)
        }
        let dedicated = runtime.requiresNoHostShares
        let shares: HostMountInventory.Check?
        do {
            shares = try await runtime.hostShareCheck()
        } catch {
            shares = nil
        }
        guard let shares, !dedicated || shares.outcome == .noneShared else {
            return decide(found: true, dedicated: dedicated, shares: shares, image: nil)
        }
        let image: ImageCheck
        do {
            _ = try await runtime.selectImage(for: .python)
            image = .registered
        } catch RunnerError.resourceLimit {
            image = .timedOut
        } catch {
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            image = .unavailable(plain(error.localizedDescription, home: home))
        }
        return decide(found: true, dedicated: dedicated, shares: shares, image: image)
    }

    /// `text`, which can hold the daemon's own error output, with the home folder written as "~"
    /// and every control, format, line or paragraph separator character replaced by a space, so it
    /// shows as one plain line and does not name the account.
    static func plain(_ text: String, home: String) -> String {
        var shown = ""
        for scalar in HostMountInventory.tilde(text, home: home).unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                shown.append(" ")
            default:
                shown.unicodeScalars.append(scalar)
            }
        }
        return shown
    }

    /// The status for what the steps found. `shares` is nil when the host-share check did not
    /// complete, and `image` is nil when the image step did not run.
    static func decide(found: Bool, dedicated: Bool, shares: HostMountInventory.Check?,
                       image: ImageCheck?) -> Status {
        guard found else {
            return Status(state: .missing, reason: "The Docker CLI or the Colima nexus VM's socket was not found. "
                          + "Start the nexus profile as docs/VERIFICATION.md describes.")
        }
        let daemon = dedicated ? "The nexus VM" : "The fallback Docker daemon allowed by NEXUS_VERIFY_FALLBACK_SOCKET"
        guard let shares else {
            return Status(state: .unreachable, reason: daemon + " was found, but its host-share check did not "
                          + "complete.")
        }
        if dedicated {
            switch shares.outcome {
            case .shared:
                return Status(state: .unreachable, reason: "The nexus VM shares host folders with this Mac, so "
                              + "verification refuses to run. " + shares.text)
            case .unknown:
                return Status(state: .unreachable, reason: "The nexus VM's host shares could not be checked, so "
                              + "verification refuses to run. " + shares.text)
            case .noneShared:
                break
            }
        }
        switch image {
        case nil:
            return Status(state: .unreachable, reason: daemon + " was not asked for its verifier image.")
        case .timedOut:
            return Status(state: .unreachable, reason: daemon + " did not answer in time.")
        case .unavailable(let message):
            return Status(state: .unreachable, reason: message)
        case .registered:
            if dedicated {
                return Status(state: .ready, reason: "The nexus VM answered, shares no host folder, enforces the "
                              + "runner's limits, and has a verifier image registered for Python.")
            }
            return Status(state: .ready, reason: daemon + " answered, enforces the runner's limits, and has a "
                          + "verifier image registered for Python. Its host shares are reported, not required to be "
                          + "none: " + shares.text)
        }
    }
}
