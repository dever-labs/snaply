import CoreGraphics
import Foundation

/// A snap target. The rectangle is normalized (0...1) against the usable area of
/// a display, with the origin in the top-left corner, so a layout works on any
/// resolution.
public struct Zone: Codable, Equatable, Identifiable {
    /// The number shown in the overlay and used by the "snap to zone N" shortcut.
    public var id: Int
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    /// Optional width in points. When set, the zone keeps this width on any
    /// display that is wide enough and its neighbours share what is left; on a
    /// display where it would not fit, the fractional `width` applies instead.
    public var fixedWidth: Double?
    /// The same for height: the zone keeps this height in points on any
    /// display that is tall enough, and the zones above and below share the rest.
    public var fixedHeight: Double?

    public init(
        id: Int, x: Double, y: Double, width: Double, height: Double, fixedWidth: Double? = nil,
        fixedHeight: Double? = nil
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.fixedWidth = fixedWidth
        self.fixedHeight = fixedHeight
    }

    /// The zone mirrored across its diagonal: columns become rows. Lets the
    /// column logic serve for rows as well.
    public var transposed: Zone {
        Zone(id: id, x: y, y: x, width: height, height: width, fixedWidth: fixedHeight, fixedHeight: fixedWidth)
    }

    public var rect: CGRect {
        get { CGRect(x: x, y: y, width: width, height: height) }
        set {
            x = Double(newValue.origin.x)
            y = Double(newValue.origin.y)
            width = Double(newValue.size.width)
            height = Double(newValue.size.height)
        }
    }

    /// Smallest zone the editor and the config loader accept, as a fraction of the display.
    public static let minimumSize = 0.04

    /// The zone clamped into the unit square, or nil if nothing sensible is left.
    public func sanitized() -> Zone? {
        guard [x, y, width, height].allSatisfy({ $0.isFinite }), id >= 1 else { return nil }
        func points(_ value: Double?) -> Double? {
            value.flatMap { $0.isFinite && $0 >= 50 && $0 <= 20000 ? $0.rounded() : nil }
        }
        let fixed = points(fixedWidth), fixedTall = points(fixedHeight)
        // Leave a healthy zone untouched: re-deriving width from clamped edges
        // would nudge values like 1/3 by a rounding error on every load.
        let epsilon = 1e-9
        if x >= 0, y >= 0, x + width <= 1 + epsilon, y + height <= 1 + epsilon,
            width >= Zone.minimumSize / 2, height >= Zone.minimumSize / 2
        {
            var copy = self
            copy.fixedWidth = fixed
            copy.fixedHeight = fixedTall
            return copy
        }
        let x0 = min(max(x, 0), 1)
        let y0 = min(max(y, 0), 1)
        let x1 = min(max(x + width, 0), 1)
        let y1 = min(max(y + height, 0), 1)
        guard x1 - x0 >= Zone.minimumSize / 2, y1 - y0 >= Zone.minimumSize / 2 else { return nil }
        return Zone(
            id: id, x: x0, y: y0, width: x1 - x0, height: y1 - y0, fixedWidth: fixed, fixedHeight: fixedTall)
    }
}

public struct Layout: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var zones: [Zone]
    /// Off by default: the editor keeps zones side by side, and dragging a
    /// shared edge resizes the zones on both sides of it. Turn on for layouts
    /// that deliberately stack or nest zones.
    public var allowOverlap: Bool

    public init(id: String = UUID().uuidString, name: String, zones: [Zone], allowOverlap: Bool = false) {
        self.id = id
        self.name = name
        self.zones = zones
        self.allowOverlap = allowOverlap
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        zones = try c.decodeIfPresent([Zone].self, forKey: .zones) ?? []
        allowOverlap = try c.decodeIfPresent(Bool.self, forKey: .allowOverlap) ?? false
    }

    public func zone(withID id: Int) -> Zone? {
        zones.first { $0.id == id }
    }

    /// Lowest zone number not yet in use.
    public var nextFreeZoneID: Int {
        let used = Set(zones.map(\.id))
        var candidate = 1
        while used.contains(candidate) { candidate += 1 }
        return candidate
    }

    /// Drops broken zones and duplicate ids (first one wins), sorted by id.
    public func sanitized() -> Layout {
        var seen = Set<Int>()
        let clean = zones.compactMap { $0.sanitized() }.filter { seen.insert($0.id).inserted }
        return Layout(
            id: id, name: name.isEmpty ? "Untitled" : name, zones: clean.sorted { $0.id < $1.id },
            allowOverlap: allowOverlap)
    }
}

public enum ModifierKey: String, Codable, CaseIterable, Identifiable {
    case shift, control, option, command

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .shift: return "⇧"
        case .control: return "⌃"
        case .option: return "⌥"
        case .command: return "⌘"
        }
    }

    public var displayName: String {
        switch self {
        case .shift: return "Shift ⇧"
        case .control: return "Control ⌃"
        case .option: return "Option ⌥"
        case .command: return "Command ⌘"
        }
    }

    /// Canonical macOS ordering, e.g. ⌃⌥⇧⌘.
    public static let displayOrder: [ModifierKey] = [.control, .option, .shift, .command]

    public static func symbols(for keys: [ModifierKey]) -> String {
        displayOrder.filter(keys.contains).map(\.symbol).joined()
    }
}

