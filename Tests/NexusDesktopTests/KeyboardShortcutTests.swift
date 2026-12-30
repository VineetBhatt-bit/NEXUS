// Copyright (c) 2026 Vineet Bhatt
//
// Configurable shortcuts. Real, not mocked: these tests run the model's own parsing, conflict and
// restore logic, and `ShortcutSettings` against a real UserDefaults suite kept in a temporary folder,
// never the user's preferences. Nothing here is a test double. Whether macOS delivers a changed
// shortcut to the Session menu, and the recorder's key monitor, stay on-screen checks.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

final class ShortcutParsingTests: XCTestCase {
    private let shiftCommand: ShortcutModifiers = [.shift, .command]

    func testTheStoredFormAndItsAliasesAreRead() {
        let cases: [(String, Shortcut)] = [
            ("shift+cmd+m", Shortcut(.character("m"), shiftCommand)),
            ("CMD + Shift + M", Shortcut(.character("m"), shiftCommand)),
            ("command+shift+m", Shortcut(.character("m"), shiftCommand)),
            ("⌘+⇧+m", Shortcut(.character("m"), shiftCommand)),
            ("cmd+return", Shortcut(.returnKey, .command)),
            ("cmd+enter", Shortcut(.returnKey, .command)),
            ("opt+cmd+esc", Shortcut(.escape, [.option, .command])),
            ("alt+cmd+escape", Shortcut(.escape, [.option, .command])),
            ("ctrl+opt+shift+cmd+space", Shortcut(.space, [.control, .option, .shift, .command])),
            ("control+cmd+.", Shortcut(.character("."), [.control, .command])),
            ("cmd+7", Shortcut(.character("7"), .command)),
            ("cmd+/", Shortcut(.character("/"), .command)),
            ("cmd+\\", Shortcut(.character("\\"), .command)),
            ("m", Shortcut(.character("m"), [])),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(Shortcut(storage: text), expected, "Misread \(text)")
        }
    }

    func testMalformedTextAndUnsupportedKeysAreRefused() {
        let refused = [
            "", " ", "cmd", "cmd+", "+m", "cmd++", "cmd+cmd+m", "shift+cmd+shift+m", "hyper+m",
            "cmd+mm", "cmd+m+shift", "cmd+tab", "cmd+delete", "cmd+left", "cmd+>", "cmd+?", "cmd+\t",
            "cmd+f1", "cmd+\u{F702}", "cmd+é\u{301}",
        ]
        for text in refused {
            XCTAssertNil(Shortcut(storage: text), "Accepted \(text.debugDescription)")
        }
    }

    func testTheStoredFormIsCanonicalAndReadsBack() {
        XCTAssertEqual(Shortcut(storage: "cmd+shift+M")?.storageString, "shift+cmd+m")
        XCTAssertEqual(Shortcut(storage: "cmd+shift+opt+ctrl+space")?.storageString, "ctrl+opt+shift+cmd+space")
        let shortcuts = [
            Shortcut(.returnKey, .command),
            Shortcut(.escape, [.option, .command]),
            Shortcut(.space, [.control, .shift, .command]),
            Shortcut(.character("."), [.shift, .command]),
            Shortcut(.character("`"), [.control, .option, .command]),
        ] + ShortcutCommand.allCases.map(\.defaultShortcut)
        for shortcut in shortcuts {
            XCTAssertEqual(Shortcut(storage: shortcut.storageString), shortcut, shortcut.storageString)
        }
    }

    func testShortcutsPrintAsMacOSMenusPrintThem() {
        XCTAssertEqual(Shortcut(.character("m"), shiftCommand).description, "⇧⌘M")
        XCTAssertEqual(Shortcut(.returnKey, .command).description, "⌘↩")
        XCTAssertEqual(Shortcut(.character("."), shiftCommand).description, "⇧⌘.")
        XCTAssertEqual(Shortcut(.escape, [.command, .option]).description, "⌥⌘⎋")
        XCTAssertEqual(Shortcut(.space, [.command, .shift, .option, .control]).description, "⌃⌥⇧⌘Space")
    }

