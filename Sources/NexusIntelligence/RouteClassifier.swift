// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// What a request's text says about the route it needs: quick (the smallest model), deep (the
/// largest that fits) or coding (a coding model). `Difficulty.classify` reads the typed question,
/// or the reviewed spoken question, through `RouteClassifier.route`.
///
/// The text only picks a local model, and decides whether the prompt names the programming
/// language. It never becomes an instruction. The weights are provisional heuristics (2026-12-30),
/// not measurements: no labelled set of questions has scored them.
///
/// Phrases match whole words in any case. Any run of characters other than letters, digits and
/// "_" counts as one space, so "trade-off" matches "trade off" and "Big-O" matches "big o".
///
/// A request longer than `readLimit` characters is read only in its first and last `readLimit / 2`
/// characters, where a question and the start of pasted code usually are, so the cost of reading a
/// request has a bound however long it is. Its length is measured whole.
///
/// **Signals**
///
/// - Code (`CodeEvidence`): a fenced block, or at least 3 points of syntax. A hint of code is exactly
///   2 points: two small marks, such as an arrow and an assignment, that requirement notes and
///   formulas also contain.
/// - Coding request: "write code", "write a function", "implement", "debug", "refactor",
///   "sql query", "this code" and the like.
/// - Behavioural framing: "a time you", "have you ever", "tell me about yourself", or a request that
///   starts "tell me about", "describe" or the like and says "you had", "your team" or the like. It
///   is a story about past work, where "debug" or "implement" names what was done rather than asks
///   for it.
/// - Coding task, 2 points each: a problem statement ("given an array", "return the indices",
///   "find the longest", "design a data structure", "what's the output", a line starting "Input:" or
///   "Example 1:"), or a request that starts with a verb such as "reverse", "merge" or "detect" and
///   names a data structure.
/// - Deep task, 2 points each: a design request ("design a", "how would you design", or "design" as
///   the first word unless "pattern" or "principle" follows, all together one task), and each
///   reasoning request ("prove", "derive", "tradeoffs", "pros and cons", "compare and contrast", "how
///   would you scale").
/// - Coding topic: complexity ("time complexity", "O(n log n)"), techniques ("algorithm", "dynamic
///   programming", "binary search"), languages ("in Python", "C++") and a hint of code, 2 points
///   each; data structures ("linked list", "hash map"), 1 point each and 2 at most.
/// - Deep topic: "system design", "architecture", "distributed system", "scalability", 2 points
///   each; infrastructure terms ("load balancer", "sharding", "throughput"), 1 point each.
/// - Length: more than 400 characters adds 2 deep topic points.
/// - Short definitional question: one line and one sentence of at most 12 words, starting "what is",
///   "what are", "what does", "define", "meaning of" and the like.
///
/// **The rule, in order**
///
/// 1. The Algorithms interview mode takes the coding route.
/// 2. Code takes the coding route.
/// 3. Behavioural framing counts no phrase: deep in a deep mode or when long, otherwise quick.
/// 4. A coding request takes the coding route.
/// 5. Tasks decide before topics, since what is asked outweighs what it is about: with any task
///    points, coding wins with at least as many as deep (a tie goes to coding, as in the earlier
///    keyword order), otherwise deep.
/// 6. Topic points decide next. In a short definitional question topics score 0: they name what is
///    being defined, which the smallest model can answer. A deep mode (research, system design, AI
///    and machine learning, MLOps) then adds 2 deep points. Coding wins with at least 2 points and no
///    fewer than deep. Otherwise deep wins with at least 2 points. Otherwise the route is quick. So
///    a deep mode's question is deep unless its coding points at least match its deep topic and
///    mode points together.
///
/// So a hint of code alone takes the coding route, but a design or reasoning task outweighs it: "QPS =
/// 10k" and "client -> cache" in a design question do not make it a coding question.
enum RouteClassifier {
    /// The interview modes whose questions take the deep route unless coding scores more.
    static let deepModes: Set<InterviewMode> = [.research, .systemDesign, .machineLearning, .mlops]
    /// The deep topic points a deep mode adds.
    static let modePoints = 2
    /// A request longer than this, in characters, adds `lengthPoints` deep topic points.
    static let longRequest = 400
    static let lengthPoints = 2
    /// The topic points a route needs.
    static let threshold = 2
    /// The most words a short definitional question has.
    static let definitionalWords = 12
    /// The most points data-structure names add.
    static let dataStructureCap = 2
    /// The most characters read for phrases and code: the first and last half of this.
    static let readLimit = 8_000

