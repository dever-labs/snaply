import AppKit
import ApplicationServices
import XCTest

@testable import SnaplyApp
import SnaplyCore

struct E2EError: Error, CustomStringConvertible {
    let description: String
}

/// Shared plumbing for tests that drive real windows.
enum E2E {
    /// CI sets SNAPLY_E2E=required: there a missing precondition is a failure,
    /// not a skip, so the suite can never pass by silently doing nothing.
    static var required: Bool { ProcessInfo.processInfo.environment["SNAPLY_E2E"] == "required" }

    static func checkPreconditions() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        var problem: String?
        if !AXIsProcessTrusted() {
            problem = "Accessibility is not granted to the process running the tests (the terminal or IDE)."
        } else if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.deverlabs.snaply").isEmpty {
            problem = "Snaply itself is running and would react to the same drags. Quit it first."
        }
        guard let problem else { return }
        if required { throw E2EError(description: problem) }
        throw XCTSkip(problem)
    }

    /// Runs the app's event loop so event monitors, hot keys and timers fire.
    static func pump(_ seconds: TimeInterval) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if let event = NSApp.nextEvent(
                matching: .any, until: Date().addingTimeInterval(0.01), inMode: .default, dequeue: true)
            {
                NSApp.sendEvent(event)
            }
        }
    }

    @discardableResult
    static func wait(_ timeout: TimeInterval, until condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if condition() { return true }
            pump(0.05)
        }
        return condition()
    }

    static var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }
}

/// A window in another process: the SnaplyTestWindow helper.
final class TestWindow {
    let process = Process()
    private(set) var window: AXWindow!

    var pid: pid_t { process.processIdentifier }

    init(minimumSize: CGSize? = nil) throws {
        let directory = Bundle(for: TestWindow.self).bundleURL.deletingLastPathComponent()
        process.executableURL = directory.appendingPathComponent("SnaplyTestWindow")
        if let minimumSize {
            process.arguments = ["--min", "\(Int(minimumSize.width))x\(Int(minimumSize.height))"]
        }
        try process.run()
        let found = E2E.wait(15) {
            guard let candidate = AXWindow.focused(pid: self.pid), candidate.frame != nil else { return false }
            self.window = candidate
            return true
        }
        guard found else {
            process.terminate()
            throw E2EError(description: "The test window did not appear, or Accessibility could not see it.")
        }
        E2E.pump(0.3)
    }

    var frame: CGRect { window.frame ?? .null }

    /// What the window server says, which is what drag detection relies on.
    var serverWindow: ServerWindow? {
        WindowServer.onScreenWindows().first { $0.pid == pid }
    }

    func activate() {
        let app = NSRunningApplication(processIdentifier: pid)
        if #available(macOS 14, *) {
            app?.activate()
        } else {
            app?.activate(options: [.activateIgnoringOtherApps])
        }
        E2E.wait(5) { NSWorkspace.shared.frontmostApplication?.processIdentifier == self.pid }
        E2E.pump(0.2)
    }

    func close() {
        guard process.isRunning else { return }
        process.terminate()
        process.waitUntilExit()
    }
}

/// Synthetic mouse and keyboard input, posted where real input enters the system.
enum Input {
    private static let source = CGEventSource(stateID: .hidSystemState)

    static func mouse(_ type: CGEventType, at point: CGPoint, flags: CGEventFlags = []) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
        else { return }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    static func key(_ code: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    /// Drags with the left button from one point to another, the way a hand does:
    /// press, move in small steps, pause, release.
    static func drag(
        from start: CGPoint, to end: CGPoint, flags: CGEventFlags = [], beforeRelease: () -> Void = {}
    ) {
        let shift: CGKeyCode = 56
        if flags.contains(.maskShift) { key(shift, down: true, flags: .maskShift) }
        mouse(.mouseMoved, at: start, flags: flags)
        E2E.pump(0.2)
        mouse(.leftMouseDown, at: start, flags: flags)
        E2E.pump(0.2)
        let steps = 24
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let point = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            mouse(.leftMouseDragged, at: point, flags: flags)
            E2E.pump(0.03)
        }
        E2E.pump(0.3)
        beforeRelease()
        mouse(.leftMouseUp, at: end, flags: flags)
        if flags.contains(.maskShift) { key(shift, down: false) }
    }
}

func assertFrame(
    _ actual: CGRect, equals expected: CGRect, tolerance: CGFloat = 3, _ message: String = "",
    file: StaticString = #filePath, line: UInt = #line
) {
    XCTAssertTrue(
        Geometry.approximatelyEqual(actual, expected, tolerance: tolerance),
        "\(message) expected \(expected), got \(actual) (macOS \(E2E.osVersion))", file: file, line: line)
}