    func testTheSwiftUIShortcutHasTheSameKeyAndModifiers() {
        let ask = Shortcut(.returnKey, .command).keyboardShortcut
        XCTAssertEqual(ask, KeyboardShortcut.generateShortcut, "Ask's default is not the earlier ⌘↩")
        let end = Shortcut(.character("."), shiftCommand).keyboardShortcut
        XCTAssertEqual(end, KeyboardShortcut(".", modifiers: [.command, .shift]))
        XCTAssertEqual(Shortcut(.space, [.control, .option]).keyboardShortcut,
                       KeyboardShortcut(.space, modifiers: [.control, .option]))
        XCTAssertEqual(Shortcut(.escape, .command).keyboardShortcut, KeyboardShortcut(.escape, modifiers: .command))
    }
}

final class ShortcutConflictTests: XCTestCase {
    func testTheDefaultsKeepTheAppsKeysAndAreFree() {
        XCTAssertEqual(ShortcutCommand.ask.defaultShortcut.description, "⌘↩")
        XCTAssertEqual(ShortcutCommand.endSession.defaultShortcut.description, "⇧⌘.")
        let defaults = ShortcutCommand.allCases.map(\.defaultShortcut)
        XCTAssertEqual(Set(defaults).count, defaults.count, "Two commands share a default")
        let map = ShortcutMap.standard
        for command in ShortcutCommand.allCases {
            XCTAssertEqual(map.shortcut(for: command), command.defaultShortcut)
            XCTAssertNil(map.problem(assigning: command.defaultShortcut, to: command),
                         "\(command)'s default conflicts")
            XCTAssertNil(ShortcutMap.empty.problem(assigning: command.defaultShortcut, to: command))
        }
    }

    func testTheStandardMacOSShortcutsAreRefusedForEveryCommand() throws {
        let standard = ["cmd+q": "Quit", "cmd+w": "Close Window", "cmd+h": "Hide", "cmd+m": "Minimize",
                        "cmd+,": "Settings"]
        for (text, name) in standard {
            let shortcut = try XCTUnwrap(Shortcut(storage: text))
            for command in ShortcutCommand.allCases {
                XCTAssertEqual(ShortcutMap.standard.problem(assigning: shortcut, to: command), .reserved(name))
                XCTAssertEqual(ShortcutMap.empty.problem(assigning: shortcut, to: command), .reserved(name))
            }
        }
        let quit = try XCTUnwrap(Shortcut(storage: "cmd+q"))
        XCTAssertEqual(ShortcutProblem.reserved("Quit").message(for: quit), "⌘Q is reserved for Quit.")
    }

    // Regression (menu bar review, finding 1): shortcuts the studio window's own menus and text fields
    // already have, such as the sidebar's ⌃⌘S and Find's ⌘F, could be given to a command.
    func testTheWindowsOwnMenuShortcutsAreRefusedForEveryCommand() throws {
        let window = ["ctrl+cmd+s": "Show Sidebar", "opt+cmd+t": "Show Toolbar", "shift+cmd+t": "Show Tab Bar",
                      "shift+cmd+\\": "Show All Tabs", "cmd+f": "Find", "opt+cmd+f": "Find and Replace",
                      "cmd+g": "Find Next", "shift+cmd+g": "Find Previous", "cmd+e": "Use Selection for Find",
                      "cmd+j": "Jump to Selection", "shift+cmd+;": "Show Spelling and Grammar",
                      "cmd+;": "Check Document Now", "opt+cmd+v": "Paste Style",
                      "opt+shift+cmd+v": "Paste and Match Style"]
        for (text, name) in window {
            let shortcut = try XCTUnwrap(Shortcut(storage: text), text)
            for command in ShortcutCommand.allCases {
                XCTAssertEqual(ShortcutMap.standard.problem(assigning: shortcut, to: command), .reserved(name), text)
            }
        }
    }