    /// The route for `text` in `mode`.
    static func route(for text: String, mode: InterviewMode) -> Difficulty {
        if mode == .algorithms {
            return .coding
        }
        return route(signals(in: text), mode: mode)
    }

    /// The rule above, applied to signals already read.
    static func route(_ signals: RouteSignals, mode: InterviewMode) -> Difficulty {
        if mode == .algorithms || signals.hasCode {
            return .coding
        }
        let deepMode = deepModes.contains(mode)
        if signals.behavioural {
            return deepMode || signals.long ? .deep : .quick
        }
        if signals.codingRequest {
            return .coding
        }
        if signals.codingTask > 0 || signals.deepTask > 0 {
            return signals.codingTask >= signals.deepTask ? .coding : .deep
        }
        let coding = signals.countedCodingTopic
        let deep = signals.countedDeepTopic + (deepMode ? modePoints : 0)
        if coding >= threshold && coding >= deep {
            return .coding
        }
        if deep >= threshold {
            return .deep
        }
        return .quick
    }

    /// Every signal in `text`.
    static func signals(in text: String) -> RouteSignals {
        let read = excerpt(of: text)
        let lowered = read.lowercased()
        let words = RouteWords(read)
        let dataStructures = words.count(dataStructurePhrases)
        let languages = words.count(languagePhrases) + rawLanguageMarks.filter { lowered.contains($0) }.count
        let complexity = words.count(complexityPhrases) + (matches(complexityNotation, in: read) ? 1 : 0)
        let code = CodeEvidence.strength(of: read)
        let codeHint = code == .hint ? 1 : 0
        let codingTopic = 2 * (words.count(techniquePhrases) + complexity + languages + codeHint)
            + min(dataStructures, dataStructureCap)
        let problemMarks = matches(problemMarker, in: read) ? 1 : 0
        let startsWithVerb = problemVerbs.contains { words.start(with: $0) }
        let verbProblem = startsWithVerb && dataStructures > 0 ? 1 : 0
        let codingTask = 2 * (words.count(problemPhrases) + problemMarks + verbProblem)
        let design = startsADesignRequest(words) || words.count(designPhrases) > 0 ? 1 : 0
        let deepTask = 2 * (design + words.count(reasoningPhrases))
        let deepTopic = 2 * words.count(deepTopicPhrases) + words.count(infrastructurePhrases)
        return RouteSignals(
            hasCode: code == .code,
            codeHint: code == .hint,
            codingRequest: words.count(codingRequestPhrases) > 0,
            behavioural: isBehavioural(words),
            definitional: isDefinitional(read, words: words),
            codingTask: codingTask,
            deepTask: deepTask,
            codingTopic: codingTopic,
            deepTopic: deepTopic,
            long: text.lowercased().count > longRequest
        )
    }

    // MARK: Matching

    /// `text` itself when it has at most `readLimit` characters, otherwise its first and last
    /// `readLimit / 2` characters on separate lines.
    static func excerpt(of text: String) -> String {
        // Counting stops at the limit, so a long text is not counted whole.
        guard let limit = text.index(text.startIndex, offsetBy: readLimit, limitedBy: text.endIndex),
              limit != text.endIndex else {
            return text
        }
        let half = readLimit / 2
        return String(text.prefix(half)) + "\n" + String(text.suffix(half))
    }

