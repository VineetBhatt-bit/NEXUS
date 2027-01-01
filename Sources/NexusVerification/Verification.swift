// Copyright (c) 2026 Vineet Bhatt
import Foundation

public enum CodingLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case c, cpp, python, java, javascript, typescript, rust, go, sql
    public var id: Self { self }
    public var displayName: String {
        switch self {
        case .c: return "C"
        case .cpp: return "C++"
        case .python: return "Python"
        case .java: return "Java"
        case .javascript: return "JavaScript"
        case .typescript: return "TypeScript"
        case .rust: return "Rust"
        case .go: return "Go"
        case .sql: return "SQL"
        }
    }
}

public struct VerificationCase: Sendable, Equatable {
    public let input: String
    public let expectedOutput: String
    public let expectsEmptyOutput: Bool
    public init(input: String, expectedOutput: String, expectsEmptyOutput: Bool = false) {
        self.expectsEmptyOutput = expectsEmptyOutput
        self.input = input
        self.expectedOutput = expectedOutput
    }
}

public enum VerificationStatus: String, Codable, Sendable {
    case unavailable, invalidInput, compileFailed, runtimeFailed, wrongAnswer, tested, cancelled, limitExceeded
}

public struct VerificationReport: Equatable, Sendable {
    public let status: VerificationStatus
    public let summary: String
    public let details: String
    public let passedCases: Int
    public let totalCases: Int
}

private struct CasePayload: Encodable {
    let language: String
    let source: String
    let input: String
}

public struct CodeVerifier: Sendable {
    private let allowedFallbackSocket: String?

    /// Uses the dedicated Colima `nexus` VM. A developer may allow one other supported Docker socket,
    /// used only when that VM is absent, by starting the app with NEXUS_VERIFY_FALLBACK_SOCKET set to
    /// its exact path (VERI-3). An app opened from the Finder does not see that variable.
    public init() {
        allowedFallbackSocket = ProcessInfo.processInfo.environment["NEXUS_VERIFY_FALLBACK_SOCKET"]
    }

    public func verify(language: CodingLanguage, source: String,
                       cases: [VerificationCase]) async -> VerificationReport {
        await verify(language: language, source: source, cases: cases,
                     runtime: DockerRuntime.locate(allowedFallbackSocket: allowedFallbackSocket))
    }

