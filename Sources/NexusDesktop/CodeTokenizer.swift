// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusVerification

/// What a coloured stretch of code is. Text outside every token is plain.
enum CodeTokenKind: Equatable, Sendable {
    case keyword
    case type
    case string
    case comment
    case number
}

/// One coloured stretch of code. The range counts the code's Unicode scalars.
struct CodeToken: Equatable, Sendable {
    let kind: CodeTokenKind
    let range: Range<Int>
}

/// Splits code into the stretches the code view colours: comments, strings, numbers, keywords and
/// type names, for the nine languages the verifier runs. Code in any other language, or with no
/// language, gets a cautious C-like reading: `//` and `/* */` comments, a `#` comment where the `#`
/// starts a line or follows a blank and a blank or the line's end follows it (`# note`, not
/// `#include`), quoted strings that end at their line, numbers and a few common keywords.
///
/// Because a keyword is coloured only where the scan meets it outside a string or a comment,
/// `"if"` and `# return` stay string- and comment-coloured. A word just after a single `.` is a
/// member, so `obj.default` and `x.delete()` stay plain, except Rust's `.await` and Java's `.class`,
/// `.this`, `.super` and `.new`. A backslash at the end of a line continues a one-line string only in
/// C, C++, JavaScript, TypeScript and Python.
///
/// The code comes from a model's answer, so it is untrusted and may stop mid-string while it streams.
/// The scan is one pass with a bounded look-ahead, so its time is linear in the length of the code:
/// every step moves forward, each scalar is read a bounded number of times, and the only searches
/// that can fail are limited: a JavaScript regular expression to one failed attempt per line, a C++
/// raw string's delimiter to 17 scalars, and a Rust raw string's opening to its own run of hashes.
/// An unterminated string or comment runs to the end of its line, or of the code where the language
/// lets it span lines.
///
/// It is a colouring aid, not a parser. Known simplifications: Python f-string fields are coloured as
/// string, SQL dollar-quoted bodies and JSX text are read as code, a JavaScript `/` is taken for a
/// regular expression only where an operand may start (never in a JSX `</` or `} />`), type names are
/// the built-in and common library ones, not every class, and a context word such as Java's `record`
/// or `var`, TypeScript's `type` or SQL's `KEY` is coloured wherever it stands, even as a name.
enum CodeTokenizer {
    /// The language a Markdown fence names, such as `py`, `c++` or `{.rust}`; nil for any other.
    static func language(forFence tag: String?) -> CodingLanguage? {
        guard let tag else {
            return nil
        }
        let separators: Set<Character> = [" ", "\t", ",", "{", "}"]
        let word = tag.lowercased().split(whereSeparator: { separators.contains($0) }).first ?? ""
        let name = word.hasPrefix(".") ? String(word.dropFirst()) : String(word)
        return fenceNames[name]
    }

    /// The coloured tokens of `code`, in order and never overlapping. A nil language means the
    /// cautious C-like reading.
    static func tokens(in code: String, language: CodingLanguage?) -> [CodeToken] {
        var scan = TokenScan(text: Array(code.unicodeScalars), grammar: Grammar.of(language))
        scan.run()
        return scan.tokens
    }

    private static let fenceNames: [String: CodingLanguage] = {
        let names: [(CodingLanguage, String)] = [
            (.python, "python py python3 py3"),
            (.sql, "sql mysql mariadb postgresql postgres pgsql plpgsql plsql sqlite sqlite3 tsql mssql"),
            (.c, "c h"),
            (.cpp, "cpp c++ cc cxx hpp hxx hh h++"),
            (.java, "java"),
            (.javascript, "javascript js jsx mjs cjs node nodejs"),
            (.typescript, "typescript ts tsx mts cts"),
            (.rust, "rust rs"),
            (.go, "go golang")
        ]
        var table: [String: CodingLanguage] = [:]
        for (language, list) in names {
            for name in list.split(separator: " ") {
                table[String(name)] = language
            }
        }
        return table
    }()
}

// MARK: - Grammars

/// How one language is read: which of the scanner's rules apply, and its word lists.
private struct Grammar {
    enum Dialect {
        case python
        case sql
        case c
        case cpp
        case java
        case javascript
        case typescript
        case rust
        case go
        case generic
    }

    let dialect: Dialect
    let keywords: Set<String>
    let types: Set<String>

    var isJavaScriptLike: Bool {
        dialect == .javascript || dialect == .typescript
    }

    var isCLike: Bool {
        dialect == .c || dialect == .cpp
    }

