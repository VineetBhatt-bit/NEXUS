// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Why `SpokenQuestionDetector` took a line for a question. The cases are listed in the order the
/// detector tries them.
enum SpokenQuestionCue: String, Equatable, Sendable {
    /// "?", "？" or "؟" that ends a word.
    case questionMark
    /// A Hindi request to tell, explain, write or give: बताइए, समझाओ, लिखिए, दीजिए, "batao", "samjhao".
    case hindiRequest
    /// A Hindi or Hinglish question word anywhere in its sentence, outside a reported clause:
    /// "यह धीमा क्यों है", "aap kya karte ho".
    case hindiQuestionWord
    /// A tag after a statement: "…, right", "…, isn't it", "… isn't it", "… na", "… है ना".
    case questionTag
    /// An English interview prompt: "Explain…", "Walk me through…", "Tell me about…", "Design a…".
    case interviewPrompt
    /// An English question word that opens a clause: "How…", "What's…", "Where is…".
    case questionWord
    /// An auxiliary verb before its subject: "Is it…", "Can you…", "Don't you…".
    case auxiliaryFirst
}

/// A rough, pure test for speech that asks something (CAP-8). It reads only the words of one
/// transcript line, so it never sees intonation: a question asked by tone alone ("You used Kafka")
/// is missed in any language. Fillers such as "so", "okay" or "अच्छा" are skipped at the start of a
/// clause. A clause ends at ", ; : ." before a space, and at "! ? । ॥ — – …" or a line break; a
/// sentence ends at ". ! ? । ॥" or a line break, and a Hindi reported clause ends with its sentence.
/// Every check is one forward pass, so the time is linear in the length of the line.
///
/// Known limits: a polite Hindi request without a listed word ("आप इसे समझा सकते हैं") is missed;
/// an exclamation such as "कितना अच्छा है" reads as a question; a romanised reported clause is
/// only recognised after a listed verb ("bataya ki…"), because "ki" also means "of" in romanised Hindi;
/// a question word after another speaker's reporting verb ("woh dekhta hai kaise…") still reads as a
/// question; and after "now", "then", "next", "also", "well" or "right" in the same clause an auxiliary
/// before "the", "a" or another determiner reads as a statement ("Now is the time…"), so "Now is the
/// array sorted" without a comma is missed. A tag needs a statement before it: "Yes, correct" is an
/// acknowledgement.
enum SpokenQuestionDetector {
    /// The first cue found in `text`, or nil when it reads as a statement.
    static func cue(in text: String) -> SpokenQuestionCue? {
        let normalized = normalize(text)
        if hasQuestionMark(normalized) {
            return .questionMark
        }
        let sentences = sentences(of: normalized)
        let clauses = sentences.flatMap { $0 }
        let words = clauses.flatMap { $0 }
        if hasHindiRequest(words) {
            return .hindiRequest
        }
        if sentences.contains(where: { hasHindiQuestionWord($0.flatMap { $0 }) }) {
            return .hindiQuestionWord
        }
        if hasQuestionTag(clauses) {
            return .questionTag
        }
        return englishCue(clauses)
    }

    // MARK: - Text

    /// Lowercased, with typographic apostrophes made plain so "don’t" matches "don't".
    static func normalize(_ text: String) -> String {
        String(text.lowercased().map { apostrophes.contains($0) ? "'" : $0 })
    }

    private static let apostrophes: Set<Character> = ["\u{2019}", "\u{2018}", "\u{02BC}", "`"]
    private static let questionMarks: Set<Character> = ["?", "\u{FF1F}", "\u{061F}"]

    /// A question mark that is not followed straight away by a letter or a digit.
    static func hasQuestionMark(_ text: String) -> Bool {
        let characters = Array(text)
        for (index, character) in characters.enumerated() where questionMarks.contains(character) {
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if let next, next.isLetter || next.isNumber {
                continue
            }
            return true
        }
        return false
    }

    /// The clauses of `text`, each as its words without surrounding punctuation. Empty clauses are
    /// left out.
    static func clauses(of text: String) -> [[String]] {
        sentences(of: text).flatMap { $0 }
    }

