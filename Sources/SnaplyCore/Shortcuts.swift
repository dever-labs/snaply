import Foundation

/// Something a keyboard shortcut (or the menu) can do.
public enum ShortcutAction: Hashable, CustomStringConvertible {
    /// Send the focused window to the zone with this number.
    case zone(Int)
    case next
    case previous
    /// Send the focused window to the next / previous display, into the zone
    /// with the same number when it sits in one.
    case nextDisplay
    case previousDisplay
    /// Switch the display under the focused window to its next layout.
    case nextLayout
    /// Switch that display to one particular layout.
    case layout(String)

    /// The spelling used in config.json.
    public var key: String {
        switch self {
        case .zone(let id): return "zone:\(id)"
        case .next: return "next"
        case .previous: return "previous"
        case .nextDisplay: return "nextDisplay"
        case .previousDisplay: return "previousDisplay"
        case .nextLayout: return "nextLayout"
        case .layout(let id): return "layout:\(id)"
        }
    }

    public init?(key: String) {
        switch key {
        case "next": self = .next
        case "previous": self = .previous
        case "nextDisplay": self = .nextDisplay
        case "previousDisplay": self = .previousDisplay
        case "nextLayout": self = .nextLayout
        default:
            if key.hasPrefix("zone:"), let id = Int(key.dropFirst(5)), id >= 1 {
                self = .zone(id)
            } else if key.hasPrefix("layout:"), key.count > 7 {
                self = .layout(String(key.dropFirst(7)))
            } else {
                return nil
            }
        }
    }

    public var description: String { key }
}

/// A key with modifiers. `keyCode` is the hardware key (a virtual key code),
/// so a shortcut stays on the same physical key in any keyboard layout.
public struct Shortcut: Codable, Hashable {
    public var keyCode: Int
    public var modifiers: [ModifierKey]

    public init(keyCode: Int, modifiers: [ModifierKey]) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// With ⇧ alone, or no modifier, a shortcut would swallow ordinary typing.
    public var isUsable: Bool {
        Shortcut.usable(modifiers) || KeyCodes.functionKeys.contains(keyCode)
    }

    public static func usable(_ modifiers: [ModifierKey]) -> Bool {
        modifiers.contains { $0 != .shift }
    }

    /// Two shortcuts are the same key press when key and modifier set match, in any order.
    public var pressIdentity: String {
        "\(keyCode):" + ModifierKey.displayOrder.filter(modifiers.contains).map(\.rawValue).joined(separator: "+")
    }

    public var displayName: String {
        ModifierKey.symbols(for: modifiers) + KeyCodes.name(of: keyCode)
    }
}

/// One entry of `shortcuts` in config.json: an action and the key for it.
/// Without a key the action has no shortcut, which is how a default is switched off.
public struct ShortcutBinding: Codable, Equatable {
    public var action: String
    public var keyCode: Int?
    public var modifiers: [ModifierKey]

    public init(action: ShortcutAction, shortcut: Shortcut?) {
        self.action = action.key
        self.keyCode = shortcut?.keyCode
        self.modifiers = shortcut?.modifiers ?? []
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        action = try c.decode(String.self, forKey: .action)
        keyCode = try c.decodeIfPresent(Int.self, forKey: .keyCode)
        modifiers = try c.decodeIfPresent([ModifierKey].self, forKey: .modifiers) ?? []
    }

    public var shortcut: Shortcut? {
        keyCode.map { Shortcut(keyCode: $0, modifiers: modifiers) }
    }
}

/// Virtual key codes of a Mac keyboard, and what is printed on those keys on
/// a US layout (other layouts print something else on some of them).
public enum KeyCodes {
    public static let digits: [Int: Int] = [1: 18, 2: 19, 3: 20, 4: 21, 5: 23, 6: 22, 7: 26, 8: 28, 9: 25, 0: 29]
    public static let leftArrow = 123
    public static let rightArrow = 124
    public static let downArrow = 125
    public static let upArrow = 126
    public static let escape = 53