    /// Keywords that may follow a ".": Rust's `x.await`, Java's `Main.class` and `Outer.this`.
    var memberKeywords: Set<String> {
        switch dialect {
        case .rust:
            return ["await"]
        case .java:
            return ["class", "this", "super", "new"]
        default:
            return []
        }
    }

    /// Whether `$` may appear in an identifier, as in JavaScript's `$el` or Java's `a$b`.
    var allowsDollar: Bool {
        isJavaScriptLike || dialect == .java || dialect == .generic
    }

    static func of(_ language: CodingLanguage?) -> Grammar {
        switch language {
        case .python:
            return python
        case .sql:
            return sql
        case .c:
            return c
        case .cpp:
            return cpp
        case .java:
            return java
        case .javascript:
            return javascript
        case .typescript:
            return typescript
        case .rust:
            return rust
        case .go:
            return go
        case nil:
            return generic
        }
    }

    private static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))
    }

    static let python = Grammar(
        dialect: .python,
        keywords: words("""
            False None True and as assert async await break class continue def del elif else except
            finally for from global if import in is lambda nonlocal not or pass raise return try while
            with yield
            """),
        types: words("bool bytearray bytes complex dict float frozenset int list object set str tuple")
    )

    /// SQL words are matched in upper case, so `select` and `SELECT` are both keywords.
    static let sql = Grammar(
        dialect: .sql,
        keywords: words("""
            ADD ALL ALTER AND ANY AS ASC BEGIN BETWEEN BY CASCADE CASE CAST CHECK COLUMN COMMIT
            CONSTRAINT CREATE CROSS CURRENT DATABASE DECLARE DEFAULT DELETE DESC DISTINCT DROP ELSE END
            ESCAPE EXCEPT EXISTS FALSE FETCH FILTER FIRST FOLLOWING FOREIGN FROM FULL FUNCTION GROUP
            HAVING IF ILIKE IN INDEX INNER INSERT INTERSECT INTO IS JOIN KEY LAST LATERAL LEFT LIKE LIMIT
            NATURAL NEXT NOT NULL NULLS OF OFFSET ON ONLY OR ORDER OUTER OVER PARTITION PRECEDING PRIMARY
            PROCEDURE RANGE RECURSIVE REFERENCES REPLACE RETURNING RETURNS RIGHT ROLLBACK ROW ROWS SELECT
            SET SOME TABLE THEN TO TRANSACTION TRIGGER TRUE TRUNCATE UNBOUNDED UNION UNIQUE UPDATE USING
            VALUES VIEW WHEN WHERE WINDOW WITH
            """),
        types: words("""
            BIGINT BIGSERIAL BINARY BIT BLOB BOOL BOOLEAN BYTEA CHAR CHARACTER DATE DATETIME DECIMAL
            DOUBLE FLOAT INT INTEGER INTERVAL JSON JSONB MONEY NUMERIC NVARCHAR PRECISION REAL SERIAL
            SMALLINT TEXT TIME TIMESTAMP TIMESTAMPTZ TINYINT UUID VARBINARY VARCHAR VARYING
            """)
    )

    static let c = Grammar(
        dialect: .c,
        keywords: words("""
            alignas alignof auto break case const constexpr continue default do else enum extern false
            for goto if inline nullptr register restrict return sizeof static static_assert struct switch
            thread_local true typedef typeof union volatile while _Alignas _Alignof _Atomic _Generic
            _Noreturn _Static_assert _Thread_local
            """),
        types: words("""
            bool char double float int long short signed unsigned void _Bool _Complex size_t ssize_t
            ptrdiff_t intptr_t uintptr_t int8_t int16_t int32_t int64_t uint8_t uint16_t uint32_t
            uint64_t wchar_t FILE
            """)
    )

    static let cpp = Grammar(
        dialect: .cpp,
        keywords: words("""
            alignas alignof and and_eq asm auto bitand bitor break case catch class compl concept const
            consteval constexpr constinit const_cast continue co_await co_return co_yield decltype default
            delete do dynamic_cast else enum explicit export extern false final for friend goto if inline
            mutable namespace new noexcept not not_eq nullptr operator or or_eq override private protected
            public register reinterpret_cast requires return sizeof static static_assert static_cast
            struct switch template this thread_local throw true try typedef typeid typename union using
            virtual volatile while xor xor_eq
            """),
        types: words("""
            bool char char8_t char16_t char32_t double float int long short signed unsigned void wchar_t
            size_t ptrdiff_t int8_t int16_t int32_t int64_t uint8_t uint16_t uint32_t uint64_t string
            vector map unordered_map multimap set unordered_set multiset pair tuple deque queue stack
            priority_queue
            """)
    )

    static let java = Grammar(
        dialect: .java,
        keywords: words("""
            abstract assert break case catch class const continue default do else enum extends final
            finally for goto if implements import instanceof interface native new package permits private
            protected public record return sealed static strictfp super switch synchronized this throw
            throws transient try var volatile while yield true false null
            """),
        types: words("""
            boolean byte char double float int long short void String Object Integer Long Double Float
            Boolean Character Byte Short StringBuilder List ArrayList LinkedList Map HashMap TreeMap
            LinkedHashMap Set HashSet TreeSet LinkedHashSet Queue Deque ArrayDeque PriorityQueue Stack
            Iterator Optional
            """)
    )

    private static let javaScriptKeywords = """
        async await break case catch class const continue debugger default delete do else export
        extends false finally for function if import in instanceof let new null of return static super
        switch this throw true try typeof undefined var void while with yield
        """

    private static let javaScriptTypes = """
        Array BigInt Boolean Date Error Map Number Object Promise RegExp Set String Symbol WeakMap WeakSet
        """

    static let javascript = Grammar(
        dialect: .javascript,
        keywords: words(javaScriptKeywords),
        types: words(javaScriptTypes)
    )

    static let typescript = Grammar(
        dialect: .typescript,
        keywords: words(javaScriptKeywords + """

            abstract as asserts declare enum implements infer interface is keyof namespace override
            private protected public readonly satisfies type
            """),
        types: words(javaScriptTypes + """

            any bigint boolean never number object string symbol unknown Partial Pick Omit Readonly
            Record Required
            """)
    )

    static let rust = Grammar(
        dialect: .rust,
        keywords: words("""
            as async await break const continue crate dyn else enum extern false fn for if impl in let
            loop match mod move mut pub ref return self Self static struct super trait true type unsafe
            use where while
            """),
        types: words("""
            bool char f32 f64 i8 i16 i32 i64 i128 isize str u8 u16 u32 u64 u128 usize String Vec Option
            Result Box Rc Arc RefCell Cell HashMap HashSet BTreeMap BTreeSet VecDeque BinaryHeap
            """)
    )

    static let go = Grammar(
        dialect: .go,
        keywords: words("""
            break case chan const continue default defer else fallthrough for func go goto if import
            interface map package range return select struct switch type var true false iota nil
            """),
        types: words("""
            any bool byte comparable complex64 complex128 error float32 float64 int int8 int16 int32 int64
            rune string uint uint8 uint16 uint32 uint64 uintptr
            """)
    )

    /// The keywords the code view coloured before it knew any language, kept for untagged code.
    static let generic = Grammar(
        dialect: .generic,
        keywords: words("""
            func def fn let var class struct SELECT FROM WHERE if else return for while import int public
            static const function try case switch enum package
            """),
        types: []
    )
}

