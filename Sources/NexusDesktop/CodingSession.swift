// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusVerification

/// Runs user code against test cases. `CodeVerifier` provides it, using a network-less
/// container; tests use a fake that runs nothing.
protocol CodeRunner: Sendable {
    func verify(language: CodingLanguage, source: String, cases: [VerificationCase]) async -> VerificationReport
}

extension CodeVerifier: CodeRunner {}

/// One editable test case on the Coding page.
struct CaseRow: Identifiable {
    let id = UUID()
    var input = ""
    var expected = ""
}

/// The Coding page's editor, test cases and isolated test run.
///
/// The code runs only through the injected `CodeRunner`, so this model can be unit-tested
/// without Docker.
@MainActor
final class CodingSession: ObservableObject {
    @Published var language = CodingLanguage.python
    @Published var problem = ""
    @Published var draftCode = ""
    @Published var caseRows = [CaseRow()]
    /// The result of the last finished check. A cancelled check leaves none.
    @Published var report: VerificationReport?
    @Published private(set) var checking = false

    private let runner: CodeRunner
    private var checkTask: Task<Void, Never>?

    init(runner: CodeRunner) {
        self.runner = runner
    }

    /// The check in progress, if any. For tests.
    var checkInProgress: Task<Void, Never>? {
        checkTask
    }

    /// Run the editor's code against the test cases. Does nothing while a check runs.
    func verify() {
        guard !checking else { return }
        let cases = caseRows.map { VerificationCase(input: $0.input, expectedOutput: $0.expected) }
        let source = draftCode
        let language = self.language
        let runner = self.runner
        checking = true
        report = nil
        checkTask = Task {
            let result = await runner.verify(language: language, source: source, cases: cases)
            // A cancelled check's result is dropped. `cancelCheck` already cleared
            // `checking`, and a newer check may be running.
            guard !Task.isCancelled else { return }
            report = result
            checking = false
            checkTask = nil
        }
    }

    /// Stop the check in progress. Cancelling the task stops the container run.
    func cancelCheck() {
        checkTask?.cancel()
        checkTask = nil
        checking = false
    }

    /// End of session: stop any check and clear the code, cases and result. The chosen
    /// language is kept.
    func reset() {
        cancelCheck()
        problem = ""
        draftCode = ""
        caseRows = [CaseRow()]
        report = nil
    }
}