    func testOnlyAnExactMatchConflicts() throws {
        for text in ["shift+cmd+q", "opt+cmd+q", "ctrl+opt+cmd+h", "shift+cmd+,", "shift+cmd+w"] {
            let shortcut = try XCTUnwrap(Shortcut(storage: text))
            XCTAssertNil(ShortcutMap.standard.problem(assigning: shortcut, to: .ask), "Refused \(text)")
        }
    }

    func testEveryReservedEntryReadsBackInItsStoredForm() {
        for entry in ReservedShortcut.all {
            XCTAssertEqual(Shortcut(storage: entry.storage), entry.shortcut, "\(entry.storage) does not parse")
            XCTAssertEqual(entry.shortcut.storageString, entry.storage, "\(entry.storage) is not canonical")
            XCTAssertTrue(entry.shortcut.modifiers.contains(.command), entry.storage)
        }
        let shortcuts = ReservedShortcut.all.map(\.shortcut)
        XCTAssertEqual(Set(shortcuts).count, shortcuts.count, "A reserved shortcut is listed twice")
    }

    func testAShortcutWithoutCommandIsRefused() {
        let shortcuts = [
            Shortcut(.character("m"), []),
            Shortcut(.character("m"), .shift),
            Shortcut(.character("k"), [.control, .option, .shift]),
            Shortcut(.returnKey, .control),
        ]
        for shortcut in shortcuts {
            XCTAssertEqual(ShortcutMap.empty.problem(assigning: shortcut, to: .ask), .needsCommand, "\(shortcut)")
        }
        XCTAssertEqual(ShortcutProblem.needsCommand.message(for: Shortcut(.character("k"), .control)),
                       "⌃K has no ⌘. Every shortcut here uses the Command key.")
    }

    func testAShortcutAnotherCommandHasIsRefusedAndNothingChanges() {
        var map = ShortcutMap.standard
        let microphone = ShortcutCommand.microphone.defaultShortcut
        XCTAssertEqual(map.assign(microphone, to: .ask), .usedBy(.microphone))
        XCTAssertEqual(map, ShortcutMap.standard, "A refused change still changed the map")
        XCTAssertEqual(ShortcutProblem.usedBy(.microphone).message(for: microphone),
                       "⇧⌘M is already used by Start or stop microphone.")
        XCTAssertNil(map.assign(microphone, to: .microphone), "Re-giving a command its own shortcut was refused")
    }

    func testClearingACommandFreesItsShortcut() {
        var map = ShortcutMap.standard
        let screen = ShortcutCommand.screen.defaultShortcut
        XCTAssertNil(map.assign(nil, to: .screen))
        XCTAssertNil(map.shortcut(for: .screen))
        XCTAssertNil(map.assign(screen, to: .endSession))
        XCTAssertEqual(map.shortcut(for: .endSession), screen)
        XCTAssertEqual(map.problem(assigning: screen, to: .screen), .usedBy(.endSession))
    }

    func testTheCaptionNamesTheAskShortcut() {
        let ask = ShortcutCommand.ask.defaultShortcut
        XCTAssertEqual(AskShortcutCaption.suffix(ask, answersSpokenQuestion: false), " · ⌘↩")
        XCTAssertEqual(AskShortcutCaption.suffix(ask, answersSpokenQuestion: true),
                       " · ⌘↩ answers the spoken question")
        let changed = Shortcut(.character("k"), [.option, .command])
        XCTAssertEqual(AskShortcutCaption.suffix(changed, answersSpokenQuestion: false), " · ⌥⌘K")
        XCTAssertEqual(AskShortcutCaption.suffix(nil, answersSpokenQuestion: true), "", "No shortcut, but one is named")
    }
}

