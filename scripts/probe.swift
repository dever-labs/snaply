// Temporary: reports what a CI runner lets a process observe and do.
import AppKit
import ApplicationServices
import Carbon

func line(_ k: String, _ v: Any) { print("PROBE \(k): \(v)") }
let v = ProcessInfo.processInfo.operatingSystemVersion
line("os", "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)")
line("axTrusted", AXIsProcessTrusted())
line("screens", NSScreen.screens.map { "\(Int($0.frame.width))x\(Int($0.frame.height))" })
if let s = NSScreen.screens.first, let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
    line("displayUUID", CGDisplayCreateUUIDFromDisplayID(n) != nil)
}
let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
line("windowListCount", info.count)
line("windowListKeys", info.first.map { $0.keys.sorted().joined(separator: ",") } ?? "none")
for key in ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator"] {
    line("pref.\(key)", CFPreferencesCopyAppValue(key as CFString, "com.apple.WindowManager" as CFString).map { "\($0)" } ?? "unset")
}
var ref: EventHotKeyRef?
let status = RegisterEventHotKey(UInt32(kVK_ANSI_1), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x534E5059, id: 1), GetApplicationEventTarget(), 0, &ref)
line("hotkeyRegister", status)

// A real window of another app: can we read and set its frame?
let cfg = NSWorkspace.OpenConfiguration()
let sem = DispatchSemaphore(value: 0)
var pid: pid_t = 0
NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/TextEdit.app"), configuration: cfg) { app, err in
    pid = app?.processIdentifier ?? 0
    line("launchTextEdit", err.map { "\($0)" } ?? "ok pid \(pid)")
    sem.signal()
}
_ = sem.wait(timeout: .now() + 20)
sleep(4)
// Make sure it has a document window.
let script = Process()
script.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
script.arguments = ["-e", "tell application \"TextEdit\" to make new document"]
try? script.run(); script.waitUntilExit()
line("osascriptNewDocument", script.terminationStatus)
sleep(3)
let after = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
let mine = after.filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
line("textEditServerWindows", mine.count)
if pid != 0 {
    let app = AXUIElementCreateApplication(pid)
    var value: CFTypeRef?
    let e = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
    line("axWindowsError", e.rawValue)
    if let windows = value as? [AXUIElement], let w = windows.first {
        line("axWindows", windows.count)
        var size = CGSize(width: 500, height: 400), pos = CGPoint(x: 120, y: 90)
        let s1 = AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
        let s2 = AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &pos)!)
        line("axSetSize", s1.rawValue); line("axSetPosition", s2.rawValue)
        usleep(500_000)
        var pv: CFTypeRef?, sv: CFTypeRef?
        AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &pv)
        AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sv)
        var rp = CGPoint.zero, rs = CGSize.zero
        if let pv { AXValueGetValue(pv as! AXValue, .cgPoint, &rp) }
        if let sv { AXValueGetValue(sv as! AXValue, .cgSize, &rs) }
        line("axFrameAfter", "\(rp) \(rs)")
        let again = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let b = again.first { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }?[kCGWindowBounds as String]
        line("serverBoundsAfter", b.map { "\($0)" } ?? "none")
    }
}