    private static func matches(_ regex: NSRegularExpression, in text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Whether "design" is the first word, as in "Design a rate limiter", and not "Design patterns".
    private static func startsADesignRequest(_ words: RouteWords) -> Bool {
        guard words.start(with: "design") else {
            return false
        }
        return !notDesignRequests.contains { words.start(with: "design " + $0) }
    }

    private static func isBehavioural(_ words: RouteWords) -> Bool {
        if words.count(storyPhrases) > 0 {
            return true
        }
        let opensAStory = storyOpeners.contains { words.start(with: $0) }
        return opensAStory && words.count(pastWorkPhrases) > 0
    }

    private static func isDefinitional(_ text: String, words: RouteWords) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard definitionalOpeners.contains(where: { words.start(with: $0) }),
              !trimmed.contains(where: \.isNewline),
              trimmed.split(whereSeparator: \.isWhitespace).count <= definitionalWords else {
            return false
        }
        // One sentence: no ending mark before the last one.
        let body = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "?!. "))
        return !body.contains("?") && !body.contains("!") && !body.contains(". ")
    }

    // MARK: Phrases (lowercase words separated by single spaces)

    static let codingRequestPhrases = [
        "write code", "write the code", "write some code", "write a function", "write a method",
        "write a program", "write a script", "write a class", "write a query", "write an sql query",
        "write a test", "write tests", "write unit tests", "write an algorithm", "implement", "debug",
        "refactor", "sql query", "fix this code", "fix my code", "fix the code", "fix this bug",
        "fix the bug", "review my code", "review this code", "code review", "code it up", "this code",
        "my code", "the following code", "this function", "this snippet", "this query",
    ]

    /// A story's own words. "A time" needs "you" or "your" after it, so "a time complexity" is none.
    static let storyPhrases = [
        "tell me about yourself", "describe a situation", "a time when you", "a time when your",
        "a time where you", "a time you", "a time your", "have you ever", "walk me through your resume",
        "why do you want", "where do you see yourself", "your greatest strength", "your greatest weakness",
        "your biggest weakness",
    ]

    static let storyOpeners = ["tell me about", "describe", "talk about", "share"]

    static let pastWorkPhrases = [
        "you had", "you did", "you were", "you faced", "you handled", "you led", "you worked", "you made",
        "you learned", "you solved", "you fixed", "you built", "you ve", "you have had", "your team",
        "your project", "your role", "your experience", "your career",
    ]

    static let definitionalOpeners = [
        "what is", "what s", "whats", "what are", "what does", "what do", "what was", "define",
        "definition of", "meaning of", "explain what", "who invented", "who created",
    ]

    static let problemPhrases = [
        "given an array", "given a string", "given a list", "given an integer", "given integers",
        "given a binary tree", "given a tree", "given a graph", "given a linked list", "given a matrix",
        "given a sorted", "given two strings", "given two arrays", "given two lists", "given two integers",
        "given two sorted", "given n", "return the index", "return the indices", "return the length",
        "return the number", "return the sum", "return the maximum", "return the minimum", "return true",
        "return false", "return all", "find the longest", "find the shortest", "find the maximum",
        "find the minimum", "find the kth", "find the number of", "find all pairs", "find duplicates",
        "count the number of", "most efficient way", "optimal solution", "brute force solution",
        "brute force approach", "leetcode", "two sum", "dry run", "find the median", "find the missing",
        "find the first", "find the smallest", "find the largest", "find the duplicate",
        // Coding problems phrased as design: with the design task they tie, and a tie goes to coding.
        "design an algorithm", "design an efficient algorithm", "design a data structure", "design a class",
        // Questions about what code prints.
        "what is the output", "what s the output", "what will this print", "what does this print",
        "what does this output", "what will be printed", "what is printed",
    ]

    /// Verbs that start a problem statement when the request also names a data structure.
    static let problemVerbs = [
        "reverse", "merge", "sort", "find", "count", "convert", "rotate", "remove", "flatten", "serialize",
        "invert", "traverse", "search", "detect", "check if", "check whether", "determine if",
        "determine whether", "compute", "calculate", "partition", "insert", "delete",
    ]

    static let complexityPhrases = ["time complexity", "space complexity", "big o", "asymptotic"]

    static let techniquePhrases = [
        "algorithm", "algorithms", "algorithmic", "dynamic programming", "recursion", "recursive",
        "backtracking", "memoization", "memoisation", "divide and conquer", "sliding window", "two pointers",
        "two pointer", "binary search", "breadth first search", "depth first search", "bfs", "dfs",
        "dijkstra", "topological sort", "union find", "bit manipulation", "quicksort", "quick sort",
        "merge sort", "mergesort", "heapsort", "heap sort", "bubble sort", "insertion sort",
        "detect a cycle", "cycle detection", "overlapping intervals", "merge intervals", "shortest path",
        "minimum spanning tree", "longest common subsequence", "knapsack", "lowest common ancestor",
        "kth largest", "top k",
    ]

    static let dataStructurePhrases = [
        "array", "arrays", "linked list", "linked lists", "hash map", "hashmap", "hash table", "hash set",
        "binary tree", "binary search tree", "bst", "trie", "heap", "min heap", "max heap", "priority queue",
        "deque", "subarray", "subsequence", "substring", "palindrome", "anagram", "adjacency list",
        "doubly linked list", "directed graph", "undirected graph", "weighted graph",
    ]

    static let languagePhrases = [
        "in python", "in java", "in javascript", "in typescript", "in golang", "in rust", "in swift",
        "in kotlin", "in ruby", "in php", "in scala", "in haskell", "using python", "using java",
        "using javascript",
    ]

    /// Language names that `RouteWords` would cut short ("c++" to "c"), matched in the lowered text.
    static let rawLanguageMarks = ["c++", "c#"]

    /// A design request. However many occur, they are one task.
    static let designPhrases = [
        "design a", "design an", "design the", "design our", "design your", "how would you design",
        "how do you design", "how to design", "how would you architect", "architect a", "architect an",
        "redesign",
    ]

    /// Words after a first "design" that name a topic rather than ask for a design.
    static let notDesignRequests = ["pattern", "patterns", "principle", "principles"]

    static let reasoningPhrases = [
        "prove", "derive", "tradeoff", "tradeoffs", "trade off", "trade offs", "pros and cons",
        "compare and contrast", "how would you scale", "how do you scale", "how to scale",
    ]

    static let deepTopicPhrases = [
        "system design", "architecture", "architectures", "distributed system", "distributed systems",
        "scalability", "scalable",
    ]

    static let infrastructurePhrases = [
        "load balancer", "load balancers", "load balancing", "sharding", "shard", "shards", "replication",
        "replica", "replicas", "partitioning", "consistent hashing", "eventual consistency",
        "strong consistency", "cap theorem", "high availability", "fault tolerance", "fault tolerant",
        "failover", "throughput", "latency", "microservice", "microservices", "message queue",
        "message broker", "kafka", "cdn", "rate limiter", "rate limiting", "url shortener",
        "cache invalidation", "caching layer", "million users", "millions of users", "requests per second",
        "qps", "horizontal scaling", "vertical scaling", "bottleneck", "single point of failure", "consensus",
        "event driven", "pub sub", "data pipeline", "database schema",
    ]

    /// Asymptotic notation such as "O(n)", "O(n log n)", "Θ(n^2)" or "O(1)".
    static let complexityNotation = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9_])[OoΘΩ]\(\s*[0-9A-Za-z^*+ ²!/.]{1,20}\)"#)

    /// A problem statement's own lines: "Input:", "Output:", "Example 1:", "Constraints:".
    static let problemMarker = try! NSRegularExpression(
        pattern: #"(?im)^[ \t]*(?:input|output|example[ \t]*\d{0,3}|constraints)[ \t]*:"#)

    /// The phrases that may occur anywhere in a request. The openers and verbs above count only
    /// as a request's first words (`RouteWords.start(with:)`).
    static let phrases: [String] = codingRequestPhrases + storyPhrases + pastWorkPhrases + problemPhrases
        + complexityPhrases + techniquePhrases + dataStructurePhrases + languagePhrases + designPhrases
        + reasoningPhrases + deepTopicPhrases + infrastructurePhrases

    /// `phrases` with their words, by their first word.
    static let phrasesByFirstWord: [String: [RouteWords.Phrase]] = {
        var index: [String: [RouteWords.Phrase]] = [:]
        for text in Set(phrases) {
            let phrase = RouteWords.Phrase(text)
            index[phrase.words[0], default: []].append(phrase)
        }
        return index
    }()
}

