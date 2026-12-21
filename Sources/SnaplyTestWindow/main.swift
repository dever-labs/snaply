// A plain window in its own process, for the end-to-end tests to move around.
// Not part of the app. Usage: SnaplyTestWindow [--min WIDTHxHEIGHT]
import AppKit

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = NSWindow(
            contentRect: NSRect(x: 120, y: 160, width: 420, height: 320),
            styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Snaply Test Window"
        window.isReleasedWhenClosed = false
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--min"), index + 1 < arguments.count {
            let parts = arguments[index + 1].split(separator: "x").compactMap { Double($0) }
            if parts.count == 2 { window.minSize = NSSize(width: parts[0], height: parts[1]) }
        }
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)

        // Never outlive the test run that started this process.
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if getppid() == 1 { exit(0) }
        }
    }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
