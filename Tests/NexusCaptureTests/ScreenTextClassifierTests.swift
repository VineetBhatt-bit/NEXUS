// Copyright (c) 2026 Vineet Bhatt
//
// Screen text classifier tests. Real unit tests of pure logic on typed OCR-like text: no screen,
// Vision request, model or fake of any kind is involved. The last test runs the app's own
// `ScreenStructure.describe`, redaction included, on lines as Vision would return them.
import CoreGraphics
import XCTest
@testable import NexusCapture

final class ScreenTextClassifierTests: XCTestCase {
    private typealias Expected = (kind: ScreenDiagnostic.Kind, language: CodeLanguage?)

    private func assertDiagnostics(_ text: String, _ expected: [Expected], file: StaticString = #filePath,
                                   line: UInt = #line) {
        let found = ScreenTextClassifier.diagnostics(in: text)
        XCTAssertEqual(found.map(\.kind), expected.map(\.kind), text, file: file, line: line)
        XCTAssertEqual(found.map(\.language), expected.map(\.language), text, file: file, line: line)
    }

    // MARK: - Language

    func testTheLanguageOfEachSupportedKindOfCode() {
        let samples: [(String, CodeLanguage)] = [
            ("import SwiftUI\nstruct ContentView: View {\n    @State private var count = 0\n"
                + "    var body: some View {\n        Button(\"Add\") { count += 1 }\n    }\n}", .swift),
            ("def two_sum(nums, target):\n    seen = {}\n    for i, n in enumerate(nums):\n"
                + "        if target - n in seen:\n            return [seen[target - n], i]\n"
                + "        seen[n] = i", .python),
            ("public class Main {\n    public static void main(String[] args) {\n"
                + "        System.out.println(\"Hello\");\n    }\n}", .java),
            ("const add = (a, b) => a + b;\nconsole.log(add(2, 3));", .javaScript),
            ("var twoSum = function(nums, target) {\n    const seen = new Map();\n    return [];\n};", .javaScript),
            ("interface User { name: string; age: number }\n"
                + "const greet = (user: User): void => console.log(user.name);", .typeScript),
            ("fn main() {\n    let mut v = vec![1, 2, 3];\n    v.push(4);\n    println!(\"{:?}\", v);\n}", .rust),
            ("package main\n\nimport \"fmt\"\n\nfunc main() {\n    total := 0\n    fmt.Println(total)\n}", .go),
            ("#include <stdio.h>\nint main(void) {\n    printf(\"%d\\n\", 42);\n    return 0;\n}", .c),
            ("#include <iostream>\n#include <vector>\nusing namespace std;\nint main() {\n"
                + "    vector<int> v{1, 2, 3};\n    cout << v.size() << endl;\n}", .cpp),
            ("SELECT name, COUNT(*) AS total\nFROM orders\nGROUP BY name\nORDER BY total DESC;", .sql),
            ("select * from users where age > 30 group by city", .sql)
        ]
        for (code, language) in samples {
            XCTAssertEqual(ScreenTextClassifier.codeLanguage(in: code), language, code)
        }
    }

    func testTypeScriptAndCppWinOverTheLanguageTheyExtend() {
        // Each holds more markers of the parent language than of its own, as real code often does.
        let typeScript = "const user = JSON.parse(text);\nconsole.log(user);\n"
            + "document.getElementById(\"total\");\nlet total: number = 0;"
        XCTAssertEqual(ScreenTextClassifier.codeLanguage(in: typeScript), .typeScript)
        let cpp = "#include <stdio.h>\n#include <stdlib.h>\nint main() {\n    std::vector<int> v;\n"
            + "    printf(\"%zu\", v.size());\n}"
        XCTAssertEqual(ScreenTextClassifier.codeLanguage(in: cpp), .cpp)
    }

