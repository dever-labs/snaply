import CoreGraphics
import Foundation

/// A display, in global coordinates with the origin at the top-left of the
/// primary display and y growing downwards. This is the space the
/// Accessibility and CGWindow APIs use, so all snapping maths happens here.
public struct ScreenGeometry: Equatable {
    public var id: String
    public var name: String
    public var frame: CGRect
    /// The frame minus menu bar and Dock.
    public var visibleFrame: CGRect

    public init(id: String, name: String, frame: CGRect, visibleFrame: CGRect) {
        self.id = id
        self.name = name
        self.frame = frame
        self.visibleFrame = visibleFrame
    }

    public var aspectRatio: Double {
        frame.height > 0 ? Double(frame.width / frame.height) : 1
    }
}

/// A zone resolved to points on a specific display.
public struct PlacedZone: Equatable {
    public var id: Int
    public var frame: CGRect

    public init(id: Int, frame: CGRect) {
        self.id = id
        self.frame = frame
    }
}

public enum Geometry {
    /// AppKit uses a bottom-left origin; flip a rect to or from the top-left space.
    public static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.origin.x, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    public static func flipped(_ point: CGPoint, primaryHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    /// Where a zone lands on a display. The gap is applied evenly between
    /// zones and against the display edge.
    public static func frame(of zone: Zone, in visibleFrame: CGRect, gap: Double) -> CGRect {
        let half = CGFloat(max(gap, 0)) / 2
        let area = visibleFrame.insetBy(dx: half, dy: half)
        let raw = CGRect(
            x: area.minX + CGFloat(zone.x) * area.width,
            y: area.minY + CGFloat(zone.y) * area.height,
            width: CGFloat(zone.width) * area.width,
            height: CGFloat(zone.height) * area.height
        ).insetBy(dx: half, dy: half)
        // Round the edges, not origin and size, so neighbours stay flush.
        let minX = raw.minX.rounded(), minY = raw.minY.rounded()
        let maxX = raw.maxX.rounded(), maxY = raw.maxY.rounded()
        return CGRect(x: minX, y: minY, width: max(maxX - minX, 1), height: max(maxY - minY, 1))
    }

    public static func place(_ layout: Layout, on screen: ScreenGeometry, gap: Double) -> [PlacedZone] {
        let area = CGSize(
            width: Double(screen.visibleFrame.width) - max(gap, 0), height: Double(screen.visibleFrame.height) - max(gap, 0))
        return resolvingFixedSizes(layout.zones, area: area).map {
            PlacedZone(id: $0.id, frame: frame(of: $0, in: screen.visibleFrame, gap: gap))
        }
    }

    /// Fixed-width zones may take at most this share of a display; beyond it
    /// the layout falls back to its proportions.
    public static let fixedWidthLimit = 0.8

    /// Whether locked heights take effect on a display this tall.
    public static func fixedHeightsApply(_ zones: [Zone], areaHeight: Double) -> Bool {
        fixedWidthsApply(zones.map(\.transposed), areaWidth: areaHeight)
    }

    /// Applies locked widths and locked heights for a display with this usable
    /// area. Each direction is independent: rows are worked out exactly like
    /// columns, and one falling back to proportions does not affect the other.
    public static func resolvingFixedSizes(_ zones: [Zone], area: CGSize) -> [Zone] {
        let wide = resolvingFixedWidths(zones, areaWidth: Double(area.width))
        return resolvingFixedWidths(wide.map(\.transposed), areaWidth: Double(area.height)).map(\.transposed)
    }

    /// Whether locked widths take effect on a display this wide, or the layout
    /// falls back to its proportions there.
    public static func fixedWidthsApply(_ zones: [Zone], areaWidth: Double) -> Bool {
        guard zones.contains(where: { $0.fixedWidth != nil }) else { return false }
        return resolvingFixedWidths(zones, areaWidth: areaWidth, forceCheck: true) != nil
    }

    /// Applies `Zone.fixedWidth` for a display whose usable width is `areaWidth`
    /// points, returning zones whose `x` and `width` are the fractions to use there.
    ///
    /// The vertical edges of all zones cut the display into columns. Columns
    /// under a fixed-width zone get that width; the remaining columns keep
    /// their proportions to each other and share the rest. If the fixed widths
    /// would take more than `fixedWidthLimit` of the display (a laptop panel, a
    /// smaller monitor), nothing is changed and the plain fractions apply.
    public static func resolvingFixedWidths(_ zones: [Zone], areaWidth: Double) -> [Zone] {
        resolvingFixedWidths(zones, areaWidth: areaWidth, forceCheck: true) ?? zones
    }

    /// nil when the locked widths cannot be honoured on this display.
    private static func resolvingFixedWidths(_ zones: [Zone], areaWidth: Double, forceCheck: Bool) -> [Zone]? {
        guard areaWidth > 0, zones.contains(where: { $0.fixedWidth != nil }) else { return nil }
        let epsilon = 1e-6
        var edges: [Double] = []
        for edge in ([0, 1] + zones.flatMap { [$0.x, $0.x + $0.width] }).map({ min(max($0, 0), 1) }).sorted()
        where edges.last.map({ edge - $0 > epsilon }) ?? true {
            edges.append(edge)
        }
        func index(of value: Double) -> Int {
            edges.indices.min { abs(edges[$0] - value) < abs(edges[$1] - value) } ?? 0
        }

        let count = edges.count - 1
        var fixed = [Double?](repeating: nil, count: count)
        for zone in zones.sorted(by: { $0.id < $1.id }) {
            guard let points = zone.fixedWidth else { continue }
            let first = index(of: zone.x), last = index(of: zone.x + zone.width)
            guard last > first, (first..<last).allSatisfy({ fixed[$0] == nil }) else { continue }
            let span = edges[last] - edges[first]
            for column in first..<last {
                fixed[column] = (points / areaWidth) * (edges[column + 1] - edges[column]) / span
            }
        }

        let fixedTotal = fixed.compactMap { $0 }.reduce(0, +)
        let flexible = (0..<count).filter { fixed[$0] == nil }.reduce(0.0) { $0 + edges[$1 + 1] - edges[$1] }
        guard fixedTotal > 0, fixedTotal <= fixedWidthLimit, flexible > epsilon else { return nil }

        let scale = (1 - fixedTotal) / flexible
        var mapped: [Double] = [0]
        for column in 0..<count {
            mapped.append(mapped[column] + (fixed[column] ?? (edges[column + 1] - edges[column]) * scale))
        }
        return zones.map { zone in
            var copy = zone
            let left = mapped[index(of: zone.x)], right = mapped[index(of: zone.x + zone.width)]
            copy.x = left
            copy.width = right - left
            return copy
        }
    }

    /// The zones a pointer selects. Normally that is the smallest zone under it
    /// (so nested zones stay reachable); close to a border it also picks up the
    /// neighbour, which lets a window span several zones.
    public static func zones(at point: CGPoint, in placed: [PlacedZone], spanThreshold: CGFloat) -> [PlacedZone] {
        let containing = placed.filter { $0.frame.contains(point) }
        let primary = containing.min { area($0.frame) < area($1.frame) }
        let near = placed.filter { zone in
            zone.id != primary?.id
                && !containing.contains { $0.id == zone.id }
                && zone.frame.insetBy(dx: -spanThreshold, dy: -spanThreshold).contains(point)
        }
        return ((primary.map { [$0] } ?? []) + near).sorted { $0.id < $1.id }
    }

    /// The area in the middle of a zone that a window is dropped on when drop
    /// targets are in use. It scales with its zone and nothing else: half the
    /// zone's width and 40 % of its height, so a target is as easy to hit in a
    /// wide zone on a large display as in a narrow one on a laptop, and the
    /// band around it, where a drop only moves the window, grows along with it.
    public static let dropTargetShare = CGSize(width: 0.5, height: 0.4)

    public static func dropTarget(in zoneFrame: CGRect) -> CGRect {
        func side(_ length: CGFloat, share: CGFloat, smallest: CGFloat) -> CGFloat {
            let wanted = max(length * share, smallest)
            // In a tiny zone the target shrinks with it, but never covers it all.
            return max(min(wanted, length - 24), min(length, 24))
        }
        let width = side(zoneFrame.width, share: dropTargetShare.width, smallest: 120)
        let height = side(zoneFrame.height, share: dropTargetShare.height, smallest: 80)
        return CGRect(
            x: (zoneFrame.midX - width / 2).rounded(), y: (zoneFrame.midY - height / 2).rounded(),
            width: width.rounded(), height: height.rounded())
    }

    /// The zone whose drop target is under the pointer. Where targets of
    /// overlapping zones cover each other, the one whose middle is closest wins.
    public static func zone(withDropTargetAt point: CGPoint, in placed: [PlacedZone]) -> PlacedZone? {
        func distanceToMiddle(_ zone: PlacedZone) -> CGFloat {
            hypot(point.x - zone.frame.midX, point.y - zone.frame.midY)
        }
        return placed.filter { dropTarget(in: $0.frame).contains(point) }
            .min { distanceToMiddle($0) < distanceToMiddle($1) }
    }

    public static func union(_ zones: [PlacedZone]) -> CGRect? {
        guard let first = zones.first else { return nil }
        return zones.dropFirst().reduce(first.frame) { $0.union($1.frame) }
    }

    /// The display a window belongs to: the one holding most of it, else the nearest.
    public static func screen(for windowFrame: CGRect, in screens: [ScreenGeometry]) -> ScreenGeometry? {
        let overlaps = screens.map { ($0, area($0.frame.intersection(windowFrame))) }
        if let best = overlaps.max(by: { $0.1 < $1.1 }), best.1 > 0 { return best.0 }
        let center = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        return screens.min { distance(center, to: $0.frame) < distance(center, to: $1.frame) }
    }

    public static func screen(at point: CGPoint, in screens: [ScreenGeometry]) -> ScreenGeometry? {
        screens.first { $0.frame.contains(point) }
            ?? screens.min { distance(point, to: $0.frame) < distance(point, to: $1.frame) }
    }

    /// The zone a window currently occupies, if it sits in one (within a tolerance
    /// for apps that round their size).
    public static func zone(matching windowFrame: CGRect, in placed: [PlacedZone], tolerance: CGFloat = 24) -> PlacedZone? {
        placed
            .filter { approximatelyEqual($0.frame, windowFrame, tolerance: tolerance) }
            .min { deviation($0.frame, windowFrame) < deviation($1.frame, windowFrame) }
    }

    /// The zone to move to for "next zone" (step +1) or "previous zone" (step -1),
    /// wrapping around. A window outside every zone goes to the nearest one.
    public static func neighbour(of windowFrame: CGRect, in placed: [PlacedZone], step: Int) -> PlacedZone? {
        let ordered = placed.sorted { $0.id < $1.id }
        guard !ordered.isEmpty else { return nil }
        if let current = zone(matching: windowFrame, in: ordered),
            let index = ordered.firstIndex(where: { $0.id == current.id })
        {
            let count = ordered.count
            return ordered[((index + step) % count + count) % count]
        }
        let center = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        return ordered.min { distance(center, to: $0.frame) < distance(center, to: $1.frame) }
    }

    /// Where to put a window that refused the size we asked for (minimum sizes,
    /// fixed-size windows, terminals that resize in whole cells): keep it anchored
    /// to the zone but never let it hang off the display.
    public static func origin(forActualSize size: CGSize, target: CGRect, within bounds: CGRect) -> CGPoint {
        var x = target.minX
        var y = target.minY
        if size.width < target.width { x = target.minX + ((target.width - size.width) / 2).rounded() }
        if size.height < target.height { y = target.minY + ((target.height - size.height) / 2).rounded() }
        if x + size.width > bounds.maxX { x = bounds.maxX - size.width }
        if y + size.height > bounds.maxY { y = bounds.maxY - size.height }
        return CGPoint(x: max(x, bounds.minX), y: max(y, bounds.minY))
    }

    public static func approximatelyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    static func deviation(_ a: CGRect, _ b: CGRect) -> CGFloat {
        abs(a.minX - b.minX) + abs(a.minY - b.minY) + abs(a.width - b.width) + abs(a.height - b.height)
    }

    static func area(_ rect: CGRect) -> CGFloat {
        rect.isNull ? 0 : rect.width * rect.height
    }

    static func distance(_ point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}

/// Helpers for the zone editor, in normalized (0...1) coordinates.
public enum EditorGeometry {
    /// Lines a dragged edge sticks to: the display edges, common fractions and
    /// the edges of the other zones.
    public static func guides(for zones: [Zone], excluding excluded: Int?) -> (x: [Double], y: [Double]) {
        let fractions: [Double] = [0, 0.25, 1.0 / 3, 0.5, 2.0 / 3, 0.75, 1]
        var xs = fractions, ys = fractions
        for zone in zones where zone.id != excluded {
            xs += [zone.x, zone.x + zone.width]
            ys += [zone.y, zone.y + zone.height]
        }
        return (xs, ys)
    }

    public static func snap(_ value: Double, to guides: [Double], threshold: Double) -> Double {
        guard let nearest = guides.min(by: { abs($0 - value) < abs($1 - value) }),
            abs(nearest - value) <= threshold
        else { return value }
        return nearest
    }

    public enum Edge {
        case left, right, top, bottom
    }

    /// Moves one edge of a zone in a tiled layout. Every zone that shares that
    /// edge moves with it: the ones on the same side grow or shrink alike, the
    /// ones across it do the opposite, so nothing overlaps and no hole opens.
    /// The move stops where a zone would get smaller than `minimum` or where a
    /// growing zone would run into one that is not attached to the edge.
    public static func movingEdge(
        _ edge: Edge, ofZone id: Int, to value: Double, in zones: [Zone], minimum: Double
    ) -> [Zone] {
        guard let primary = zones.first(where: { $0.id == id }) else { return zones }
        let horizontal = edge == .left || edge == .right
        // Along the axis the edge moves on, and across it.
        func lo(_ z: Zone) -> Double { horizontal ? z.x : z.y }
        func hi(_ z: Zone) -> Double { horizontal ? z.x + z.width : z.y + z.height }
        func crossLo(_ z: Zone) -> Double { horizontal ? z.y : z.x }
        func crossHi(_ z: Zone) -> Double { horizontal ? z.y + z.height : z.x + z.width }
        func crossOverlap(_ a: Zone, _ b: Zone) -> Bool {
            min(crossHi(a), crossHi(b)) - max(crossLo(a), crossLo(b)) > epsilon
        }
        let line = (edge == .left || edge == .top) ? lo(primary) : hi(primary)
        func endsAtLine(_ z: Zone) -> Bool { abs(hi(z) - line) < epsilon }
        func startsAtLine(_ z: Zone) -> Bool { abs(lo(z) - line) < epsilon }

        // Zones attached to the same stretch of the line, found by walking
        // outwards from the dragged zone.
        var linked = [primary]
        var grew = true
        while grew {
            grew = false
            for zone in zones where !linked.contains(where: { $0.id == zone.id }) {
                if (endsAtLine(zone) || startsAtLine(zone)) && linked.contains(where: { crossOverlap($0, zone) }) {
                    linked.append(zone)
                    grew = true
                }
            }
        }
        let enders = linked.filter(endsAtLine)
        let starters = linked.filter { startsAtLine($0) && !endsAtLine($0) }
        let others = zones.filter { zone in !linked.contains { $0.id == zone.id } }

        var lower = enders.map { lo($0) + minimum }.max() ?? 0
        var upper = starters.map { hi($0) - minimum }.min() ?? 1
        if value > line {
            // Zones ending at the line grow forwards: stop at the first unattached zone in their way.
            let blocked = others.filter { o in lo(o) >= line - epsilon && enders.contains { crossOverlap($0, o) } }
            upper = min(upper, blocked.map(lo).min() ?? 1)
        } else {
            let blocked = others.filter { o in hi(o) <= line + epsilon && starters.contains { crossOverlap($0, o) } }
            lower = max(lower, blocked.map(hi).max() ?? 0)
        }
        lower = max(lower, 0)
        upper = min(upper, 1)
        guard lower <= upper + epsilon else { return zones }
        let target = min(max(value, lower), upper)

        return zones.map { zone in
            var copy = zone
            if enders.contains(where: { $0.id == zone.id }) {
                if horizontal { copy.width = target - zone.x } else { copy.height = target - zone.y }
            } else if starters.contains(where: { $0.id == zone.id }) {
                if horizontal {
                    copy.width = zone.x + zone.width - target
                    copy.x = target
                } else {
                    copy.height = zone.y + zone.height - target
                    copy.y = target
                }
            }
            return copy
        }
    }

    /// Makes two zones trade places: each keeps its number and takes over the
    /// other's rectangle. What dragging one zone onto another does in a tiled layout.
    public static func swappingPlaces(_ first: Int, _ second: Int, in zones: [Zone]) -> [Zone] {
        guard first != second, let a = zones.firstIndex(where: { $0.id == first }),
            let b = zones.firstIndex(where: { $0.id == second })
        else { return zones }
        var result = zones
        result[a].id = second
        result[b].id = first
        return result
    }

    /// Edge snapping that leaves an edge free near where it started, so a
    /// drag does not stick to its own starting position.
    public static func snap(_ value: Double, to guides: [Double], threshold: Double, startingAt start: Double) -> Double {
        abs(value - start) <= threshold ? value : snap(value, to: guides, threshold: threshold)
    }

    public static func overlaps(_ a: Zone, _ b: Zone) -> Bool {
        min(a.x + a.width, b.x + b.width) - max(a.x, b.x) > epsilon
            && min(a.y + a.height, b.y + b.height) - max(a.y, b.y) > epsilon
    }

    /// Shrinks a rectangle being drawn from `anchor` so it does not cover any
    /// existing zone. Returns nil if the anchor itself is inside a zone.
    public static func clipped(_ zone: Zone, anchoredAt anchor: CGPoint, avoiding others: [Zone]) -> Zone? {
        var result = zone
        let ax = Double(anchor.x), ay = Double(anchor.y)
        for _ in 0...others.count {
            guard let hit = others.first(where: { overlaps(result, $0) }) else { return result }
            var options: [Zone] = []
            let maxX = result.x + result.width, maxY = result.y + result.height
            if hit.x >= ax - epsilon { options.append(Zone(id: result.id, x: result.x, y: result.y, width: hit.x - result.x, height: result.height)) }
            if hit.x + hit.width <= ax + epsilon {
                options.append(Zone(id: result.id, x: hit.x + hit.width, y: result.y, width: maxX - hit.x - hit.width, height: result.height))
            }
            if hit.y >= ay - epsilon { options.append(Zone(id: result.id, x: result.x, y: result.y, width: result.width, height: hit.y - result.y)) }
            if hit.y + hit.height <= ay + epsilon {
                options.append(Zone(id: result.id, x: result.x, y: hit.y + hit.height, width: result.width, height: maxY - hit.y - hit.height))
            }
            guard let best = options.max(by: { $0.width * $0.height < $1.width * $1.height }) else { return nil }
            result = best
        }
        return others.contains { overlaps(result, $0) } ? nil : result
    }

    static let epsilon = 1e-6

    public enum Field: CaseIterable {
        case x, y, width, height
    }

    /// Sets one number of a zone, as typed into the editor (a fraction of the
    /// usable area). In a tiled layout that moves an edge, and the zones
    /// sharing it follow: the left or top edge for x and y, the right or
    /// bottom edge for width and height, or the opposite one for a zone that
    /// already ends at the display edge. With overlap allowed, x and y move the
    /// zone and width and height resize it, kept on the display.
    public static func setting(
        _ field: Field, ofZone id: Int, to value: Double, in zones: [Zone], allowOverlap: Bool,
        minimum: Double = Zone.minimumSize
    ) -> [Zone] {
        guard value.isFinite, let index = zones.firstIndex(where: { $0.id == id }) else { return zones }
        let zone = zones[index]
        if allowOverlap {
            var copy = zone
            switch field {
            case .x: copy.x = min(max(value, 0), 1 - zone.width)
            case .y: copy.y = min(max(value, 0), 1 - zone.height)
            case .width: copy.width = min(max(value, minimum), 1 - zone.x)
            case .height: copy.height = min(max(value, minimum), 1 - zone.y)
            }
            var result = zones
            result[index] = copy
            return result
        }
        switch field {
        case .x: return movingEdge(.left, ofZone: id, to: value, in: zones, minimum: minimum)
        case .y: return movingEdge(.top, ofZone: id, to: value, in: zones, minimum: minimum)
        case .width:
            let atEdge = zone.x + zone.width >= 1 - epsilon && zone.x > epsilon
            return atEdge
                ? movingEdge(.left, ofZone: id, to: 1 - value, in: zones, minimum: minimum)
                : movingEdge(.right, ofZone: id, to: zone.x + value, in: zones, minimum: minimum)
        case .height:
            let atEdge = zone.y + zone.height >= 1 - epsilon && zone.y > epsilon
            return atEdge
                ? movingEdge(.top, ofZone: id, to: 1 - value, in: zones, minimum: minimum)
                : movingEdge(.bottom, ofZone: id, to: zone.y + value, in: zones, minimum: minimum)
        }
    }

    /// Splits a zone in two equal parts. The first half keeps the id.
    public static func split(_ zone: Zone, vertically: Bool, newID: Int) -> (Zone, Zone) {
        if vertically {
            let w = zone.width / 2
            return (
                Zone(id: zone.id, x: zone.x, y: zone.y, width: w, height: zone.height),
                Zone(id: newID, x: zone.x + w, y: zone.y, width: w, height: zone.height)
            )
        }
        let h = zone.height / 2
        return (
            Zone(id: zone.id, x: zone.x, y: zone.y, width: zone.width, height: h),
            Zone(id: newID, x: zone.x, y: zone.y + h, width: zone.width, height: h)
        )
    }
}
