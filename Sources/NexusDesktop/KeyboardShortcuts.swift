// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

// Configurable keyboard shortcuts for the main commands. The model here is pure value logic:
// parsing and printing a shortcut, the defaults, and the conflict rules. `ShortcutSettings`
// keeps the user's choices in UserDefaults; the Session menu and the Live page read them.

/// The modifier keys of a shortcut.
struct ShortcutModifiers: OptionSet, Hashable {
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    static let control = ShortcutModifiers(rawValue: 1 << 0)
    static let option = ShortcutModifiers(rawValue: 1 << 1)
    static let shift = ShortcutModifiers(rawValue: 1 << 2)
    static let command = ShortcutModifiers(rawValue: 1 << 3)

    /// The modifiers in the order macOS menus print them, ⌃⌥⇧⌘, with their symbol and stored name.
    static let ordered: [(modifier: ShortcutModifiers, symbol: String, name: String)] = [
        (.control, "⌃", "ctrl"),
        (.option, "⌥", "opt"),
        (.shift, "⇧", "shift"),
        (.command, "⌘", "cmd"),
    ]

    /// One modifier from a stored token, its symbol or a common alias; nil for anything else.
    init?(token: String) {
        switch token {
        case "ctrl", "control", "⌃":
            self = .control
        case "opt", "option", "alt", "⌥":
            self = .option
        case "shift", "⇧":
            self = .shift
        case "cmd", "command", "⌘":
            self = .command
        default:
            return nil
        }
    }

    var eventModifiers: EventModifiers {
        var result: EventModifiers = []
        if contains(.control) {
            result.insert(.control)
        }
        if contains(.option) {
            result.insert(.option)
        }
        if contains(.shift) {
            result.insert(.shift)
        }
        if contains(.command) {
            result.insert(.command)
        }
        return result
    }
}

/// The key of a shortcut: a letter, a digit or a punctuation key, or Return, Space or Escape.
///
/// Arrow keys, Delete and Tab are left out: with ⌘ they move, delete and select in text fields, or
/// switch apps, so a shortcut on them would break typing. Letters are kept in lower case; Shift is
/// a modifier, never part of the key.
enum ShortcutKey: Hashable {
    case character(Character)
    case returnKey
    case space
    case escape

    /// The punctuation keys of a US keyboard, unshifted.
    static let punctuation: Set<Character> = ["`", "-", "=", "[", "]", "\\", ";", "'", ",", ".", "/"]

    /// A key from one typed character, in lower case; nil if it cannot be a shortcut's key.
    init?(character: Character) {
        let loweredText = String(character).lowercased()
        guard loweredText.count == 1, let lowered = loweredText.first, lowered.unicodeScalars.count == 1 else {
            return nil
        }
        let isDigit = lowered.isASCII && lowered.isNumber
        let isLetter = lowered.isLetter && lowered.isLowercase
        guard isDigit || isLetter || Self.punctuation.contains(lowered) else {
            return nil
        }
        self = .character(lowered)
    }

    /// A key from a stored token: a key's name or one character.
    init?(token: String) {
        switch token {
        case "return", "enter", "↩":
            self = .returnKey
        case "space":
            self = .space
        case "escape", "esc", "⎋":
            self = .escape
        default:
            guard token.count == 1, let character = token.first else {
                return nil
            }
            self.init(character: character)
        }
    }

    var storageName: String {
        switch self {
        case .character(let character):
            return String(character)
        case .returnKey:
            return "return"
        case .space:
            return "space"
        case .escape:
            return "escape"
        }
    }

    /// How a macOS menu prints the key.
    var symbol: String {
        switch self {
        case .character(let character):
            return String(character).uppercased()
        case .returnKey:
            return "↩"
        case .space:
            return "Space"
        case .escape:
            return "⎋"
        }
    }

    var keyEquivalent: KeyEquivalent {
        switch self {
        case .character(let character):
            return KeyEquivalent(character)
        case .returnKey:
            return .return
        case .space:
            return .space
        case .escape:
            return .escape
        }
    }
}

/// A key with its modifiers, such as ⇧⌘M.
struct Shortcut: Hashable, CustomStringConvertible {
    let key: ShortcutKey
    let modifiers: ShortcutModifiers

    init(_ key: ShortcutKey, _ modifiers: ShortcutModifiers) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Reads the stored form, such as "shift+cmd+m": modifiers, then the key, joined by "+".
    /// Case and spaces around tokens are ignored. Returns nil for an unknown or repeated
    /// modifier, a missing key or a key that cannot be a shortcut's.
    init?(storage text: String) {
        let tokens = text.lowercased()
            .split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard let last = tokens.last, let key = ShortcutKey(token: last) else {
            return nil
        }
        var modifiers: ShortcutModifiers = []
        for token in tokens.dropLast() {
            guard let modifier = ShortcutModifiers(token: token), !modifiers.contains(modifier) else {
                return nil
            }
            modifiers.insert(modifier)
        }
        self.init(key, modifiers)
    }