/// What a window drag shows, given the settings and whether the trigger key is down.
public enum DragDisplay: Equatable {
    /// The full zones: dropping anywhere in one snaps.
    case zones
    /// A drop target per zone: only dropping on a target snaps.
    case targets
}

public struct Config: Codable, Equatable {
    public static let currentVersion = 1

    public var version: Int
    public var enabled: Bool
    /// Hold this key while dragging a window to show the zones.
    public var dragModifier: ModifierKey
    /// When false, zones show on every window drag and the modifier hides them instead.
    public var requireModifier: Bool
    /// Off by default. When on, a drag without the trigger key shows a small
    /// drop target in each zone, and dropping the window on one snaps it into
    /// that zone. The trigger key still shows the full zones; `requireModifier`
    /// is not used.
    public var dropTargets: Bool
    /// Modifiers for "snap focused window to zone N" (plus the digit) and next/previous zone (plus arrows).
    public var hotkeyModifiers: [ModifierKey]
    public var hotkeysEnabled: Bool
    /// Shortcuts the user set themselves: for actions that have none by default
    /// (zones above 9, switching layouts), or in place of a default.
    public var shortcuts: [ShortcutBinding]
    /// Space between zones and around the display edge, in points.
    public var gap: Double
    /// Give a window its pre-snap size back when it is dragged out of a zone.
    public var restoreSizeOnUnsnap: Bool
    /// Show zones on all displays while dragging, not only the one under the pointer.
    public var showOverlayOnAllDisplays: Bool
    /// Off by default. When on, Snaply writes what it does to a log file on
    /// this Mac, to help find out why something did not snap.
    public var diagnostics: Bool
    public var layouts: [Layout]
    /// Display UUID -> layout id.
    public var displayLayouts: [String: String]
    /// Off by default. When on, a display remembers its layout separately for
    /// each combination of connected displays, so the laptop panel can be one
    /// full zone beside the desk monitor and two columns on its own.
    public var layoutsPerDisplaySet: Bool
    /// Combination of displays (see `displaySetKey`) -> display UUID -> layout id.
    public var displaySetLayouts: [String: [String: String]]

    public init(
        version: Int = Config.currentVersion,
        enabled: Bool = true,
        dragModifier: ModifierKey = .shift,
        requireModifier: Bool = true,
        dropTargets: Bool = false,
        hotkeyModifiers: [ModifierKey] = [.control, .option],
        hotkeysEnabled: Bool = true,
        shortcuts: [ShortcutBinding] = [],
        gap: Double = 8,
        restoreSizeOnUnsnap: Bool = true,
        showOverlayOnAllDisplays: Bool = true,
        diagnostics: Bool = false,
        layouts: [Layout] = Templates.defaultLayouts(),
        displayLayouts: [String: String] = [:],
        layoutsPerDisplaySet: Bool = false,
        displaySetLayouts: [String: [String: String]] = [:]
    ) {
        self.version = version
        self.enabled = enabled
        self.dragModifier = dragModifier
        self.requireModifier = requireModifier
        self.dropTargets = dropTargets
        self.hotkeyModifiers = hotkeyModifiers
        self.hotkeysEnabled = hotkeysEnabled
        self.shortcuts = shortcuts
        self.gap = gap
        self.restoreSizeOnUnsnap = restoreSizeOnUnsnap
        self.showOverlayOnAllDisplays = showOverlayOnAllDisplays
        self.diagnostics = diagnostics
        self.layouts = layouts
        self.displayLayouts = displayLayouts
        self.layoutsPerDisplaySet = layoutsPerDisplaySet
        self.displaySetLayouts = displaySetLayouts
    }

