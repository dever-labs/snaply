import AppKit
import SnaplyCore

enum SnapAction: Equatable {
    case zone(Int)
    case next
    case previous
}

/// Puts windows into zones and remembers what size they had before.
final class SnapEngine {
    var config = Config()

    private struct Memory {
        var originalSize: CGSize
        var snappedFrame: CGRect
    }

    /// Bumped whenever a new mouse gesture starts, so follow-up checks from an
    /// earlier snap never fight a window the user has picked up again.
    private var recheckGeneration = 0

    func cancelRechecks() {
        recheckGeneration += 1
    }

    /// Pre-snap sizes, keyed by window server id.
    private var memory: [CGWindowID: Memory] = [:]

    /// A window that left its zone but could not take its old size back yet.
    private struct PendingRestore {
        let id: CGWindowID
        let window: AXWindow
        let size: CGSize
        var lastOrigin: CGPoint
        var lastAttempt: TimeInterval
    }

    private var pendingRestore: PendingRestore?
    private var restoreGeneration = 0

    func placedZones(on screen: ScreenGeometry) -> [PlacedZone] {
        let layout = config.layout(forDisplay: screen.id, aspectRatio: screen.aspectRatio)
        return Geometry.place(layout, on: screen, gap: config.gap)
    }

    /// Keyboard and menu entry point: acts on the focused window.
    @discardableResult
    func perform(_ action: SnapAction) -> Bool {
        guard let window = AXWindow.focused(), !window.isFullScreen, let frame = window.frame else {
            NSSound.beep()
            return false
        }
        let screens = Screens.all().map(\.geometry)
        guard let screen = Geometry.screen(for: frame, in: screens) else { return false }
        let placed = placedZones(on: screen)
        let target: PlacedZone?
        switch action {
        case .zone(let id): target = placed.first { $0.id == id }
        case .next: target = Geometry.neighbour(of: frame, in: placed, step: 1)
        case .previous: target = Geometry.neighbour(of: frame, in: placed, step: -1)
        }
        guard let target else {
            NSSound.beep()
            return false
        }
        let id = WindowServer.windowID(pid: window.pid, frame: frame)
        snap(window, from: frame, to: target.frame, on: screen, windowID: id, recheck: false)
        return true
    }

    /// - Parameter recheck: after a drag, something else may place the window
    ///   once more when the mouse button comes up and undo the snap: the app
    ///   itself, or macOS' own edge tiling, which animates the window into a
    ///   half or quarter of the screen over roughly half a second. Look again
    ///   a few times and put the window back if that happened.
    func snap(
        _ window: AXWindow, from current: CGRect, to target: CGRect, on screen: ScreenGeometry,
        windowID: CGWindowID?, recheck: Bool
    ) {
        // Any new snap, by drag or shortcut, supersedes follow-up checks from an
        // earlier one; otherwise they would pull the window back to the old zone.
        recheckGeneration += 1
        let generation = recheckGeneration
        guard let result = window.setFrame(target, within: screen.visibleFrame) else { return }
        if let id = windowID {
            if let pending = pendingRestore, pending.id == id {
                // Picked up from a zone and dropped into another before its old size fitted.
                memory[id] = Memory(originalSize: pending.size, snappedFrame: result)
                pendingRestore = nil
            } else if let existing = memory[id], Geometry.approximatelyEqual(existing.snappedFrame, current, tolerance: 4) {
                // Zone to zone: keep the size from before the first snap.
                memory[id] = Memory(originalSize: existing.originalSize, snappedFrame: result)
            } else {
                memory[id] = Memory(originalSize: current.size, snappedFrame: result)
            }
            pruneMemory()
        }
        guard recheck else { return }
        var expected = result
        for delay in [0.08, 0.3, 0.6, 1.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.recheckGeneration == generation,
                    let now = window.frame, !Geometry.approximatelyEqual(now, expected, tolerance: 2)
                else { return }
                if let again = window.setFrame(target, within: screen.visibleFrame) {
                    expected = again
                    if let id = windowID { self.memory[id]?.snappedFrame = again }
                }
            }
        }
    }

    func isRemembered(_ id: CGWindowID) -> Bool {
        memory[id] != nil
    }

    /// Called when a window starts being dragged. If it was sitting in a zone,
    /// give it back the size it had before it was snapped.
    func windowLeftZone(id: CGWindowID, pid: pid_t, boundsAtDragStart: CGRect, boundsNow: CGRect) {
        guard let remembered = memory.removeValue(forKey: id) else { return }
        guard config.restoreSizeOnUnsnap,
            Geometry.approximatelyEqual(remembered.snappedFrame, boundsAtDragStart, tolerance: 4),
            let window = AXWindow.find(pid: pid, matching: boundsNow)
        else { return }
        window.setSize(remembered.originalSize)
        print("RESTORE first: boundsNow \(boundsNow) ax after \(String(describing: window.frame))")
        // macOS clips a resize at the edge of the display. A window leaving a
        // zone on the right or bottom edge cannot grow back where it is, so
        // keep trying while the drag makes room.
        if let now = window.frame, !SnapEngine.sameSize(now.size, remembered.originalSize) {
            pendingRestore = PendingRestore(
                id: id, window: window, size: remembered.originalSize, lastOrigin: now.origin,
                lastAttempt: ProcessInfo.processInfo.systemUptime)
        }
    }

    /// Tries again to give a dragged window its old size. Called while the
    /// drag goes on, and one last time (`final`) when the button comes up.
    func continueRestore(final: Bool = false) {
        guard var pending = pendingRestore else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard final || now - pending.lastAttempt >= 0.1 else { return }
        guard let frame = pending.window.frame else {
            print("RESTORE read failed final=\(final)")
            abandonRestore()
            return
        }
        if !SnapEngine.sameSize(frame.size, pending.size), final || frame.origin != pending.lastOrigin {
            pending.window.setSize(pending.size)
        }
        print("RESTORE retry final=\(final): ax before \(frame) after \(String(describing: pending.window.frame)) server \(String(describing: WindowServer.onScreenWindows().first { $0.id == pending.id }?.bounds))")
        pending.lastOrigin = frame.origin
        pending.lastAttempt = now
        pendingRestore = pending
        guard final else { return }

        // While it is being dragged, an app can be behind on where its window
        // is, and clips the resize against the old position. Look again once
        // it has caught up, unless the user has started something new.
        restoreGeneration += 1
        let generation = restoreGeneration
        let delays = [0.15, 0.5]
        for delay in delays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.restoreGeneration == generation, let pending = self.pendingRestore else { print("RESTORE late: gone"); return }
                print("RESTORE late \(delay): ax \(String(describing: pending.window.frame)) server \(String(describing: WindowServer.onScreenWindows().first { $0.id == pending.id }?.bounds))")
                if let frame = pending.window.frame, !SnapEngine.sameSize(frame.size, pending.size) {
                    pending.window.setSize(pending.size)
                }
                if delay == delays.last { self.pendingRestore = nil }
            }
        }
    }

    func abandonRestore() {
        restoreGeneration += 1
        pendingRestore = nil
    }

    private static func sameSize(_ a: CGSize, _ b: CGSize) -> Bool {
        abs(a.width - b.width) <= 1 && abs(a.height - b.height) <= 1
    }

    private func pruneMemory() {
        guard memory.count > 48 else { return }
        let alive = Set(WindowServer.onScreenWindows().map(\.id))
        memory = memory.filter { alive.contains($0.key) }
    }
}