    /// The stored form: modifiers in menu order, then the key, such as "shift+cmd+m".
    var storageString: String {
        let names = ShortcutModifiers.ordered.filter { modifiers.contains($0.modifier) }.map(\.name)
        return (names + [key.storageName]).joined(separator: "+")
    }

    /// How a macOS menu prints it, such as "⇧⌘M".
    var description: String {
        let symbols = ShortcutModifiers.ordered.filter { modifiers.contains($0.modifier) }.map(\.symbol)
        return symbols.joined() + key.symbol
    }

    var keyboardShortcut: KeyboardShortcut {
        KeyboardShortcut(key.keyEquivalent, modifiers: modifiers.eventModifiers)
    }

    /// The shortcut a key press makes, or nil if the key cannot be a shortcut's.
    ///
    /// - Parameters:
    ///   - keyCode: the hardware key code. Return (36), Space (49) and Escape (53) are read
    ///     from it, because their characters are control characters.
    ///   - characters: what the key types with no modifier held, as
    ///     `NSEvent.characters(byApplyingModifiers: [])` gives it, so ⇧⌘. reads ".", not ">".
    ///   - flags: the modifier keys held.
    static func recorded(keyCode: UInt16, characters: String?, flags: NSEvent.ModifierFlags) -> Shortcut? {
        let key: ShortcutKey
        switch keyCode {
        case 36:
            key = .returnKey
        case 49:
            key = .space
        case 53:
            key = .escape
        default:
            guard let characters, characters.count == 1, let first = characters.first,
                  let typed = ShortcutKey(character: first) else {
                return nil
            }
            key = typed
        }
        var modifiers: ShortcutModifiers = []
        if flags.contains(.control) {
            modifiers.insert(.control)
        }
        if flags.contains(.option) {
            modifiers.insert(.option)
        }
        if flags.contains(.shift) {
            modifiers.insert(.shift)
        }
        if flags.contains(.command) {
            modifiers.insert(.command)
        }
        return Shortcut(key, modifiers)
    }
}

/// The commands whose shortcuts the user can change.
enum ShortcutCommand: String, CaseIterable, Identifiable {
    case ask
    case microphone
    case screen
    case endSession

    var id: String {
        rawValue
    }

    /// The name in Settings and in conflict messages.
    var title: String {
        switch self {
        case .ask:
            return "Ask"
        case .microphone:
            return "Start or stop microphone"
        case .screen:
            return "Choose screen or stop sharing"
        case .endSession:
            return "End session…"
        }
    }

    /// Where the shortcut works, under its name in Settings.
    var detail: String {
        switch self {
        case .ask:
            return "On the Live page: generates the answer, or answers a spoken question waiting for review."
        case .microphone:
            return "Session menu. Opens the Live page; starting needs the session's consent."
        case .screen:
            return "Session menu. Opens the Live page; starting needs the session's consent."
        case .endSession:
            return "Session menu. Asks before the session ends."
        }
    }

    /// The shortcut before the user changes it. Ask and End Session keep the app's earlier keys.
    var defaultShortcut: Shortcut {
        switch self {
        case .ask:
            return Shortcut(.returnKey, .command)
        case .microphone:
            return Shortcut(.character("m"), [.shift, .command])
        case .screen:
            return Shortcut(.character("d"), [.shift, .command])
        case .endSession:
            return Shortcut(.character("."), [.shift, .command])
        }
    }

    /// The UserDefaults key of the user's choice. An empty string means no shortcut.
    var defaultsKey: String {
        "shortcut." + rawValue
    }
}

/// A shortcut that no command may take, and what it does.
struct ReservedShortcut: Equatable {
    /// The stored form it was written in.
    let storage: String
    let shortcut: Shortcut
    let name: String

    init(_ storage: String, _ name: String) {
        // Every entry is a literal, and the tests check each reads back in its stored form, so a
        // typo fails them. Until then it holds a shortcut no keyboard sends.
        self.storage = storage
        self.shortcut = Shortcut(storage: storage) ?? Shortcut(.escape, [.control, .option, .shift, .command])
        self.name = name
    }