    func testProseAndProblemStatementsNameNoLanguage() {
        // Each held a marker of the old keyword table ("function ", ": number", "select ") or a weak one now.
        let prose = [
            "This function returns the select value from the list.", "Output: number of islands",
            "Answer True or False", "The method throws an exception if the file extension is wrong.",
            "Close the window.", "Constraints: any integer between 1 and 10^5",
            "Given an array of integers nums and an integer target, return indices of the two numbers.",
            "Nonetheless, the interface is undefined.", "Meeting notes: lambda calculus"
        ]
        for text in prose {
            XCTAssertNil(ScreenTextClassifier.codeLanguage(in: text), text)
        }
    }

    func testMarkersMatchWholeWordsOnly() {
        XCTAssertTrue(ScreenTextClassifier.contains("def ", in: "  def solve():"))
        XCTAssertFalse(ScreenTextClassifier.contains("def ", in: "#undef MAX"))
        XCTAssertFalse(ScreenTextClassifier.contains("True", in: "Trueman"))
        XCTAssertTrue(ScreenTextClassifier.contains("True", in: "x = True"))
        XCTAssertTrue(ScreenTextClassifier.contains("self.", in: "self.count += 1"))
        XCTAssertFalse(ScreenTextClassifier.contains("self.", in: "It explains itself."))
        XCTAssertTrue(ScreenTextClassifier.contains("std::", in: "    std::sort(v.begin(), v.end());"))
    }

    func testADiagnosticNamesTheLanguageWhenTheCodeDoesNot() {
        let traceback = "Traceback (most recent call last):\n  File \"main.py\", line 3, in <module>\nKeyError: 'id'"
        XCTAssertEqual(ScreenTextClassifier.classify(traceback).language, .python)
        XCTAssertEqual(ScreenTextClassifier.classify("Nothing to see here").language, nil)
    }

    // MARK: - Diagnostics, language by language

    func testSwiftCompilerErrorsWarningsAndCrashes() {
        assertDiagnostics("main.swift:3:5: error: cannot find 'x' in scope", [(.error, .swift)])
        assertDiagnostics("/tmp/App/Sources/My View.swift:10:9: warning: variable 'y' was never used",
                          [(.warning, .swift)])
        assertDiagnostics("Swift/ContiguousArrayBuffer.swift:600: Fatal error: Index out of range",
                          [(.runtimeError, .swift)])
        assertDiagnostics("Fatal error: Unexpectedly found nil while unwrapping an Optional value",
                          [(.runtimeError, .swift)])
        assertDiagnostics("0   libswiftCore.dylib   0x000000018a3c4f1c $ss17_assertionFailure", [(.traceLine, .swift)])
    }

    func testPythonTracebacks() {
        let traceback = """
        Traceback (most recent call last):
          File "main.py", line 3, in <module>
            print(1 / 0)
        ZeroDivisionError: division by zero
        """
        assertDiagnostics(traceback, [(.traceLine, .python), (.traceLine, .python), (.runtimeError, .python)])
        // OCR often reads straight quotes as curly ones. SyntaxError exists in JavaScript too, so the frame decides.
        let syntax = "File \u{201C}solution.py\u{201D}, line 2\n    print(\"hi\"\n         ^\n"
            + "SyntaxError: '(' was never closed"
        assertDiagnostics(syntax, [(.traceLine, .python), (.error, .python)])
        assertDiagnostics("/app/util.py:12: DeprecationWarning: datetime.utcnow() is deprecated", [(.warning, .python)])
    }

    func testJavaStackTracesAndCompilerErrors() {
        let trace = """
        Exception in thread "main" java.lang.NullPointerException: Cannot invoke "String.length()"
        \tat com.example.Main.run(Main.java:14)
        \tat com.example.Main.main(Main.java:5)
        Caused by: java.lang.IllegalStateException: boom
        \tat java.base/java.lang.Thread.run(Native Method)
        \t... 2 more
        """
        assertDiagnostics(trace, [
            (.runtimeError, .java), (.traceLine, .java), (.traceLine, .java), (.runtimeError, .java),
            (.traceLine, .java), (.traceLine, .java)
        ])
        assertDiagnostics("Main.java:5: error: ';' expected", [(.error, .java)])
        assertDiagnostics("java.util.ConcurrentModificationException", [(.runtimeError, .java)])
    }

