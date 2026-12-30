// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A programming language the screen classifier can name. The raw value is the name the summary
/// shows.
enum CodeLanguage: String, CaseIterable, Sendable {
    case cpp = "C++"
    case c = "C"
    case python = "Python"
    case java = "Java"
    case typeScript = "TypeScript"
    case javaScript = "JavaScript"
    case rust = "Rust"
    case go = "Go"
    case sql = "SQL"
    case swift = "Swift"
}

/// One line of recognized screen text that reads as compiler, linker or runtime output.
struct ScreenDiagnostic: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// A compile or build error: "main.swift:3:5: error: …", "error[E0382]: …", "Main.java:5: error: …".
        case error
        case warning
        /// "undefined reference to …", "Undefined symbols for architecture arm64:".
        case linkError
        /// An exception, panic or crash headline: "ZeroDivisionError: …", "panic: …", "Fatal error: …".
        case runtimeError
        /// A stack frame or traceback header: `File "main.py", line 3`, "at Main.main(Main.java:5)".
        case traceLine
        /// A pointer into the source that belongs to another line: "--> src/main.rs:4:20".
        case location
    }

    let kind: Kind
    /// The language whose tools print this format, or nil when the format is shared and nothing
    /// else on screen tells.
    var language: CodeLanguage?
    /// The line, trimmed and cut to 300 characters.
    let line: String
}

/// What the classifier found in one screen reading.
struct ScreenTextClassification: Equatable, Sendable {
    let language: CodeLanguage?
    /// In reading order.
    let diagnostics: [ScreenDiagnostic]

    /// The summary lines for the screen preview: the likely language, what kinds of output were
    /// recognized ("Python stack trace"), and up to three diagnostic lines, headlines first.
    var summaryLines: [String] {
        var lines: [String] = []
        if let language {
            lines.append("Likely source language: " + language.rawValue)
        }
        let labels = recognizedLabels
        if !labels.isEmpty {
            lines.append("Recognized: " + labels.joined(separator: ", "))
        }
        let shown = shownDiagnostics
        if !shown.isEmpty {
            lines.append("Diagnostics: " + shown.map(\.line).joined(separator: " • "))
        }
        return lines
    }

    /// Up to three labels, in order of first appearance. A stack trace stands for the runtime error
    /// of the same language; a location adds no label of its own.
    var recognizedLabels: [String] {
        let traced = Set(diagnostics.filter { $0.kind == .traceLine }.map(\.language))
        var labels: [String] = []
        for diagnostic in diagnostics {
            if diagnostic.kind == .runtimeError && traced.contains(diagnostic.language) {
                continue
            }
            guard let label = Self.label(for: diagnostic), !labels.contains(label) else {
                continue
            }
            labels.append(label)
        }
        return Array(labels.prefix(3))
    }

    /// Up to three diagnostic lines in reading order. Headlines (errors, warnings, link and runtime
    /// errors) are chosen before frames and locations.
    var shownDiagnostics: [ScreenDiagnostic] {
        let indexed = Array(diagnostics.enumerated())
        let headlines = indexed.filter { ![.traceLine, .location].contains($0.element.kind) }
        let others = indexed.filter { [.traceLine, .location].contains($0.element.kind) }
        let chosen = (headlines + others).prefix(3)
        return chosen.sorted { $0.offset < $1.offset }.map(\.element)
    }

    private static func label(for diagnostic: ScreenDiagnostic) -> String? {
        let name = diagnostic.language?.rawValue
        switch diagnostic.kind {
        case .error:
            return name.map { $0 + " compiler error" } ?? "error message"
        case .warning:
            return name.map { $0 + " compiler warning" } ?? "warning"
        case .linkError:
            return name.map { $0 + " linker error" } ?? "linker error"
        case .runtimeError:
            return name.map { $0 + " runtime error" } ?? "runtime error"
        case .traceLine:
            return name.map { $0 + " stack trace" } ?? "stack trace"
        case .location:
            return nil
        }
    }
}