// MARK: - Scanner

/// The ASCII characters the scanner looks for, as scalar values.
private enum ASCII {
    static let tab: UInt32 = 0x09
    static let newline: UInt32 = 0x0A
    static let verticalTab: UInt32 = 0x0B
    static let formFeed: UInt32 = 0x0C
    static let carriageReturn: UInt32 = 0x0D
    static let space: UInt32 = 0x20
    static let quote: UInt32 = 0x22
    static let hash: UInt32 = 0x23
    static let dollar: UInt32 = 0x24
    static let apostrophe: UInt32 = 0x27
    static let openParen: UInt32 = 0x28
    static let closeParen: UInt32 = 0x29
    static let star: UInt32 = 0x2A
    static let plus: UInt32 = 0x2B
    static let minus: UInt32 = 0x2D
    static let dot: UInt32 = 0x2E
    static let slash: UInt32 = 0x2F
    static let zero: UInt32 = 0x30
    static let nine: UInt32 = 0x39
    static let less: UInt32 = 0x3C
    static let greater: UInt32 = 0x3E
    static let openBracket: UInt32 = 0x5B
    static let backslash: UInt32 = 0x5C
    static let closeBracket: UInt32 = 0x5D
    static let underscore: UInt32 = 0x5F
    static let backtick: UInt32 = 0x60
    static let openBrace: UInt32 = 0x7B
    static let closeBrace: UInt32 = 0x7D
    /// OR-ing this into an ASCII letter gives its lower case.
    static let lowerCaseBit: UInt32 = 0x20
    static let lowerE: UInt32 = 0x65
    static let lowerP: UInt32 = 0x70
    static let lowerX: UInt32 = 0x78
}