    /// The sentences of `text`, each as its clauses. A sentence ends where a clause ends at ". ! ? । ॥"
    /// or a line break, not at a comma, a dash or an ellipsis. Empty clauses and sentences are left out.
    static func sentences(of text: String) -> [[[String]]] {
        let characters = Array(text)
        var sentences: [[[String]]] = []
        var clauses: [[String]] = []
        var current = ""
        for index in characters.indices {
            guard endsClause(at: index, in: characters) else {
                current.append(characters[index])
                continue
            }
            clauses.append(words(in: current))
            current = ""
            if endSentence.contains(characters[index]) {
                sentences.append(clauses)
                clauses = []
            }
        }
        clauses.append(words(in: current))
        sentences.append(clauses)
        return sentences.map { $0.filter { !$0.isEmpty } }.filter { !$0.isEmpty }
    }

    private static let alwaysEndClause: Set<Character> = [
        "!", "?", "\u{FF1F}", "\u{061F}", "\u{0964}", "\u{0965}", "\u{2014}", "\u{2013}", "\u{2026}", "\n"
    ]
    private static let endClauseBeforeSpace: Set<Character> = [",", ";", ":", "."]
    private static let endSentence: Set<Character> = [
        "!", "?", "\u{FF1F}", "\u{061F}", "\u{0964}", "\u{0965}", "\n", "."
    ]
    private static let wordEdges = CharacterSet.punctuationCharacters.union(.symbols).union(.whitespacesAndNewlines)

    private static func endsClause(at index: Int, in characters: [Character]) -> Bool {
        let character = characters[index]
        if alwaysEndClause.contains(character) {
            return true
        }
        let next = index + 1 < characters.count ? characters[index + 1] : nil
        let spaceAfter = next.map(\.isWhitespace) ?? true
        if endClauseBeforeSpace.contains(character) {
            return spaceAfter
        }
        if character == "-" && index > 0 {
            return characters[index - 1].isWhitespace && spaceAfter
        }
        return false
    }