/// Recognizes code, compiler and linker errors and stack traces in OCR text. Pure and heuristic: it
/// reads the redacted text `ScreenStructure.describe` passes it and never runs anything.
///
/// The language is scored from markers that are each counted once ("fn main(" for Rust,
/// "System.out." for Java), matched case-sensitively unless noted, so "This function returns…"
/// in prose is not JavaScript. A language needs a score of 2. TypeScript and C++ also take the
/// markers of JavaScript and C once their own score reaches 2, so they win over their parent.
/// Each language named by a diagnostic adds 3. On a tie the earlier case of `CodeLanguage` wins.
enum ScreenTextClassifier {
    static func classify(_ text: String) -> ScreenTextClassification {
        let found = diagnostics(in: text)
        return ScreenTextClassification(language: codeLanguage(in: text, diagnostics: found), diagnostics: found)
    }

    // MARK: - Language

    /// The most likely language of the code in `text`, or nil when no language scores 2.
    static func codeLanguage(in text: String, diagnostics: [ScreenDiagnostic] = []) -> CodeLanguage? {
        // One UTF-16 copy each, searched by every marker, rather than bridging the text per marker.
        let source = NSString(string: text)
        let lowercased = NSString(string: text.lowercased())
        var own: [CodeLanguage: Int] = [:]
        for (language, markers) in languageMarkers {
            own[language] = markers.reduce(0) { total, marker in
                let haystack = marker.anyCase ? lowercased : source
                return contains(marker.text, in: haystack) ? total + marker.weight : total
            }
        }
        // A TypeScript annotation such as "name: string;" or "(a: number, b: number): void {". Prose such as
        // "Output: number of islands" is not one, because a symbol must follow the type.
        let annotation = #/[\w)\]]\??:\s?(?:string|number|boolean|void|unknown|never)(?:\[\])?\s*(?:[;,)=|>{}\]])/#
        if text.firstMatch(of: annotation) != nil {
            own[.typeScript, default: 0] += 3
        }
        var scores = own
        for (child, parent) in [(CodeLanguage.typeScript, CodeLanguage.javaScript), (.cpp, .c)] {
            let childScore = own[child] ?? 0
            if childScore >= 2 {
                scores[child] = childScore + (own[parent] ?? 0)
            }
        }
        for language in Set(diagnostics.compactMap(\.language)) {
            scores[language, default: 0] += 3
        }
        var best: (language: CodeLanguage, score: Int)?
        for language in CodeLanguage.allCases {
            let score = scores[language] ?? 0
            if score >= 2 && score > (best?.score ?? 0) {
                best = (language, score)
            }
        }
        return best?.language
    }

    /// Whether `marker` occurs in `text` as whole words: a marker that begins with a letter, digit
    /// or "_" must not follow one, and one that ends with one must not precede one, so "undef x"
    /// holds no "def " and "Trueman" no "True".
    static func contains(_ marker: String, in text: String) -> Bool {
        contains(marker, in: NSString(string: text))
    }

    private static func contains(_ marker: String, in text: NSString) -> Bool {
        guard let first = marker.unicodeScalars.first, let last = marker.unicodeScalars.last else {
            return false
        }
        let checksStart = isWordScalar(first)
        let checksEnd = isWordScalar(last)
        let length = text.length
        var start = 0
        while start < length {
            let range = NSRange(location: start, length: length - start)
            let found = text.range(of: marker, options: .literal, range: range)
            guard found.location != NSNotFound else {
                return false
            }
            start = found.location + 1
            if checksStart && found.location > 0 && isWordUnit(text.character(at: found.location - 1)) {
                continue
            }
            let end = found.location + found.length
            if checksEnd && end < length && isWordUnit(text.character(at: end)) {
                continue
            }
            return true
        }
        return false
    }

    /// A UTF-16 unit outside a surrogate pair that is a letter, mark, digit or "_".
    private static func isWordUnit(_ unit: unichar) -> Bool {
        Unicode.Scalar(unit).map(isWordScalar) ?? false
    }