/// One pass over the scalars of one piece of code.
private struct TokenScan {
    let text: [Unicode.Scalar]
    let grammar: Grammar
    var position = 0
    var tokens: [CodeToken] = []
    /// Only blanks since the last line break, so a C `#` starts a preprocessor directive.
    var atLineStart = true
    /// JavaScript: whether a `/` here would start a regular expression rather than divide.
    var regexAllowed = true
    /// JavaScript: no `/` before this offset starts a regular expression, because one already failed
    /// to close on this line. This keeps a line of `/[` from being rescanned once per slash.
    var noRegexBefore = 0
    /// JavaScript: one entry per open `${` of a template literal, counting the `{` opened inside it.
    var interpolationDepths: [Int] = []

    private static let operandKeywords: Set<String> = ["this", "super", "true", "false", "null", "undefined"]
    private static let pythonPrefixes: Set<String> = ["r", "u", "b", "f", "t", "br", "rb", "fr", "rf", "tr", "rt"]
    private static let cPrefixes: Set<String> = ["L", "u", "U", "u8"]
    private static let cppRawPrefixes: Set<String> = ["R", "LR", "uR", "UR", "u8R"]
    /// A keyword or type name is never longer, so a longer word is not looked up.
    private static let longestWord = 32
    /// The C++ standard limits a raw string's delimiter to 16 characters.
    private static let rawDelimiterLimit = 16

    init(text: [Unicode.Scalar], grammar: Grammar) {
        self.text = text
        self.grammar = grammar
    }

    var count: Int {
        text.count
    }

    /// The scalar value at `offset`, or 0 past either end. No caller compares it with 0.
    func value(_ offset: Int) -> UInt32 {
        offset >= 0 && offset < text.count ? text[offset].value : 0
    }

    mutating func run() {
        while position < count {
            let start = position
            step()
            if position <= start {
                // Every step moves forward; this guard makes sure a mistake can never loop forever.
                position = start + 1
            }
        }
    }

    mutating func emit(_ kind: CodeTokenKind, _ start: Int, _ end: Int) {
        let upper = min(end, count)
        guard start < upper else {
            return
        }
        tokens.append(CodeToken(kind: kind, range: start..<upper))
    }

    private mutating func step() {
        let character = value(position)
        if isNewline(character) {
            atLineStart = true
            position += 1
            return
        }
        if isBlank(character) {
            position += 1
            return
        }
        let lineStart = atLineStart
        atLineStart = false
        if scanComment(character, lineStart: lineStart) {
            return
        }
        if grammar.isJavaScriptLike && character == ASCII.slash && regexAllowed && position >= noRegexBefore
            && scanRegex() {
            return
        }
        if scanString(character) {
            return
        }
        let leadingDot = character == ASCII.dot && isDigit(value(position + 1)) && !endsOperand(position - 1)
        if isDigit(character) || leadingDot {
            scanNumber()
            return
        }
        if isIdentifierStart(character) {
            scanWord()
            return
        }
        if lineStart && character == ASCII.hash && grammar.isCLike {
            scanDirective()
            return
        }
        scanPunctuation(character)
    }

    // MARK: Comments

    private mutating func scanComment(_ character: UInt32, lineStart: Bool) -> Bool {
        let next = value(position + 1)
        let lineComment: Bool
        switch grammar.dialect {
        case .python:
            lineComment = character == ASCII.hash
        case .sql:
            lineComment = character == ASCII.minus && next == ASCII.minus
        case .generic:
            // Untagged code may be a shell or Ruby script: "# note" is a comment, "#include" is not.
            let hashComment = character == ASCII.hash && (lineStart || isBlank(value(position - 1)))
                && (position + 1 >= count || isBlank(next) || isNewline(next))
            lineComment = hashComment || (character == ASCII.slash && next == ASCII.slash)
        default:
            lineComment = character == ASCII.slash && next == ASCII.slash
        }
        if lineComment {
            var end = position
            while end < count && !isNewline(text[end].value) {
                end += 1
            }
            emit(.comment, position, end)
            position = end
            return true
        }
        guard grammar.dialect != .python, character == ASCII.slash, next == ASCII.star else {
            return false
        }
        // Rust block comments nest; the others end at the first */.
        var end = position + 2
        var depth = 1
        while end < count {
            let here = text[end].value
            let after = value(end + 1)
            if here == ASCII.star && after == ASCII.slash {
                end += 2
                depth -= 1
                if depth == 0 {
                    break
                }
            } else if grammar.dialect == .rust && here == ASCII.slash && after == ASCII.star {
                end += 2
                depth += 1
            } else {
                end += 1
            }
        }
        emit(.comment, position, end)
        position = min(end, count)
        return true
    }

    // MARK: Strings