    func verify(language: CodingLanguage, source: String, cases: [VerificationCase],
                runtime: (any VerificationRuntime)?) async -> VerificationReport {
        var passed = 0
        // The host-share check's result is kept with every result after it, so the user sees which
        // daemon ran the code and what it shares.
        var shareReport = ""
        func report(_ status: VerificationStatus, _ summary: String, _ details: String = "") -> VerificationReport {
            let evidence = [details, shareReport].filter { !$0.isEmpty }.joined(separator: "\n\n")
            return .init(status: status, summary: summary, details: evidence, passedCases: passed,
                         totalCases: cases.count)
        }
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, source.utf8.count <= 65_536 else {
            return report(.invalidInput, "Enter a program of up to 64 KiB.")
        }
        let casesFit = cases.allSatisfy { $0.input.utf8.count <= 16_384 && $0.expectedOutput.utf8.count <= 16_384 }
        guard (1...8).contains(cases.count), casesFit else {
            return report(.invalidInput, "Provide 1–8 test cases, with up to 16 KiB per input or expected output.")
        }
        guard cases.allSatisfy({ $0.expectsEmptyOutput || !Self.normalize($0.expectedOutput).isEmpty }) else {
            return report(.invalidInput, "Enter expected output for each test case.")
        }
        guard !Task.isCancelled else { return report(.cancelled, "Verification cancelled.") }
        guard let runtime else {
            return report(.unavailable, "Verification needs the Docker CLI and the dedicated Colima nexus VM.",
                          "Start the nexus profile as docs/VERIFICATION.md describes. A developer can allow one other "
                          + "Docker socket (default Colima, Docker Desktop, OrbStack or the system socket) by starting "
                          + "the app from a terminal with NEXUS_VERIFY_FALLBACK_SOCKET set to its exact path.")
        }
        do {
            let shares = try await runtime.hostShareCheck()
            shareReport = shares.text
            try Task.checkCancellation()
            // Untrusted code runs in the dedicated VM only once it is known to share no host folder.
            if runtime.requiresNoHostShares && shares.outcome != .noneShared {
                let summary = shares.outcome == .shared
                    ? "Verification stopped: the nexus VM shares host folders with this Mac."
                    : "Verification stopped: the nexus VM's host shares could not be checked."
                return report(.unavailable, summary, "Nothing was run. The verifier runs code only in a VM that shares "
                              + "no host folder; docs/VERIFICATION.md shows how to start the nexus profile without "
                              + "mounts.")
            }
            let image = try await runtime.selectImage(for: language)
            for (index, test) in cases.enumerated() {
                try Task.checkCancellation()
                let payload = try JSONEncoder().encode(CasePayload(language: language.rawValue, source: source,
                                                                   input: test.input))
                let result = try await runtime.runCase(image: image, payload: payload)
                let label = "Case \(index + 1) of \(cases.count)"
                let diagnostic = String(decoding: result.stderr.prefix(4096), as: UTF8.self)
                switch result.status {
                case 0: break
                case 30: return report(.compileFailed, "\(label) failed its compilation or syntax check.", diagnostic)
                case 31:
                    // runner.py exits with 31 for an SQLite error in the query or the case's setup statements,
                    // its standard input, as well as for a program's runtime error (VER-11).
                    let what = language == .sql
                        ? "stopped with an SQL error, in the query or in its standard input."
                        : "exited with a runtime error."
                    return report(.runtimeFailed, "\(label) \(what)", diagnostic)
                case 32, 124, 137, 152: return report(.limitExceeded, "\(label) exceeded a resource limit.", diagnostic)
                default: return report(.unavailable, "\(label) could not complete in the runner.", diagnostic)
                }
                guard let output = String(data: result.stdout, encoding: .utf8) else {
                    return report(.wrongAnswer, "\(label) produced non-UTF-8 output.")
                }
                guard Self.normalize(output).utf8.elementsEqual(Self.normalize(test.expectedOutput).utf8) else {
                    return report(.wrongAnswer, "\(label) produced different output.",
                                  "Expected:\n\(test.expectedOutput.prefix(2048))\n\nReceived:\n\(output.prefix(2048))")
                }
                passed += 1
            }
            return report(.tested, "Passed \(passed) of \(cases.count) supplied test cases.",
                          "Compared standard output in a fresh isolated container per case. General correctness "
                          + "and complexity remain unverified.")
        } catch is CancellationError {
            return report(.cancelled, "Verification cancelled.")
        } catch RunnerError.resourceLimit {
            return report(.limitExceeded, "The runner exceeded its time or output limit.")
        } catch {
            return report(.unavailable, "Verification could not run.", error.localizedDescription)
        }
    }

    // Ignore CRLF transport and a single final newline. Blank lines and spaces are significant.
    static func normalize(_ output: String) -> String {
        var result = output.replacingOccurrences(of: "\r\n", with: "\n")
        if result.last == "\n" { result.removeLast() }
        return result
    }
}

protocol VerificationRuntime: Sendable {
    /// Whether this daemon must share no host folder before code runs (the dedicated VM).
    var requiresNoHostShares: Bool { get }
    func hostShareCheck() async throws -> HostMountInventory.Check
    func selectImage(for language: CodingLanguage) async throws -> String
    func runCase(image: String, payload: Data) async throws -> CLIResult
}

struct CLIResult: Sendable {
    let status: Int32
    let stdout: Data
    let stderr: Data
}

enum RunnerError: LocalizedError {
    case unavailable(String)
    case resourceLimit
    var errorDescription: String? {
        switch self {
        case .unavailable(let message): return message
        case .resourceLimit: return "The runner exceeded its time or output limit."
        }
    }
}
