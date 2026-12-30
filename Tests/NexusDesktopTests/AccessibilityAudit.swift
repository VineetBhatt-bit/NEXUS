// Copyright (c) 2026 Vineet Bhatt
//
// An in-process accessibility audit of the studio's pages (release criterion 5, M2). It hosts a
// view offscreen, turns on SwiftUI's accessibility tree for the test process, reads that tree in
// process, and reports every interactive element (button, checkbox, pop-up, menu, text field,
// link, disclosure triangle and the like) that has no name, every image-only button whose only
// name is SwiftUI's generic description of its symbol, every name two controls on one page
// share, and every busy indicator that carries a name: SwiftUI gives a control whose label holds a
// spinner to assistive apps as a busy indicator, so it is no longer read as a control.
//
// This reads SwiftUI's accessibility tree, as the app gives it to assistive apps. It is not
// VoiceOver: what VoiceOver speaks, the order it moves in and whether each control can be reached
// with the keyboard stay on-screen checks (docs/ON_SCREEN_CHECKS.md, Part 11). Not read:
//   - the sidebar's page rows, which AppKit's outline view does not draw in a window that was never
//     shown, so they are skipped; the window's own close, minimise and zoom buttons, and scroll
//     bars with their arrow and page buttons (all macOS's);
//   - menus, which macOS draws only while they are open (the Session menu, the menu bar extra,
//     and the items of a pop-up or "Load practice exercise");
//   - alerts and the save panel, which are macOS's.
import AppKit
import SwiftUI
import XCTest

/// One interactive element, as SwiftUI's accessibility tree gives it to assistive apps.
struct AuditedControl: Equatable, CustomStringConvertible {
    /// The accessibility role, such as "AXButton".
    let role: String
    /// The name an assistive app reads: the element's label, else its title, else the text of the
    /// element that titles it (how SwiftUI names a pop-up whose label is drawn beside it).
    let label: String
    /// The SF Symbol a control shows when it shows nothing else. SwiftUI gives an image-only button
    /// its symbol's name as its identifier, and no identifier to a button that shows text.
    let symbol: String
    let enabled: Bool

    init(role: String, label: String, symbol: String = "", enabled: Bool = true) {
        self.role = role
        self.label = label
        self.symbol = symbol
        self.enabled = enabled
    }

    var description: String {
        let shown = label.isEmpty ? "no name" : "\u{201C}" + label + "\u{201D}"
        let image = symbol.isEmpty ? "" : ", symbol " + symbol
        return role + " " + shown + image + (enabled ? "" : ", not enabled in the tree")
    }
}

/// A problem the audit found on one page.
enum AccessibilityFinding: Equatable, CustomStringConvertible {
    /// An interactive element with no name at all.
    case unlabelled(AuditedControl)
    /// An image-only control named only by SwiftUI's generic description of its symbol, such as
    /// "Remove" for `minus.circle`, or by the symbol's own name.
    case imageOnlyWithoutLabel(AuditedControl, generic: String)
    /// Two or more controls on one page with the same name, so a listener cannot tell them apart.
    case sharedLabel(String, [AuditedControl])
    /// A busy indicator with a name. In the studio that is a control whose label holds a spinner,
    /// which SwiftUI then gives to assistive apps as a busy indicator instead of a control. A
    /// spinner of its own with a label would be reported too; none is in the studio.
    case controlShownAsBusyIndicator(AuditedControl)

    var description: String {
        switch self {
        case .unlabelled(let control):
            return "No accessibility label: " + control.description
        case .imageOnlyWithoutLabel(let control, let generic):
            return "Image-only control named only by its symbol (\u{201C}" + generic + "\u{201D}): "
                + control.description
        case .sharedLabel(let label, let controls):
            return "\(controls.count) controls share the label \u{201C}" + label + "\u{201D}: "
                + controls.map(\.description).joined(separator: "; ")
        case .controlShownAsBusyIndicator(let control):
            return "A control is read as a busy indicator (hide its spinner from assistive apps): "
                + control.description
        }
    }
}

