import AppKit
import SnaplyCore

/// Watches mouse drags and, when a window is being moved with the trigger key
/// held, shows the zones and snaps the window on release. With drop targets
/// turned on, a drag without the key shows a target in each zone instead.
///
/// It only observes events (it cannot delay or swallow input), and it decides
/// that "a window is moving" from window server data rather than by asking the
/// dragged app, so a busy app cannot stall the pointer.
final class DragSnapController {
    var config = Config()

    private let engine: SnapEngine
    private let overlay: OverlayController
    private var monitors: [Any] = []

    /// One mouse-button-down-to-up gesture.
    private struct Gesture {
        let downPoint: CGPoint
        /// Windows under the pointer at mouse down, with their bounds at that time.
        var candidates: [ServerWindow]?
        var moving: ServerWindow?
        var lastSample: TimeInterval = 0
        /// Zones per display, resolved once per gesture.
        var screens: [(screen: ResolvedScreen, zones: [PlacedZone])]?
        var selection: (screen: ScreenGeometry, zones: [PlacedZone])?
        /// The drop target the pointer was already on when the drag began. It
        /// does not count until the pointer has left it, so nudging a window
        /// whose title bar happens to sit on a target does not snap it.
        var startedOn: (screenID: String, zoneID: Int)?
        var checkedStart = false
    }

    private var gesture: Gesture?

    init(engine: SnapEngine, overlay: OverlayController) {
        self.engine = engine
        self.overlay = overlay
    }

    var isRunning: Bool { !monitors.isEmpty }

    /// A window is being dragged with the zones on screen.
    var isShowingZones: Bool { gesture?.moving != nil && overlay.isVisible }

