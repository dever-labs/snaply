import AppKit
import SnaplyCore

/// The translucent zone preview shown while a window is being dragged.
final class OverlayController {
    /// Kept between drags: creating a window the size of a display is the
    /// slowest part of showing the zones.
    private var windows: [String: OverlayWindow] = [:]

    private(set) var isVisible = false

    private struct Shown {
        let screens: [(screen: ResolvedScreen, zones: [PlacedZone])]
        let activeScreenID: String?
        let highlighted: Set<Int>
        let display: DragDisplay
    }
    /// What is on screen now, to draw it again after a change of desktop.
    private var shown: Shown?
    private var spaceObserver: NSObjectProtocol?

    init() {
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.activeSpaceChanged() }
    }

    deinit {
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
    }

    /// A kept window can stay behind on the desktop (Space) it was first shown
    /// on, although it is set to join all of them: the zones then work on the
    /// other desktops but cannot be seen. A new window always appears on the
    /// desktop in front, so the kept ones are dropped when the desktop changes,
    /// and drawn again at once if a drag is showing zones (a window can be
    /// carried to another desktop mid-drag).
    func activeSpaceChanged() {
        windows.values.forEach { $0.orderOut(nil) }
        windows.removeAll()
        if isVisible, let shown {
            show(shown.screens, activeScreenID: shown.activeScreenID, highlighted: shown.highlighted, display: shown.display)
        }
    }

    /// Number of overlay windows currently kept; for tests.
    var windowCount: Int { windows.count }

    /// Shows (or updates) the zones on the given displays. `highlighted` are the
    /// zone ids the pointer currently selects on `activeScreenID`.
    func show(
        _ screens: [(screen: ResolvedScreen, zones: [PlacedZone])], activeScreenID: String?, highlighted: Set<Int>,
        display: DragDisplay = .zones
    ) {
        var stale = Set(windows.keys)
        for entry in screens {
            let id = entry.screen.geometry.id
            stale.remove(id)
            let window = windows[id] ?? makeWindow(for: entry.screen)
            windows[id] = window
            window.zoneView.update(
                zones: entry.zones,
                origin: entry.screen.geometry.frame.origin,
                highlighted: id == activeScreenID ? highlighted : [],
                display: display)
            if window.frame != entry.screen.screen.frame { window.setFrame(entry.screen.screen.frame, display: false) }
            if !window.isVisible { window.orderFrontRegardless() }
        }
        for id in stale { windows[id]?.orderOut(nil) }
        isVisible = !screens.isEmpty
        shown = isVisible
            ? Shown(screens: screens, activeScreenID: activeScreenID, highlighted: highlighted, display: display) : nil
    }

    func hide() {
        guard isVisible else { return }
        windows.values.forEach { $0.orderOut(nil) }
        isVisible = false
        shown = nil
    }

    /// Displays changed: drop the cached windows, they are rebuilt on demand.
    func reset() {
        windows.values.forEach { $0.orderOut(nil) }
        windows.removeAll()
        isVisible = false
        shown = nil
    }

    private func makeWindow(for screen: ResolvedScreen) -> OverlayWindow {
        let window = OverlayWindow(
            contentRect: screen.screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        window.setFrame(screen.screen.frame, display: false)
        return window
    }
}

final class OverlayWindow: NSPanel {
    let zoneView = OverlayView()

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backing, defer: flag)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = .floating
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = zoneView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class OverlayView: NSView {
    private var zones: [PlacedZone] = []
    private var origin: CGPoint = .zero
    private var highlighted: Set<Int> = []
    private var display = DragDisplay.zones

    override var isFlipped: Bool { true }

    func update(zones: [PlacedZone], origin: CGPoint, highlighted: Set<Int>, display: DragDisplay = .zones) {
        guard
            zones != self.zones || origin != self.origin || highlighted != self.highlighted || display != self.display
        else { return }
        self.zones = zones
        self.origin = origin
        self.highlighted = highlighted
        self.display = display
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let accent = NSColor.controlAccentColor
        for zone in zones {
            let rect = zone.frame.offsetBy(dx: -origin.x, dy: -origin.y).insetBy(dx: 1.5, dy: 1.5)
            let active = highlighted.contains(zone.id)
            // With drop targets only the zone about to be used is shown in full.
            if display == .targets, !active {
                let target = Geometry.dropTarget(in: zone.frame).offsetBy(dx: -origin.x, dy: -origin.y)
                ZoneDrawing.draw(id: zone.id, in: target, accent: accent, emphasized: false, dimmedLabel: false, fill: 0.3)
                continue
            }
            ZoneDrawing.draw(id: zone.id, in: rect, accent: accent, emphasized: active, dimmedLabel: !active)
        }
    }
}

/// Shared look for zones in the drag overlay and the editor.
enum ZoneDrawing {
    static func draw(id: Int, in rect: CGRect, accent: NSColor, emphasized: Bool, dimmedLabel: Bool, caption: String? = nil, fill: CGFloat? = nil) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        accent.withAlphaComponent(fill ?? (emphasized ? 0.45 : 0.14)).setFill()
        path.fill()
        accent.withAlphaComponent(emphasized ? 1 : 0.7).setStroke()
        path.lineWidth = emphasized ? 3 : 2
        path.stroke()

        let fontSize = min(max(min(rect.width, rect.height) * 0.3, 18), 96)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
        shadow.shadowBlurRadius = 6
        let label = NSAttributedString(
            string: "\(id)",
            attributes: [
                .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: NSColor.white.withAlphaComponent(dimmedLabel ? 0.75 : 1),
                .shadow: shadow,
            ])
        let size = label.size()
        label.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))

        if let caption {
            let text = NSAttributedString(
                string: caption,
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                    .foregroundColor: NSColor.white.withAlphaComponent(0.9),
                    .shadow: shadow,
                ])
            let captionSize = text.size()
            if captionSize.width < rect.width - 12, rect.height > size.height + captionSize.height + 24 {
                text.draw(at: CGPoint(x: rect.midX - captionSize.width / 2, y: rect.midY + size.height / 2 + 2))
            }
        }
    }
}