    /// A string that starts with a quote here, with no prefix letters.
    private mutating func scanString(_ character: UInt32) -> Bool {
        let isQuote = character == ASCII.quote || character == ASCII.apostrophe
        switch grammar.dialect {
        case .python:
            guard isQuote else {
                return false
            }
            scanPythonString(from: position, quoteAt: position)
        case .sql:
            if character == ASCII.apostrophe {
                // Standard SQL: a doubled quote stands for one quote, and a backslash is ordinary.
                finish(.string, at: endOfQuoted(quoteAt: position, escapes: false, multiline: true, doubled: true))
            } else if character == ASCII.quote || character == ASCII.backtick {
                // A quoted identifier, such as "order": plain, so a keyword inside it is not coloured.
                position = endOfQuoted(quoteAt: position, escapes: false, multiline: false, doubled: true)
            } else {
                return false
            }
        case .java:
            guard isQuote else {
                return false
            }
            if isTripleQuote(at: position) {
                finish(.string, at: endOfTripleQuoted(quoteAt: position))
            } else {
                finish(.string, at: endOfQuoted(quoteAt: position, escapes: true, multiline: false))
            }
        case .c, .cpp, .generic:
            guard isQuote else {
                return false
            }
            let continues = grammar.dialect != .generic
            finish(.string, at: endOfQuoted(quoteAt: position, escapes: true, multiline: false,
                                            continuesLines: continues))
        case .javascript, .typescript:
            if character == ASCII.backtick {
                scanTemplate(from: position)
                return true
            }
            guard isQuote else {
                return false
            }
            finish(.string, at: endOfQuoted(quoteAt: position, escapes: true, multiline: false,
                                            continuesLines: true))
        case .rust:
            if character == ASCII.quote {
                finish(.string, at: endOfQuoted(quoteAt: position, escapes: true, multiline: true))
            } else if character == ASCII.apostrophe {
                scanRustApostrophe(from: position, quoteAt: position)
            } else {
                return false
            }
        case .go:
            if character == ASCII.backtick {
                finish(.string, at: endOfQuoted(quoteAt: position, escapes: false, multiline: true))
            } else if isQuote {
                finish(.string, at: endOfQuoted(quoteAt: position, escapes: true, multiline: false))
            } else {
                return false
            }
        }
        regexAllowed = false
        return true
    }

    /// Colours from `position` to `end` and moves there.
    private mutating func finish(_ kind: CodeTokenKind, at end: Int, from start: Int? = nil) {
        emit(kind, start ?? position, end)
        position = min(end, count)
    }

    /// Just past the closing quote of the string whose opening quote is at `quoteAt`. With none, the
    /// end of its line when `multiline` is false, else the end of the code. In a one-line string a
    /// backslash before a line break continues the string on the next line when `continuesLines`
    /// (C, C++, JavaScript, Python), a CRLF counting as one break; otherwise the string ends there.
    private func endOfQuoted(quoteAt: Int, escapes: Bool, multiline: Bool, doubled: Bool = false,
                             continuesLines: Bool = false) -> Int {
        let quote = text[quoteAt].value
        var end = quoteAt + 1
        while end < count {
            let here = text[end].value
            if escapes && here == ASCII.backslash {
                let next = value(end + 1)
                if !multiline && isNewline(next) {
                    guard continuesLines else {
                        return end + 1
                    }
                    let crlf = next == ASCII.carriageReturn && value(end + 2) == ASCII.newline
                    end += crlf ? 3 : 2
                    continue
                }
                end += 2
                continue
            }
            if here == quote {
                if doubled && value(end + 1) == quote {
                    end += 2
                    continue
                }
                return end + 1
            }
            if !multiline && isNewline(here) {
                return end
            }
            end += 1
        }
        return count
    }

    private func isTripleQuote(at offset: Int) -> Bool {
        let quote = value(offset)
        return value(offset + 1) == quote && value(offset + 2) == quote
    }

    /// Just past the closing three quotes of a Python triple-quoted string or a Java text block.
    private func endOfTripleQuoted(quoteAt: Int) -> Int {
        let quote = text[quoteAt].value
        var end = quoteAt + 3
        while end < count {
            let here = text[end].value
            if here == ASCII.backslash {
                end += 2
                continue
            }
            if here == quote && value(end + 1) == quote && value(end + 2) == quote {
                return end + 3
            }
            end += 1
        }
        return count
    }

    private mutating func scanPythonString(from start: Int, quoteAt: Int) {
        if isTripleQuote(at: quoteAt) {
            finish(.string, at: endOfTripleQuoted(quoteAt: quoteAt), from: start)
        } else {
            finish(.string, at: endOfQuoted(quoteAt: quoteAt, escapes: true, multiline: false,
                                            continuesLines: true), from: start)
        }
    }