    func start() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(global)
        }
        // Global monitors skip our own windows (Settings, the permission window).
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.handle(event)
            return event
        }) {
            monitors.append(local)
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        cancel()
    }

    func cancel() {
        gesture = nil
        overlay.hide()
    }

    private func handle(_ event: NSEvent) {
        // Snaply's own gesture for moving a window to another desktop is not a drag to snap.
        guard !DesktopMover.isRunning else {
            if gesture != nil { cancel() }
            return
        }
        guard config.enabled else {
            if gesture != nil { cancel() }
            return
        }
        switch event.type {
        case .leftMouseDown:
            overlay.hide()
            engine.cancelRechecks()
            engine.abandonRestore()
            // Note the windows under the pointer right away, so the very first
            // drag event can already tell whether one of them has moved.
            let point = Screens.pointer
            var started = Gesture(downPoint: point)
            started.candidates = WindowServer.onScreenWindows().filter { $0.bounds.contains(point) }
            gesture = started
        case .leftMouseDragged, .flagsChanged:
            guard gesture != nil, event.type == .leftMouseDragged || gesture?.candidates != nil else { return }
            update(flags: event.modifierFlags)
        case .leftMouseUp:
            finish()
        default:
            break
        }
    }

    private func display(for flags: NSEvent.ModifierFlags) -> DragDisplay? {
        let flag: NSEvent.ModifierFlags
        switch config.dragModifier {
        case .shift: flag = .shift
        case .control: flag = .control
        case .option: flag = .option
        case .command: flag = .command
        }
        return config.dragDisplay(triggerKeyHeld: flags.contains(flag))
    }

    private func update(flags: NSEvent.ModifierFlags) {
        guard var current = gesture else { return }
        defer { if gesture != nil { gesture = current } }

        if current.candidates == nil {
            current.candidates = WindowServer.onScreenWindows().filter { $0.bounds.contains(current.downPoint) }
        }
        guard let candidates = current.candidates, !candidates.isEmpty else { return }

        let display = display(for: flags)
        let wanted = display != nil

        if current.moving == nil {
            // Only pay for sampling when the answer matters: the trigger is
            // held, or a snapped window may need its old size back.
            guard wanted || candidates.contains(where: { engine.isRemembered($0.id) }) else { return }
            let now = ProcessInfo.processInfo.systemUptime
            guard now - current.lastSample >= 0.016 else { return }
            current.lastSample = now

            let live = Dictionary(WindowServer.onScreenWindows().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var remaining: [ServerWindow] = []
            for candidate in candidates {
                guard let nowWindow = live[candidate.id] else { continue }
                let sizeChanged =
                    abs(nowWindow.bounds.width - candidate.bounds.width) > 1
                    || abs(nowWindow.bounds.height - candidate.bounds.height) > 1
                if sizeChanged { continue }  // being resized, not moved
                let moved =
                    abs(nowWindow.bounds.minX - candidate.bounds.minX) >= 1
                    || abs(nowWindow.bounds.minY - candidate.bounds.minY) >= 1
                if moved, current.moving == nil {
                    current.moving = candidate
                    Log.write("drag: a window is moving, showing \(display.map { "\($0)" } ?? "nothing")")
                    // Giving a snapped window its old size back talks to its app,
                    // which may be slow to answer. Show the zones first.
                    DispatchQueue.main.async { [engine] in
                        engine.windowLeftZone(
                            id: candidate.id, pid: candidate.pid, boundsAtDragStart: candidate.bounds,
                            boundsNow: nowWindow.bounds)
                    }
                }
                remaining.append(candidate)
            }
            current.candidates = remaining

            // A dragged window follows the pointer point for point. If the pointer
            // has travelled this far and no window came along, this is some other
            // drag (selecting text, a slider, a canvas): stop looking.
            if current.moving == nil {
                let pointer = Screens.pointer
                let travelled = hypot(pointer.x - current.downPoint.x, pointer.y - current.downPoint.y)
                if travelled > 24 {
                    current.candidates = []
                    Log.write("drag: pointer moved \(Int(travelled)) pt and no window followed, not a window drag")
                }
            }
        }

        guard current.moving != nil else { return }
        guard let display else {
            current.selection = nil
            overlay.hide()
            return
        }

        if current.screens == nil {
            current.screens = Screens.all().map { ($0, engine.placedZones(on: $0.geometry)) }
        }
        guard let screens = current.screens else { return }
        let pointer = Screens.pointer
        let active = Geometry.screen(at: pointer, in: screens.map(\.screen.geometry))
        if !current.checkedStart {
            current.checkedStart = true
            if let screen = Geometry.screen(at: current.downPoint, in: screens.map(\.screen.geometry)),
                let entry = screens.first(where: { $0.screen.geometry.id == screen.id }),
                let zone = Geometry.zone(withDropTargetAt: current.downPoint, in: entry.zones)
            {
                current.startedOn = (screen.id, zone.id)
            }
        }
        var hit: [PlacedZone] = []
        if let active, let entry = screens.first(where: { $0.screen.geometry.id == active.id }) {
            switch display {
            case .zones:
                let threshold = max(CGFloat(config.gap) / 2 + 4, 12)
                hit = Geometry.zones(at: pointer, in: entry.zones, spanThreshold: threshold)
            case .targets:
                let zone = Geometry.zone(withDropTargetAt: pointer, in: entry.zones)
                if let started = current.startedOn, started.screenID != active.id || started.zoneID != zone?.id {
                    current.startedOn = nil
                }
                if let zone, current.startedOn == nil { hit = [zone] }
            }
            current.selection = hit.isEmpty ? nil : (active, hit)
        } else {
            current.selection = nil
            current.startedOn = nil
        }
        let visible = config.showOverlayOnAllDisplays ? screens : screens.filter { $0.screen.geometry.id == active?.id }
        overlay.show(visible, activeScreenID: active?.id, highlighted: Set(hit.map(\.id)), display: display)
    }

    private func finish() {
        var snapped = false
        defer {
            // Not dropped into a zone: the window may still be owed its old size.
            if !snapped { engine.finishRestore() }
            cancel()
        }
        guard let current = gesture, overlay.isVisible, let moving = current.moving,
            let selection = current.selection, let target = Geometry.union(selection.zones)
        else {
            if gesture?.moving != nil { Log.write("drag: dropped outside a zone or target") }
            return
        }
        Log.write("drag: dropped on zone \(selection.zones.map { "\($0.id)" }.joined(separator: "+"))")
        // Where the window server says the window is right now; fall back to the focused window.
        let live = WindowServer.onScreenWindows().first { $0.id == moving.id }
        guard let window = AXWindow.find(pid: moving.pid, matching: live?.bounds ?? moving.bounds),
            let frame = window.frame
        else {
            Log.write("drag: the dropped window could not be found through Accessibility")
            return
        }
        snapped = true
        engine.snap(window, from: frame, to: target, on: selection.screen, windowID: moving.id, recheck: true)
    }
}