    private static func isWordScalar(_ scalar: Unicode.Scalar) -> Bool {
        scalar == "_" || CharacterSet.alphanumerics.contains(scalar)
    }

    struct Marker {
        let text: String
        let weight: Int
        /// Matched against the lowercased text, for SQL written in either case.
        var anyCase = false
    }

    private static func markers(_ list: [(String, Int)]) -> [Marker] {
        list.map { Marker(text: $0.0, weight: $0.1) }
    }

    static let languageMarkers: [(CodeLanguage, [Marker])] = [
        (.cpp, markers([
            ("#include <iostream>", 3), ("#include <vector>", 3), ("#include <bits/stdc++.h>", 3), ("std::", 3),
            ("cout <<", 3), ("cout<<", 3), ("cin >>", 3), ("using namespace std", 3), ("nullptr", 3),
            ("template <", 3), ("template<", 3), ("unordered_map<", 3), ("vector<", 2), ("endl", 2),
            ("public:", 1), ("private:", 1), ("auto ", 1)
        ])),
        (.c, markers([
            ("#include <stdio.h>", 3), ("#include <stdlib.h>", 3), ("#include <string.h>", 3), ("scanf(", 3),
            ("malloc(", 3), ("typedef struct", 3), ("printf(", 2), ("int main(", 2), ("sizeof(", 2),
            ("#define ", 2), ("#include", 1), ("free(", 1), ("NULL", 1), ("char *", 1)
        ])),
        (.python, markers([
            ("elif ", 3), ("import numpy", 3), ("import pandas", 3), ("__name__", 3), ("__init__", 3),
            ("print(f\"", 3), ("print(f'", 3), ("in range(", 3), ("except:", 3), ("except Exception", 3),
            ("async def ", 3), ("from typing import", 3), ("def ", 2), ("(self", 2), ("enumerate(", 2),
            (" as e:", 2), ("lambda ", 1), ("self.", 1)
        ])),
        (.java, markers([
            ("public class ", 3), ("System.out.", 3), ("public static void main", 3), ("import java.", 3),
            ("String[] args", 3), ("new ArrayList", 3), ("new HashMap", 3), ("@Override", 2),
            ("private final ", 2), ("public void ", 2), ("private static ", 2), ("throws ", 1), ("implements ", 1),
            ("extends ", 1), ("List<", 1), ("Map<", 1)
        ])),
        (.typeScript, markers([
            ("export interface", 3), ("import type", 3), (" as const", 3), ("readonly ", 2), ("interface ", 1)
        ])),
        (.javaScript, markers([
            ("document.getElementById", 3), ("document.querySelector", 3), ("require(", 3), ("module.exports", 3),
            ("addEventListener", 3), ("JSON.parse", 3), ("JSON.stringify", 3), ("= function(", 3), ("console.log(", 2),
            ("=> {", 2), ("===", 2), ("!==", 2), ("async function", 2), ("export default", 2), (".then(", 2),
            ("for (let ", 2), ("new Map(", 2), ("new Set(", 2), ("function ", 1), ("const ", 1), ("=> ", 1),
            ("undefined", 1), ("document.", 1), ("window.", 1)
        ])),
        (.rust, markers([
            ("fn main(", 3), ("let mut ", 3), ("println!", 3), ("impl ", 3), ("&mut ", 3), ("use std::", 3),
            ("-> Result<", 3), ("Vec<", 3), ("pub fn ", 3), ("#[derive", 3), (".unwrap()", 3), ("&str", 3),
            ("usize", 3), ("vec![", 3), ("String::from", 3), ("&self", 3), ("macro_rules!", 3), ("i32", 2),
            ("u32", 2), ("i64", 2), ("Some(", 2), ("fn ", 1), ("match ", 1), ("Option<", 1)
        ])),
        (.go, markers([
            ("package main", 3), ("func main(", 3), ("fmt.Println", 3), ("fmt.Printf", 3), ("fmt.Sprintf", 3),
            ("go func", 3), ("chan ", 3), ("err != nil", 3), ("\"fmt\"", 3), ("[]int", 3), ("[]string", 3),
            ("map[string]", 3), ("func (", 2), (":=", 1), ("make(", 1), ("defer ", 1), ("func ", 1)
        ])),
        (.sql, markers([
            ("GROUP BY", 3), ("ORDER BY", 3), ("INSERT INTO", 3), ("CREATE TABLE", 3), (" JOIN ", 2),
            ("SELECT ", 1), (" FROM ", 1), ("WHERE ", 1), ("COUNT(", 1)
        ]) + [
            Marker(text: "select * from", weight: 3, anyCase: true),
            Marker(text: "insert into ", weight: 3, anyCase: true),
            Marker(text: "create table ", weight: 3, anyCase: true),
            Marker(text: "inner join ", weight: 3, anyCase: true),
            Marker(text: "left join ", weight: 3, anyCase: true),
            Marker(text: "group by ", weight: 2, anyCase: true)
        ]),
        (.swift, markers([
            ("import SwiftUI", 3), ("import Foundation", 3), ("import UIKit", 3), ("import XCTest", 3),
            ("guard let ", 3), ("some View", 3), ("@Published", 3), ("@MainActor", 3), ("inout ", 3),
            ("override func ", 3), ("var body", 3), ("weak self", 3), ("try await", 3), ("if let ", 2),
            // "\\(" is also a regular expression's escaped parenthesis, so it takes another marker.
            ("@State ", 2), ("\\(", 1), ("case .", 2), ("protocol ", 1), ("extension ", 1), ("func ", 1),
            ("?? ", 1), ("init(", 1)
        ]))
    ]