    /// A Rust character such as 'a' or '\n', or else a lifetime or loop label such as 'a, left plain.
    private mutating func scanRustApostrophe(from start: Int, quoteAt: Int) {
        let next = value(quoteAt + 1)
        let closesAfterOne = value(quoteAt + 2) == ASCII.apostrophe
        let isSimpleCharacter = next != ASCII.apostrophe && !isNewline(next) && closesAfterOne
        if next == ASCII.backslash || isSimpleCharacter {
            finish(.string, at: endOfQuoted(quoteAt: quoteAt, escapes: true, multiline: false), from: start)
            return
        }
        var end = quoteAt + 1
        while end < count && isIdentifierContinue(text[end].value) {
            end += 1
        }
        position = end
    }

    /// A Rust raw string such as r#"..."#, whose hashes or quote start at `offset`. False when no quote
    /// follows the hashes. The closing quote must be followed by as many hashes as the opening one.
    private mutating func scanRustRaw(from start: Int, at offset: Int) -> Bool {
        var hashes = 0
        var cursor = offset
        while cursor < count && text[cursor].value == ASCII.hash {
            hashes += 1
            cursor += 1
        }
        guard value(cursor) == ASCII.quote else {
            return false
        }
        var end = cursor + 1
        while end < count {
            guard text[end].value == ASCII.quote else {
                end += 1
                continue
            }
            var run = 0
            while run < hashes && value(end + 1 + run) == ASCII.hash {
                run += 1
            }
            // The hashes just read cannot start a closing quote, so the scan moves past them.
            end += 1 + run
            if run == hashes {
                finish(.string, at: end, from: start)
                return true
            }
        }
        finish(.string, at: count, from: start)
        return true
    }

    /// A C++ raw string such as R"x(...)x", whose quote is at `quoteAt`. False when the delimiter
    /// before "(" is missing, too long or holds a character C++ does not allow there.
    private mutating func scanCppRaw(from start: Int, quoteAt: Int) -> Bool {
        let delimiterStart = quoteAt + 1
        var cursor = delimiterStart
        while cursor < count && cursor - delimiterStart <= Self.rawDelimiterLimit {
            let here = text[cursor].value
            if here == ASCII.openParen {
                break
            }
            let forbidden = here == ASCII.closeParen || here == ASCII.backslash || here > 0x7E
            if forbidden || isBlank(here) || isNewline(here) {
                return false
            }
            cursor += 1
        }
        guard value(cursor) == ASCII.openParen, cursor - delimiterStart <= Self.rawDelimiterLimit else {
            return false
        }
        let length = cursor - delimiterStart
        var end = cursor + 1
        while end < count {
            if text[end].value == ASCII.closeParen && delimiter(at: delimiterStart, length: length, matches: end + 1)
                && value(end + 1 + length) == ASCII.quote {
                finish(.string, at: end + length + 2, from: start)
                return true
            }
            end += 1
        }
        finish(.string, at: count, from: start)
        return true
    }

    private func delimiter(at start: Int, length: Int, matches offset: Int) -> Bool {
        guard offset + length <= count else {
            return false
        }
        for index in 0..<length where text[start + index] != text[offset + index] {
            return false
        }
        return true
    }

    /// The text part of a JavaScript template literal from `start` (its backtick, or the "}" that
    /// closes an interpolation) up to and including the closing backtick or the next "${".
    private mutating func scanTemplate(from start: Int) {
        var end = start + 1
        while end < count {
            let here = text[end].value
            if here == ASCII.backslash {
                end += 2
                continue
            }
            if here == ASCII.backtick {
                finish(.string, at: end + 1, from: start)
                regexAllowed = false
                return
            }
            if here == ASCII.dollar && value(end + 1) == ASCII.openBrace {
                finish(.string, at: end + 2, from: start)
                interpolationDepths.append(0)
                regexAllowed = true
                return
            }
            end += 1
        }
        finish(.string, at: count, from: start)
    }

    /// A JavaScript regular expression such as /a[/]b/g. False, with the "/" left to be read as
    /// division, when it does not close on its line; then no later "/" on that line is tried. Also
    /// false for a JSX closing tag's "</" and for "/>" after "}", as in `<Foo a={x} />`.
    private mutating func scanRegex() -> Bool {
        if value(position - 1) == ASCII.less {
            return false
        }
        if value(position + 1) == ASCII.greater && previousSignificant(before: position) == ASCII.closeBrace {
            return false
        }
        var end = position + 1
        var inClass = false
        while end < count {
            let here = text[end].value
            if isNewline(here) {
                break
            }
            if here == ASCII.backslash {
                if end + 1 < count && !isNewline(text[end + 1].value) {
                    end += 2
                    continue
                }
                break
            }
            if here == ASCII.openBracket {
                inClass = true
            } else if here == ASCII.closeBracket {
                inClass = false
            } else if here == ASCII.slash && !inClass {
                end += 1
                while end < count && isASCIILetter(text[end].value) {
                    end += 1
                }
                finish(.string, at: end)
                regexAllowed = false
                return true
            }
            end += 1
        }
        noRegexBefore = end
        return false
    }

