import AppKit
import ApplicationServices
import SnaplyCore

// MARK: - Displays

struct ResolvedScreen {
    let screen: NSScreen
    let geometry: ScreenGeometry
}

enum Screens {
    /// Height of the primary display: the pivot between AppKit's bottom-left
    /// coordinates and the top-left space everything else uses.
    static var primaryHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    static func all() -> [ResolvedScreen] {
        let height = primaryHeight
        return NSScreen.screens.map { screen in
            ResolvedScreen(
                screen: screen,
                geometry: ScreenGeometry(
                    id: identifier(of: screen),
                    name: screen.localizedName,
                    frame: Geometry.flipped(screen.frame, primaryHeight: height),
                    visibleFrame: Geometry.flipped(screen.visibleFrame, primaryHeight: height)
                ))
        }
    }

    /// Ids of every connected display: what a layout choice can depend on.
    static var connectedIDs: [String] {
        NSScreen.screens.map(identifier(of:))
    }

    static var pointer: CGPoint {
        Geometry.flipped(NSEvent.mouseLocation, primaryHeight: primaryHeight)
    }

    /// A stable id for a physical display, so a layout sticks to its monitor
    /// across restarts and re-plugging.
    static func identifier(of screen: NSScreen) -> String {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return screen.localizedName
        }
        let displayID = CGDirectDisplayID(number.uint32Value)
        if let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
            let string = CFUUIDCreateString(nil, uuid) as String?
        {
            return string
        }
        return "display-\(displayID)"
    }
}

// MARK: - Window server

/// Window facts straight from the window server. Unlike Accessibility calls
/// these never wait on the app that owns the window, so they are safe to use
/// while a drag is in flight even if that app is busy or hung.
struct ServerWindow {
    let id: CGWindowID
    let pid: pid_t
    let bounds: CGRect
}

enum WindowServer {
    /// Normal, visible windows, front to back.
    static func onScreenWindows() -> [ServerWindow] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { entry in
            guard (entry[kCGWindowLayer as String] as? Int) == 0,
                (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let id = entry[kCGWindowNumber as String] as? CGWindowID,
                let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDict)
            else { return nil }
            return ServerWindow(id: id, pid: pid, bounds: bounds)
        }
    }

    static func windowID(pid: pid_t, frame: CGRect) -> CGWindowID? {
        onScreenWindows().first { $0.pid == pid && Geometry.approximatelyEqual($0.bounds, frame, tolerance: 2) }?.id
    }
}

// MARK: - Accessibility

enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// True once macOS has turned a call down for lack of access. The trusted
    /// answer above can stay "yes" for a running process whose access no
    /// longer works, so the calls themselves are the only reliable signal.
    private(set) static var refused = false
    /// Called on the main queue the first time a call is refused.
    static var onRefused: (() -> Void)?

    /// Every Accessibility call reports its result here.
    static func note(_ error: AXError) {
        guard error == .apiDisabled, !refused else { return }
        refused = true
        Log.write("an Accessibility call was refused for lack of access")
        DispatchQueue.main.async { onRefused?() }
    }

    /// Makes one harmless call to see whether access really works.
    @discardableResult
    static func probe() -> Bool {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(
            AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute as CFString, &value)
        refused = error == .apiDisabled
        return !refused
    }

    /// Asks macOS to list the app under Privacy & Security > Accessibility.
    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// Never let a busy or hung app freeze Snaply: every Accessibility call
    /// made by this process gives up after this long.
    static func configureTimeout() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.5)
    }
}

/// One window of another app, driven through the Accessibility API.
struct AXWindow {
    let element: AXUIElement
    let pid: pid_t

    /// The window that has keyboard focus in the frontmost app.
    static func focused() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return focused(pid: app.processIdentifier)
    }

    static func focused(pid: pid_t) -> AXWindow? {
        let app = AXUIElementCreateApplication(pid)
        let candidates =
            [element(app, kAXFocusedWindowAttribute), element(app, kAXMainWindowAttribute)].compactMap { $0 }
            + windows(of: app)
        guard let window = candidates.first(where: isStandardWindow) else { return nil }
        return AXWindow(element: window, pid: pid)
    }

    /// The window of `pid` currently at `bounds` (as reported by the window server).
    static func find(pid: pid_t, matching bounds: CGRect) -> AXWindow? {
        let app = AXUIElementCreateApplication(pid)
        let all = windows(of: app).map { AXWindow(element: $0, pid: pid) }
        let match = all.first { window in
            window.frame.map { Geometry.approximatelyEqual($0, bounds, tolerance: 3) } ?? false
        }
        return match ?? focused(pid: pid)
    }

    var frame: CGRect? {
        guard let position = AXWindow.point(element, kAXPositionAttribute),
            let size = AXWindow.size(element, kAXSizeAttribute)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    var isFullScreen: Bool {
        AXWindow.bool(element, "AXFullScreen") ?? false
    }

    /// Moves and resizes the window, returning the frame it actually ended up with.
    @discardableResult
    func setFrame(_ target: CGRect, within bounds: CGRect) -> CGRect? {
        // Apps with "enhanced user interface" on (set by some assistive tools,
        // common with Chromium and Electron) animate every change and end up
        // in the wrong place. Switch it off for the duration of the move.
        let app = AXUIElementCreateApplication(pid)
        let enhanced = AXWindow.bool(app, "AXEnhancedUserInterface") ?? false
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer {
            if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
        }

        // Size, then position, then size again: the first resize can be clipped
        // by the display the window is leaving, the second by nothing.
        setSize(target.size)
        setPosition(target.origin)
        setSize(target.size)

        guard var actual = frame else { return nil }
        if abs(actual.width - target.width) > 1 || abs(actual.height - target.height) > 1 {
            // The app refused the size (minimum size, fixed-size window, ...).
            let origin = Geometry.origin(forActualSize: actual.size, target: target, within: bounds)
            if origin != actual.origin {
                setPosition(origin)
                actual = frame ?? actual
            }
        }
        return actual
    }

    func setSize(_ size: CGSize) {
        var value = size
        guard let boxed = AXValueCreate(.cgSize, &value) else { return }
        Accessibility.note(AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, boxed))
    }

    func setPosition(_ point: CGPoint) {
        var value = point
        guard let boxed = AXValueCreate(.cgPoint, &value) else { return }
        Accessibility.note(AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, boxed))
    }

    // MARK: Attribute helpers

    private static func isStandardWindow(_ element: AXUIElement) -> Bool {
        guard string(element, kAXRoleAttribute) == kAXWindowRole else { return false }
        return point(element, kAXPositionAttribute) != nil && size(element, kAXSizeAttribute) != nil
    }

    private static func windows(of app: AXUIElement) -> [AXUIElement] {
        (value(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        Accessibility.note(error)
        return error == .success ? value : nil
    }

    private static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let raw = value(element, attribute), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        return (raw as! AXUIElement)
    }

    private static func bool(_ element: AXUIElement, _ attribute: String) -> Bool? {
        value(element, attribute) as? Bool
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        value(element, attribute) as? String
    }

    private static func point(_ element: AXUIElement, _ attribute: String) -> CGPoint? {
        guard let raw = value(element, attribute), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(raw as! AXValue, .cgPoint, &point) ? point : nil
    }

    private static func size(_ element: AXUIElement, _ attribute: String) -> CGSize? {
        guard let raw = value(element, attribute), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(raw as! AXValue, .cgSize, &size) ? size : nil
    }
}