    // MARK: - Diagnostics

    /// The diagnostic lines of `text`, in reading order. A line whose format several languages share
    /// takes the language most diagnostics on screen name, if any do.
    static func diagnostics(in text: String) -> [ScreenDiagnostic] {
        let patterns = Patterns()
        var found: [ScreenDiagnostic] = []
        for line in text.components(separatedBy: "\n") {
            if let diagnostic = diagnostic(for: line, patterns: patterns) {
                found.append(diagnostic)
            }
        }
        let named = found.compactMap(\.language)
        let counts = Dictionary(named.map { ($0, 1) }, uniquingKeysWith: +)
        let most = counts.values.max()
        if let dominant = named.first(where: { counts[$0] == most }) {
            for index in found.indices where found[index].language == nil {
                found[index].language = dominant
            }
        }
        return found
    }

    /// The regular expressions, built once per call to `diagnostics(in:)`.
    struct Patterns {
        /// "main.swift:3:5: error: …", "Main.java:5: error: …", "./main.go:5:2: undefined: x".
        let fileLocation = #/^(?<file>.*?)\.(?<ext>[A-Za-z+]{1,5}):(?<line>\d+)(?::(?<column>\d+))?:\s?(?<rest>.*)$/#
        /// A bare "app.js:3", as Node prints above the failing source line.
        let bareLocation = #/^\S+\.(?<ext>[A-Za-z]{1,5}):\d+$/#
        /// MSVC and tsc: "main.cpp(10): error C2065: …", "src/app.ts(3,7): error TS2322: …".
        let parenthesisedLocation = #/\.(?<ext>[A-Za-z+]{1,5})\(\d+(?:,\s*\d+)?\)\s*:\s*(?<severity>error|warning)\b/#
            .ignoresCase()
        /// tsc's pretty format: "src/app.ts:3:7 - error TS2322: …".
        let tscPretty = #/\.(?<ext>[A-Za-z]{2,3}):\d+:\d+\s+-\s+(?<severity>error|warning)\s+TS\d+/#
        /// GCC: "main.cpp: In function 'int main()':".
        let gccContext = #/^(?<file>.*?)\.(?<ext>[A-Za-z+]{1,5}):\s+In\s+(?:member\s+)?(?:function|constructor)\b/#
        /// Rust: " --> src/main.rs:4:20".
        let arrowLocation = #/^-->\s*(?<file>.*?)\.(?<ext>[A-Za-z+]{1,5}):\d+:\d+/#
        /// Rust and generic: "error[E0382]: …", "warning: unused variable".
        let severityFirst = #/^(?<severity>error|warning)(?:\[(?<code>E\d{4})\])?:\s/#
        /// Python: `File "main.py", line 3, in <module>`, with straight or curly quotes.
        let pythonFrame = #/^File\s+["“”']?(?<file>[^"“”']*?)["“”']?\s*,\s*line\s+\d+/#
        /// Java: "at com.example.Main.main(Main.java:5)", "(Native Method)", "(Unknown Source)".
        let javaFrame = #/^at\s+[\w$.<>\/]+\((?:[\w$]+\.(?<ext>java|kt|scala):\d+|Native Method|Unknown Source)\)$/#
        /// Java: "... 5 more".
        let javaMore = #/^\.\.\.\s*\d+\s+more$/#
        /// Node: "at Object.<anonymous> (/home/u/app.js:3:17)", "at node:internal/main:10:5".
        let jsFrame = #/^at\s+(?:.*?\s+\()?(?<location>[^\s()]+?):\d+:\d+\)?$/#
        /// Go: "goroutine 1 [running]:".
        let goroutine = #/^goroutine\s+\d+\s+\[/#
        /// Go: "/tmp/prog.go:8 +0x1d".
        let goFrame = #/\.go:\d+(?:\s+\+0x[0-9a-fA-F]+)?$/#
        /// A native crash frame: "0  libswiftCore.dylib  0x000000018a3c4f1c $ss17_assertionFailure…".
        let nativeFrame = #/^\d+\s+\S+\s+0x[0-9a-fA-F]{6,}\s/#
        /// Python's warnings module: "DeprecationWarning: …" after a file location.
        let namedWarning = #/^[A-Z]\w*Warning:/#
        /// Rust: "thread 'main' panicked at src/main.rs:2:5:".
        let rustPanic = #/^thread\s+'[^']*'\s+(?:\(\d+\)\s+)?panicked\s+at\b/#
        /// An exception headline: "ZeroDivisionError: division by zero", "java.lang.IllegalStateException",
        /// "Uncaught TypeError: …", "AssertionError [ERR_ASSERTION]: …".
        let exception = #/
            ^(?<uncaught>Uncaught\s+(?:\(in\ promise\)\s+)?)?
            (?<name>(?:[A-Za-z_][\w$]*\.)*[A-Z][\w$]*?(?:Error|Exception|Warning|Interrupt|Exit|Iteration))
            (?:\s*:\s*.*|\s+\[[A-Z_]+\].*)?$
            /#
    }

