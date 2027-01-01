// Copyright (c) 2026 Vineet Bhatt
import Foundation
import XCTest
@testable import NexusVerification

/// A runtime double: fixed host-share result and case results, nothing launched (mocked).
private actor StubRuntime: VerificationRuntime {
    let results: [CLIResult]
    let share: HostMountInventory.Check
    nonisolated let requiresNoHostShares: Bool
    var payloads: [Data] = []
    var imageRequests = 0

    init(_ results: [CLIResult], share: HostMountInventory.Check.Outcome = .noneShared, dedicated: Bool = true) {
        self.results = results
        self.share = HostMountInventory.Check(outcome: share, text: "Fixture VM host shares: \(share).")
        requiresNoHostShares = dedicated
    }

    func hostShareCheck() -> HostMountInventory.Check {
        share
    }

    func selectImage(for language: CodingLanguage) -> String {
        imageRequests += 1
        return "fixture"
    }

    func runCase(image: String, payload: Data) -> CLIResult {
        defer { payloads.append(payload) }
        return results[payloads.count]
    }
}

final class VerificationTests: XCTestCase {
    let verifier = CodeVerifier()
    let sample = VerificationCase(input: "3 4", expectedOutput: "7")
    func testDaemonSelectionRequiresConsentForTheSpecificFallback() {
        let home = "/Users/fixture"
        let nexus = home + "/.colima/nexus/docker.sock"
        let desktop = home + "/.docker/run/docker.sock"
        let other = home + "/.colima/default/docker.sock"
        func select(_ allowed: String?, _ available: Set<String>) -> String? {
            DockerRuntime.chooseSocket(home: home, allowedFallbackSocket: allowed, exists: available.contains)
        }
        XCTAssertNil(select(nil, [desktop, other, "/var/run/docker.sock"]))
        XCTAssertEqual(select(desktop, [desktop, other]), desktop)
        XCTAssertNil(select(other, [desktop]))
        XCTAssertNil(select("1", [desktop, "1"]))
        XCTAssertNil(select("tcp://localhost:2375", ["tcp://localhost:2375"]))
        XCTAssertEqual(select(desktop, [desktop, nexus]), nexus)
        XCTAssertEqual(select(nil, [nexus]), nexus)
    }

    func testTheHostShareReportIsKeptWithPassingAndFailingCases() async {
        for stdout in ["7", "wrong"] {
            let runtime = StubRuntime([.init(status: 0, stdout: Data(stdout.utf8), stderr: Data())])
            let result = await verifier.verify(language: .python, source: "fixture", cases: [sample], runtime: runtime)
            XCTAssertEqual(result.status, stdout == "7" ? .tested : .wrongAnswer)
            XCTAssertTrue(result.details.contains("Fixture VM host shares: noneShared."))
        }
    }

    func testTheDedicatedVMRunsNothingUnlessItSharesNoHostFolder() async {
        let summaries: [(HostMountInventory.Check.Outcome, String)] = [
            (.shared, "Verification stopped: the nexus VM shares host folders with this Mac."),
            (.unknown, "Verification stopped: the nexus VM's host shares could not be checked."),
        ]
        for (outcome, summary) in summaries {
            let runtime = StubRuntime([.init(status: 0, stdout: Data("7".utf8), stderr: Data())], share: outcome)
            let result = await verifier.verify(language: .python, source: "fixture", cases: [sample], runtime: runtime)
            XCTAssertEqual(result.status, .unavailable)
            XCTAssertEqual(result.summary, summary)
            XCTAssertTrue(result.details.hasPrefix("Nothing was run."))
            XCTAssertTrue(result.details.contains("Fixture VM host shares: \(outcome)."))
            let images = await runtime.imageRequests
            let payloads = await runtime.payloads
            XCTAssertEqual(images, 0, "No image is chosen")
            XCTAssertEqual(payloads, [], "No case is run")
        }
    }

    func testAFallbackDaemonIsReportedButNotGated() async {
        // The developer authorized it with its risk, so its unknown shares are shown, not refused.
        let runtime = StubRuntime([.init(status: 0, stdout: Data("7".utf8), stderr: Data())], share: .unknown,
                                  dedicated: false)
        let result = await verifier.verify(language: .python, source: "fixture", cases: [sample], runtime: runtime)
        XCTAssertEqual(result.status, .tested)
        XCTAssertTrue(result.details.contains("Fixture VM host shares: unknown."))
    }
    func testInputValidationAndMissingRuntime() async {
        let invalid = await verifier.verify(language: .python, source: "", cases: [sample], runtime: nil)
        XCTAssertEqual(invalid.status, .invalidInput)
        let oversized = await verifier.verify(language: .c, source: String(repeating: "x", count: 65537), cases: [sample], runtime: nil)
        XCTAssertEqual(oversized.status, .invalidInput)
        let noCases = await verifier.verify(language: .sql, source: "select 1", cases: [], runtime: nil)
        XCTAssertEqual(noCases.status, .invalidInput)
        let unavailable = await verifier.verify(language: .java, source: "class Main {}", cases: [sample], runtime: nil)
        XCTAssertEqual(unavailable.status, .unavailable)
    }