/// A request's whole words, lowercased, and the phrases of `RouteClassifier.phrases` among them.
///
/// A word is a run of letters, digits and "_". The text is read once: at each word, only the
/// phrases that start with that word are compared, so the cost grows with the text's length and
/// not with the number of phrases times the length.
struct RouteWords {
    /// A phrase and its words.
    struct Phrase {
        let text: String
        let words: [String]

        init(_ text: String) {
            self.text = text
            words = text.split(separator: " ").map(String.init)
        }
    }

    /// The words in order.
    let all: [String]
    /// The phrases found, each as its words joined by single spaces.
    let found: Set<String>

    init(_ text: String) {
        var all: [String] = []
        var word = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber || character == "_" {
                word.append(character)
            } else if !word.isEmpty {
                all.append(word)
                word = ""
            }
        }
        if !word.isEmpty {
            all.append(word)
        }
        var found = Set<String>()
        for start in all.indices {
            for phrase in RouteClassifier.phrasesByFirstWord[all[start]] ?? []
            where Self.has(phrase.words, in: all, at: start) {
                found.insert(phrase.text)
            }
        }
        self.all = all
        self.found = found
    }

    /// Whether `phrase` occurs in `all` from `start`.
    private static func has(_ phrase: [String], in all: [String], at start: Int) -> Bool {
        guard start + phrase.count <= all.count else {
            return false
        }
        for offset in phrase.indices where all[start + offset] != phrase[offset] {
            return false
        }
        return true
    }

    /// How many of `phrases` occur. Each must be in `RouteClassifier.phrases`.
    func count(_ phrases: [String]) -> Int {
        phrases.filter { found.contains($0) }.count
    }

    /// Whether the words start with `phrase`, which is lowercase words separated by single spaces.
    func start(with phrase: String) -> Bool {
        Self.has(Phrase(phrase).words, in: all, at: 0)
    }
}

