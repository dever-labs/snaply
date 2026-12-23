import AppKit
import SnaplyCore

typealias SnapAction = ShortcutAction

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
        let pid: pid_t
        /// Nil when the app did not answer while its window was being dragged.
        var window: AXWindow?
        let size: CGSize
    }

    private var pendingRestore: PendingRestore?
    private var restoreGeneration = 0

    func placedZones(on screen: ScreenGeometry) -> [PlacedZone] {
        let layout = config.layout(forDisplay: screen.id, aspectRatio: screen.aspectRatio, connected: Screens.connectedIDs)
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
        case .nextDisplay, .previousDisplay:
            return move(window, at: frame, from: screen, zones: placed, in: screens, step: action == .nextDisplay ? 1 : -1)
        case .nextLayout, .layout:
            return false  // changes the config: handled by the app delegate
        }
        guard let target else {
            NSSound.beep()
            return false
        }
        let id = WindowServer.windowID(pid: window.pid, frame: frame)
        snap(window, from: frame, to: target.frame, on: screen, windowID: id, recheck: false)
        return true
    }

    /// Sends a window to the next or previous display.
    private func move(
        _ window: AXWindow, at frame: CGRect, from screen: ScreenGeometry, zones: [PlacedZone],
        in screens: [ScreenGeometry], step: Int
    ) -> Bool {
        guard let destination = Geometry.screen(after: screen, in: screens, step: step) else {
            NSSound.beep()
            return false
        }
        let target = Geometry.frame(
            moving: frame, from: screen, zones: zones, to: destination, zones: placedZones(on: destination))
        let id = WindowServer.windowID(pid: window.pid, frame: frame)
        if target.zone != nil {
            snap(window, from: frame, to: target.frame, on: destination, windowID: id, recheck: false)
        } else {
            // Not in a zone: it only changes display, so there is no size to remember.
            recheckGeneration += 1
            window.setFrame(target.frame, within: destination.visibleFrame)
            Log.write("moved to another display, \(Log.describe(target.frame))")
        }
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
        guard let result = window.setFrame(target, within: screen.visibleFrame) else {
            Log.write("snap to \(Log.describe(target)) failed: the window did not answer")
            return
        }
        Log.write("snap from \(Log.describe(current)) to \(Log.describe(target)), window is now \(Log.describe(result))")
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
                Log.write("window moved after the snap to \(Log.describe(now)), putting it back")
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
            Geometry.approximatelyEqual(remembered.snappedFrame, boundsAtDragStart, tolerance: 4)
        else { return }
        // An app that is busy with the drag may not answer. The size is then
        // still owed, not forgotten: it is given back at the drop, or carried
        // over if the window is dropped into a zone.
        guard let window = AXWindow.find(pid: pid, matching: boundsNow) else {
            Log.write("restore: the window did not answer during the drag, trying again at the drop")
            pendingRestore = PendingRestore(id: id, pid: pid, window: nil, size: remembered.originalSize)
            return
        }
        window.setSize(remembered.originalSize)
        // macOS clips a resize at the edge of the display, so a window leaving
        // a zone on the right or bottom edge cannot grow back where it is.
        // Finish the job when it is dropped. The same when the result cannot be read.
        let restored = window.frame.map { SnapEngine.sameSize($0.size, remembered.originalSize) } ?? false
        if !restored {
            pendingRestore = PendingRestore(id: id, pid: pid, window: window, size: remembered.originalSize)
        }
    }

    /// The drag ended outside a zone: give the window the rest of its old
    /// size, now that it is where the user wants it.
    ///
    /// Not while it is being dragged. During a drag an app is behind on where
    /// its window is, and a resize puts the window back at that older
    /// position, so repeated attempts pull it away from the pointer.
    func finishRestore() {
        guard pendingRestore != nil else { return }
        restoreGeneration += 1
        let generation = restoreGeneration
        // Twice: right after the drop the app may still be catching up.
        let delays = [0.05, 0.3]
        for delay in delays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.restoreGeneration == generation, var pending = self.pendingRestore else { return }
                if pending.window == nil,
                    let bounds = WindowServer.onScreenWindows().first(where: { $0.id == pending.id })?.bounds
                {
                    pending.window = AXWindow.find(pid: pending.pid, matching: bounds)
                    self.pendingRestore = pending
                }
                if let window = pending.window, let frame = window.frame, !SnapEngine.sameSize(frame.size, pending.size) {
                    window.setSize(pending.size)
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