    func testExpectedOutputIsCheckedOnHostAndKeptOutOfPayload() async throws {
        let stub = StubRuntime([.init(status: 0, stdout: Data("7\r\n".utf8), stderr: Data()),
                                .init(status: 0, stdout: Data("actual\n".utf8), stderr: Data())])
        let mismatch = VerificationCase(input: "second", expectedOutput: "private-oracle")
        let result = await verifier.verify(language: .python, source: "source", cases: [sample, mismatch], runtime: stub)
        XCTAssertEqual(result.status, .wrongAnswer)
        XCTAssertEqual(result.passedCases, 1)
        let payloads = await stub.payloads
        XCTAssertEqual(payloads.count, 2)
        XCTAssertFalse(String(decoding: payloads[1], as: UTF8.self).contains("private-oracle"))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: payloads[1]) as? [String: String])
        XCTAssertEqual(fields, ["language": "python", "source": "source", "input": "second"])
    }

    func testEmptyExpectedOutputRequiresIntent() async {
        let blank = VerificationCase(input: "", expectedOutput: "")
        let runtime = StubRuntime([.init(status: 0, stdout: Data(), stderr: Data())])
        let emptyDraft = await verifier.verify(language: .python, source: "pass", cases: [blank], runtime: runtime)
        XCTAssertEqual(emptyDraft.status, .invalidInput)
        let explicit = VerificationCase(input: "", expectedOutput: "", expectsEmptyOutput: true)
        let intentional = await verifier.verify(language: .python, source: "pass", cases: [explicit], runtime: runtime)
        XCTAssertEqual(intentional.status, .tested)
    }

    func testResultsRepresentEvidence() async {
        for (exitCode, status): (Int32, VerificationStatus) in [(0, .tested), (30, .compileFailed), (31, .runtimeFailed),
                                                                (32, .limitExceeded), (137, .limitExceeded), (125, .unavailable)] {
            let stub = StubRuntime([.init(status: exitCode, stdout: Data("7\n".utf8), stderr: Data("diagnostic".utf8))])
            let result = await verifier.verify(language: .c, source: "source", cases: [sample], runtime: stub)
            XCTAssertEqual(result.status, status)
        }
        XCTAssertNotEqual(CodeVerifier.normalize("x\n\n"), CodeVerifier.normalize("x\n"))
        XCTAssertNotEqual(CodeVerifier.normalize(" x"), CodeVerifier.normalize("x"))
    }

    /// Regression (VER-11): the runner exits with 31 for an SQLite error (`sqlite3.Error`, runner.py) as for a
    /// program's runtime error, and the summary called both a runtime error. Mocked: StubRuntime returns the exit
    /// status and diagnostic the runner gives; nothing is launched.
    func testAnSQLErrorIsReportedAsAnSQLError() async {
        let diagnostic = "near \"FROM\": syntax error"
        let setup = VerificationCase(input: "CREATE TABLE t(x);", expectedOutput: "1")
        let stub = StubRuntime([.init(status: 31, stdout: Data(), stderr: Data(diagnostic.utf8))])
        let sql = await verifier.verify(language: .sql, source: "SELECT FROM t", cases: [setup], runtime: stub)
        XCTAssertEqual(sql.summary, "Case 1 of 1 stopped with an SQL error, in the query or in its standard input.")
        XCTAssertEqual(sql.status, .runtimeFailed, "The outcome's kind, and so its symbol, is unchanged")
        XCTAssertTrue(sql.details.hasPrefix(diagnostic), sql.details)

        let crash = StubRuntime([.init(status: 31, stdout: Data(), stderr: Data("ZeroDivisionError".utf8))])
        let python = await verifier.verify(language: .python, source: "1/0", cases: [sample], runtime: crash)
        XCTAssertEqual(python.summary, "Case 1 of 1 exited with a runtime error.", "Control: other languages")
    }

    func testSandboxArgumentsAndCapabilityGate() {
        let args = DockerRuntime.runArguments(name: "nexus-case-id", image: "sha256:local")
        for flag in ["--pull=never", "--network=none", "--read-only", "--cap-drop=ALL", "--security-opt=no-new-privileges=true",
                     "--user=65534:65534", "--pids-limit=64", "--cpus=1", "--memory=512m", "--memory-swap=512m", "--rm", "--log-driver=none"] {
            XCTAssertTrue(args.contains(flag), flag)
        }
        XCTAssertFalse(args.contains { $0 == "-v" || $0.hasPrefix("--volume") || $0.hasPrefix("--mount") || $0.hasPrefix("--privileged") })
        XCTAssertTrue(DockerRuntime.supportsLimits("linux|true|true|true|true|[\"name=seccomp,profile=builtin\"]\n"))
        XCTAssertFalse(DockerRuntime.supportsLimits("linux|true|false|true|true|[\"name=seccomp\"]"))
        XCTAssertFalse(DockerRuntime.supportsLimits("linux|true|true|true|true|[]"))
        XCTAssertFalse(DockerRuntime.supportsLimits("linux|true|true|true|true|[\"name=seccomp,profile=unconfined\"]"))
    }

    func testImagePinRequiresCorrectIdentityAndNoVolumes() {
        let pin = "sha256:" + String(repeating: "1", count: 64)
        func image(_ config: [String: Any]) -> Data {
            try! JSONSerialization.data(withJSONObject: ["Id": pin, "Config": config])
        }
        XCTAssertTrue(DockerRuntime.matchesImage(image([:]), pin: pin))
        XCTAssertTrue(DockerRuntime.matchesImage(image(["Volumes": [:]]), pin: pin))
        XCTAssertFalse(DockerRuntime.matchesImage(image(["Volumes": ["/work": [:]]]), pin: pin))
        XCTAssertFalse(DockerRuntime.matchesImage(image([:]), pin: "other"))
    }

    func testOraclesCoverBoundariesAndMetamorphicExamples() {
        let gcd = PracticeExercise.greatestCommonDivisor.cases(seed: 42)
        XCTAssertEqual(gcd.count, 8)
        XCTAssertEqual(gcd[0].expectedOutput, "0")
        XCTAssertEqual(gcd[1].expectedOutput, "17")
        XCTAssertEqual(gcd[4].expectedOutput, gcd[5].expectedOutput)
        XCTAssertEqual(gcd, PracticeExercise.greatestCommonDivisor.cases(seed: 42))
        let subarrays = PracticeExercise.maximumSubarray.cases()
        XCTAssertEqual(subarrays.prefix(5).map(\.expectedOutput), ["-4", "0", "-2", "6", "5"])
    }

    func testTrustedCLITransportHandlesEOFAndLimits() async throws {
        let payload = Data(repeating: 0x42, count: 40_000)
        let echoed = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/bin/cat"), arguments: [], input: payload, timeout: 4)
        XCTAssertEqual(echoed.stdout, payload)
        let output = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/true"), arguments: [], input: payload, timeout: 4)
        XCTAssertEqual(output.status, 0)
        do {
            _ = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/usr/bin/yes"), arguments: [], input: Data(), timeout: 4)
            XCTFail("Output quota must terminate the client")
        } catch RunnerError.resourceLimit {}
        do {
            _ = try await BoundedProcess.run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["2"], input: Data(), timeout: 0.05)
            XCTFail("Wall deadline must terminate the client")
        } catch RunnerError.resourceLimit {}
    }

    func testCancellationStopsClient() async throws {
        let task = Task {
            try await BoundedProcess.run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["4"], input: Data(), timeout: 10)
        }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        do { _ = try await task.value; XCTFail("Cancellation must stop the child") }
        catch is CancellationError {}
    }

    func testLiveGeneratedEdgeCases() async throws {
        let tier = ProcessInfo.processInfo.environment["NEXUS_VERIFY_LIVE"]
        try XCTSkipUnless(tier == "core" || tier == "full", "Opt in after building the local runner.")
        let programs: [(PracticeExercise, String)] = [
            (.greatestCommonDivisor, "from math import gcd\na, b = map(int, input().split())\nprint(gcd(a, b))"),
            (.maximumSubarray, """
            values = list(map(int, input().split()))
            current = best = values[0]
            for n in values[1:]:
                current = max(n, current + n)
                best = max(best, current)
            print(best)
            """)
        ]
        for (exercise, source) in programs {
            let result = await verifier.verify(language: .python, source: source, cases: exercise.cases(seed: 42))
            XCTAssertEqual(result.status, .tested, exercise.rawValue + " " + result.summary + " " + result.details)
            XCTAssertEqual(result.passedCases, 8)
        }
    }

    func testLiveLatencyBenchmark() async throws {
        let optedIn = ProcessInfo.processInfo.environment["NEXUS_VERIFY_BENCHMARK"] == "1"
        try XCTSkipUnless(optedIn, "Opt in to 25 local container runs.")
        var durations: [Double] = []
        for _ in 0..<25 {
            let start = ProcessInfo.processInfo.systemUptime
            let source = "print(sum(map(int, input().split())))"
            let result = await verifier.verify(language: .python, source: source, cases: [sample])
            XCTAssertEqual(result.status, .tested, result.summary + " " + result.details)
            guard result.status == .tested else { return }
            durations.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
        }
        durations.sort()
        func nearestRank(_ percentile: Double) -> Int {
            Int(durations[Int(ceil(percentile * Double(durations.count))) - 1].rounded())
        }
        print("Python one-case verification milliseconds, n=25, failures=0, "
              + "p50=\(nearestRank(0.50)), p95=\(nearestRank(0.95)), p99=\(nearestRank(0.99))")
    }

    func testLiveContainerCases() async throws {
        let tier = ProcessInfo.processInfo.environment["NEXUS_VERIFY_LIVE"]
        try XCTSkipUnless(tier == "full" || tier == "core", "Opt in with NEXUS_VERIFY_LIVE=core or full after building the local runner.")
        var sources: [(CodingLanguage, String, String)] = [
            (.python, "print(sum(map(int, input().split())))", "3 4\n"),
            (.sql, "SELECT SUM(n) FROM numbers", "CREATE TABLE numbers(n); INSERT INTO numbers VALUES (3),(4);")
        ]
        if tier == "full" {
            sources += [
                (.c, "#include <stdio.h>\nint main(void){puts(\"7\");}", ""),
                (.cpp, "#include <iostream>\nint main(){std::cout << 7;}", ""),
                (.java, "class Main { public static void main(String[] args){System.out.println(7);} }", ""),
                (.javascript, "console.log(7)", ""),
                (.typescript, "import {readFileSync} from \"fs\"; const n: number = Number(readFileSync(0, \"utf8\")); console.log(n)", "7"),
                (.rust, "fn main(){println!(\"7\");}", ""),
                (.go, "package main\nimport \"fmt\"\nfunc main(){fmt.Println(7)}", "")
            ]
        }
        for (language, source, input) in sources {
            let start = ProcessInfo.processInfo.systemUptime
            let result = await verifier.verify(language: language, source: source, cases: [.init(input: input, expectedOutput: "7")])
            let milliseconds = (ProcessInfo.processInfo.systemUptime - start) * 1000
            let status = result.status.rawValue
            print("Runner fixture \(language.displayName): \(status), \(Int(milliseconds.rounded())) ms")
            XCTAssertEqual(result.status, .tested, "\(language): \(result.summary) \(result.details)")
        }
        let inspectLimits = """
        import os
        from pathlib import Path
        from socket import if_nameindex
        status = dict(line.split(":", 1) for line in Path("/proc/self/status").read_text().splitlines() if ":" in line)
        assert os.getuid() == 65534
        assert int(status["CapEff"].strip(), 16) == 0
        assert status["NoNewPrivs"].strip() == "1"
        assert status["Seccomp"].strip() == "2"
        assert os.statvfs("/").f_flag & os.ST_RDONLY
        assert {name for _, name in if_nameindex()} == {"lo"}
        if Path("/sys/fs/cgroup/cgroup.controllers").exists():
            assert int(Path("/sys/fs/cgroup/memory.max").read_text()) <= 512 * 1024 * 1024
            assert int(Path("/sys/fs/cgroup/pids.max").read_text()) <= 64
            quota, period = map(int, Path("/sys/fs/cgroup/cpu.max").read_text().split())
            assert quota <= period
        assert not Path("/work/sentinel").exists()
        Path("/work/sentinel").touch()
        print("ok")
        """
        let checks = Array(repeating: VerificationCase(input: "", expectedOutput: "ok"), count: 2)
        let isolation = await verifier.verify(language: .python, source: inspectLimits, cases: checks)
        XCTAssertEqual(isolation.status, .tested, "\(isolation.summary) \(isolation.details)")
        let overflow = await verifier.verify(language: .python, source: "print('x' * 70_000)", cases: [sample])
        XCTAssertEqual(overflow.status, .limitExceeded)
        let syntax = await verifier.verify(language: .python, source: "print(", cases: [sample])
        XCTAssertEqual(syntax.status, .compileFailed)
        let wrong = await verifier.verify(language: .python, source: "print(8)", cases: [sample])
        XCTAssertEqual(wrong.status, .wrongAnswer)
    }
}