/// The signals `RouteClassifier` reads from a request's text.
struct RouteSignals: Equatable {
    var hasCode = false
    /// A hint of code: already counted in `codingTopic`.
    var codeHint = false
    var codingRequest = false
    var behavioural = false
    var definitional = false
    var codingTask = 0
    var deepTask = 0
    var codingTopic = 0
    var deepTopic = 0
    var long = false

    /// The coding topic points that count: none in a short definitional question.
    var countedCodingTopic: Int {
        definitional ? 0 : codingTopic
    }

    /// The deep topic points that count: none in a short definitional question, and length.
    var countedDeepTopic: Int {
        (definitional ? 0 : deepTopic) + (long ? RouteClassifier.lengthPoints : 0)
    }
}

/// Whether a request's text contains code.
///
/// Code is a fenced block (a line that starts with ``` or ~~~), or at least `threshold` (3) points of
/// syntax. A function, method or class definition and a complete SQL statement score 3 each, so
/// either alone is code. Each of these families scores 1: a control line (`if (…) {`, `for x in y:`)
/// or a comprehension (`[x for x in y]`), a line ending in `;` or `{` or holding only closing
/// brackets, a declaration or assignment, an
/// import, a code operator (`==`, `!=`, `&&`, `||`, `=>`, `->`, `++`, `::`, `+=`, `-=`, `<=`, `>=`), a
/// call (`nums.sort()`, `print(`, `snake_case(`, `camelCase(`), a line comment (`//`, `/*`), and two or
/// more consecutive indented lines (4 spaces or a tab). Each family counts once, so prose that
/// mentions one operator, such as "== versus ===", is not code. Exactly `hintThreshold` (2) points
/// is only a hint of code (see `RouteClassifier`).
enum CodeEvidence {
    struct Family {
        let name: String
        let points: Int
        let pattern: NSRegularExpression
    }

    /// The points that make code.
    static let threshold = 3
    /// The points of a hint of code, short of `threshold`.
    static let hintThreshold = 2
    /// The points of an indented block.
    static let indentationPoints = 1

    /// How much code `text` shows.
    enum Strength: Equatable {
        case none, hint, code
    }

    static func strength(of text: String) -> Strength {
        if isFenced(text) {
            return .code
        }
        let found = points(in: text)
        if found >= threshold {
            return .code
        }
        return found >= hintThreshold ? .hint : .none
    }

    /// The syntax points in `text`: each family found once, and an indented block.
    static func points(in text: String) -> Int {
        let found = families(in: text).reduce(0) { $0 + $1.points }
        return found + (hasIndentedBlock(text) ? indentationPoints : 0)
    }

    /// The families found in `text`.
    static func families(in text: String) -> [Family] {
        let range = NSRange(text.startIndex..., in: text)
        return families.filter { $0.pattern.firstMatch(in: text, range: range) != nil }
    }

    static func isFenced(_ text: String) -> Bool {
        text.split(whereSeparator: \.isNewline).contains { line in
            let start = line.drop { $0 == " " || $0 == "\t" }
            return start.hasPrefix("```") || start.hasPrefix("~~~")
        }
    }