    // MARK: Numbers and words

    private mutating func scanNumber() {
        let start = position
        let hex = value(start) == ASCII.zero && (value(start + 1) | ASCII.lowerCaseBit) == ASCII.lowerX
        var end = start
        while end < count {
            let here = text[end].value
            if isAlphanumeric(here) || here == ASCII.underscore {
                end += 1
                let lower = here | ASCII.lowerCaseBit
                let exponent = hex ? lower == ASCII.lowerP : lower == ASCII.lowerE
                let sign = value(end) == ASCII.plus || value(end) == ASCII.minus
                if exponent && sign && isDigit(value(end + 1)) {
                    end += 1
                }
                continue
            }
            if here == ASCII.dot && isDigit(value(end + 1)) {
                end += 1
                continue
            }
            // C++14 and C23 digit separators, as in 1'000'000 or 0xFF'FF.
            if here == ASCII.apostrophe && grammar.isCLike && end > start && isAlphanumeric(value(end - 1))
                && isAlphanumeric(value(end + 1)) {
                end += 1
                continue
            }
            break
        }
        finish(.number, at: end)
        regexAllowed = false
    }

    private mutating func scanWord() {
        let start = position
        var end = position + 1
        while end < count && isIdentifierContinue(text[end].value) {
            end += 1
        }
        regexAllowed = false
        let next = value(end)
        if grammar.dialect == .rust && next == ASCII.hash && isIdentifierStart(value(end + 1))
            && end - start == 1 && text[start] == "r" {
            // A raw identifier such as r#match is a name, not the keyword.
            var stop = end + 1
            while stop < count && isIdentifierContinue(text[stop].value) {
                stop += 1
            }
            position = stop
            return
        }
        if scanPrefixedString(start: start, end: end, next: next) {
            return
        }
        position = end
        guard let word = asciiWord(start, end) else {
            return
        }
        if isMember(at: start) && !grammar.memberKeywords.contains(word) {
            return
        }
        let key = grammar.dialect == .sql ? word.uppercased() : word
        if grammar.keywords.contains(key) {
            emit(.keyword, start, end)
            regexAllowed = !Self.operandKeywords.contains(word)
        } else if grammar.types.contains(key) {
            emit(.type, start, end)
        }
    }

    /// A string whose prefix letters are `start..<end`, such as Python's rb'', Rust's br#""# or
    /// C++'s u8R"(...)". False when the word is not a prefix of a string here.
    private mutating func scanPrefixedString(start: Int, end: Int, next: UInt32) -> Bool {
        let opensString = next == ASCII.quote || next == ASCII.apostrophe || next == ASCII.hash
        guard end - start <= 3, opensString, let prefix = asciiWord(start, end) else {
            return false
        }
        switch grammar.dialect {
        case .python:
            guard next != ASCII.hash, Self.pythonPrefixes.contains(prefix.lowercased()) else {
                return false
            }
            scanPythonString(from: start, quoteAt: end)
            return true
        case .rust:
            if prefix == "r" || prefix == "br" || prefix == "cr" {
                return scanRustRaw(from: start, at: end)
            }
            if next == ASCII.quote && (prefix == "b" || prefix == "c") {
                finish(.string, at: endOfQuoted(quoteAt: end, escapes: true, multiline: true), from: start)
                return true
            }
            if next == ASCII.apostrophe && prefix == "b" {
                scanRustApostrophe(from: start, quoteAt: end)
                return true
            }
            return false
        case .c, .cpp:
            if next == ASCII.quote && grammar.dialect == .cpp && Self.cppRawPrefixes.contains(prefix) {
                return scanCppRaw(from: start, quoteAt: end)
            }
            guard next != ASCII.hash, Self.cPrefixes.contains(prefix) else {
                return false
            }
            finish(.string, at: endOfQuoted(quoteAt: end, escapes: true, multiline: false, continuesLines: true),
                   from: start)
            return true
        default:
            return false
        }
    }

