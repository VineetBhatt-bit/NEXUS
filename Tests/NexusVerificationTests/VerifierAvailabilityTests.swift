// Copyright (c) 2026 Vineet Bhatt
//
// "Check connections", the verifier line (connection health).
// - `DecideTests` and `PlainTextTests` are real tests of pure logic.
// - `MockedRuntimeTests` are mocked: a stub runtime stands in for Docker and Colima, so they test
//   the order of the steps, not a real VM.
// - `LiveTests` is opt-in (NEXUS_VERIFY_LIVE set): it runs the real, read-only check against the
//   nexus VM on this Mac.
import Foundation
import XCTest
@testable import NexusVerification

private func shares(_ outcome: HostMountInventory.Check.Outcome) -> HostMountInventory.Check {
    HostMountInventory.Check(outcome: outcome, text: "Fixture host shares: \(outcome).")
}

final class VerifierAvailabilityDecideTests: XCTestCase {
    func testNoRuntimeIsMissing() {
        let status = VerifierAvailability.decide(found: false, dedicated: true, shares: nil, image: nil)
        XCTAssertEqual(status.state, .missing)
        XCTAssertTrue(status.reason.contains("docs/VERIFICATION.md"))
    }

    func testTheDedicatedVMIsReadyOnlyWithNoSharesAndAnImage() {
        let ready = VerifierAvailability.decide(found: true, dedicated: true, shares: shares(.noneShared),
                                                image: .registered)
        XCTAssertEqual(ready.state, .ready)
        XCTAssertTrue(ready.reason.contains("shares no host folder"))
    }

    /// The verifier refuses a dedicated VM that shares host folders, or whose shares are unknown,
    /// so the line must not say OK, whatever the image step said.
    func testTheDedicatedVMWithSharesOrUnknownSharesIsUnreachable() {
        for outcome in [HostMountInventory.Check.Outcome.shared, .unknown] {
            for image in [VerifierAvailability.ImageCheck.registered, .timedOut, .unavailable("x")] {
                let status = VerifierAvailability.decide(found: true, dedicated: true, shares: shares(outcome),
                                                         image: image)
                XCTAssertEqual(status.state, .unreachable, "\(outcome) \(image)")
                XCTAssertTrue(status.reason.contains("refuses to run"), status.reason)
                XCTAssertTrue(status.reason.contains("Fixture host shares"), "The share report is not shown")
            }
        }
    }

    func testAShareCheckThatDidNotCompleteIsUnreachable() {
        for dedicated in [true, false] {
            let status = VerifierAvailability.decide(found: true, dedicated: dedicated, shares: nil,
                                                     image: .registered)
            XCTAssertEqual(status.state, .unreachable)
            XCTAssertTrue(status.reason.contains("did not complete"))
        }
    }

    func testAMissingImageOrSilentDaemonIsUnreachableWithItsReason() {
        let missing = VerifierAvailability.decide(found: true, dedicated: true, shares: shares(.noneShared),
                                                  image: .unavailable("Build the local verifier first."))
        XCTAssertEqual(missing, .init(state: .unreachable, reason: "Build the local verifier first."))
        let silent = VerifierAvailability.decide(found: true, dedicated: true, shares: shares(.noneShared),
                                                 image: .timedOut)
        XCTAssertEqual(silent.state, .unreachable)
        XCTAssertTrue(silent.reason.contains("did not answer in time"))
        let notAsked = VerifierAvailability.decide(found: true, dedicated: false, shares: shares(.unknown),
                                                   image: nil)
        XCTAssertEqual(notAsked.state, .unreachable)
    }

    /// A fallback daemon the developer allowed is not gated on its shares, as in `CodeVerifier`,
    /// but they are reported.
    func testAnAllowedFallbackIsReadyWithItsSharesReported() {
        for outcome in [HostMountInventory.Check.Outcome.shared, .unknown, .noneShared] {
            let status = VerifierAvailability.decide(found: true, dedicated: false, shares: shares(outcome),
                                                     image: .registered)
            XCTAssertEqual(status.state, .ready, "\(outcome)")
            XCTAssertTrue(status.reason.contains("NEXUS_VERIFY_FALLBACK_SOCKET"))
            XCTAssertTrue(status.reason.contains("Fixture host shares: \(outcome)."))
        }
    }
}

final class VerifierAvailabilityPlainTextTests: XCTestCase {
    func testTheHomeFolderAndLineBreaksAreNotShown() {
        let home = "/Users/fixture"
        let text = "Cannot connect at unix:///Users/fixture/.colima/nexus/docker.sock\nFAKE LINE\u{202E}x"
        let shown = VerifierAvailability.plain(text, home: home)
        XCTAssertEqual(shown, "Cannot connect at unix://~/.colima/nexus/docker.sock FAKE LINE x")
        XCTAssertFalse(shown.contains("fixture"))
    }