    /// The standard macOS shortcuts (the app, window and Edit menus, and system-wide keys such as
    /// Spotlight and the screenshot keys), the ones the studio window's own menus and text fields add
    /// (the sidebar, toolbar and tab bar, Find, spelling and the paste variants), then the app's own
    /// fixed menu shortcuts.
    static let all: [ReservedShortcut] = [
        ReservedShortcut("cmd+q", "Quit"),
        ReservedShortcut("cmd+w", "Close Window"),
        ReservedShortcut("cmd+h", "Hide"),
        ReservedShortcut("cmd+m", "Minimize"),
        ReservedShortcut("cmd+,", "Settings"),
        ReservedShortcut("opt+cmd+h", "Hide Others"),
        ReservedShortcut("opt+cmd+w", "Close All"),
        ReservedShortcut("opt+cmd+m", "Minimize All"),
        ReservedShortcut("ctrl+cmd+f", "Enter Full Screen"),
        ReservedShortcut("cmd+`", "Cycle Through Windows"),
        ReservedShortcut("shift+cmd+/", "Help"),
        ReservedShortcut("cmd+x", "Cut"),
        ReservedShortcut("cmd+c", "Copy"),
        ReservedShortcut("cmd+v", "Paste"),
        ReservedShortcut("cmd+a", "Select All"),
        ReservedShortcut("cmd+z", "Undo"),
        ReservedShortcut("shift+cmd+z", "Redo"),
        ReservedShortcut("ctrl+cmd+q", "Lock Screen"),
        ReservedShortcut("opt+cmd+escape", "Force Quit"),
        ReservedShortcut("cmd+space", "Spotlight"),
        ReservedShortcut("opt+cmd+space", "Finder Search"),
        ReservedShortcut("ctrl+cmd+space", "Emoji & Symbols"),
        ReservedShortcut("shift+cmd+3", "Screenshot"),
        ReservedShortcut("shift+cmd+4", "Screenshot of a Selection"),
        ReservedShortcut("shift+cmd+5", "Screenshot and Recording Options"),
        ReservedShortcut("ctrl+cmd+s", "Show Sidebar"),
        ReservedShortcut("opt+cmd+t", "Show Toolbar"),
        ReservedShortcut("shift+cmd+t", "Show Tab Bar"),
        ReservedShortcut("shift+cmd+\\", "Show All Tabs"),
        ReservedShortcut("cmd+f", "Find"),
        ReservedShortcut("opt+cmd+f", "Find and Replace"),
        ReservedShortcut("cmd+g", "Find Next"),
        ReservedShortcut("shift+cmd+g", "Find Previous"),
        ReservedShortcut("cmd+e", "Use Selection for Find"),
        ReservedShortcut("cmd+j", "Jump to Selection"),
        ReservedShortcut("shift+cmd+;", "Show Spelling and Grammar"),
        ReservedShortcut("cmd+;", "Check Document Now"),
        ReservedShortcut("opt+cmd+v", "Paste Style"),
        ReservedShortcut("opt+shift+cmd+v", "Paste and Match Style"),
        ReservedShortcut("shift+cmd+l", "Open Live Session"),
        ReservedShortcut("opt+cmd+p", "Show Answer Panel"),
    ]
}

/// Why a shortcut cannot be given to a command.
enum ShortcutProblem: Equatable {
    /// It has no ⌘. Without it, a shortcut would take keys from text fields.
    case needsCommand
    /// A standard macOS shortcut or one of the app's fixed menu shortcuts.
    case reserved(String)
    /// Another command has it.
    case usedBy(ShortcutCommand)

    func message(for shortcut: Shortcut) -> String {
        switch self {
        case .needsCommand:
            return "\(shortcut) has no ⌘. Every shortcut here uses the Command key."
        case .reserved(let name):
            return "\(shortcut) is reserved for \(name)."
        case .usedBy(let command):
            return "\(shortcut) is already used by \(command.title)."
        }
    }
}

/// Which shortcut each command has. A command can have none.
struct ShortcutMap: Equatable {
    private var assigned: [ShortcutCommand: Shortcut]

    /// Every command with its default shortcut.
    static let standard = ShortcutMap(
        assigned: Dictionary(uniqueKeysWithValues: ShortcutCommand.allCases.map { ($0, $0.defaultShortcut) })
    )

    /// No command has a shortcut.
    static let empty = ShortcutMap(assigned: [:])

    private init(assigned: [ShortcutCommand: Shortcut]) {
        self.assigned = assigned
    }

    func shortcut(for command: ShortcutCommand) -> Shortcut? {
        assigned[command]
    }

    /// Why `shortcut` cannot be given to `command`, or nil if it can. Giving a command the
    /// shortcut it already has is no problem.
    func problem(assigning shortcut: Shortcut, to command: ShortcutCommand) -> ShortcutProblem? {
        guard shortcut.modifiers.contains(.command) else {
            return .needsCommand
        }
        if let reserved = ReservedShortcut.all.first(where: { $0.shortcut == shortcut }) {
            return .reserved(reserved.name)
        }
        if let other = ShortcutCommand.allCases.first(where: { $0 != command && assigned[$0] == shortcut }) {
            return .usedBy(other)
        }
        return nil
    }