/// Recording one key press, from the values `NSEvent` gives.
final class ShortcutRecordingTests: XCTestCase {
    private let map = ShortcutMap.standard

    private func outcome(_ keyCode: UInt16, _ characters: String?, _ flags: NSEvent.ModifierFlags,
                         for command: ShortcutCommand = .ask) -> ShortcutRecording {
        ShortcutRecording.outcome(keyCode: keyCode, characters: characters, flags: flags, for: command, in: map)
    }

    func testEscapeAloneCancelsAndWithCommandIsAShortcut() {
        XCTAssertEqual(outcome(53, "\u{1b}", []), .cancelled)
        XCTAssertEqual(outcome(53, "\u{1b}", [.capsLock]), .cancelled, "Caps Lock is not a modifier")
        XCTAssertEqual(outcome(53, "\u{1b}", .command), .accepted(Shortcut(.escape, .command)))
    }

    func testNamedKeysAreReadFromTheirKeyCodes() {
        XCTAssertEqual(outcome(36, "\r", [.command, .shift]), .accepted(Shortcut(.returnKey, [.shift, .command])))
        XCTAssertEqual(outcome(49, " ", [.command, .shift]), .accepted(Shortcut(.space, [.shift, .command])))
    }

    func testTheUnshiftedCharacterAndTheHeldModifiersMakeTheShortcut() {
        // ⇧⌘. types ">", but the recorder is given what the key types with no modifier.
        XCTAssertEqual(outcome(47, ".", [.shift, .command], for: .endSession),
                       .accepted(Shortcut(.character("."), [.shift, .command])))
        XCTAssertEqual(outcome(40, "K", [.control, .option, .command]),
                       .accepted(Shortcut(.character("k"), [.control, .option, .command])))
        XCTAssertEqual(outcome(40, "k", [.command, .option, .capsLock, .numericPad, .function]),
                       .accepted(Shortcut(.character("k"), [.option, .command])),
                       "A flag that is not a modifier became part of the shortcut")
    }

    func testAKeyThatCannotBeAShortcutIsRefused() {
        let unsupported = [
            (48 as UInt16, "\t"), (51, "\u{7f}"), (123, "\u{F702}"), (122, "\u{F704}"), (76, "\u{3}"),
        ]
        for (keyCode, characters) in unsupported {
            XCTAssertEqual(outcome(keyCode, characters, .command), .rejected(ShortcutRecording.unsupportedKey),
                           "Key code \(keyCode) was accepted")
        }
        XCTAssertEqual(outcome(40, nil, .command), .rejected(ShortcutRecording.unsupportedKey))
        XCTAssertEqual(outcome(40, "", .command), .rejected(ShortcutRecording.unsupportedKey))
    }

    func testAConflictingPressIsRefusedWithItsReason() {
        XCTAssertEqual(outcome(12, "q", .command), .rejected("⌘Q is reserved for Quit."))
        XCTAssertEqual(outcome(43, ",", .command), .rejected("⌘, is reserved for Settings."))
        XCTAssertEqual(outcome(46, "m", [.shift, .command]),
                       .rejected("⇧⌘M is already used by Start or stop microphone."))
        XCTAssertEqual(outcome(46, "m", .shift),
                       .rejected("⇧M has no ⌘. Every shortcut here uses the Command key."))
        XCTAssertEqual(outcome(46, "m", [.shift, .command], for: .microphone),
                       .accepted(ShortcutCommand.microphone.defaultShortcut), "A command's own shortcut was refused")
    }
}

/// `ShortcutSettings` against a real UserDefaults suite in a temporary folder.
@MainActor
final class ShortcutSettingsTests: XCTestCase {
    private var directory: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // A suite name that is a path keeps the plist in the test's folder.
        suiteName = directory.appendingPathComponent("defaults").path
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    private var storedKeys: Set<String> {
        Set((defaults.persistentDomain(forName: suiteName) ?? [:]).keys)
    }

