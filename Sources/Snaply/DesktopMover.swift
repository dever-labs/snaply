import AppKit
import SnaplyCore

/// Moves a window to the neighbouring desktop (Space).
///
/// macOS offers no way to ask for this. What it does offer is the gesture a
/// person uses: hold a window by its title bar and press the "move left / right
/// a space" shortcut, and the window comes along. This performs that gesture
/// with synthetic input. It is the only place Snaply produces input, it
/// happens only when this action is invoked, and it takes the pointer for
/// about half a second.
enum DesktopMover {
    /// True while the gesture runs, so the drag detector ignores it.
    private(set) static var isRunning = false

    /// The system's "move left / right a space" shortcut, as set in
    /// System Settings > Keyboard > Keyboard Shortcuts > Mission Control.
    struct SystemShortcut: Equatable {
        var keyCode: CGKeyCode
        var flags: CGEventFlags
    }

    /// Ids of the two shortcuts in com.apple.symbolichotkeys.
    static let moveLeftID = 79, moveRightID = 81

    /// Reads one of those shortcuts; nil when the user has switched it off.
    /// An entry that was never touched is absent, and is on with ⌃ and an arrow.
    static func systemShortcut(id: Int, in table: [String: Any]?) -> SystemShortcut? {
        let fallback = SystemShortcut(keyCode: id == moveLeftID ? 123 : 124, flags: .maskControl)
        guard let entry = table?["\(id)"] as? [String: Any] else { return fallback }
        guard (entry["enabled"] as? NSNumber)?.boolValue ?? true else { return nil }
        guard let value = entry["value"] as? [String: Any], let parameters = value["parameters"] as? [NSNumber],
            parameters.count >= 3, parameters[1].intValue != 65535
        else { return fallback }
        let modifiers = NSEvent.ModifierFlags(rawValue: parameters[2].uintValue)
        var flags: CGEventFlags = []
        if modifiers.contains(.control) { flags.insert(.maskControl) }
        if modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if modifiers.contains(.shift) { flags.insert(.maskShift) }
        if modifiers.contains(.command) { flags.insert(.maskCommand) }
        return SystemShortcut(keyCode: CGKeyCode(parameters[1].uint16Value), flags: flags)
    }

    static func systemShortcut(next: Bool) -> SystemShortcut? {
        let table = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys")
        return systemShortcut(id: next ? moveRightID : moveLeftID, in: table)
    }

    /// The modifier keys physically held right now.
    static func modifiersHeld() -> CGEventFlags {
        CGEventSource.flagsState(.hidSystemState).intersection([.maskControl, .maskAlternate, .maskShift, .maskCommand])
    }

    /// Where a window is held: the strip along its top edge, which is part of
    /// the title bar in every window that has one, clear of tabs and toolbar buttons.
    static func grip(for frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.minY + 5)
    }

    /// Starts the gesture. Returns false when it cannot be tried at all.
    /// `completion` runs when the pointer has been given back.
    @discardableResult
    static func move(_ window: AXWindow, frame: CGRect, next: Bool, completion: (() -> Void)? = nil) -> Bool {
        guard !isRunning, let shortcut = systemShortcut(next: next) else {
            Log.write("desktop move: the macOS shortcut for it is switched off, or a move is already running")
            return false
        }
        guard NSEvent.pressedMouseButtons == 0 else {
            Log.write("desktop move: a mouse button is down")
            return false
        }
        let source = CGEventSource(stateID: .hidSystemState)
        let hold = grip(for: frame)
        let pointer = Screens.pointer
        func mouse(_ type: CGEventType, at point: CGPoint) {
            guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            else { return }
            // No modifiers, whatever is held on the keyboard: the action is usually
            // started with a shortcut, and a press with ⌃ still down is a
            // control-click, which opens a context menu instead of holding the window.
            event.flags = []
            event.post(tap: .cghidEventTap)
        }
        func key(down: Bool) {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: shortcut.keyCode, keyDown: down) else { return }
            // A real arrow key always carries these two flags as well.
            let arrow = (123...126).contains(Int(shortcut.keyCode))
            event.flags = arrow ? shortcut.flags.union([.maskSecondaryFn, .maskNumericPad]) : shortcut.flags
            event.post(tap: .cghidEventTap)
        }
        func after(_ delay: TimeInterval, _ step: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: step)
        }

        isRunning = true
        func perform() {
            Log.write("desktop move \(next ? "next" : "previous"): holding the window at (\(Int(hold.x)),\(Int(hold.y)))")
            mouse(.mouseMoved, at: hold)
            after(0.05) { mouse(.leftMouseDown, at: hold) }
            // A window only counts as held once it has moved a little.
            after(0.12) { mouse(.leftMouseDragged, at: CGPoint(x: hold.x + 3, y: hold.y + 3)) }
            after(0.18) { mouse(.leftMouseDragged, at: CGPoint(x: hold.x + 6, y: hold.y + 6)) }
            after(0.26) { key(down: true) }
            after(0.30) { key(down: false) }
            // The desktops slide for about half a second; let go when they have arrived.
            after(0.95) { mouse(.leftMouseDragged, at: hold) }
            after(1.02) { mouse(.leftMouseUp, at: hold) }
            after(1.10) {
                CGWarpMouseCursorPosition(pointer)
                // Holding it nudged the window: put it back exactly where it was.
                window.setPosition(frame.origin)
                isRunning = false
                Log.write("desktop move: done, window at \(window.frame.map(Log.describe) ?? "unknown")")
                completion?()
            }
        }
        // Wait for the keys of the shortcut that started this to come up, so
        // they mix into neither the press nor the system shortcut. Not forever:
        // someone holding a key down still gets the move.
        func whenKeysAreUp(tries: Int) {
            if tries == 0 || modifiersHeld().isEmpty {
                if tries == 0 { Log.write("desktop move: modifier keys still held, going ahead") }
                perform()
            } else {
                after(0.03) { whenKeysAreUp(tries: tries - 1) }
            }
        }
        whenKeysAreUp(tries: 25)
        return true
    }
}