    /// Gives `command` the shortcut, or no shortcut for nil. Changes nothing and returns the
    /// problem if the shortcut cannot be given.
    @discardableResult
    mutating func assign(_ shortcut: Shortcut?, to command: ShortcutCommand) -> ShortcutProblem? {
        guard let shortcut else {
            assigned[command] = nil
            return nil
        }
        if let problem = problem(assigning: shortcut, to: command) {
            return problem
        }
        assigned[command] = shortcut
        return nil
    }

    /// Rebuilds the map from stored text, one value per command: nil when nothing is stored, an
    /// empty string for no shortcut, or the stored form.
    ///
    /// Stored choices are applied first, in command order; one that does not parse, has no ⌘, is
    /// reserved or repeats an earlier command's is dropped. Commands without a usable stored
    /// choice then get their default, unless a stored choice already took it.
    static func restored(from stored: (ShortcutCommand) -> String?) -> ShortcutMap {
        var map = ShortcutMap.empty
        var needDefault: [ShortcutCommand] = []
        for command in ShortcutCommand.allCases {
            guard let text = stored(command) else {
                needDefault.append(command)
                continue
            }
            if text.isEmpty {
                continue
            }
            guard let shortcut = Shortcut(storage: text), map.assign(shortcut, to: command) == nil else {
                needDefault.append(command)
                continue
            }
        }
        for command in needDefault {
            map.assign(command.defaultShortcut, to: command)
        }
        return map
    }
}

/// What recording a key press for a command came to.
enum ShortcutRecording: Equatable {
    /// Escape with no modifier: recording stops and nothing changes.
    case cancelled
    /// The shortcut is free and can be saved.
    case accepted(Shortcut)
    /// Nothing changes; the message says why.
    case rejected(String)

    static let unsupportedKey = "That key cannot be part of a shortcut. Use a letter, a digit, a punctuation key, "
        + "Return, Space or Escape, with ⌘."

    /// Reads one key press for `command` against `map`. See `Shortcut.recorded` for the values.
    static func outcome(keyCode: UInt16, characters: String?, flags: NSEvent.ModifierFlags,
                        for command: ShortcutCommand, in map: ShortcutMap) -> ShortcutRecording {
        let held = flags.intersection([.control, .option, .shift, .command])
        if keyCode == 53 && held.isEmpty {
            return .cancelled
        }
        guard let shortcut = Shortcut.recorded(keyCode: keyCode, characters: characters, flags: held) else {
            return .rejected(unsupportedKey)
        }
        if let problem = map.problem(assigning: shortcut, to: command) {
            return .rejected(problem.message(for: shortcut))
        }
        return .accepted(shortcut)
    }
}

/// The words after "Local inference" beside the Live page's Ask buttons, naming the Ask shortcut.
enum AskShortcutCaption {
    static func suffix(_ shortcut: Shortcut?, answersSpokenQuestion: Bool) -> String {
        guard let shortcut else {
            return ""
        }
        return " · \(shortcut)" + (answersSpokenQuestion ? " answers the spoken question" : "")
    }
}

/// The user's shortcuts, kept in UserDefaults. The app uses `shared`; tests make their own with
/// their own defaults.
@MainActor
final class ShortcutSettings: ObservableObject {
    static let shared = ShortcutSettings(defaults: .standard)

    @Published private(set) var map: ShortcutMap
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        _map = Published(initialValue: ShortcutMap.restored { defaults.string(forKey: $0.defaultsKey) })
    }

    func shortcut(for command: ShortcutCommand) -> Shortcut? {
        map.shortcut(for: command)
    }

    func keyboardShortcut(for command: ShortcutCommand) -> KeyboardShortcut? {
        map.shortcut(for: command)?.keyboardShortcut
    }

    /// Every command has its default shortcut.
    var isStandard: Bool {
        map == .standard
    }

    /// Gives `command` the shortcut and remembers it. Changes nothing and returns the problem if
    /// the shortcut cannot be given.
    @discardableResult
    func set(_ shortcut: Shortcut, for command: ShortcutCommand) -> ShortcutProblem? {
        var next = map
        if let problem = next.assign(shortcut, to: command) {
            return problem
        }
        map = next
        defaults.set(shortcut.storageString, forKey: command.defaultsKey)
        return nil
    }

    /// Leaves `command` without a shortcut, and remembers that.
    func clear(_ command: ShortcutCommand) {
        var next = map
        next.assign(nil, to: command)
        map = next
        defaults.set("", forKey: command.defaultsKey)
    }

    /// Forgets every choice, so each command has its default again.
    func resetToDefaults() {
        for command in ShortcutCommand.allCases {
            defaults.removeObject(forKey: command.defaultsKey)
        }
        map = .standard
    }
}