    /// A C preprocessor directive such as #include, and the <header> after #include.
    private mutating func scanDirective() {
        let start = position
        var cursor = position + 1
        while cursor < count && isBlank(text[cursor].value) {
            cursor += 1
        }
        guard isIdentifierStart(value(cursor)) else {
            position = start + 1
            return
        }
        let nameStart = cursor
        while cursor < count && isIdentifierContinue(text[cursor].value) {
            cursor += 1
        }
        emit(.keyword, start, cursor)
        position = cursor
        let name = asciiWord(nameStart, cursor)
        guard name == "include" || name == "include_next" || name == "import" else {
            return
        }
        var pathStart = cursor
        while pathStart < count && isBlank(text[pathStart].value) {
            pathStart += 1
        }
        guard value(pathStart) == ASCII.less else {
            return
        }
        var end = pathStart + 1
        while end < count && !isNewline(text[end].value) {
            let here = text[end].value
            end += 1
            if here == ASCII.greater {
                break
            }
        }
        finish(.string, at: end, from: pathStart)
    }

    private mutating func scanPunctuation(_ character: UInt32) {
        if grammar.isJavaScriptLike {
            if character == ASCII.openBrace && !interpolationDepths.isEmpty {
                interpolationDepths[interpolationDepths.count - 1] += 1
            } else if character == ASCII.closeBrace, let depth = interpolationDepths.last {
                if depth == 0 {
                    // The "}" that closes a "${": back to the template literal's text.
                    interpolationDepths.removeLast()
                    scanTemplate(from: position)
                    return
                }
                interpolationDepths[interpolationDepths.count - 1] = depth - 1
            }
            regexAllowed = regexMayFollow(character)
        }
        position += 1
    }

    /// After ")" or "]", or the second sign of a ++ or --, a "/" divides; after other punctuation it
    /// may start a regular expression.
    private func regexMayFollow(_ character: UInt32) -> Bool {
        if character == ASCII.closeParen || character == ASCII.closeBracket {
            return false
        }
        if (character == ASCII.plus || character == ASCII.minus) && value(position - 1) == character {
            return false
        }
        return true
    }

    // MARK: Character classes

    /// Whether the word at `start` follows a single ".", as a member does: `obj.default`, `a?.type`.
    /// Two dots before it are a spread or a range, as in `...new` and `0..len`.
    private func isMember(at start: Int) -> Bool {
        value(start - 1) == ASCII.dot && value(start - 2) != ASCII.dot
    }

    /// The last scalar before `offset` that is neither a blank nor a line break, or 0 at the start.
    /// A call scans only the blanks just before one "/", so calls for different slashes never scan the
    /// same blank and their total time stays linear.
    private func previousSignificant(before offset: Int) -> UInt32 {
        var cursor = offset - 1
        while cursor >= 0 && (isBlank(text[cursor].value) || isNewline(text[cursor].value)) {
            cursor -= 1
        }
        return value(cursor)
    }

    /// Whether the scalar at `offset` ends a name, a number, a call, an index or a "." so that a "."
    /// after it is a member access or a range, as in Rust's `t.0` and `0..10`, not a number's start.
    private func endsOperand(_ offset: Int) -> Bool {
        let before = value(offset)
        return isIdentifierContinue(before) || before == ASCII.closeParen || before == ASCII.closeBracket
            || before == ASCII.dot
    }

    /// The word at `start..<end` when it is short ASCII, the only kind a word list holds.
    private func asciiWord(_ start: Int, _ end: Int) -> String? {
        guard end - start <= Self.longestWord else {
            return nil
        }
        var word = String.UnicodeScalarView()
        for index in start..<end {
            guard text[index].isASCII else {
                return nil
            }
            word.append(text[index])
        }
        return String(word)
    }

    private func isNewline(_ character: UInt32) -> Bool {
        character == ASCII.newline || character == ASCII.carriageReturn
    }

    private func isBlank(_ character: UInt32) -> Bool {
        character == ASCII.space || character == ASCII.tab || character == ASCII.verticalTab
            || character == ASCII.formFeed
    }

    private func isDigit(_ character: UInt32) -> Bool {
        character >= ASCII.zero && character <= ASCII.nine
    }

    private func isASCIILetter(_ character: UInt32) -> Bool {
        let lower = character | ASCII.lowerCaseBit
        return lower >= 0x61 && lower <= 0x7A
    }

    private func isAlphanumeric(_ character: UInt32) -> Bool {
        isASCIILetter(character) || isDigit(character)
    }

    /// Letters, "_", "$" where the language allows it, and every non-ASCII scalar, so a name in any
    /// script stays one plain word.
    private func isIdentifierStart(_ character: UInt32) -> Bool {
        isASCIILetter(character) || character == ASCII.underscore
            || (character == ASCII.dollar && grammar.allowsDollar) || character > 0x7F
    }

    private func isIdentifierContinue(_ character: UInt32) -> Bool {
        isIdentifierStart(character) || isDigit(character)
    }
}