    func testJavaScriptAndTypeScriptErrors() {
        let node = """
        /home/user/app.js:3
        TypeError: Cannot read properties of undefined (reading 'name')
            at Object.<anonymous> (/home/user/app.js:3:17)
            at Module._compile (node:internal/modules/cjs/loader:1256:14)
            at new Promise (<anonymous>)
        """
        assertDiagnostics(node, [
            (.location, .javaScript), (.runtimeError, .javaScript), (.traceLine, .javaScript),
            (.traceLine, .javaScript), (.traceLine, .javaScript)
        ])
        assertDiagnostics("Uncaught ReferenceError: total is not defined", [(.runtimeError, .javaScript)])
        assertDiagnostics("RangeError: Maximum call stack size exceeded", [(.runtimeError, .javaScript)])
        assertDiagnostics("src/app.ts(3,7): error TS2322: Type 'string' is not assignable to type 'number'.",
                          [(.error, .typeScript)])
        assertDiagnostics("src/app.ts:3:7 - error TS2322: Type 'string' is not assignable to type 'number'.",
                          [(.error, .typeScript)])
        assertDiagnostics("npm ERR! code ELIFECYCLE", [(.error, .javaScript)])
    }

    func testRustErrorsWarningsAndPanics() {
        let output = """
        error[E0382]: borrow of moved value: `v`
         --> src/main.rs:4:20
        warning: unused variable: `x`
        thread 'main' panicked at src/main.rs:2:5:
        note: run with `RUST_BACKTRACE=1` environment variable to display a backtrace
        error: could not compile `app` (bin "app") due to 1 previous error
        """
        assertDiagnostics(output, [
            (.error, .rust), (.location, .rust), (.warning, .rust), (.runtimeError, .rust), (.location, .rust),
            (.error, .rust)
        ])
    }

    func testGoCompileErrorsAndPanics() {
        let output = """
        ./main.go:5:2: undefined: total
        panic: runtime error: index out of range [5] with length 3

        goroutine 1 [running]:
        main.main()
        \t/tmp/sandbox/prog.go:8 +0x1d
        exit status 2
        """
        assertDiagnostics(output, [(.error, .go), (.runtimeError, .go), (.traceLine, .go), (.traceLine, .go)])
        assertDiagnostics("fatal error: all goroutines are asleep - deadlock!", [(.runtimeError, .go)])
    }

    func testCAndCppCompilerLinkerAndRuntimeErrors() {
        assertDiagnostics("solution.c:4:5: error: use of undeclared identifier 'count'", [(.error, .c)])
        let gcc = "main.cpp: In function 'int main()':\nmain.cpp:5:3: error: 'cout' was not declared in this scope"
        assertDiagnostics(gcc, [(.location, .cpp), (.error, .cpp)])
        assertDiagnostics("main.cpp(10): error C2065: 'x': undeclared identifier", [(.error, .cpp)])
        assertDiagnostics("terminate called after throwing an instance of 'std::out_of_range'", [(.runtimeError, .cpp)])
        let gnu = "/usr/bin/ld: /tmp/main.o: in function `main': main.c:(.text+0x15): undefined reference to `helper'"
        assertDiagnostics(gnu, [(.linkError, nil)])
        assertDiagnostics("Undefined symbols for architecture arm64:\nld: symbol(s) not found for architecture arm64",
                          [(.linkError, nil), (.linkError, nil)])
        assertDiagnostics("Segmentation fault (core dumped)", [(.runtimeError, nil)])
    }

