// Copyright (c) 2026 Vineet Bhatt
//
// The code view's tokenizer, language by language: comments, strings, numbers, keywords and types
// of the nine verifier languages and the cautious reading of untagged code, and which fence names
// pick which language. Not mocked: every test runs the real `CodeTokenizer` on literal code, with
// no test double, view, model or container involved.
import NexusVerification
import XCTest
@testable import NexusDesktop

/// One coloured stretch, as its kind and its text, so a failure prints readable code.
private struct Run: Equatable, CustomStringConvertible {
    let kind: CodeTokenKind
    let text: String

    var description: String {
        "\(kind) \(text.debugDescription)"
    }
}

private func runs(_ code: String, _ language: CodingLanguage?) -> [Run] {
    let scalars = Array(code.unicodeScalars)
    return CodeTokenizer.tokens(in: code, language: language).map { token in
        var text = String.UnicodeScalarView()
        text.append(contentsOf: scalars[token.range])
        return Run(kind: token.kind, text: String(text))
    }
}

private func keyword(_ text: String) -> Run {
    Run(kind: .keyword, text: text)
}

private func type(_ text: String) -> Run {
    Run(kind: .type, text: text)
}

private func string(_ text: String) -> Run {
    Run(kind: .string, text: text)
}

private func comment(_ text: String) -> Run {
    Run(kind: .comment, text: text)
}

private func number(_ text: String) -> Run {
    Run(kind: .number, text: text)
}

final class CodeTokenizerTests: XCTestCase {
    // MARK: Python