    private static func words(in clause: String) -> [String] {
        clause.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: wordEdges) }
            .filter { !$0.isEmpty }
    }

    /// `words` without the fillers that open it: "okay so now explain it" becomes "explain it".
    static func droppingFillers(_ words: [String]) -> ArraySlice<String> {
        var rest = words[...]
        while let first = rest.first {
            if let second = rest.dropFirst().first, fillerPairs.contains([first, second]) {
                rest = rest.dropFirst(2)
            } else if fillers.contains(first) {
                rest = rest.dropFirst()
            } else {
                break
            }
        }
        return rest
    }

    // MARK: - Hindi and Hinglish

    /// A request counts anywhere, except "ध्यान दीजिए" ("pay attention").
    static func hasHindiRequest(_ words: [String]) -> Bool {
        for (index, word) in words.enumerated() where hindiRequests.contains(word) {
            if index > 0 && attentionWords.contains(words[index - 1]) {
                continue
            }
            return true
        }
        return false
    }

    /// A question word counts anywhere in its sentence, because Hindi puts it before the verb ("यह धीमा
    /// क्यों है"), unless it sits in a reported clause ("मुझे नहीं पता कि यह कैसे काम करता है", "main
    /// dekhta hoon kaise…") or means "because" ("क्यों कि"). A sentence that opens with क्या or "kya" is
    /// a yes/no question whatever follows. `words` are the words of one sentence: a reported clause ends
    /// with it. One forward pass: a clause once reported stays reported to the end of the sentence.
    static func hasHindiQuestionWord(_ words: [String]) -> Bool {
        if let opening = droppingFillers(words).first, yesNoMarkers.contains(opening) {
            return true
        }
        if hasDontKnowPhrase(words) {
            return false
        }
        var reported = false
        for (index, word) in words.enumerated() {
            if !reported && opensReportedClause(at: index, in: words) {
                reported = true
            }
            guard !reported, hindiQuestionWords.contains(word) else {
                continue
            }
            let next = index + 1 < words.count ? words[index + 1] : nil
            if becauseWords.contains(word), let next, next == "कि" || next == "ki" {
                continue
            }
            return true
        }
        return false
    }

    private static func hasDontKnowPhrase(_ words: [String]) -> Bool {
        zip(words, words.dropFirst()).contains { pair in
            dontKnowPhrases.contains([pair.0, pair.1])
        }
    }

    /// Whether the word at `index` opens a reported clause: Devanagari कि (distinct from की, "of");
    /// romanised "ki" just after a reporting verb ("maine bataya ki…", "pata hai ki…"); or a first-person
    /// reporting or knowing verb ("main bataunga…", "main dekhta hoon…", "samajh gaya…").
    private static func opensReportedClause(at index: Int, in words: [String]) -> Bool {
        let word = words[index]
        let next = index + 1 < words.count ? words[index + 1] : nil
        if word == "कि" || firstPersonFutureVerbs.contains(word) {
            return true
        }
        if word == "ki" {
            return words[max(0, index - 2)..<index].contains(where: { reportingVerbs.contains($0) })
        }
        guard let next else {
            return false
        }
        if presentReportingVerbs.contains(word) {
            return firstPersonPresent.contains(next)
        }
        return understandWords.contains(word) && understoodEndings.contains(next)
    }

    // MARK: - Tags

    /// "…, right", "…, is it", "…, na" after a statement, or a tag the speaker ran on without a
    /// comma: "… isn't it", "… na", "… है ना". A separate tag needs a clause before it that holds more
    /// than fillers and acknowledgements, so "Yes, correct" and "Okay, right" are statements.
    static func hasQuestionTag(_ clauses: [[String]]) -> Bool {
        guard let last = clauses.last else {
            return false
        }
        if clauses.count > 1 && isSeparateTag(last) && clauses.dropLast().contains(where: isStatement) {
            return true
        }
        if last.count >= 3 {
            let pair = Array(last.suffix(2))
            let subjects = personal.union(demonstratives)
            if negativeAuxiliaries.contains(pair[0]) && subjects.contains(pair[1]) {
                return true
            }
            if endingTagPairs.contains(pair) {
                return true
            }
        }
        if last.count >= 2, let final = last.last, endingTagWords.contains(final) {
            return true
        }
        return false
    }

    /// Whether `clause` says something beyond fillers and acknowledgements such as "yes" or "exactly".
    private static func isStatement(_ clause: [String]) -> Bool {
        droppingFillers(clause).contains { !acknowledgements.contains($0) }
    }

    private static func isSeparateTag(_ clause: [String]) -> Bool {
        if separateTags.contains(clause) {
            return true
        }
        guard clause.count == 2 else {
            return false
        }
        let subjects = personal.union(demonstratives)
        return auxiliaries.contains(clause[0]) && subjects.contains(clause[1])
    }

    // MARK: - English

    /// Prompts and auxiliary or question-word openings, clause by clause. A task verb ("Design a…",
    /// "Implement…") counts in the first clause, or after a clause that sets a scenario ("Given an
    /// array, find…"), so narration such as "First, implement the trie" stays a statement. After a
    /// scenario a question word also counts as in a first clause: "Suppose it is full, what happens".
    /// A prompt verb ("Explain…", "Tell me…") counts in any clause except a later one that a connective
    /// such as "and" or "then" ties to the speaker's own sentence: "We'll code it up, then explain the
    /// result". After a filler such as "now" in the same clause, an auxiliary needs a pronoun subject,
    /// since "Now is the time…" is a statement.
    static func englishCue(_ clauses: [[String]]) -> SpokenQuestionCue? {
        var isFirst = true
        var afterScenario = false
        for clause in clauses {
            let words = Array(droppingFillers(clause))
            guard !words.isEmpty else {
                continue
            }
            let dropped = clause.prefix(clause.count - words.count)
            let continuesSentence = dropped.contains(where: connectives.contains)
            let prompts = isFirst || afterScenario || !continuesSentence
            if prompts && promptOpenings.contains(where: { words.starts(with: $0) }) {
                return .interviewPrompt
            }
            if (isFirst || afterScenario) && opensWithTask(words) {
                return .interviewPrompt
            }
            if opensWithQuestionWord(words, isFirst: isFirst || afterScenario) {
                return .questionWord
            }
            let opensStatement = dropped.contains(where: statementOpeners.contains)
            if opensWithAuxiliary(words, isFirst: isFirst && !opensStatement) {
                return .auxiliaryFirst
            }
            if scenarioOpenings.contains(words[0]) || words.starts(with: ["for", "example"])
                || words.starts(with: ["for", "instance"]) {
                afterScenario = true
            }
            isFirst = false
        }
        return nil
    }

    private static func opensWithTask(_ words: [String]) -> Bool {
        guard words.count >= 2 else {
            return false
        }
        if tasksTakingAnyObject.contains(words[0]) {
            return true
        }
        return tasksTakingAnObject.contains(words[0]) && taskObjects.contains(words[1])
    }

    /// "How…", "Why…", "What…", "Which…", "Who…" open a first clause unless a subject follows
    /// ("What I did was…", "How we solved it…"), it continues an earlier sentence ("Which means…",
    /// "Which is why…", "Which is fine") or it is an exclamation ("What a…"). "When" and
    /// "Where" need an auxiliary or "to" ("Where is…", "When to use…"), since "When I joined…" is a
    /// statement. A later clause needs the question word and an auxiliary: "…, how would you…".
    static func opensWithQuestionWord(_ words: [String], isFirst: Bool) -> Bool {
        let head = words[0]
        let next = words.count > 1 ? words[1] : nil
        if contractedQuestionWords.contains(head) {
            return true
        }
        if isFirst {
            if openingQuestionWords.contains(head) {
                guard let next else {
                    return true
                }
                if subjectsAfterQuestionWord.contains(next) {
                    return false
                }
                if relativeContinuations.contains(where: { words.starts(with: $0) }) {
                    return false
                }
                if isVerdict(words) {
                    return false
                }
                return !(head == "what" && (next == "a" || next == "an"))
            }
            if head == "when" || head == "where" {
                return next.map { auxiliaries.contains($0) || $0 == "to" } ?? false
            }
            return false
        }
        guard laterQuestionWords.contains(head), let next else {
            return false
        }
        return auxiliaries.contains(next) || (head == "how" && howModifiers.contains(next))
    }

    /// "Which is fine", "Which was fine for us": a verdict on what was just said that ends the clause, or
    /// is followed only by "for", "by", "with" or "to" and a pronoun or "now". "Which is good for
    /// caching" still asks.
    private static func isVerdict(_ words: [String]) -> Bool {
        guard words.count > 2, words[0] == "which", words[1] == "is" || words[1] == "was",
              verdicts.contains(words[2]) else {
            return false
        }
        let rest = Array(words.dropFirst(3))
        if rest.isEmpty {
            return true
        }
        return rest.count == 2 && verdictLinks.contains(rest[0]) && verdictObjects.contains(rest[1])
    }

    /// An auxiliary before its subject. "Do", "have" and "am" need a person after them, so "Do it
    /// now" and "Have a look" stay statements. In a later clause the subject must be a pronoun or
    /// "this"/"that": "I used a heap, does that work".
    static func opensWithAuxiliary(_ words: [String], isFirst: Bool) -> Bool {
        guard words.count >= 2 else {
            return false
        }
        let verb = words[0]
        let subject = words[1]
        if closedAuxiliaries.contains(verb) {
            return people.contains(subject)
        }
        guard openAuxiliaries.contains(verb) else {
            return false
        }
        if personal.contains(subject) || demonstratives.contains(subject) {
            return true
        }
        return isFirst && determiners.contains(subject)
    }

    // MARK: - Word lists

    static let fillers: Set<String> = [
        "so", "okay", "ok", "okey", "alright", "right", "now", "and", "but", "well", "next", "then", "also",
        "um", "umm", "uh", "uhh", "er", "hmm", "great", "cool", "good", "fine", "perfect", "nice", "sure",
        "please", "kindly", "actually", "basically", "hey", "hi", "hello", "yeah", "yes", "thanks",
        "achha", "accha", "acha", "toh", "haan", "ji", "chaliye", "अच्छा", "तो", "हाँ", "हां", "जी", "चलिए"
    ]
    static let fillerPairs: Set<[String]> = [
        ["all", "right"], ["thank", "you"], ["theek", "hai"], ["thik", "hai"], ["ठीक", "है"]
    ]

    static let hindiQuestionWords: Set<String> = [
        "क्या", "कैसे", "कैसा", "कैसी", "क्यों", "क्यूँ", "क्यूं", "कब", "कहाँ", "कहां", "कौन", "कौनसा", "कौनसी",
        "कौनसे", "किसने", "किसको", "किसका", "किसकी", "किसके", "किसे", "किस", "कितना", "कितनी", "कितने",
        "kya", "kyaa", "kaise", "kaisa", "kaisi", "kese", "kyun", "kyon", "kyu", "kyoon", "kab", "kahan",
        "kahaan", "kaun", "kon", "kaunsa", "kaunsi", "konsa", "konsi", "kisne", "kisko", "kiska", "kiski",
        "kiske", "kise", "kitna", "kitni", "kitne"
    ]
    static let yesNoMarkers: Set<String> = ["क्या", "kya", "kyaa"]
    static let becauseWords: Set<String> = ["क्यों", "क्यूँ", "क्यूं", "kyun", "kyon", "kyu", "kyoon"]
    static let hindiRequests: Set<String> = [
        "बताइए", "बताइये", "बताओ", "बताएं", "बताएँ", "बतायें", "बताइएगा", "समझाइए", "समझाइये", "समझाओ",
        "समझाएं", "समझाएँ", "समझायें", "समझाइएगा", "लिखिए", "लिखिये", "लिखो", "दीजिए", "दीजिये",
        "batao", "bataao", "bataiye", "bataie", "bataye", "batayein", "bataiyega", "samjhao", "samjhaao",
        "samjhaiye", "samjhaie", "samjhayein", "samjhaiyega", "likhiye", "likhie", "likho", "dijiye", "dijie",
        "deejiye"
    ]
    static let attentionWords: Set<String> = ["ध्यान", "dhyan", "dhyaan"]
    static let dontKnowPhrases: Set<[String]> = [
        ["पता", "नहीं"], ["नहीं", "पता"], ["मालूम", "नहीं"], ["नहीं", "मालूम"],
        ["pata", "nahi"], ["pata", "nahin"], ["pata", "nhi"], ["nahi", "pata"], ["nahin", "pata"],
        ["maloom", "nahi"], ["malum", "nahi"], ["nahi", "maloom"], ["nahi", "malum"]
    ]
    static let reportingVerbs: Set<String> = [
        "bataya", "batayi", "socha", "sochi", "dekha", "samjha", "suna", "kaha", "pucha", "poocha", "puchha",
        "jaanta", "janta", "jaante", "jante", "jaanti", "janti", "pata", "maloom", "malum"
    ]
    /// First-person future forms of tell, see, explain and think: "main bataunga kaise".
    static let firstPersonFutureVerbs: Set<String> = [
        "bataunga", "bataungi", "dekhunga", "dekhungi", "samjhaunga", "samjhaungi", "sochunga", "sochungi",
        "बताऊँगा", "बताऊंगा", "बताऊँगी", "बताऊंगी", "देखूँगा", "देखूंगा", "देखूँगी", "देखूंगी", "समझाऊँगा",
        "समझाऊंगा", "समझाऊँगी", "समझाऊंगी", "सोचूँगा", "सोचूंगा", "सोचूँगी", "सोचूंगी"
    ]
    /// Present forms of tell, see, explain, know and think, which report only before "hoon": "main
    /// dekhta hoon kaise".
    static let presentReportingVerbs: Set<String> = [
        "batata", "batati", "dekhta", "dekhti", "samajhta", "samajhti", "samjhta", "samjhti", "samjhata",
        "samjhati", "janta", "jaanta", "janti", "jaanti", "sochta", "sochti",
        "बताता", "बताती", "देखता", "देखती", "समझता", "समझती", "समझाता", "समझाती", "जानता", "जानती", "सोचता",
        "सोचती"
    ]
    static let firstPersonPresent: Set<String> = ["hoon", "hun", "hu", "hoo", "हूँ", "हूं"]
    /// "samajh gaya kaise": understood how.
    static let understandWords: Set<String> = ["samajh", "samjh", "समझ"]
    static let understoodEndings: Set<String> = ["gaya", "gayi", "gaye", "aaya", "aya", "गया", "गई", "गयी", "गए", "आया"]

    /// Words that only agree, so a clause of them and fillers is no statement for a tag to follow.
    static let acknowledgements: Set<String> = [
        "no", "nope", "yep", "yup", "exactly", "correct", "true", "indeed", "absolutely", "definitely",
        "totally", "right", "huh", "nahi", "nahin", "नहीं", "bilkul", "बिल्कुल"
    ]
    static let separateTags: Set<[String]> = [
        ["right"], ["correct"], ["huh"], ["eh"], ["na"], ["naa"], ["ना"], ["hai", "na"], ["है", "ना"],
        ["है", "न"], ["right", "na"], ["isn't", "that", "so"], ["don't", "you", "think"],
        ["wouldn't", "you", "say"]
    ]
    static let endingTagPairs: Set<[String]> = [["hai", "na"], ["है", "ना"], ["है", "न"], ["हैं", "ना"], ["हैं", "न"]]
    static let endingTagWords: Set<String> = ["na", "naa", "ना"]

    static let promptOpenings: [[String]] = [
        ["explain"], ["describe"], ["elaborate"], ["walk", "me", "through"], ["walk", "us", "through"],
        ["talk", "me", "through"], ["talk", "us", "through"], ["take", "me", "through"], ["take", "us", "through"],
        ["run", "me", "through"], ["tell", "me"], ["tell", "us"], ["give", "me", "an", "example"],
        ["give", "us", "an", "example"], ["give", "an", "example"], ["give", "me", "some", "examples"],
        ["give", "some", "examples"], ["i'd", "like", "you", "to"], ["i", "would", "like", "you", "to"],
        ["i", "want", "you", "to"], ["we'd", "like", "you", "to"], ["we", "would", "like", "you", "to"],
        ["i'd", "like", "to", "know"], ["i", "would", "like", "to", "know"], ["i", "want", "to", "know"],
        ["i", "was", "wondering"], ["any", "questions"], ["any", "question"]
    ]
    static let tasksTakingAnyObject: Set<String> = ["implement", "compare", "define"]
    static let tasksTakingAnObject: Set<String> = [
        "design", "build", "write", "find", "solve", "optimize", "optimise", "create"
    ]
    static let taskObjects: Set<String> = determiners.union(demonstratives).union([
        "me", "us", "it", "out", "whether", "if", "how", "code", "function", "program", "query", "class",
        "method", "test", "tests"
    ])
    static let scenarioOpenings: Set<String> = [
        "given", "suppose", "supposing", "assume", "assuming", "imagine", "consider", "say", "if", "let's"
    ]

    static let openingQuestionWords: Set<String> = ["how", "why", "what", "which", "who", "whom", "whose"]
    static let laterQuestionWords: Set<String> = ["how", "why", "what", "when", "where"]
    static let contractedQuestionWords: Set<String> = [
        "what's", "how's", "where's", "when's", "who's", "why's", "how'd", "what'd", "why'd"
    ]
    static let subjectsAfterQuestionWord: Set<String> = [
        "i", "we", "he", "she", "they", "it", "i'm", "i've", "i'd", "i'll", "we're", "we've", "we'd", "we'll",
        "he's", "she's", "they're", "they've", "it's"
    ]
    static let relativeContinuations: [[String]] = [
        ["which", "means"], ["which", "meant"], ["which", "is", "why"], ["which", "was", "why"],
        ["which", "makes", "sense"], ["which", "works"], ["which", "worked"], ["which", "helps"],
        ["which", "helped"]
    ]
    /// A verdict on what was just said: "Which is fine". "Which is better" and "Which is correct" still
    /// ask, since a choice follows them.
    static let verdicts: Set<String> = [
        "fine", "great", "good", "okay", "ok", "alright", "nice", "perfect", "expected", "normal",
        "acceptable", "enough", "interesting", "cool", "awesome"
    ]
    static let verdictLinks: Set<String> = ["for", "by", "with", "to"]
    static let verdictObjects: Set<String> = ["me", "us", "you", "them", "him", "her", "now"]
    /// Fillers that tie a later clause to the speaker's own sentence.
    static let connectives: Set<String> = ["and", "then", "but", "also"]
    /// Fillers after which an auxiliary and a determiner read as a statement: "Now is the time…".
    static let statementOpeners: Set<String> = ["now", "then", "next", "also", "well", "right"]
    static let howModifiers: Set<String> = ["much", "many", "long", "often", "far", "big", "fast", "about", "come"]

    /// Auxiliaries that open a question before any subject: "Is the array sorted", "Did the build fail".
    static let openAuxiliaries: Set<String> = [
        "is", "isn't", "are", "aren't", "was", "wasn't", "were", "weren't", "does", "doesn't", "did", "didn't",
        "can", "can't", "could", "couldn't", "would", "wouldn't", "will", "won't", "should", "shouldn't",
        "shall", "may", "might", "must", "has", "hasn't"
    ]
    /// Auxiliaries that also open commands ("Do it", "Have a seat"), so only a person may follow.
    static let closedAuxiliaries: Set<String> = ["do", "don't", "have", "haven't", "had", "hadn't", "am"]
    static let auxiliaries = openAuxiliaries.union(closedAuxiliaries)
    static let negativeAuxiliaries: Set<String> = [
        "isn't", "aren't", "wasn't", "weren't", "doesn't", "didn't", "can't", "couldn't", "wouldn't", "won't",
        "shouldn't", "hasn't", "don't", "haven't", "hadn't"
    ]

    static let people: Set<String> = [
        "i", "you", "we", "they", "he", "she", "anyone", "anybody", "someone", "somebody", "everyone",
        "everybody", "y'all"
    ]
    static let personal = people.union(["it", "there"])
    static let demonstratives: Set<String> = ["this", "that", "these", "those"]
    static let determiners: Set<String> = [
        "the", "a", "an", "your", "my", "our", "their", "his", "her", "its", "any", "each", "every", "all",
        "some", "one"
    ]
}
