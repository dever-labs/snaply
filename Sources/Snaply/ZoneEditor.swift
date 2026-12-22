import AppKit
import SnaplyCore

/// Full-screen editor for one layout, drawn over the display it is for so
/// zones are edited at their real size and position.
final class ZoneEditor: NSObject, NSWindowDelegate {
    private let window: EditorWindow
    private let panel: NSPanel
    private let canvas: EditorCanvas
    private let nameField = NSTextField()
    private let layoutID: String
    private let original: Layout
    /// The display this editor covers.
    let displayID: String
    private let overlapBox = NSButton(checkboxWithTitle: "Allow overlapping zones", target: nil, action: nil)
    private var numberFields: [EditorGeometry.Field: NSTextField] = [:]
    private let undoButton = NSButton(title: "Undo", target: nil, action: nil)
    private let redoButton = NSButton(title: "Redo", target: nil, action: nil)
    private var applyingNumber = false
    private var onFinish: ((Layout?) -> Void)?

    init(screen: ResolvedScreen, layout: Layout, onFinish: @escaping (Layout?) -> Void) {
        self.layoutID = layout.id
        self.displayID = screen.geometry.id
        self.onFinish = onFinish

        let frame = screen.screen.frame
        let area = screen.geometry.visibleFrame.offsetBy(dx: -screen.geometry.frame.minX, dy: -screen.geometry.frame.minY)
        // Show zones as they really land on this display, locked sizes applied.
        let shown = Geometry.resolvingFixedSizes(layout.zones, area: area.size)
        canvas = EditorCanvas(frame: CGRect(origin: .zero, size: frame.size), area: area, zones: shown)
        original = Layout(id: layout.id, name: layout.name, zones: shown, allowOverlap: layout.allowOverlap)

        window = EditorWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.setFrame(frame, display: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        window.contentView = canvas

        panel = NSPanel(
            contentRect: CGRect(x: 0, y: 0, width: 420, height: 10), styleMask: [.titled, .utilityWindow],
            backing: .buffered, defer: false)
        panel.title = "Edit Layout — \(screen.geometry.name)"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false

        super.init()

        canvas.allowOverlap = layout.allowOverlap
        canvas.onSave = { [weak self] in self?.finish(save: true) }
        canvas.onCancel = { [weak self] in self?.finish(save: false) }
        canvas.onChange = { [weak self] in self?.refreshPanel() }
        buildPanel(layoutName: layout.name)
        refreshPanel()

        let visible = screen.screen.visibleFrame
        panel.setFrameOrigin(
            CGPoint(x: visible.midX - panel.frame.width / 2, y: visible.maxY - panel.frame.height - 40))
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.addChildWindow(panel, ordered: .above)
        panel.orderFront(nil)
        window.makeFirstResponder(canvas)
    }

    func close() {
        finish(save: false)
    }

    /// The layout as it stands in the editor right now.
    var draft: Layout {
        let name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return Layout(
            id: layoutID, name: name.isEmpty ? "Untitled" : name, zones: canvas.zones, allowOverlap: canvas.allowOverlap)
    }

    var hasChanges: Bool { draft != original }

    /// Takes the editor off screen without saving or cancelling and hands back
    /// the work in progress, so it can be reopened or offered for saving.
    func detach() -> Layout {
        let current = draft
        onFinish = nil
        hideWindows()
        return current
    }

    private func hideWindows() {
        window.removeChildWindow(panel)
        panel.orderOut(nil)
        window.orderOut(nil)
    }

    private func finish(save: Bool) {
        // A number still being typed counts.
        if save, let editing = numberFields.values.first(where: { $0.currentEditor() != nil }) { numberEntered(editing) }
        var result: Layout?
        if save {
            guard !canvas.zones.isEmpty else {
                NSSound.beep()
                return
            }
            result = draft.sanitized()
        }
        hideWindows()
        let callback = onFinish
        onFinish = nil
        callback?(result)
    }

    // MARK: Panel

    private func buildPanel(layoutName: String) {
        nameField.stringValue = layoutName
        nameField.placeholderString = "Layout name"

        let templates = NSPopUpButton(frame: .zero, pullsDown: true)
        templates.addItem(withTitle: "Start from Template")
        for (index, template) in Templates.all().enumerated() {
            templates.addItem(withTitle: template.name)
            templates.lastItem?.tag = index
        }
        templates.target = self
        templates.action = #selector(applyTemplate(_:))

        let splitV = NSButton(title: "Split ◫", target: self, action: #selector(splitVertically))
        splitV.toolTip = "Split the selected zone into left and right halves"
        let splitH = NSButton(title: "Split ⊟", target: self, action: #selector(splitHorizontally))
        splitH.toolTip = "Split the selected zone into top and bottom halves"
        let lock = NSButton(title: "Lock Width", target: self, action: #selector(toggleFixedWidth))
        lock.toolTip =
            "Keep the selected zone at its current width in points on every display that is wide enough. "
            + "Its neighbours share the remaining space. Click again to unlock."
        let lockHeight = NSButton(title: "Lock Height", target: self, action: #selector(toggleFixedHeight))
        lockHeight.toolTip =
            "Keep the selected zone at its current height in points on every display that is tall enough. "
            + "The zones above and below share the remaining space. Click again to unlock."
        let delete = NSButton(title: "Delete", target: self, action: #selector(deleteZone))
        let clear = NSButton(title: "Clear", target: self, action: #selector(clearZones))

        let hint = NSTextField(
            wrappingLabelWithString:
                "Drag on empty space to draw a zone. Drag a zone onto another to swap them, or into free space to move it. Drag an edge to resize; zones sharing that edge resize with it. "
                + "Press 1–9 to renumber the selected zone, ⌫ to delete it, ⌘Z to undo. Type exact numbers for the selected zone in the fields above. Edges stick to other zones and to halves, thirds and quarters. "
                + "Lock Width and Lock Height keep a zone the same size in points on other displays that are large enough."
        )
        hint.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancelEditing))
        cancel.keyEquivalent = "\u{1b}"
        let save = NSButton(title: "Save", target: self, action: #selector(saveEditing))
        // No Return key equivalent: in a number field Return applies the number.
        // With the zones in focus, Return and ⌘S save.
        save.toolTip = "Return or ⌘S"

        var numberViews: [NSView] = []
        let labels: [(EditorGeometry.Field, String, String)] = [
            (.x, "X", "Left edge, in points from the left of the usable area"),
            (.y, "Y", "Top edge, in points from the top of the usable area"),
            (.width, "W", "Width in points on this display"), (.height, "H", "Height in points on this display"),
        ]
        for (field, label, help) in labels {
            let input = NSTextField()
            input.alignment = .right
            input.placeholderString = "–"
            input.toolTip = help
            input.target = self
            input.action = #selector(numberEntered(_:))
            // Also when the field is left by Tab or a click: a typed number is never dropped silently.
            input.cell?.sendsActionOnEndEditing = true
            input.tag = EditorGeometry.Field.allCases.firstIndex(of: field) ?? 0
            input.widthAnchor.constraint(equalToConstant: 62).isActive = true
            numberFields[field] = input
            numberViews += [NSTextField(labelWithString: label), input]
        }
        numberViews.append(NSTextField(labelWithString: "pt"))
        undoButton.target = self
        undoButton.action = #selector(undoEdit)
        undoButton.toolTip = "⌘Z"
        redoButton.target = self
        redoButton.action = #selector(redoEdit)
        redoButton.toolTip = "⇧⌘Z"
        let numberSpacer = NSView()
        numberSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let numberRow = NSStackView(views: numberViews + [numberSpacer, undoButton, redoButton])

        overlapBox.target = self
        overlapBox.action = #selector(toggleOverlap)
        overlapBox.state = canvas.allowOverlap ? .on : .off
        overlapBox.toolTip =
            "Off: zones stay side by side and shared edges move together. On: zones can be placed on top of or inside each other."

        let nameRow = NSStackView(views: [NSTextField(labelWithString: "Name"), nameField])
        let toolRow = NSStackView(views: [templates, splitV, splitH, lock, lockHeight, delete, clear])
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttonRow = NSStackView(views: [spacer, cancel, save])

        let stack = NSStackView(views: [nameRow, toolRow, numberRow, overlapBox, hint, buttonRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        for row in [nameRow, toolRow, numberRow, buttonRow] as [NSView] {
            row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -28).isActive = true
        }
        hint.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -28).isActive = true

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 540),
        ])
        panel.contentView = content
        panel.setContentSize(content.fittingSize)
    }

    @objc private func applyTemplate(_ sender: NSPopUpButton) {
        guard let item = sender.selectedItem, sender.indexOfSelectedItem > 0 else { return }
        let templates = Templates.all()
        guard templates.indices.contains(item.tag) else { return }
        canvas.replaceZones(templates[item.tag].zones)
    }

    /// Shows the selected zone's numbers and what can be undone.
    private func refreshPanel() {
        let values = canvas.selectedPoints
        for (field, input) in numberFields {
            // Leave a field alone while it is being typed in.
            guard input.currentEditor() == nil else { continue }
            input.isEnabled = values != nil
            input.stringValue = values?[field].map { String(Int($0)) } ?? ""
        }
        undoButton.isEnabled = canvas.canUndo
        redoButton.isEnabled = canvas.canRedo
    }

    @objc private func numberEntered(_ sender: NSTextField) {
        let fields = EditorGeometry.Field.allCases
        // Ending the edit below sends this action once more.
        guard fields.indices.contains(sender.tag), !applyingNumber else { return }
        applyingNumber = true
        defer { applyingNumber = false }
        let text = sender.stringValue.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        let shown = canvas.selectedPoints?[fields[sender.tag]].map { String(Int($0)) }
        if let value = Double(text) {
            // Leaving a field untouched must not move anything: the fields show whole points.
            if text != shown { canvas.setSelected(fields[sender.tag], points: value) }
        } else if !text.isEmpty {
            NSSound.beep()
        }
        if let event = NSApp.currentEvent, event.type == .keyDown, [36, 76].contains(Int(event.keyCode)) {
            // Return: back to the zones, so Return and ⌘Z work on them again.
            // Tab or a click keeps the focus where the user put it.
            panel.makeFirstResponder(nil)
            window.makeKey()
            window.makeFirstResponder(canvas)
        }
        // Show what the number became; the field that was just left is free to update.
        DispatchQueue.main.async { [weak self] in self?.refreshPanel() }
    }

    @objc private func undoEdit() { canvas.undo() }
    @objc private func redoEdit() { canvas.redo() }

    @objc private func splitVertically() { canvas.splitSelected(vertically: true) }
    @objc private func splitHorizontally() { canvas.splitSelected(vertically: false) }
    @objc private func toggleOverlap() { canvas.allowOverlap = overlapBox.state == .on }
    @objc private func toggleFixedWidth() { canvas.toggleFixedWidthOfSelected() }
    @objc private func toggleFixedHeight() { canvas.toggleFixedHeightOfSelected() }
    @objc private func deleteZone() { canvas.deleteSelected() }
    @objc private func clearZones() { canvas.replaceZones([]) }
    @objc private func cancelEditing() { finish(save: false) }
    @objc private func saveEditing() { finish(save: true) }
}

final class EditorWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class EditorCanvas: NSView {
    private(set) var zones: [Zone] {
        didSet { if zones != oldValue { onChange?() } }
    }
    var onSave: (() -> Void)?
    var onCancel: (() -> Void)?
    /// Zones, selection or undo history changed.
    var onChange: (() -> Void)?

    private var history = EditHistory<[Zone]>()
    private var zonesAtMouseDown: [Zone]?
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }

    /// Runs one editing command as a single undo step.
    private func edit(_ change: () -> Void) {
        let before = zones
        change()
        history.record(before: before, after: zones)
        needsDisplay = true
        onChange?()
    }

    func undo() {
        guard let previous = history.undo(from: zones) else { return NSSound.beep() }
        restore(previous)
    }

    func redo() {
        guard let next = history.redo(from: zones) else { return NSSound.beep() }
        restore(next)
    }

    private func restore(_ state: [Zone]) {
        zones = state
        if let id = selectedID, !zones.contains(where: { $0.id == id }) { selectedID = nil }
        needsDisplay = true
        onChange?()
    }
    /// When false (the default) zones tile: shared edges move together and
    /// zones cannot be drawn or moved on top of each other.
    var allowOverlap = false

    /// The usable part of the display (below the menu bar, beside the Dock), in view coordinates.
    private let area: CGRect
    private(set) var selectedID: Int? {
        didSet { if selectedID != oldValue { onChange?() } }
    }
    private var draft: Zone?
    private var drag: Drag?
    /// The zone a dragged zone would trade places with if dropped now.
    private var swapTargetID: Int?

    private struct Edges: OptionSet {
        let rawValue: Int
        static let left = Edges(rawValue: 1)
        static let right = Edges(rawValue: 2)
        static let top = Edges(rawValue: 4)
        static let bottom = Edges(rawValue: 8)
    }

    private enum Drag {
        case create(start: CGPoint)
        case move(original: Zone, start: CGPoint)
        case resize(original: Zone, edges: Edges, snapshot: [Zone])
    }

    init(frame: CGRect, area: CGRect, zones: [Zone]) {
        self.area = area
        self.zones = zones
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(
            NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
        super.updateTrackingAreas()
    }

    // MARK: Editing commands

    func replaceZones(_ new: [Zone]) {
        edit {
            zones = new
            selectedID = nil
        }
    }

    func deleteSelected() {
        guard let id = selectedID else { return NSSound.beep() }
        edit {
            zones.removeAll { $0.id == id }
            selectedID = nil
        }
    }

    func select(_ id: Int?) {
        selectedID = id
        needsDisplay = true
    }

    /// Position and size of the selected zone in points on this display.
    var selectedPoints: [EditorGeometry.Field: Double]? {
        guard let id = selectedID, let zone = zones.first(where: { $0.id == id }) else { return nil }
        return [
            .x: (zone.x * Double(area.width)).rounded(), .y: (zone.y * Double(area.height)).rounded(),
            .width: points(zone), .height: pointsTall(zone),
        ]
    }

    /// Sets one number of the selected zone, given in points on this display.
    func setSelected(_ field: EditorGeometry.Field, points value: Double) {
        guard let id = selectedID else { return NSSound.beep() }
        let length = Double(field == .x || field == .width ? area.width : area.height)
        guard length > 0 else { return }
        edit {
            let before = zones
            var result = EditorGeometry.setting(field, ofZone: id, to: value / length, in: zones, allowOverlap: allowOverlap)
            // A locked zone that was resized stays locked, at its new size.
            for index in result.indices {
                guard let old = before.first(where: { $0.id == result[index].id }) else { continue }
                if result[index].fixedWidth != nil, old.width != result[index].width, locksApply(before) {
                    result[index].fixedWidth = points(result[index])
                }
                if result[index].fixedHeight != nil, old.height != result[index].height, heightLocksApply(before) {
                    result[index].fixedHeight = pointsTall(result[index])
                }
            }
            zones = result
        }
    }

    func splitSelected(vertically: Bool) {
        guard let id = selectedID, let index = zones.firstIndex(where: { $0.id == id }) else { return NSSound.beep() }
        let zone = zones[index]
        guard (vertically ? zone.width : zone.height) >= Zone.minimumSize * 2 else { return NSSound.beep() }
        let newID = Layout(name: "", zones: zones).nextFreeZoneID
        let (first, second) = EditorGeometry.split(zone, vertically: vertically, newID: newID)
        edit {
            zones[index] = first
            zones.append(second)
        }
    }

    /// Width of a zone in points on this display.
    private func points(_ zone: Zone) -> Double {
        (zone.width * Double(area.width)).rounded()
    }

    /// Height of a zone in points on this display.
    private func pointsTall(_ zone: Zone) -> Double {
        (zone.height * Double(area.height)).rounded()
    }

    func toggleFixedHeightOfSelected() {
        guard let id = selectedID, let index = zones.firstIndex(where: { $0.id == id }) else { return NSSound.beep() }
        edit { zones[index].fixedHeight = zones[index].fixedHeight == nil ? pointsTall(zones[index]) : nil }
    }

    func toggleFixedWidthOfSelected() {
        guard let id = selectedID, let index = zones.firstIndex(where: { $0.id == id }) else { return NSSound.beep() }
        edit { zones[index].fixedWidth = zones[index].fixedWidth == nil ? points(zones[index]) : nil }
    }

    private func renumberSelected(to newID: Int) {
        guard let id = selectedID, let index = zones.firstIndex(where: { $0.id == id }), newID != id else { return }
        edit {
            if let other = zones.firstIndex(where: { $0.id == newID }) { zones[other].id = id }
            zones[index].id = newID
            selectedID = newID
        }
    }

    // MARK: Coordinates

    private func normalized(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max((point.x - area.minX) / area.width, 0), 1),
            y: min(max((point.y - area.minY) / area.height, 0), 1))
    }

    private func viewRect(_ zone: Zone) -> CGRect {
        CGRect(
            x: area.minX + CGFloat(zone.x) * area.width, y: area.minY + CGFloat(zone.y) * area.height,
            width: CGFloat(zone.width) * area.width, height: CGFloat(zone.height) * area.height)
    }

    /// The smallest zone under a point, so a zone inside another stays reachable.
    private func zone(at point: CGPoint) -> Zone? {
        zones.filter { viewRect($0).contains(point) }.min { $0.width * $0.height < $1.width * $1.height }
    }

    private func edges(of zone: Zone, near point: CGPoint) -> Edges {
        let rect = viewRect(zone)
        let grip: CGFloat = min(10, rect.width / 4, rect.height / 4)
        var edges: Edges = []
        if point.x - rect.minX < grip { edges.insert(.left) }
        if rect.maxX - point.x < grip { edges.insert(.right) }
        if point.y - rect.minY < grip { edges.insert(.top) }
        if rect.maxY - point.y < grip { edges.insert(.bottom) }
        return edges
    }

    // MARK: Mouse

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let zone = zone(at: point) else {
            NSCursor.crosshair.set()
            return
        }
        let edges = edges(of: zone, near: point)
        if edges.isEmpty {
            NSCursor.openHand.set()
        } else if edges.isSubset(of: [.left, .right]) {
            NSCursor.resizeLeftRight.set()
        } else if edges.isSubset(of: [.top, .bottom]) {
            NSCursor.resizeUpDown.set()
        } else {
            NSCursor.crosshair.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        press(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        drag(to: convert(event.locationInWindow, from: nil))
    }

    override func mouseUp(with event: NSEvent) {
        release()
    }

    /// The mouse went down at a point of the view.
    func press(at point: CGPoint) {
        zonesAtMouseDown = zones
        if let zone = zone(at: point) {
            selectedID = zone.id
            let edges = edges(of: zone, near: point)
            drag = edges.isEmpty ? .move(original: zone, start: normalized(point)) : .resize(original: zone, edges: edges, snapshot: zones)
        } else {
            selectedID = nil
            drag = .create(start: normalized(point))
        }
        needsDisplay = true
    }

    /// Locked widths only take effect on a display wide enough for them.
    private func locksApply(_ zones: [Zone]) -> Bool {
        Geometry.fixedWidthsApply(zones, areaWidth: Double(area.width))
    }

    /// And locked heights on one tall enough.
    private func heightLocksApply(_ zones: [Zone]) -> Bool {
        Geometry.fixedHeightsApply(zones, areaHeight: Double(area.height))
    }

    /// The pressed mouse moved to a point of the view.
    func drag(to viewPoint: CGPoint) {
        guard let drag else { return }
        let p = normalized(viewPoint)
        let thresholdX = Double(10 / area.width), thresholdY = Double(10 / area.height)
        let minimum = Zone.minimumSize

        switch drag {
        case .create(let start):
            let guides = EditorGeometry.guides(for: zones, excluding: nil)
            let x0 = EditorGeometry.snap(Double(start.x), to: guides.x, threshold: thresholdX)
            let y0 = EditorGeometry.snap(Double(start.y), to: guides.y, threshold: thresholdY)
            let x1 = EditorGeometry.snap(Double(p.x), to: guides.x, threshold: thresholdX)
            let y1 = EditorGeometry.snap(Double(p.y), to: guides.y, threshold: thresholdY)
            let drawn = Zone(
                id: Layout(name: "", zones: zones).nextFreeZoneID, x: min(x0, x1), y: min(y0, y1),
                width: abs(x1 - x0), height: abs(y1 - y0))
            draft = allowOverlap ? drawn : EditorGeometry.clipped(drawn, anchoredAt: CGPoint(x: x0, y: y0), avoiding: zones)

        case .move(let original, let start):
            let guides = EditorGeometry.guides(for: zones, excluding: original.id)
            func place(_ origin: Double, _ length: Double, _ lines: [Double], _ threshold: Double) -> Double {
                var value = EditorGeometry.snap(origin, to: lines, threshold: threshold)
                if value == origin {
                    let far = EditorGeometry.snap(origin + length, to: lines, threshold: threshold)
                    if far != origin + length { value = far - length }
                }
                return min(max(value, 0), 1 - length)
            }
            var moved = original
            moved.x = place(original.x + Double(p.x - start.x), original.width, guides.x, thresholdX)
            moved.y = place(original.y + Double(p.y - start.y), original.height, guides.y, thresholdY)
            if allowOverlap {
                replace(moved)
            } else if let target = zones.first(where: { $0.id != original.id && viewRect($0).contains(viewPoint) }) {
                // Tiled layouts: over another zone, offer to trade places with it.
                swapTargetID = target.id
                replace(original)
            } else {
                // ...and otherwise a zone only moves into free space.
                swapTargetID = nil
                if !zones.contains(where: { $0.id != moved.id && EditorGeometry.overlaps($0, moved) }) { replace(moved) }
            }

        case .resize(let original, let edges, let snapshot) where !allowOverlap:
            let guides = EditorGeometry.guides(for: snapshot, excluding: original.id)
            let startX = edges.contains(.left) ? original.x : original.x + original.width
            let startY = edges.contains(.top) ? original.y : original.y + original.height
            let px = EditorGeometry.snap(Double(p.x), to: guides.x, threshold: thresholdX, startingAt: startX)
            let py = EditorGeometry.snap(Double(p.y), to: guides.y, threshold: thresholdY, startingAt: startY)
            var result = snapshot
            let moves: [(Edges, EditorGeometry.Edge, Double)] = [
                (.left, .left, px), (.right, .right, px), (.top, .top, py), (.bottom, .bottom, py),
            ]
            for (flag, edge, value) in moves where edges.contains(flag) {
                result = EditorGeometry.movingEdge(edge, ofZone: original.id, to: value, in: result, minimum: minimum)
            }
            // Locked zones that were resized stay locked, at their new width -- but
            // only on a display where the lock is in effect. On a smaller one the
            // zone is shown by proportion, and its size there says nothing about the lock.
            for index in result.indices where result[index].fixedWidth != nil && locksApply(snapshot) {
                if let before = snapshot.first(where: { $0.id == result[index].id }), before.width != result[index].width {
                    result[index].fixedWidth = points(result[index])
                }
            }
            for index in result.indices where result[index].fixedHeight != nil && heightLocksApply(snapshot) {
                if let before = snapshot.first(where: { $0.id == result[index].id }), before.height != result[index].height {
                    result[index].fixedHeight = pointsTall(result[index])
                }
            }
            zones = result

        case .resize(let original, let edges, _):
            let guides = EditorGeometry.guides(for: zones, excluding: original.id)
            var x0 = original.x, x1 = original.x + original.width
            var y0 = original.y, y1 = original.y + original.height
            let px = EditorGeometry.snap(
                Double(p.x), to: guides.x, threshold: thresholdX, startingAt: edges.contains(.left) ? x0 : x1)
            let py = EditorGeometry.snap(
                Double(p.y), to: guides.y, threshold: thresholdY, startingAt: edges.contains(.top) ? y0 : y1)
            if edges.contains(.left) { x0 = min(px, x1 - minimum) }
            if edges.contains(.right) { x1 = max(px, x0 + minimum) }
            if edges.contains(.top) { y0 = min(py, y1 - minimum) }
            if edges.contains(.bottom) { y1 = max(py, y0 + minimum) }
            var resized = Zone(
                id: original.id, x: x0, y: y0, width: x1 - x0, height: y1 - y0, fixedWidth: original.fixedWidth,
                fixedHeight: original.fixedHeight)
            if original.fixedWidth != nil, locksApply(zones) { resized.fixedWidth = points(resized) }
            if original.fixedHeight != nil, heightLocksApply(zones) { resized.fixedHeight = pointsTall(resized) }
            replace(resized)
        }
        needsDisplay = true
    }

    /// The mouse came up: one drag is one undo step.
    func release() {
        defer {
            if let before = zonesAtMouseDown { history.record(before: before, after: zones) }
            zonesAtMouseDown = nil
            onChange?()
        }
        if case .create = drag, let draft, draft.width >= Zone.minimumSize, draft.height >= Zone.minimumSize {
            zones.append(draft)
            selectedID = draft.id
        }
        if case .move(let original, _) = drag, let target = swapTargetID {
            zones = EditorGeometry.swappingPlaces(original.id, target, in: zones)
            selectedID = original.id
        }
        swapTargetID = nil
        draft = nil
        drag = nil
        needsDisplay = true
    }

    private func replace(_ zone: Zone) {
        guard let index = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        zones[index] = zone
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        let command = event.modifierFlags.contains(.command)
        switch event.keyCode {
        case 53: onCancel?()  // esc
        case 36, 76: onSave?()  // return, enter
        case 51, 117: deleteSelected()  // delete, forward delete
        default:
            let characters = event.charactersIgnoringModifiers ?? ""
            if command, characters.lowercased() == "z" {
                event.modifierFlags.contains(.shift) ? redo() : undo()
            } else if command, characters == "s" {
                onSave?()
            } else if let digit = Int(characters), (1...9).contains(digit), selectedID != nil {
                renumberSelected(to: digit)
            } else {
                super.keyDown(with: event)
            }
        }
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.45).setFill()
        bounds.fill()

        let outline = NSBezierPath(rect: area.insetBy(dx: 0.5, dy: 0.5))
        NSColor.white.withAlphaComponent(0.35).setStroke()
        outline.setLineDash([6, 4], count: 2, phase: 0)
        outline.stroke()

        let accent = NSColor.controlAccentColor
        for zone in zones.sorted(by: { $0.width * $0.height > $1.width * $1.height }) {
            ZoneDrawing.draw(
                id: zone.id, in: viewRect(zone).insetBy(dx: 3, dy: 3), accent: accent,
                emphasized: zone.id == selectedID || zone.id == swapTargetID, dimmedLabel: false, caption: caption(for: zone))
        }
        if let draft, draft.width > 0, draft.height > 0 {
            ZoneDrawing.draw(
                id: draft.id, in: viewRect(draft).insetBy(dx: 3, dy: 3), accent: accent, emphasized: true,
                dimmedLabel: false, caption: caption(for: draft))
        }
        if zones.isEmpty, draft == nil {
            let text = NSAttributedString(
                string: "Drag anywhere to draw your first zone",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 22, weight: .medium),
                    .foregroundColor: NSColor.white.withAlphaComponent(0.85),
                ])
            let size = text.size()
            text.draw(at: CGPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2))
        }
    }

    private func caption(for zone: Zone) -> String {
        func part(_ fraction: Double, locked: Double?, applies: Bool, larger: String) -> String {
            let percent = "\(Int((fraction * 100).rounded()))%"
            guard let locked else { return percent }
            return applies ? "locked \(Int(locked)) pt" : "\(percent) here, locked \(Int(locked)) pt on \(larger) displays"
        }
        return part(zone.width, locked: zone.fixedWidth, applies: locksApply(zones), larger: "wider") + " × "
            + part(zone.height, locked: zone.fixedHeight, applies: heightLocksApply(zones), larger: "taller")
    }
}