    public static let functionKeys: Set<Int> = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90]

    private static let names: [Int: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J", 40: "K", 37: "L",
        46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V", 13: "W", 7: "X",
        16: "Y", 6: "Z",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        49: "Space", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦", 53: "⎋",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        27: "-", 24: "=", 33: "[", 30: "]", 41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 42: "\\", 50: "`",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
        82: "Num 0", 83: "Num 1", 84: "Num 2", 85: "Num 3", 86: "Num 4", 87: "Num 5", 88: "Num 6", 89: "Num 7",
        91: "Num 8", 92: "Num 9",
    ]

    public static func name(of keyCode: Int) -> String {
        names[keyCode] ?? "Key \(keyCode)"
    }
}

extension Config {
    /// The shortcuts every install starts with: the modifier set plus 1…9 for
    /// the zones, ←/→ for previous / next zone and ↑/↓ for previous / next display.
    public var defaultShortcuts: [(action: ShortcutAction, shortcut: Shortcut)] {
        guard Shortcut.usable(hotkeyModifiers) else { return [] }
        func with(_ keyCode: Int) -> Shortcut { Shortcut(keyCode: keyCode, modifiers: hotkeyModifiers) }
        var result: [(ShortcutAction, Shortcut)] = (1...9).map { (.zone($0), with(KeyCodes.digits[$0]!)) }
        result.append((.next, with(KeyCodes.rightArrow)))
        result.append((.previous, with(KeyCodes.leftArrow)))
        result.append((.nextDisplay, with(KeyCodes.downArrow)))
        result.append((.previousDisplay, with(KeyCodes.upArrow)))
        return result
    }

    /// The entry in `shortcuts` for an action, if the user changed it.
    public func customBinding(for action: ShortcutAction) -> ShortcutBinding? {
        shortcuts.first { $0.action == action.key }
    }

    /// The shortcut an action has right now: the user's own, else the default.
    public func shortcut(for action: ShortcutAction) -> Shortcut? {
        if let custom = customBinding(for: action) { return custom.shortcut }
        return defaultShortcuts.first { $0.action == action }?.shortcut
    }

    /// Every shortcut to register, the user's own first. `conflicts` are the
    /// actions left without one because an earlier action has the same keys.
    public func resolvedShortcuts() -> (bindings: [(action: ShortcutAction, shortcut: Shortcut)], conflicts: [ShortcutAction]) {
        var bindings: [(ShortcutAction, Shortcut)] = []
        var conflicts: [ShortcutAction] = []
        var taken = Set<String>()
        var customised = Set<ShortcutAction>()
        for entry in shortcuts {
            guard let action = ShortcutAction(key: entry.action), customised.insert(action).inserted else { continue }
            guard let shortcut = entry.shortcut else { continue }
            if taken.insert(shortcut.pressIdentity).inserted {
                bindings.append((action, shortcut))
            } else {
                conflicts.append(action)
            }
        }
        for (action, shortcut) in defaultShortcuts where !customised.contains(action) {
            // A default silently gives way to a custom shortcut on the same keys.
            if taken.insert(shortcut.pressIdentity).inserted { bindings.append((action, shortcut)) }
        }
        return (bindings, conflicts)
    }

    /// The shortcut that is really registered for an action: unlike
    /// `shortcut(for:)` it is nil for a default whose keys went to another action.
    public func effectiveShortcut(for action: ShortcutAction) -> Shortcut? {
        resolvedShortcuts().bindings.first { $0.action == action }?.shortcut
    }

    /// The action these keys currently trigger, other than `action` itself.
    public func action(using shortcut: Shortcut, except action: ShortcutAction) -> ShortcutAction? {
        resolvedShortcuts().bindings.first { $0.action != action && $0.shortcut.pressIdentity == shortcut.pressIdentity }?.action
    }

    /// Gives keys to an action, taking them from whichever action had them, so
    /// no key press ever belongs to two actions. Returns the action that lost them.
    @discardableResult
    public mutating func takeShortcut(_ shortcut: Shortcut, for action: ShortcutAction) -> ShortcutAction? {
        let previous = self.action(using: shortcut, except: action)
        // A shortcut the user recorded for the other action is dropped; a default
        // gives way by itself. Either way that action goes back to what is free.
        if let previous, customBinding(for: previous) != nil { setShortcut(nil, for: previous) }
        setShortcut(.some(shortcut), for: action)
        return previous
    }

    /// Sets, clears (`.some(nil)`) or resets to the default (`nil`) the shortcut of an action.
    public mutating func setShortcut(_ shortcut: Shortcut??, for action: ShortcutAction) {
        shortcuts.removeAll { $0.action == action.key }
        if let shortcut { shortcuts.append(ShortcutBinding(action: action, shortcut: shortcut)) }
    }
}

extension Geometry {
    /// Displays in reading order: left to right, then top to bottom.
    public static func ordered(_ screens: [ScreenGeometry]) -> [ScreenGeometry] {
        screens.sorted { ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY) }
    }

    /// The display `step` places after `current` in reading order, wrapping
    /// around; nil when there is no other display.
    public static func screen(after current: ScreenGeometry, in screens: [ScreenGeometry], step: Int) -> ScreenGeometry? {
        let order = ordered(screens)
        guard order.count > 1, let index = order.firstIndex(where: { $0.id == current.id }) else { return nil }
        let count = order.count
        return order[((index + step) % count + count) % count]
    }

    /// Where a window goes when it is sent to another display. A window that
    /// sits in a zone goes to the zone with the same number, if the other
    /// display has one. Any other window keeps its place and size relative to
    /// the usable area, shrunk where it would not fit.
    public static func frame(
        moving windowFrame: CGRect, from source: ScreenGeometry, zones sourceZones: [PlacedZone],
        to destination: ScreenGeometry, zones destinationZones: [PlacedZone]
    ) -> (frame: CGRect, zone: PlacedZone?) {
        if let current = zone(matching: windowFrame, in: sourceZones),
            let same = destinationZones.first(where: { $0.id == current.id })
        {
            return (same.frame, same)
        }
        let from = source.visibleFrame, to = destination.visibleFrame
        guard from.width > 0, from.height > 0 else { return (to, nil) }
        let width = min(windowFrame.width, to.width), height = min(windowFrame.height, to.height)
        let relativeX = (windowFrame.midX - from.minX) / from.width
        let relativeY = (windowFrame.midY - from.minY) / from.height
        let x = min(max(to.minX + relativeX * to.width - width / 2, to.minX), to.maxX - width)
        let y = min(max(to.minY + relativeY * to.height - height / 2, to.minY), to.maxY - height)
        return (CGRect(x: x.rounded(), y: y.rounded(), width: width, height: height), nil)
    }
}
