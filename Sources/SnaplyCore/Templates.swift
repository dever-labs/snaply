import Foundation

/// Ready-made layouts. They seed a fresh config and back the editor's "Template" menu.
public enum Templates {
    public static let twoColumnsID = "two-columns"
    public static let threeColumnsID = "three-columns"
    public static let ultrawideID = "ultrawide"

    public static func columns(_ count: Int) -> Layout {
        let n = max(count, 1)
        let w = 1.0 / Double(n)
        return Layout(
            id: "columns-\(n)",
            name: "\(n) Columns",
            zones: (0..<n).map { Zone(id: $0 + 1, x: Double($0) * w, y: 0, width: w, height: 1) }
        )
    }

    public static func rows(_ count: Int) -> Layout {
        let n = max(count, 1)
        let h = 1.0 / Double(n)
        return Layout(
            id: "rows-\(n)",
            name: "\(n) Rows",
            zones: (0..<n).map { Zone(id: $0 + 1, x: 0, y: Double($0) * h, width: 1, height: h) }
        )
    }

    public static func grid(columns: Int, rows: Int) -> Layout {
        let c = max(columns, 1), r = max(rows, 1)
        let w = 1.0 / Double(c), h = 1.0 / Double(r)
        var zones: [Zone] = []
        for row in 0..<r {
            for col in 0..<c {
                zones.append(Zone(id: row * c + col + 1, x: Double(col) * w, y: Double(row) * h, width: w, height: h))
            }
        }
        return Layout(id: "grid-\(c)x\(r)", name: "Grid \(c)×\(r)", zones: zones)
    }

    /// A wide centre column with a narrower one on each side.
    public static func priority() -> Layout {
        Layout(
            id: "priority",
            name: "Priority",
            zones: [
                Zone(id: 1, x: 0, y: 0, width: 0.25, height: 1),
                Zone(id: 2, x: 0.25, y: 0, width: 0.5, height: 1),
                Zone(id: 3, x: 0.75, y: 0, width: 0.25, height: 1),
            ]
        )
    }

    /// A large main area on the left and two stacked zones on the right.
    public static func mainAndStack() -> Layout {
        Layout(
            id: "main-and-stack",
            name: "Main + Stack",
            zones: [
                Zone(id: 1, x: 0, y: 0, width: 0.6, height: 1),
                Zone(id: 2, x: 0.6, y: 0, width: 0.4, height: 0.5),
                Zone(id: 3, x: 0.6, y: 0.5, width: 0.4, height: 0.5),
            ]
        )
    }

    /// One zone covering the whole display: the blank canvas to split up from.
    public static func full() -> Layout {
        Layout(id: "full", name: "Full Screen", zones: [Zone(id: 1, x: 0, y: 0, width: 1, height: 1)])
    }

    /// A full-width zone on top and two side by side below it.
    public static func topAndSplit() -> Layout {
        Layout(
            id: "top-and-split",
            name: "Top + Two Below",
            zones: [
                Zone(id: 1, x: 0, y: 0, width: 1, height: 0.5),
                Zone(id: 2, x: 0, y: 0.5, width: 0.5, height: 0.5),
                Zone(id: 3, x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            ]
        )
    }

    /// For ultrawide displays: a medium zone, a large centre zone and two
    /// small zones stacked on the right.
    public static func ultrawide() -> Layout {
        Layout(
            id: ultrawideID,
            name: "Ultrawide",
            zones: [
                Zone(id: 1, x: 0, y: 0, width: 0.3, height: 1),
                Zone(id: 2, x: 0.3, y: 0, width: 0.45, height: 1),
                Zone(id: 3, x: 0.75, y: 0, width: 0.25, height: 0.5),
                Zone(id: 4, x: 0.75, y: 0.5, width: 0.25, height: 0.5),
            ]
        )
    }

    public static func all() -> [Layout] {
        [
            full(), columns(2), rows(2), columns(3), rows(3), columns(4), grid(columns: 2, rows: 2),
            grid(columns: 3, rows: 2), priority(), mainAndStack(), topAndSplit(), ultrawide(),
        ]
    }

    public static func defaultLayouts() -> [Layout] {
        var two = columns(2)
        two.id = twoColumnsID
        var three = columns(3)
        three.id = threeColumnsID
        return [two, three, ultrawide(), priority(), grid(columns: 2, rows: 2), mainAndStack()]
    }
}