    /// Two or more consecutive lines that start with 4 spaces or a tab and hold more than spacing.
    static func hasIndentedBlock(_ text: String) -> Bool {
        var run = 0
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let indented = line.hasPrefix("    ") || line.hasPrefix("\t")
            let blank = line.allSatisfy { $0 == " " || $0 == "\t" }
            run = indented && !blank ? run + 1 : 0
            if run >= 2 {
                return true
            }
        }
        return false
    }

    // Patterns are compiled with `^` and `$` matching at line breaks.
    static let families: [Family] = [
        family("definition", points: 3, [
            #"^[ \t]*(?:export[ \t]+)?(?:async[ \t]+)?(?:def|func|fn|function|fun|sub)[ \t]+"#
                + #"[A-Za-z_]\w*[ \t]*[(<]"#,
            #"\bdef[ \t]+[A-Za-z_]\w*\([^()\n]{0,200}\)[ \t]*(?:->[^:\n]{0,80})?:"#,
            #"\b(?:func|fn)[ \t]+[A-Za-z_]\w*[ \t]*\("#,
            #"^[ \t]*(?:export[ \t]+|public[ \t]+|final[ \t]+|abstract[ \t]+)*"#
                + #"(?:class|struct|interface|enum|trait)[ \t]+[A-Z]\w*[ \t]*(?:[:({<]|extends\b|implements\b)"#,
            #"\b(?:public|private|protected|static|void|int|bool|boolean|char|double|float|long|String|string)"#
                + #"[ \t]+[A-Za-z_]\w*[ \t]*\([^()\n]{0,200}\)[ \t]*(?:\{|throws\b|->)"#,
        ]),
        family("sql", points: 3, [
            #"\bSELECT\b[^;\n]{1,400}?\bFROM[ \t]+\w"#,
            #"(?i:\bselect[ \t]+(?:distinct[ \t]+)?(?:\*|[\w.]+(?:[ \t]*,[ \t]*[\w.]+)+)[ \t]+from[ \t]+\w)"#,
            #"\b(?:INSERT[ \t]+INTO|CREATE[ \t]+(?:TABLE|INDEX|VIEW)|DELETE[ \t]+FROM|ALTER[ \t]+TABLE)\b"#,
            #"\bUPDATE[ \t]+\w+[ \t]+SET\b"#,
        ]),
        family("control", points: 1, [
            #"\b(?:if|for|while|switch|catch)[ \t]*\([^\n]{0,200}\)[ \t]*\{"#,
            #"^[ \t]*(?:(?:for[ \t]+\w+(?:[ \t]*,[ \t]*\w+)*[ \t]+in|while|if|elif|except)[ \t]+\S[^\n]{0,200}"#
                + #"|else|try|finally)[ \t]*:[ \t]*$"#,
            #"\bfor[ \t]+\w+[ \t]+in[ \t]+[\w.\[\]()]{1,80}[ \t]*:"#,
            // A comprehension: "[i * i for i in range(3)]".
            #"\[[^\[\]\n]{1,80}[ \t]for[ \t]+\w+[ \t]+in[ \t]+[^\[\]\n]{1,80}\]"#,
        ]),
        family("line end", points: 1, [
            #"(?:[;{]|^[ \t]*[})\]]+[;,)]*)[ \t]*$"#,
        ]),
        family("declaration", points: 1, [
            #"\b(?:let|var|const|val|auto)[ \t]+[A-Za-z_]\w*[ \t]*(?::[ \t]*[\w<>\[\]?.]{1,40}[ \t]*)?=(?!=)"#,
            #"^[ \t]*[A-Za-z_][\w.\[\]]{0,60}[ \t]*(?:\+=|-=|\*=|/=|:=|=(?!=))[ \t]*\S"#,
        ]),
        family("import", points: 1, [
            #"^[ \t]*(?:import[ \t]+[\w.{}*]|from[ \t]+[\w.]+[ \t]+import[ \t]|#include[ \t]*[<"]"#
                + #"|using[ \t]+(?:namespace[ \t]+)?[\w.]+;|package[ \t]+[\w.]+;?[ \t]*$|use[ \t]+[\w:]+;)"#,
        ]),
        family("operator", points: 1, [
            #"==|!=|&&|\|\||=>|->|\+\+|::|\+=|-=|<=|>="#,
        ]),
        family("call", points: 1, [
            #"\b[A-Za-z_]\w*\.[A-Za-z_]\w*\([^()\n]{0,120}\)"#,
            #"\b(?:print|println|printf|len|range|malloc|sizeof|strlen|isinstance|enumerate|sorted|append"#
                + #"|push_back)\("#,
            #"\b[a-z][a-z0-9]*(?:_[a-z0-9]+)+\("#,
            #"\b[a-z]+[A-Z][A-Za-z0-9]*\("#,
        ]),
        family("comment", points: 1, [
            #"^[ \t]*(?://|/\*)"#,
        ]),
    ]

    private static func family(_ name: String, points: Int, _ patterns: [String]) -> Family {
        let joined = patterns.map { "(?:" + $0 + ")" }.joined(separator: "|")
        let pattern = try! NSRegularExpression(pattern: joined, options: [.anchorsMatchLines])
        return Family(name: name, points: points, pattern: pattern)
    }
}