/// The audit's rules, on controls already read from a tree. Pure: no view, window or tree.
enum AccessibilityAuditRules {
    /// The roles of elements a person operates. A radio group is the segmented control itself.
    static let interactiveRoles: Set<String> = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXRadioGroup", "AXPopUpButton", "AXMenuButton",
        "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField", "AXSlider", "AXIncrementor",
        "AXDisclosureTriangle", "AXLink", "AXColorWell", "AXDateField", "AXTabGroup", "AXMenuItem",
    ]

    /// The role SwiftUI gives a spinner, and a control whose label holds one.
    static let busyIndicatorRole = "AXBusyIndicator"

    /// A name as compared for sharing: case, outer space and runs of space ignored.
    static func normalized(_ label: String) -> String {
        label.lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// Whether `label` is an SF Symbol's own name, such as "minus.circle", which SwiftUI may read
    /// out for a symbol it has no description of.
    static func looksLikeSymbolName(_ label: String) -> Bool {
        label.wholeMatch(of: #/[a-z0-9]+(\.[a-z0-9]+)+/#) != nil
    }

    /// The problems in one page's `controls`. `genericName` gives SwiftUI's own name for an
    /// image-only button that shows a symbol, or nil when it has none.
    static func findings(in controls: [AuditedControl],
                         genericName: (String) -> String?) -> [AccessibilityFinding] {
        var found: [AccessibilityFinding] = []
        let namedBusy = controls.filter { $0.role == busyIndicatorRole && !normalized($0.label).isEmpty }
        found += namedBusy.map(AccessibilityFinding.controlShownAsBusyIndicator)
        // A spinner is not a control: the name checks are for the rest.
        let operated = controls.filter { $0.role != busyIndicatorRole }
        for control in operated {
            let name = normalized(control.label)
            if name.isEmpty {
                found.append(.unlabelled(control))
            } else if looksLikeSymbolName(control.label) {
                found.append(.imageOnlyWithoutLabel(control, generic: control.label))
            } else if !control.symbol.isEmpty, let generic = genericName(control.symbol),
                      normalized(generic) == name {
                found.append(.imageOnlyWithoutLabel(control, generic: generic))
            }
        }
        // In the order the first of each group appears, so a report reads top to bottom.
        var order: [String] = []
        var groups: [String: [AuditedControl]] = [:]
        for control in operated {
            let name = normalized(control.label)
            guard !name.isEmpty else {
                continue
            }
            if groups[name] == nil {
                order.append(name)
            }
            groups[name, default: []].append(control)
        }
        for name in order {
            if let members = groups[name], members.count > 1 {
                found.append(.sharedLabel(members[0].label, members))
            }
        }
        return found
    }
}

/// Reads the studio's accessibility tree in process.
@MainActor
enum AccessibilityTree {
    /// Turns on SwiftUI's accessibility tree for the test process until `testCase` ends.
    ///
    /// SwiftUI builds that tree only while an assistive app is connected. VoiceOver tells an app by
    /// setting the `AXEnhancedUserInterface` attribute on it, which is not public API. This sets it
    /// for the test process, as SpokenQuestionCardAccessibilityTests does, and clears it afterwards.
    static func turnOn(for testCase: XCTestCase) {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        testCase.addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
    }

    /// `view` in an offscreen window of `size`, never shown, closed when `testCase` ends.
    static func host<Content: View>(_ view: Content, size: NSSize, in testCase: XCTestCase) -> NSWindow {
        turnOn(for: testCase)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view)
        window.contentView = host
        settle(window)
        testCase.addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        return window
    }

    /// Lets SwiftUI apply pending state and lay the window out again.
    static func settle(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    /// Every interactive element and busy indicator in `window`, in tree order, with every
    /// disclosure group opened first, so the controls inside them are read too.
    static func controls(in window: NSWindow) -> [AuditedControl] {
        // A group can hold another group, so open them a few rounds deep. Each group is pressed once
        // and given up to a second to open: a second press would close it again.
        var pressed: Set<String> = []
        func closedGroups() -> [AnyObject] {
            nodes(in: window).filter {
                role(of: $0) == "AXDisclosureTriangle" && (value(of: $0) as? NSNumber)?.intValue == 0
            }
        }
        for _ in 0..<4 {
            let closed = closedGroups().filter { !pressed.contains(name(of: $0)) }
            if closed.isEmpty {
                break
            }
            for node in closed {
                _ = node.accessibilityPerformPress?()
            }
            pressed.formUnion(closed.map { name(of: $0) })
            for _ in 0..<20 {
                settle(window)
                if !closedGroups().contains(where: { pressed.contains(name(of: $0)) }) {
                    break
                }
            }
        }
        return nodes(in: window).compactMap { node in
            let role = role(of: node)
            guard AccessibilityAuditRules.interactiveRoles.contains(role)
                    || role == AccessibilityAuditRules.busyIndicatorRole else {
                return nil
            }
            return AuditedControl(role: role, label: name(of: node), symbol: symbol(of: node),
                                  enabled: node.isAccessibilityEnabled?() ?? true)
        }
    }

    /// Presses the first interactive element named `label`, as an assistive app would. Returns
    /// whether there was one.
    @discardableResult
    static func press(_ label: String, in window: NSWindow) -> Bool {
        let match = nodes(in: window).first {
            AccessibilityAuditRules.interactiveRoles.contains(role(of: $0)) && name(of: $0) == label
        }
        guard let match else {
            return false
        }
        _ = match.accessibilityPerformPress?()
        settle(window)
        return true
    }

    /// SwiftUI's own name for an image-only button showing `symbol`, read from a reference button
    /// with no label of its own. Nil when `symbol` is not an SF Symbol. Call it while the tree is
    /// turned on (`turnOn`); an empty name, as read with the tree off, is not kept.
    static func genericName(of symbol: String) -> String? {
        if let known = genericNames[symbol] {
            return known
        }
        guard NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil else {
            return nil
        }
        let reference = Button {} label: {
            Image(systemName: symbol)
        }
        .buttonStyle(.plain)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 80, height: 80),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: reference)
        settle(window)
        let name = nodes(in: window).first { role(of: $0) == "AXButton" }.map { self.name(of: $0) }
        window.close()
        if let name, !name.isEmpty {
            genericNames[symbol] = name
        }
        return name
    }

    private static var genericNames: [String: String?] = [:]

    // MARK: Reading nodes

    /// The first interactive element named `label`, with its placeholder and the input labels Voice
    /// Control matches (`AXPlaceholderValue`, `AXUserInputLabels`), or nil when there is none.
    static func field(_ label: String, in window: NSWindow) -> (placeholder: String, inputLabels: [String])? {
        let match = nodes(in: window).first {
            AccessibilityAuditRules.interactiveRoles.contains(role(of: $0)) && name(of: $0) == label
        }
        guard let match else {
            return nil
        }
        var placeholder = string("accessibilityPlaceholderValue", of: match)
        if placeholder.isEmpty {
            placeholder = attribute("AXPlaceholderValue", of: match) as? String ?? ""
        }
        let selector = NSSelectorFromString("accessibilityUserInputLabels")
        var labels: [String] = []
        if match.responds(to: selector), let value = match.perform(selector)?.takeUnretainedValue() {
            labels = value as? [String] ?? []
        }
        if labels.isEmpty {
            labels = attribute("AXUserInputLabels", of: match) as? [String] ?? []
        }
        return (placeholder, labels)
    }

    /// The window's elements in tree order: its content and its toolbar. The sidebar's outline,
    /// whose rows are not drawn offscreen, scroll bars and the window's own title-bar buttons, which
    /// macOS draws, are skipped.
    private static func nodes(in window: NSWindow) -> [AnyObject] {
        var found: [AnyObject] = []
        let skippedSubroles: Set<String> = [
            "AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton",
            "AXIncrementArrow", "AXDecrementArrow",
        ]
        func visit(_ node: AnyObject) {
            let role = role(of: node)
            if role == "AXOutline" || role == "AXScrollBar" || skippedSubroles.contains(subrole(of: node)) {
                return
            }
            found.append(node)
            for child in children(of: node) {
                visit(child)
            }
        }
        let top = window.accessibilityChildren() ?? []
        for child in top {
            visit(child as AnyObject)
        }
        return found
    }

    private static func string(_ selectorName: String, of node: AnyObject) -> String {
        let selector = NSSelectorFromString(selectorName)
        guard node.responds(to: selector), let value = node.perform(selector)?.takeUnretainedValue() else {
            return ""
        }
        if let text = value as? String {
            return text
        }
        if let text = value as? NSAttributedString {
            return text.string
        }
        return ""
    }

    /// An attribute through AppKit's older attribute API, which AppKit's own elements still answer.
    private static func attribute(_ name: String, of node: AnyObject) -> AnyObject? {
        let selector = NSSelectorFromString("accessibilityAttributeValue:")
        guard node.responds(to: selector) else {
            return nil
        }
        return node.perform(selector, with: name)?.takeUnretainedValue()
    }

    private static func role(of node: AnyObject) -> String {
        if let role = node.accessibilityRole?() ?? nil {
            return role.rawValue
        }
        return attribute("AXRole", of: node) as? String ?? ""
    }

    private static func subrole(of node: AnyObject) -> String {
        if let subrole = node.accessibilitySubrole?() ?? nil {
            return subrole.rawValue
        }
        return attribute("AXSubrole", of: node) as? String ?? ""
    }

    private static func value(of node: AnyObject) -> Any? {
        let selector = NSSelectorFromString("accessibilityValue")
        guard node.responds(to: selector) else {
            return nil
        }
        return node.perform(selector)?.takeUnretainedValue()
    }

    private static func symbol(of node: AnyObject) -> String {
        let identifier = string("accessibilityIdentifier", of: node)
        guard !identifier.isEmpty, NSImage(systemSymbolName: identifier, accessibilityDescription: nil) != nil else {
            return ""
        }
        return identifier
    }

    private static func name(of node: AnyObject) -> String {
        for selector in ["accessibilityLabel", "accessibilityTitle"] {
            let text = string(selector, of: node)
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return text
            }
        }
        for attributeName in ["AXDescription", "AXTitle"] {
            if let text = attribute(attributeName, of: node) as? String,
               !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return text
            }
        }
        if let title = node.accessibilityTitleUIElement?() ?? nil {
            let element = title as AnyObject
            let text = (value(of: element) as? String) ?? string("accessibilityLabel", of: element)
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return text
            }
        }
        return ""
    }

    private static func children(of node: AnyObject) -> [AnyObject] {
        if let children = node.accessibilityChildren?() ?? nil {
            return children.map { $0 as AnyObject }
        }
        return (attribute("AXChildren", of: node) as? [Any] ?? []).map { $0 as AnyObject }
    }
}