    func testGenericErrorLinesAndTheirLanguageFromContext() {
        assertDiagnostics("error: unexpected indent", [(.error, nil)])
        assertDiagnostics("Build error: Missing module 'Foo'", [(.error, nil)])
        assertDiagnostics("ERROR: something failed", [(.error, nil)])
        // A shared exception name takes the language the other lines name.
        assertDiagnostics("TypeError: unsupported operand type(s)", [(.runtimeError, nil)])
        assertDiagnostics("File \"a.py\", line 1, in <module>\nTypeError: unsupported operand type(s)",
                          [(.traceLine, .python), (.runtimeError, .python)])
        assertDiagnostics("TypeError: x is not a function\n    at run (/srv/app.mjs:2:3)",
                          [(.runtimeError, .javaScript), (.traceLine, .javaScript)])
    }

    func testCodeAndProseThatMentionErrorsAreNotDiagnostics() {
        let lines = [
            "let error: Error = .timeout", "func handle(error: Error) {", "    error: null,",
            "print(\"error: \\(message)\")", "if error: raise ValueError(error)", "catch (e) { console.error(e) }",
            "except ValueError as e:", "raise KeyError(key)", "enum NetworkError: Error {",
            "Explain the error in this code", "https://example.com:8080/api", "Meeting at 10.30:45: notes",
            "main.main()", "exit status 2", "    warning: { level: 2 }", "at 10:30:45",
            "2009/11/10 23:00:00 main.go:12: listening on :8080", "// TODO: handle the error: case",
            "fprintf(stderr, \"error: %s\\n\", msg);", "log.Fatalf(\"error: %v\", err)"
        ]
        for line in lines {
            XCTAssertTrue(ScreenTextClassifier.diagnostics(in: line).isEmpty, line)
        }
    }

    // MARK: - Summary

    func testTheSummaryNamesTheLanguageWhatWasRecognizedAndTheHeadlinesFirst() {
        let traceback = """
        Traceback (most recent call last):
          File "main.py", line 9, in <module>
          File "main.py", line 4, in solve
        ZeroDivisionError: division by zero
        """
        XCTAssertEqual(ScreenTextClassifier.classify(traceback).summaryLines, [
            "Likely source language: Python",
            "Recognized: Python stack trace",
            "Diagnostics: Traceback (most recent call last): • File \"main.py\", line 9, in <module> • "
                + "ZeroDivisionError: division by zero"
        ])
    }

    func testRecognizedLabelsKeepTheirOrderAndStopAtThree() {
        let mixed = """
        warning: unused variable: `x`
         --> src/main.rs:3:9
        error[E0308]: mismatched types
        thread 'main' panicked at src/main.rs:2:5:
        Undefined symbols for architecture arm64:
        """
        let classification = ScreenTextClassifier.classify(mixed)
        XCTAssertEqual(classification.recognizedLabels,
                       ["Rust compiler warning", "Rust compiler error", "Rust runtime error"])
        XCTAssertEqual(classification.shownDiagnostics.map(\.line), [
            "warning: unused variable: `x`", "error[E0308]: mismatched types",
            "thread 'main' panicked at src/main.rs:2:5:"
        ])
        XCTAssertEqual(ScreenTextClassifier.classify("let total = 0").summaryLines, [])
    }

    func testDescribeReportsTheClassificationOfTheRedactedText() {
        // The app path: ScreenStructure.describe redacts the lines, then classifies them.
        let lines = ["package main", "func main() {", "    fmt.Println(total)", "}",
                     "./main.go:3:17: undefined: total"]
        let (_, summary) = ScreenStructure.describe(lines.map { ScreenLine(text: $0, bounds: .zero) })
        let summaryLines = summary.components(separatedBy: "\n")
        XCTAssertEqual(Array(summaryLines.prefix(3)), [
            "Likely source language: Go", "Recognized: Go compiler error",
            "Diagnostics: ./main.go:3:17: undefined: total"
        ])
    }
}