    /// Every key is optional on disk, so hand-edited or older files keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Config()
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? d.version
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        dragModifier = try c.decodeIfPresent(ModifierKey.self, forKey: .dragModifier) ?? d.dragModifier
        requireModifier = try c.decodeIfPresent(Bool.self, forKey: .requireModifier) ?? d.requireModifier
        dropTargets = try c.decodeIfPresent(Bool.self, forKey: .dropTargets) ?? d.dropTargets
        hotkeyModifiers = try c.decodeIfPresent([ModifierKey].self, forKey: .hotkeyModifiers) ?? d.hotkeyModifiers
        hotkeysEnabled = try c.decodeIfPresent(Bool.self, forKey: .hotkeysEnabled) ?? d.hotkeysEnabled
        shortcuts = try c.decodeIfPresent([ShortcutBinding].self, forKey: .shortcuts) ?? d.shortcuts
        gap = try c.decodeIfPresent(Double.self, forKey: .gap) ?? d.gap
        restoreSizeOnUnsnap = try c.decodeIfPresent(Bool.self, forKey: .restoreSizeOnUnsnap) ?? d.restoreSizeOnUnsnap
        showOverlayOnAllDisplays =
            try c.decodeIfPresent(Bool.self, forKey: .showOverlayOnAllDisplays) ?? d.showOverlayOnAllDisplays
        diagnostics = try c.decodeIfPresent(Bool.self, forKey: .diagnostics) ?? d.diagnostics
        layouts = try c.decodeIfPresent([Layout].self, forKey: .layouts) ?? d.layouts
        displayLayouts = try c.decodeIfPresent([String: String].self, forKey: .displayLayouts) ?? d.displayLayouts
        layoutsPerDisplaySet = try c.decodeIfPresent(Bool.self, forKey: .layoutsPerDisplaySet) ?? d.layoutsPerDisplaySet
        displaySetLayouts =
            try c.decodeIfPresent([String: [String: String]].self, forKey: .displaySetLayouts) ?? d.displaySetLayouts
    }

    /// Repairs anything that would make the app misbehave: bad numbers, duplicate
    /// ids, assignments that point at layouts that no longer exist.
    public func sanitized() -> Config {
        var copy = self
        copy.version = Config.currentVersion
        copy.gap = gap.isFinite ? min(max(gap, 0), 64) : 8
        var seen = Set<String>()
        copy.hotkeyModifiers = hotkeyModifiers.filter { seen.insert($0.rawValue).inserted }
        var layoutIDs = Set<String>()
        copy.layouts = layouts.map { $0.sanitized() }.filter { layoutIDs.insert($0.id).inserted }
        if copy.layouts.isEmpty { copy.layouts = Templates.defaultLayouts() }
        let valid = Set(copy.layouts.map(\.id))
        // One entry per action; drop unknown actions, layouts that are gone and
        // keys that would swallow typing.
        var actions = Set<ShortcutAction>()
        copy.shortcuts = shortcuts.compactMap { entry in
            guard let action = ShortcutAction(key: entry.action), actions.insert(action).inserted else { return nil }
            if case .layout(let id) = action, !valid.contains(id) { return nil }
            var seen = Set<String>()
            let modifiers = entry.modifiers.filter { seen.insert($0.rawValue).inserted }
            guard let keyCode = entry.keyCode else { return ShortcutBinding(action: action, shortcut: nil) }
            let shortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
            return (0...255).contains(keyCode) && shortcut.isUsable ? ShortcutBinding(action: action, shortcut: shortcut) : nil
        }
        copy.displayLayouts = displayLayouts.filter { valid.contains($0.value) }
        copy.displaySetLayouts = displaySetLayouts.mapValues { $0.filter { valid.contains($0.value) } }.filter { !$0.value.isEmpty }
        return copy
    }

    /// What to show while a window is dragged; nil for nothing.
    public func dragDisplay(triggerKeyHeld held: Bool) -> DragDisplay? {
        if dropTargets { return held ? .zones : .targets }
        return held == requireModifier ? .zones : nil
    }

    public func layout(withID id: String) -> Layout? {
        layouts.first { $0.id == id }
    }

    /// Remembers the user's choice of layout for a display. With
    /// `layoutsPerDisplaySet` on it is remembered for the current combination
    /// of displays; the display's general choice, which every combination
    /// without a choice of its own falls back to, is only set if there is none yet.
    public mutating func assign(layout layoutID: String, toDisplay displayID: String, connected: [String]) {
        guard layoutsPerDisplaySet, !connected.isEmpty else {
            displayLayouts[displayID] = layoutID
            return
        }
        displaySetLayouts[Config.displaySetKey(connected), default: [:]][displayID] = layoutID
        if displayLayouts[displayID] == nil { displayLayouts[displayID] = layoutID }
    }

    /// Names a combination of connected displays, whatever order they are listed in.
    public static func displaySetKey(_ displayIDs: [String]) -> String {
        Set(displayIDs).sorted().joined(separator: "+")
    }

    /// The layout used on a display. With `layoutsPerDisplaySet` on and the
    /// connected displays given, the choice made for exactly that combination
    /// comes first; then the display's general choice; then a default.
    public func layout(forDisplay displayID: String, aspectRatio: Double, connected: [String] = []) -> Layout {
        if layoutsPerDisplaySet, !connected.isEmpty,
            let id = displaySetLayouts[Config.displaySetKey(connected)]?[displayID], let layout = layout(withID: id)
        {
            return layout
        }
        if let id = displayLayouts[displayID], let layout = layout(withID: id) { return layout }
        // A display Snaply has not seen before gets a layout that suits its shape.
        let preferred = aspectRatio >= 2 ? [Templates.ultrawideID, Templates.threeColumnsID] : [Templates.twoColumnsID]
        return preferred.lazy.compactMap { self.layout(withID: $0) }.first ?? layouts.first ?? Templates.columns(2)
    }
}