    /// The diagnostic `line` holds, or nil. Formats are tried from the most specific to generic
    /// "error:" and "warning:" lines, on the line as `matchable` gives it.
    static func diagnostic(for line: String, patterns: Patterns) -> ScreenDiagnostic? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        let matched = matchable(trimmed)
        let found = locatedDiagnostic(matched, patterns: patterns)
            ?? traceDiagnostic(matched, patterns: patterns)
            ?? crashDiagnostic(matched, patterns: patterns)
            ?? genericDiagnostic(matched, patterns: patterns)
        guard let found else {
            return nil
        }
        return ScreenDiagnostic(kind: found.0, language: found.1, line: String(trimmed.prefix(300)))
    }

    /// The most characters of a line the patterns read. A diagnostic says what it is at its start.
    static let matchLimit = 1_000

    /// `line` with each run of whitespace made one space, cut to `matchLimit` characters: what the
    /// patterns read. Several patterns hold more than one whitespace quantifier, which backtrack in
    /// cubic time over a long run of blanks ("File", 1,000 spaces and "x" took about 4.5 s), so a run
    /// of one space keeps every match linear. OCR text is untrusted.
    static func matchable(_ line: String) -> String {
        var result = ""
        var count = 0
        var afterSpace = false
        for character in line {
            if character.isWhitespace {
                if afterSpace {
                    continue
                }
                afterSpace = true
                result.append(" ")
            } else {
                afterSpace = false
                result.append(character)
            }
            count += 1
            if count == matchLimit {
                break
            }
        }
        return result
    }

    private typealias Found = (ScreenDiagnostic.Kind, CodeLanguage?)

    /// Lines that name a source file: compiler output and location pointers. Each pattern runs only
    /// when the line holds the characters it needs, so ordinary code lines cost a few searches.
    private static func locatedDiagnostic(_ line: String, patterns: Patterns) -> Found? {
        guard line.contains(":") && line.contains(".") else {
            return nil
        }
        if line.contains("("), let match = line.firstMatch(of: patterns.parenthesisedLocation),
           let language = language(forExtension: match.ext) {
            return (match.severity.lowercased() == "warning" ? .warning : .error, language)
        }
        if line.contains("-"), let match = line.firstMatch(of: patterns.tscPretty),
           let language = language(forExtension: match.ext) {
            return (match.severity == "warning" ? .warning : .error, language)
        }
        if let match = line.wholeMatch(of: patterns.fileLocation), let language = language(forExtension: match.ext),
           let found = fileDiagnostic(String(match.rest), language: language, hasColumn: match.column != nil,
                                      patterns: patterns) {
            return found
        }
        if let match = line.wholeMatch(of: patterns.bareLocation), let language = language(forExtension: match.ext) {
            return (.location, language)
        }
        if line.contains("In"), let match = line.firstMatch(of: patterns.gccContext),
           let language = language(forExtension: match.ext) {
            return (.location, language)
        }
        if line.hasPrefix("-->"), let match = line.firstMatch(of: patterns.arrowLocation) {
            return (.location, language(forExtension: match.ext))
        }
        return nil
    }

    /// What follows "file.ext:line:column:" says the kind. Go prints its compile errors bare, always with a
    /// column, so a log line such as "main.go:12: listening on :8080" is not one.
    private static func fileDiagnostic(_ rest: String, language: CodeLanguage, hasColumn: Bool,
                                       patterns: Patterns) -> Found? {
        let lower = rest.lowercased()
        if rest.hasPrefix("Fatal error") {
            return (.runtimeError, language)
        }
        if lower.hasPrefix("error") || lower.hasPrefix("fatal error") {
            return (.error, language)
        }
        if lower.hasPrefix("warning") || rest.firstMatch(of: patterns.namedWarning) != nil {
            return (.warning, language)
        }
        if lower.hasPrefix("note") || lower.hasPrefix("remark") {
            return (.location, language)
        }
        if language == .go && hasColumn && !rest.isEmpty {
            return (.error, .go)
        }
        return nil
    }

    /// Stack frames and traceback headers.
    private static func traceDiagnostic(_ line: String, patterns: Patterns) -> Found? {
        if line.lowercased().hasPrefix("traceback (most recent call") {
            return (.traceLine, .python)
        }
        if line.hasPrefix("File"), line.firstMatch(of: patterns.pythonFrame) != nil {
            return (.traceLine, .python)
        }
        if line.hasPrefix("at"), let found = callFrame(line, patterns: patterns) {
            return found
        }
        if line.hasPrefix("..."), line.wholeMatch(of: patterns.javaMore) != nil {
            return (.traceLine, .java)
        }
        if line.hasPrefix("goroutine") && line.firstMatch(of: patterns.goroutine) != nil {
            return (.traceLine, .go)
        }
        if line.contains(".go:") && line.firstMatch(of: patterns.goFrame) != nil {
            return (.traceLine, .go)
        }
        if line.first?.isASCII == true && line.first?.isNumber == true,
           line.firstMatch(of: patterns.nativeFrame) != nil {
            let swift = line.contains("libswift") || line.contains(" $s")
            return (.traceLine, swift ? .swift : nil)
        }
        if line.hasPrefix("Thread ") && line.contains("Crashed") {
            return (.traceLine, nil)
        }
        if line.contains("RUST_BACKTRACE") {
            return (.location, .rust)
        }
        return nil
    }

    /// "at …" frames: Java's "(Main.java:5)" has no column, Node's "(app.js:3:17)" does. A Node location
    /// holds a path or a file name, so "at 10:30:45" is not a frame.
    private static func callFrame(_ line: String, patterns: Patterns) -> Found? {
        if let match = line.wholeMatch(of: patterns.javaFrame) {
            return (.traceLine, match.ext == nil || match.ext == "java" ? .java : nil)
        }
        if let match = line.wholeMatch(of: patterns.jsFrame), match.location.contains(where: { "/.".contains($0) }) {
            let location = String(match.location)
            let named = location.split(separator: ".").last.flatMap { language(forExtension: $0) }
            return (.traceLine, named ?? .javaScript)
        }
        if line.hasPrefix("at ") && (line.contains("(<anonymous>)") || line.contains("(node:")) {
            return (.traceLine, .javaScript)
        }
        return nil
    }

    /// Exceptions, panics, crashes and link failures.
    private static func crashDiagnostic(_ line: String, patterns: Patterns) -> Found? {
        if line.hasPrefix("Exception in thread") || line.hasPrefix("Caused by:") {
            return (.runtimeError, .java)
        }
        if line.hasPrefix("panic: ") || line.hasPrefix("fatal error: all goroutines are asleep") {
            return (.runtimeError, .go)
        }
        if line.hasPrefix("thread"), line.firstMatch(of: patterns.rustPanic) != nil {
            return (.runtimeError, .rust)
        }
        if line.contains("Fatal error:") || line.contains("Unexpectedly found nil while") {
            return (.runtimeError, .swift)
        }
        if line.contains("terminate called after throwing an instance of") {
            return (.runtimeError, .cpp)
        }
        let crashes = [
            "Segmentation fault", "Bus error", "AddressSanitizer", "Program crashed:", "stack smashing detected"
        ]
        if crashes.contains(where: line.contains) {
            return (.runtimeError, nil)
        }
        let linker = [
            "undefined reference to", "Undefined symbols for architecture", "symbol(s) not found",
            "linker command failed", "ld returned 1 exit status", "unresolved external symbol"
        ]
        if linker.contains(where: line.contains) {
            return (.linkError, nil)
        }
        let suffixes = ["Error", "Exception", "Warning", "Interrupt", "Exit", "Iteration"]
        if suffixes.contains(where: line.contains), let match = line.wholeMatch(of: patterns.exception) {
            return exception(named: String(match.name), uncaught: match.uncaught != nil)
        }
        return nil
    }

    /// The kind and language of an exception headline. Dotted names are JVM classes; some names
    /// exist in only Python or only JavaScript; "TypeError" and "SyntaxError" exist in both.
    private static func exception(named name: String, uncaught: Bool) -> Found {
        let shortName = name.split(separator: ".").last.map(String.init) ?? name
        let kind: ScreenDiagnostic.Kind
        if shortName.hasSuffix("Warning") {
            kind = .warning
        } else if ["SyntaxError", "IndentationError", "TabError"].contains(shortName) {
            kind = .error
        } else {
            kind = .runtimeError
        }
        if uncaught || javaScriptOnlyErrors.contains(shortName) {
            return (kind, .javaScript)
        }
        if name.contains(".") {
            return (kind, name.hasPrefix("kotlin.") ? nil : .java)
        }
        return (kind, pythonOnlyErrors.contains(shortName) ? .python : nil)
    }

    /// Generic "error:" and "warning:" lines, and the Rust and npm forms. A code line that only
    /// names something "error" is not one: "error: null,", "let error: Error", "if error: raise".
    private static func genericDiagnostic(_ line: String, patterns: Patterns) -> Found? {
        let severityFirst = line.hasPrefix("error") || line.hasPrefix("warning")
        if severityFirst, let match = line.firstMatch(of: patterns.severityFirst) {
            let kind: ScreenDiagnostic.Kind = match.severity == "warning" ? .warning : .error
            if match.code != nil || line.hasPrefix("error: could not compile") || line.hasPrefix("error: aborting") {
                return (kind, .rust)
            }
            return isCodeValue(after: match.range.upperBound, in: line) ? nil : (kind, nil)
        }
        if line.hasPrefix("npm ERR!") || line.hasPrefix("npm error") {
            return (.error, .javaScript)
        }
        let lower = line.lowercased()
        let start = lower.drop { !$0.isLetter }
        for (prefix, kind) in genericPrefixes where start.hasPrefix(prefix) {
            let end = start.index(start.startIndex, offsetBy: prefix.count)
            return isCodeValue(after: end, in: lower) ? nil : (kind, nil)
        }
        if lower.contains(": error:") || lower.contains(": fatal error:") {
            return (.error, nil)
        }
        if lower.contains(": warning:") {
            return (.warning, nil)
        }
        // "Build error: …", "PHP Parse error: …": up to three plain words, the last naming a tool or a
        // stage, so prose such as "Common error: forgetting the base case" is not one.
        for (marker, kind) in [(" error: ", ScreenDiagnostic.Kind.error), (" warning: ", .warning)] {
            guard let range = lower.range(of: marker) else {
                continue
            }
            let before = lower[..<range.lowerBound]
            let words = before.split(separator: " ").map(String.init)
            let plain = before.allSatisfy { $0.isLetter || $0 == " " }
            if plain && words.count <= 3 && toolWordsBeforeSeverity.contains(words.last ?? "") {
                return (kind, nil)
            }
        }
        if lower.contains("syntaxerror") {
            return (.error, nil)
        }
        return nil
    }

    private static let genericPrefixes: [(String, ScreenDiagnostic.Kind)] = [
        ("fatal error:", .error), ("error:", .error), ("warning:", .warning)
    ]

    /// Whether what follows a "name:" at `index` looks like a value in code rather than a message.
    private static func isCodeValue(after index: String.Index, in line: String) -> Bool {
        let value = line[index...].trimmingCharacters(in: .whitespaces)
        guard let first = value.first else {
            return true
        }
        if "{[\"'(".contains(first) || first.isNumber || value.hasSuffix(",") || value.hasSuffix(";") {
            return true
        }
        return ["null", "nil", "none", "true", "false", "undefined"].contains(value.lowercased())
    }

    /// The word before "error:" or "warning:" in a tool's message: "Build error:", "Linker warning:".
    private static let toolWordsBeforeSeverity: Set<String> = [
        "build", "compile", "compiler", "compilation", "link", "linker", "linking", "runtime", "syntax",
        "parse", "parser", "parsing", "type", "fatal", "internal", "uncaught", "unhandled", "assertion",
        "test", "lint", "linter", "deprecation", "segmentation"
    ]

    static func language(forExtension ext: Substring) -> CodeLanguage? {
        switch ext.lowercased() {
        case "swift":
            return .swift
        case "py":
            return .python
        case "java":
            return .java
        case "js", "mjs", "cjs", "jsx":
            return .javaScript
        case "ts", "tsx", "mts", "cts":
            return .typeScript
        case "rs":
            return .rust
        case "go":
            return .go
        case "c", "h":
            return .c
        case "cpp", "cc", "cxx", "hpp", "hh", "hxx", "c++":
            return .cpp
        case "sql":
            return .sql
        default:
            return nil
        }
    }

    private static let pythonOnlyErrors: Set<String> = [
        "ZeroDivisionError", "IndentationError", "TabError", "NameError", "KeyError", "IndexError",
        "AttributeError", "ValueError", "ImportError", "ModuleNotFoundError", "FileNotFoundError", "RecursionError",
        "UnboundLocalError", "NotImplementedError", "StopIteration", "OverflowError", "KeyboardInterrupt",
        "SystemExit", "LookupError", "ArithmeticError", "PermissionError", "FloatingPointError"
    ]
    private static let javaScriptOnlyErrors: Set<String> = [
        "ReferenceError", "RangeError", "URIError", "EvalError", "AggregateError", "InternalError"
    ]
}