    func testPythonColoursDocstringsPrefixedStringsCommentsAndNumbers() {
        let code = #"""
        def area(r: float) -> float:
            """Return the area; if r < 0, raise."""
            # return 0 if negative
            s = 'it\'s def' + rb"\x00" + f"{r}"
            return 3.14 * r ** 2  # pi
        """#
        XCTAssertEqual(runs(code, .python), [
            keyword("def"), type("float"), type("float"),
            string("\"\"\"Return the area; if r < 0, raise.\"\"\""),
            comment("# return 0 if negative"),
            string(#"'it\'s def'"#), string(#"rb"\x00""#), string(#"f"{r}""#),
            keyword("return"), number("3.14"), number("2"), comment("# pi")
        ])
    }

    func testPythonTripleQuotedStringsSpanLinesAndHideTheirKeywords() {
        let code = "x = '''first\nif while\nlast'''\ny = None"
        XCTAssertEqual(runs(code, .python), [
            string("'''first\nif while\nlast'''"), keyword("None")
        ])
    }

    func testPythonQuotesAfterAnOrdinaryNameAreNotAPrefix() {
        XCTAssertEqual(runs("bar'x' rb = 1", .python), [string("'x'"), number("1")])
    }

    // MARK: SQL

    func testSQLColoursKeywordsInAnyCaseDoubledQuotesAndBothComments() {
        let code = """
        SELECT name, COUNT(*) AS n -- count per name
        FROM "order" o
        WHERE o.note = 'it''s from here' AND o.total > 10.5
        /* group
           by */ group by name;
        """
        XCTAssertEqual(runs(code, .sql), [
            keyword("SELECT"), keyword("AS"), comment("-- count per name"),
            keyword("FROM"),
            keyword("WHERE"), string("'it''s from here'"), keyword("AND"), number("10.5"),
            comment("/* group\n   by */"), keyword("group"), keyword("by")
        ])
    }

    func testSQLTypesAndABackslashThatDoesNotEscape() {
        XCTAssertEqual(runs(#"select cast(x as varchar(10)), 'C:\' from t"#, .sql), [
            keyword("select"), keyword("cast"), keyword("as"), type("varchar"), number("10"),
            string(#"'C:\'"#), keyword("from")
        ])
    }

    func testSQLDollarQuotedBodiesAreReadAsCode() {
        XCTAssertEqual(runs("CREATE FUNCTION f() RETURNS int AS $$ SELECT 1 $$", .sql), [
            keyword("CREATE"), keyword("FUNCTION"), keyword("RETURNS"), type("int"), keyword("AS"),
            keyword("SELECT"), number("1")
        ])
    }

    // MARK: C

    func testCColoursDirectivesEscapesCharactersAndDigitSeparators() {
        let code = #"""
        #include <stdio.h>
          #define MAX 10 // limit
        /* if this */ int main(void) {
            char *s = "while \"x\" for";
            char c = '\'';
            unsigned long n = 0xFFu + 1'000;
            return printf("%d\n", MAX);
        }
        """#
        XCTAssertEqual(runs(code, .c), [
            keyword("#include"), string("<stdio.h>"),
            keyword("#define"), number("10"), comment("// limit"),
            comment("/* if this */"), type("int"), type("void"),
            type("char"), string(#""while \"x\" for""#),
            type("char"), string(#"'\''"#),
            type("unsigned"), type("long"), number("0xFFu"), number("1'000"),
            keyword("return"), string(#""%d\n""#)
        ])
    }

    func testCHashInsideALineIsNotADirective() {
        XCTAssertEqual(runs("#define S(x) #x", .c), [keyword("#define")])
    }

    // MARK: C++

    func testCppColoursRawStringsPrefixesTemplatesAndLibraryTypes() {
        let code = #"""
        #include <vector>
        template <typename T>
        auto f(std::vector<T> v) -> bool {
            auto s = R"x(a "quoted" )" if)x";
            std::string t = u8"for";
            return v.size() > 1'000'000 && s != nullptr; // done
        }
        """#
        XCTAssertEqual(runs(code, .cpp), [
            keyword("#include"), string("<vector>"),
            keyword("template"), keyword("typename"),
            keyword("auto"), type("vector"), type("bool"),
            keyword("auto"), string(#"R"x(a "quoted" )" if)x""#),
            type("string"), string(#"u8"for""#),
            keyword("return"), number("1'000'000"), keyword("nullptr"), comment("// done")
        ])
    }

    func testCppRawStringWithAnInvalidDelimiterIsAnOrdinaryString() {
        // A space may not appear in a raw string's delimiter, so R is a name and the quote opens a
        // plain string.
        XCTAssertEqual(runs(#"R"ab cd(x)ab cd" if"#, .cpp), [string(#""ab cd(x)ab cd""#), keyword("if")])
    }

    func testCppRawStringDelimitersMayHaveSixteenCharactersButNotSeventeen() {
        let sixteen = #"R"abcdefghijklmnop(x)abcdefghijklmnop""#
        XCTAssertEqual(runs(sixteen + " if", .cpp), [string(sixteen), keyword("if")])
        let seventeen = #""abcdefghijklmnopq(x)abcdefghijklmnopq""#
        XCTAssertEqual(runs("R" + seventeen + " if", .cpp), [string(seventeen), keyword("if")])
    }

    func testCppRawStringSpansLines() {
        XCTAssertEqual(runs("R\"(line\nif)\" else", .cpp), [string("R\"(line\nif)\""), keyword("else")])
    }

    // MARK: Java

    func testJavaColoursTextBlocksCharactersAndSuffixedNumbers() {
        let code = #"""
        public class Main {
            // static helper
            public static void main(String[] args) {
                String q = """
                    SELECT "if" FROM t
                    """;
                char c = 'x';
                long n = 1_000L;
                System.out.println(q + c + n); /* end */
            }
        }
        """#
        let textBlock = "\"\"\"\n            SELECT \"if\" FROM t\n            \"\"\""
        XCTAssertEqual(runs(code, .java), [
            keyword("public"), keyword("class"),
            comment("// static helper"),
            keyword("public"), keyword("static"), type("void"), type("String"),
            type("String"), string(textBlock),
            type("char"), string("'x'"),
            type("long"), number("1_000L"),
            comment("/* end */")
        ])
    }

    // MARK: JavaScript

    func testJavaScriptColoursTemplateLiteralsAndTheCodeInsideTheirInterpolations() {
        let code = #"let msg = `total: ${items.map(i => `#${i}`).join(", ")} for ${n}`; return"#
        XCTAssertEqual(runs(code, .javascript), [
            keyword("let"),
            string("`total: ${"), string("`#${"), string("}`"), string(#"", ""#), string("} for ${"), string("}`"),
            keyword("return")
        ])
    }

    func testJavaScriptKeywordsInsideAnInterpolationAreColouredButNotInTheTemplateText() {
        XCTAssertEqual(runs("`if ${typeof x} else`", .javascript), [
            string("`if ${"), keyword("typeof"), string("} else`")
        ])
    }

    func testJavaScriptBracesInsideAnInterpolationDoNotEndIt() {
        XCTAssertEqual(runs("`a ${ {k: 1}.k } b` if", .javascript), [
            string("`a ${"), number("1"), string("} b`"), keyword("if")
        ])
    }

    func testJavaScriptRegularExpressionsWhereAnOperandMayStart() {
        let code = #"""
        const re = /if[/]x/g; // regex
        s.replace(/"/g, "'");
        const half = total / 2 / count;
        n = a++ / 2 / b;
        """#
        XCTAssertEqual(runs(code, .javascript), [
            keyword("const"), string("/if[/]x/g"), comment("// regex"),
            string(#"/"/g"#), string(#""'""#),
            keyword("const"), number("2"),
            number("2")
        ])
    }

    func testJavaScriptARegularExpressionThatDoesNotCloseLeavesTheLineAsCode() {
        XCTAssertEqual(runs("let r = (/[/ ;\nif (x) {}", .javascript), [keyword("let"), keyword("if")])
    }

    func testJavaScriptSingleQuotedStringsKeepEscapes() {
        XCTAssertEqual(runs(#"if (x) return 'it\'s';"#, .javascript), [
            keyword("if"), keyword("return"), string(#"'it\'s'"#)
        ])
    }

    // MARK: TypeScript

    func testTypeScriptColoursItsOwnKeywordsAndTypes() {
        let code = """
        interface User { name: string; age?: number }
        type Id = string | number;
        function greet(u: User): void {
            const tag = `if ${u.name}`; // template
            let n: bigint = 10n;
        }
        """
        XCTAssertEqual(runs(code, .typescript), [
            keyword("interface"), type("string"), type("number"),
            keyword("type"), type("string"), type("number"),
            keyword("function"), keyword("void"),
            keyword("const"), string("`if ${"), string("}`"), comment("// template"),
            keyword("let"), type("bigint"), number("10n")
        ])
    }

    func testTypeScriptWordsAreNotKeywordsInJavaScript() {
        XCTAssertEqual(runs("interface type", .javascript), [])
    }

    // MARK: Rust

    func testRustColoursNestedCommentsRawStringsCharactersAndLifetimes() {
        let code = #"""
        /* outer /* inner */ still comment */
        fn longest<'a>(x: &'a str, y: &'a str) -> &'a str {
            let raw = r#"say "if" here"#;
            let c = 'x';
            let nl = '\n';
            let b = b"bytes";
            let r#match = 1u32 + 0x1F;
            if x.len() > y.len() { x } else { y } // pick
        }
        """#
        XCTAssertEqual(runs(code, .rust), [
            comment("/* outer /* inner */ still comment */"),
            keyword("fn"), type("str"), type("str"), type("str"),
            keyword("let"), string(##"r#"say "if" here"#"##),
            keyword("let"), string("'x'"),
            keyword("let"), string(#"'\n'"#),
            keyword("let"), string(#"b"bytes""#),
            keyword("let"), number("1u32"), number("0x1F"),
            keyword("if"), keyword("else"), comment("// pick")
        ])
    }

    func testRustRawStringsNeedAsManyClosingHashesAsOpeningOnes() {
        XCTAssertEqual(runs(###"r##"a "# b"## fn"###, .rust), [string(###"r##"a "# b"##"###), keyword("fn")])
    }

    /// Regression test: a range such as 0..10 coloured ".10" as one number, dot included.
    func testRustRangesAndTupleFieldsDoNotStartANumberAtTheDot() {
        XCTAssertEqual(runs("for i in 0..10 { p.0 }", .rust), [
            keyword("for"), keyword("in"), number("0"), number("10"), number("0")
        ])
    }

    func testANumberMayStartWithADotWhereAnOperandMayStart() {
        XCTAssertEqual(runs("let x = .5 + (.25);", .javascript), [keyword("let"), number(".5"), number(".25")])
    }

    func testRustStringsSpanLines() {
        XCTAssertEqual(runs("let s = \"a\nif\";\nreturn", .rust), [
            keyword("let"), string("\"a\nif\""), keyword("return")
        ])
    }

    // MARK: Go

    func testGoColoursRawStringsRunesAndExponents() {
        let code = """
        package main

        import "fmt"

        // Sum adds; return is a keyword
        func Sum(xs []int) (total int) {
        \tq := `raw "if"
        for`
        \tr := '\\''
        \tfor _, x := range xs { total += x }
        \tfmt.Println(q, r, 1.5e-3)
        \treturn
        }
        """
        XCTAssertEqual(runs(code, .go), [
            keyword("package"),
            keyword("import"), string("\"fmt\""),
            comment("// Sum adds; return is a keyword"),
            keyword("func"), type("int"), type("int"),
            string("`raw \"if\"\nfor`"),
            string(#"'\''"#),
            keyword("for"), keyword("range"),
            number("1.5e-3"),
            keyword("return")
        ])
    }

    // MARK: Untagged code

    func testUntaggedCodeGetsTheCautiousReading() {
        XCTAssertEqual(runs(#"func main() { let s = "if"; return 1 } // done"#, nil), [
            keyword("func"), keyword("let"), string(#""if""#), keyword("return"), number("1"), comment("// done")
        ])
    }

    // MARK: Every language

    /// For each language, a keyword of that language inside a string and inside a comment.
    private let hiddenKeywords: [(CodingLanguage?, String, String, String)] = [
        (.python, #"x = "if" # while"#, #""if""#, "# while"),
        (.sql, "x = 'from' -- where", "'from'", "-- where"),
        (.c, #"x = "if"; // while"#, #""if""#, "// while"),
        (.cpp, #"x = "if"; /* while */"#, #""if""#, "/* while */"),
        (.java, #"x = "if"; // while"#, #""if""#, "// while"),
        (.javascript, "x = 'if'; // while", "'if'", "// while"),
        (.typescript, "x = `if`; /* while */", "`if`", "/* while */"),
        (.rust, #"x = "if"; // while"#, #""if""#, "// while"),
        (.go, "x := `if` // for", "`if`", "// for"),
        (nil, #"x = "if"; // while"#, #""if""#, "// while")
    ]

    func testKeywordsInsideStringsAndCommentsAreNotColouredInAnyLanguage() {
        for (language, code, quoted, remark) in hiddenKeywords {
            let found = runs(code, language)
            let name = language?.displayName ?? "untagged"
            XCTAssertTrue(found.contains(string(quoted)), "\(name): \(found)")
            XCTAssertTrue(found.contains(comment(remark)), "\(name): \(found)")
            XCTAssertFalse(found.contains { $0.kind == .keyword }, "\(name): \(found)")
        }
    }

    func testAnUnterminatedSingleLineStringEndsAtItsLine() {
        let cases: [(CodingLanguage?, String)] = [
            (.python, "s = \"open if\nreturn"),
            (.c, "s = \"open if\nreturn"),
            (.cpp, "s = 'open if\nreturn"),
            (.java, "s = \"open if\nreturn"),
            (.javascript, "s = 'open if\nreturn"),
            (.typescript, "s = \"open if\nreturn"),
            (.go, "s = \"open if\nreturn"),
            (nil, "s = \"open if\nreturn")
        ]
        for (language, code) in cases {
            let found = runs(code, language)
            let name = language?.displayName ?? "untagged"
            XCTAssertEqual(found.first?.kind, .string, name)
            XCTAssertEqual(found.first?.text.hasSuffix("open if"), true, "\(name): \(found)")
            XCTAssertEqual(found.last, keyword("return"), "\(name): \(found)")
        }
    }

    func testAnUnterminatedStringThatMaySpanLinesRunsToTheEnd() {
        let cases: [(CodingLanguage, String)] = [
            (.python, "'''open\nreturn"),
            (.sql, "'open\nselect"),
            (.java, "\"\"\"\nopen\nreturn"),
            (.javascript, "`open\nreturn"),
            (.rust, "\"open\nreturn"),
            (.rust, "r#\"open\"\nreturn"),
            (.cpp, "R\"x(open)\"\nreturn"),
            (.go, "`open\nreturn")
        ]
        for (language, code) in cases {
            XCTAssertEqual(runs(code, language), [string(code)], language.displayName)
        }
    }

    func testAnUnterminatedBlockCommentRunsToTheEnd() {
        let languages: [CodingLanguage?] = [.sql, .c, .cpp, .java, .javascript, .typescript, .rust, .go, nil]
        for language in languages {
            let code = "/* open\nreturn if"
            XCTAssertEqual(runs(code, language), [comment(code)], language?.displayName ?? "untagged")
        }
        XCTAssertEqual(runs("/* /* */ return", .rust), [comment("/* /* */ return")], "Rust comments nest")
        XCTAssertEqual(runs("/* /* */ return", .c), [comment("/* /* */"), keyword("return")])
    }

    func testTheCodeMayEndInsideAnEscapeOrAPrefix() {
        let cases: [(CodingLanguage?, String)] = [
            (.python, "'\\"), (.python, "rb"), (.python, "f'"),
            (.rust, "r#"), (.rust, "br##"), (.rust, "'"), (.rust, "'\\"), (.rust, "b'"),
            (.cpp, "R\""), (.cpp, "u8R\"abc"), (.cpp, "#"), (.cpp, "#include <"),
            (.javascript, "`${"), (.javascript, "`\\"), (.javascript, "x = /"), (.javascript, "x = /\\"),
            (.sql, "'"), (.sql, "\""), (.go, "`"), (.java, "\"\"\""), (nil, "\"\\")
        ]
        for (language, code) in cases {
            let tokens = CodeTokenizer.tokens(in: code, language: language)
            let count = code.unicodeScalars.count
            XCTAssertTrue(tokens.allSatisfy { $0.range.upperBound <= count }, "\(code.debugDescription)")
        }
    }

    // MARK: Review fixes (2026-12-30)

    func testABackslashAtTheEndOfALineEndsAStringWhereTheLanguageHasNoContinuation() {
        // Java and Go have no backslash-newline in a string, and untagged code is read cautiously.
        let cases: [(CodingLanguage?, String)] = [
            (.java, "s = \"a\\\nif (x) {}"), (.go, "s := \"a\\\nif x {}"), (.go, "r := 'a\\\nif x {}"),
            (.rust, "c = '\\\nif x {}"), (nil, "s = \"a\\\nif x {}"), (.java, "s = \"a\\\r\nif (x) {}")
        ]
        for (language, code) in cases {
            let found = runs(code, language)
            let name = language?.displayName ?? "untagged"
            XCTAssertEqual(found.first?.kind, .string, "\(name): \(found)")
            XCTAssertFalse(found.first?.text.contains("if") ?? true, "\(name): \(found)")
            XCTAssertTrue(found.contains(keyword("if")), "\(name): \(found)")
        }
    }

    func testABackslashAtTheEndOfALineContinuesAStringInCJavaScriptAndPython() {
        // C, C++, JavaScript and Python continue the string on the next line, after LF or CRLF alike.
        let cases: [(CodingLanguage, String)] = [
            (.c, "s = \"a\\\nif\";"), (.cpp, "s = \"a\\\r\nif\";"), (.javascript, "s = 'a\\\r\nif';"),
            (.typescript, "s = \"a\\\nif\";"), (.python, "s = 'a\\\r\nif'")
        ]
        for (language, code) in cases {
            let found = runs(code, language)
            XCTAssertEqual(found.filter { $0.kind == .string }.count, 1, "\(language.displayName): \(found)")
            XCTAssertEqual(found.first?.text.hasSuffix("if\"") == true || found.first?.text.hasSuffix("if'") == true,
                           true, "\(language.displayName): \(found)")
            XCTAssertFalse(found.contains(keyword("if")), "\(language.displayName): \(found)")
        }
    }

    func testJSXClosingAndSelfClosingTagsAreNotRegularExpressions() {
        XCTAssertEqual(runs("<b>x</b><i>y</i>", .javascript), [])
        XCTAssertEqual(runs("<Foo a={x} /> </div>", .javascript), [])
        XCTAssertEqual(runs("<Foo {...props}/>\nreturn x", .typescript), [keyword("return")])
        // A regular expression that starts with ">" still reads as one.
        XCTAssertEqual(runs("s.replace(/</g, a).replace(/>/g, b)", .javascript), [string("/</g"), string("/>/g")])
    }

    func testAMemberNamedLikeAKeywordIsPlain() {
        XCTAssertEqual(runs("x.default = obj.delete(); y.catch(e)", .javascript), [])
        XCTAssertEqual(runs("self.list = args.dict", .python), [])
        XCTAssertEqual(runs("a?.default", .typescript), [])
        // Spread and range dots are not member access; Rust's .await and Java's .class are keywords.
        XCTAssertEqual(runs("[...new Set(a)]", .javascript), [keyword("new"), type("Set")])
        XCTAssertEqual(runs("f().await", .rust), [keyword("await")])
        XCTAssertEqual(runs("Main.class", .java), [keyword("class")])
    }

    func testUntaggedCodeTakesAHashAndABlankAsAComment() {
        XCTAssertEqual(runs("# if you want, for each\nreturn x", nil), [comment("# if you want, for each"),
                                                                       keyword("return")])
        XCTAssertEqual(runs("x = 1  # if", nil), [number("1"), comment("# if")])
        XCTAssertEqual(runs("#", nil), [comment("#")])
        // A directive, an id or a hash inside a word is not one.
        XCTAssertEqual(runs("#include <stdio.h>\nint x;", nil), [keyword("int")])
        XCTAssertEqual(runs("a#if b", nil), [keyword("if")])
    }

    // MARK: Fence names

    func testFenceNamesPickTheLanguage() {
        let cases: [(String?, CodingLanguage?)] = [
            ("python", .python), ("py", .python), ("Python3", .python),
            ("sql", .sql), ("PostgreSQL", .sql), ("mysql", .sql),
            ("c", .c), ("h", .c),
            ("cpp", .cpp), ("c++", .cpp), ("CXX", .cpp), ("hpp", .cpp),
            ("java", .java),
            ("js", .javascript), ("jsx", .javascript), ("javascript", .javascript),
            ("ts", .typescript), ("tsx", .typescript), ("typescript", .typescript),
            ("rust", .rust), ("rs", .rust), ("rust,ignore", .rust), ("{.rust}", .rust),
            ("go", .go), ("golang", .go), ("go title=main.go", .go), ("  go", .go),
            (nil, nil), ("", nil), ("swift", nil), ("pythonic", nil), ("print(1)", nil)
        ]
        for (tag, language) in cases {
            XCTAssertEqual(CodeTokenizer.language(forFence: tag), language, "\(String(describing: tag))")
        }
    }
}