    func testOrdinaryTextIsUnchanged() {
        let text = "Build the local verifier with scripts/verification-build.sh core to register its image digest."
        XCTAssertEqual(VerifierAvailability.plain(text, home: "/Users/fixture"), text)
    }
}

/// A stub runtime (mocked): it records which steps ran and answers from fixtures.
private actor StubAvailabilityRuntime: VerificationRuntime {
    nonisolated let requiresNoHostShares: Bool
    private let share: Result<HostMountInventory.Check, Error>
    private let image: Result<String, Error>
    private(set) var shareChecks = 0
    private(set) var imageRequests: [CodingLanguage] = []
    private(set) var runs = 0

    init(dedicated: Bool, share: Result<HostMountInventory.Check, Error>, image: Result<String, Error>) {
        requiresNoHostShares = dedicated
        self.share = share
        self.image = image
    }

    func hostShareCheck() async throws -> HostMountInventory.Check {
        shareChecks += 1
        return try share.get()
    }

    func selectImage(for language: CodingLanguage) async throws -> String {
        imageRequests.append(language)
        return try image.get()
    }

    func runCase(image: String, payload: Data) async throws -> CLIResult {
        runs += 1
        return CLIResult(status: 0, stdout: Data(), stderr: Data())
    }
}

final class VerifierAvailabilityMockedRuntimeTests: XCTestCase {
    func testAReadyDedicatedVMIsAskedForThePythonImageAndRunsNothing() async {
        let runtime = StubAvailabilityRuntime(dedicated: true, share: .success(shares(.noneShared)),
                                              image: .success("sha256:fixture"))
        let status = await VerifierAvailability.check(runtime)
        XCTAssertEqual(status.state, .ready)
        let checks = await runtime.shareChecks
        let images = await runtime.imageRequests
        let runs = await runtime.runs
        XCTAssertEqual(checks, 1)
        XCTAssertEqual(images, [.python])
        XCTAssertEqual(runs, 0, "The availability check ran a container")
    }

    /// As in `CodeVerifier`, a dedicated VM with host shares is not asked anything further.
    func testADedicatedVMWithSharesIsNotAskedForAnImage() async {
        let runtime = StubAvailabilityRuntime(dedicated: true, share: .success(shares(.shared)),
                                              image: .success("sha256:fixture"))
        let status = await VerifierAvailability.check(runtime)
        XCTAssertEqual(status.state, .unreachable)
        let images = await runtime.imageRequests
        XCTAssertEqual(images, [])
    }

    func testImageStepFailuresAreUnreachable() async {
        let unavailable = StubAvailabilityRuntime(dedicated: true, share: .success(shares(.noneShared)),
                                                  image: .failure(RunnerError.unavailable("Daemon unavailable.")))
        let first = await VerifierAvailability.check(unavailable)
        XCTAssertEqual(first, .init(state: .unreachable, reason: "Daemon unavailable."))
        let silent = StubAvailabilityRuntime(dedicated: true, share: .success(shares(.noneShared)),
                                             image: .failure(RunnerError.resourceLimit))
        let second = await VerifierAvailability.check(silent)
        XCTAssertEqual(second.state, .unreachable)
        XCTAssertTrue(second.reason.contains("did not answer in time"))
    }

    func testAShareCheckThatThrowsIsUnreachable() async {
        let runtime = StubAvailabilityRuntime(dedicated: true, share: .failure(CancellationError()),
                                              image: .success("sha256:fixture"))
        let status = await VerifierAvailability.check(runtime)
        XCTAssertEqual(status.state, .unreachable)
        let images = await runtime.imageRequests
        XCTAssertEqual(images, [])
    }

    func testNoRuntimeIsMissing() async {
        let status = await VerifierAvailability.check(nil)
        XCTAssertEqual(status.state, .missing)
    }
}

/// Opt-in (NEXUS_VERIFY_LIVE set, as for the live container tests): the real check against the
/// nexus VM on this Mac. It only reads, as the type's documentation says. It needs a running nexus
/// profile with no host shares and a built runner image.
final class VerifierAvailabilityLiveTests: XCTestCase {
    func testTheNexusVMIsReady() async throws {
        guard ProcessInfo.processInfo.environment["NEXUS_VERIFY_LIVE"] != nil else {
            throw XCTSkip("Opt in with NEXUS_VERIFY_LIVE=core or full, with the nexus VM running.")
        }
        let status = await VerifierAvailability.check()
        XCTAssertEqual(status.state, .ready, status.reason)
    }
}