    // Regression (menu bar review, finding 2): recording stayed armed after the user switched to another
    // app or window, and its key monitor kept taking every key press of this app.
    func testRecordingStopsWhenTheAppOrAWindowLosesFocus() async throws {
        _ = NSApplication.shared
        let settings = ShortcutSettings(defaults: defaults)
        let center = NotificationCenter()
        for name in [NSApplication.didResignActiveNotification, NSWindow.didResignKeyNotification] {
            let recorder = ShortcutRecorder(notifications: center)
            recorder.start(.microphone, settings: settings)
            XCTAssertEqual(recorder.recording, .microphone)
            center.post(name: name, object: nil)
            for _ in 0..<200 where recorder.recording != nil {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            XCTAssertNil(recorder.recording, "\(name.rawValue) left the recorder armed")
        }
        XCTAssertEqual(settings.map, .standard, "Stopping changed a shortcut")
    }

    func testANewStoreHasTheDefaultsAndStoresNothing() {
        let settings = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(settings.map, .standard)
        XCTAssertTrue(settings.isStandard)
        for command in ShortcutCommand.allCases {
            XCTAssertEqual(settings.shortcut(for: command), command.defaultShortcut)
            XCTAssertEqual(settings.keyboardShortcut(for: command), command.defaultShortcut.keyboardShortcut)
        }
        XCTAssertEqual(storedKeys, [])
    }

    func testAChangeIsSavedAndReadBackByANewStore() throws {
        let settings = ShortcutSettings(defaults: defaults)
        let shortcut = try XCTUnwrap(Shortcut(storage: "opt+cmd+k"))
        XCTAssertNil(settings.set(shortcut, for: .ask))
        XCTAssertEqual(settings.shortcut(for: .ask), shortcut)
        XCTAssertFalse(settings.isStandard)
        XCTAssertEqual(defaults.string(forKey: "shortcut.ask"), "opt+cmd+k")
        XCTAssertEqual(storedKeys, ["shortcut.ask"], "Saving one command stored others")

        let reopened = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(reopened.shortcut(for: .ask), shortcut)
        XCTAssertEqual(reopened.shortcut(for: .microphone), ShortcutCommand.microphone.defaultShortcut)
    }

    func testARefusedChangeIsNeitherAppliedNorSaved() throws {
        let settings = ShortcutSettings(defaults: defaults)
        let quit = try XCTUnwrap(Shortcut(storage: "cmd+q"))
        XCTAssertEqual(settings.set(quit, for: .screen), .reserved("Quit"))
        XCTAssertEqual(settings.set(ShortcutCommand.endSession.defaultShortcut, for: .screen), .usedBy(.endSession))
        XCTAssertEqual(settings.set(Shortcut(.character("s"), .option), for: .screen), .needsCommand)
        XCTAssertEqual(settings.map, .standard)
        XCTAssertEqual(storedKeys, [])
    }

    func testClearingIsRememberedAndFreesTheShortcut() {
        let settings = ShortcutSettings(defaults: defaults)
        settings.clear(.microphone)
        XCTAssertNil(settings.shortcut(for: .microphone))
        XCTAssertNil(settings.keyboardShortcut(for: .microphone))
        XCTAssertEqual(defaults.string(forKey: "shortcut.microphone"), "")
        XCTAssertNil(ShortcutSettings(defaults: defaults).shortcut(for: .microphone), "Clearing was forgotten")

        XCTAssertNil(settings.set(ShortcutCommand.microphone.defaultShortcut, for: .ask))
        let reopened = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(reopened.shortcut(for: .ask), ShortcutCommand.microphone.defaultShortcut)
        XCTAssertNil(reopened.shortcut(for: .microphone))
    }

    func testResetForgetsEveryChoice() throws {
        let settings = ShortcutSettings(defaults: defaults)
        settings.clear(.endSession)
        XCTAssertNil(settings.set(try XCTUnwrap(Shortcut(storage: "ctrl+cmd+k")), for: .screen))
        XCTAssertEqual(storedKeys, ["shortcut.endSession", "shortcut.screen"])

        settings.resetToDefaults()
        XCTAssertEqual(settings.map, .standard)
        XCTAssertTrue(settings.isStandard)
        XCTAssertEqual(storedKeys, [], "Reset left a choice stored")
        XCTAssertEqual(ShortcutSettings(defaults: defaults).map, .standard)
    }

    func testRestoringDropsUnusableStoredValues() {
        defaults.set("not a shortcut", forKey: "shortcut.ask")
        defaults.set("m", forKey: "shortcut.microphone")
        defaults.set("cmd+q", forKey: "shortcut.screen")
        defaults.set(42, forKey: "shortcut.endSession")
        XCTAssertEqual(ShortcutSettings(defaults: defaults).map, .standard)
    }

    func testRestoringPrefersStoredChoicesOverDefaultsAndEarlierCommandsOverLater() throws {
        // Ask's stored choice takes the microphone's default, so the microphone has none.
        defaults.set("shift+cmd+m", forKey: "shortcut.ask")
        var settings = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(settings.shortcut(for: .ask), ShortcutCommand.microphone.defaultShortcut)
        XCTAssertNil(settings.shortcut(for: .microphone))

        // Two stored choices collide: the earlier command keeps it, the later falls back to its default.
        defaults.set("opt+cmd+k", forKey: "shortcut.ask")
        defaults.set("opt+cmd+k", forKey: "shortcut.screen")
        settings = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(settings.shortcut(for: .ask), try XCTUnwrap(Shortcut(storage: "opt+cmd+k")))
        XCTAssertEqual(settings.shortcut(for: .screen), ShortcutCommand.screen.defaultShortcut)
        XCTAssertEqual(settings.shortcut(for: .microphone), ShortcutCommand.microphone.defaultShortcut)
    }

    func testRestoringReadsAStoredValueWrittenInAnotherForm() throws {
        defaults.set("Command + Option + K", forKey: "shortcut.endSession")
        let settings = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(settings.shortcut(for: .endSession), try XCTUnwrap(Shortcut(storage: "opt+cmd+k")))
    }
}

/// The card in Settings, rendered offscreen with its own store. Real: no test double; the store
/// reads and writes a temporary UserDefaults suite.
@MainActor
final class ShortcutSettingsCardTests: XCTestCase {
    private var directory: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        suiteName = directory.appendingPathComponent("defaults").path
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    /// The accessibility labels and text values of `view`, in reading order. SwiftUI builds that tree only while
    /// an assistive app is connected, which the `AXEnhancedUserInterface` attribute tells it; this
    /// sets it for the test and clears it afterwards, as ReleaseLabelTests does.
    private func labels<Content: View>(of view: Content) -> [String] {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 900),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: 476))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        var found: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                found.append(label)
            }
            // A static text's words are its value.
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                found.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in host.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    func testTheCardNamesEachCommandsShortcut() {
        let settings = ShortcutSettings(defaults: defaults)
        let found = labels(of: ShortcutSettingsCard(settings: settings))
        let all = found.joined(separator: "\n")
        for command in ShortcutCommand.allCases {
            let expected = command.title + " shortcut: " + command.defaultShortcut.description
            XCTAssertTrue(found.contains(expected), "Missing \(expected):\n\(all)")
            XCTAssertTrue(found.contains("Change the " + command.title + " shortcut"), "No Change button:\n\(all)")
        }
    }

    func testTheCardShowsAClearedShortcutAsNone() {
        let settings = ShortcutSettings(defaults: defaults)
        settings.clear(.screen)
        let found = labels(of: ShortcutSettingsCard(settings: settings))
        XCTAssertTrue(found.contains("Choose screen or stop sharing shortcut: none"), found.joined(separator: "\n"))
    }
}
