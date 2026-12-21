#!/usr/bin/env python3
"""Temporary: plants one bug at a time in the app code and checks the end-to-end tests notice."""
import subprocess, sys

P = "Sources/Snaply/"
MUTANTS = [
    ("window is resized but never moved", P + "Platform.swift",
     "        setSize(target.size)\n        setPosition(target.origin)\n        setSize(target.size)",
     "        setSize(target.size)\n        setSize(target.size)"),
    ("window is moved but never resized", P + "Platform.swift",
     "        setSize(target.size)\n        setPosition(target.origin)\n        setSize(target.size)",
     "        setPosition(target.origin)"),
    ("refused size is not corrected", P + "Platform.swift",
     "            if origin != actual.origin {", "            if false {"),
    ("window list keeps the wrong layer", P + "Platform.swift",
     "guard (entry[kCGWindowLayer as String] as? Int) == 0,", "guard (entry[kCGWindowLayer as String] as? Int) == 1,"),
    ("display id is not the UUID", P + "Platform.swift",
     "            return string\n", "            return \"display-\" + string\n"),
    ("pointer position not flipped to top-left", P + "Platform.swift",
     "        Geometry.flipped(NSEvent.mouseLocation, primaryHeight: primaryHeight)", "        NSEvent.mouseLocation"),
    ("trigger key logic inverted", P + "DragSnapController.swift",
     "        return config.requireModifier ? held : !held", "        return config.requireModifier ? !held : held"),
    ("a moving window is never noticed", P + "DragSnapController.swift",
     "                    abs(nowWindow.bounds.minX - candidate.bounds.minX) >= 1\n                    || abs(nowWindow.bounds.minY - candidate.bounds.minY) >= 1",
     "                    abs(nowWindow.bounds.minX - candidate.bounds.minX) >= 100000\n                    && abs(nowWindow.bounds.minY - candidate.bounds.minY) >= 100000"),
    ("no snap on release", P + "DragSnapController.swift",
     "        engine.snap(window, from: frame, to: target, on: selection.screen, windowID: moving.id, recheck: true)", "        _ = (window, frame, target)"),
    ("overlay left on screen after a drag", P + "DragSnapController.swift",
     "    func cancel() {\n        gesture = nil\n        overlay.hide()", "    func cancel() {\n        gesture = nil"),
    ("event monitors never installed", P + "DragSnapController.swift",
     "        guard monitors.isEmpty else { return }\n        let mask", "        guard false else { return }\n        let mask"),
    ("next goes backwards", P + "SnapEngine.swift",
     "        case .next: target = Geometry.neighbour(of: frame, in: placed, step: 1)", "        case .next: target = Geometry.neighbour(of: frame, in: placed, step: -1)"),
    ("shortcut goes to the wrong zone", P + "SnapEngine.swift",
     "        case .zone(let id): target = placed.first { $0.id == id }", "        case .zone(let id): target = placed.first { $0.id == id + 1 }"),
    ("size not restored when leaving a zone", P + "SnapEngine.swift",
     "        window.setSize(remembered.originalSize)", "        _ = window"),
    ("zone-to-zone forgets the original size", P + "SnapEngine.swift",
     "                memory[id] = Memory(originalSize: existing.originalSize, snappedFrame: result)", "                memory[id] = Memory(originalSize: current.size, snappedFrame: result)"),
    ("snap targets the wrong display bounds / ignores target", P + "SnapEngine.swift",
     "        guard let result = window.setFrame(target, within: screen.visibleFrame) else { return }", "        guard let result = window.setFrame(target.offsetBy(dx: 40, dy: 0), within: screen.visibleFrame) else { return }"),
    ("digit shortcut mapped to the wrong zone", P + "HotkeyManager.swift",
     "            bindings.append((UInt32(digit), keyCode, .zone(digit), \"\\(digit)\"))", "            bindings.append((UInt32(digit), keyCode, .zone(digit + 1), \"\\(digit)\"))"),
    ("arrow shortcuts swapped", P + "HotkeyManager.swift",
     "        bindings.append((100, kVK_RightArrow, .next, \"→\"))", "        bindings.append((100, kVK_RightArrow, .previous, \"→\"))"),
    ("shift alone accepted as shortcut modifier", P + "HotkeyManager.swift",
     "        modifiers.contains { $0 != .shift }", "        !modifiers.isEmpty"),
    ("turning off macOS tiling turns it on", P + "SystemTiling.swift",
     "CFPreferencesSetAppValue(trigger.key as CFString, kCFBooleanFalse, domain)", "CFPreferencesSetAppValue(trigger.key as CFString, kCFBooleanTrue, domain)"),
    ("edge restore is never retried", P + "SnapEngine.swift",
     "        guard pendingRestore != nil else { return }", "        guard pendingRestore != nil, restoreGeneration < 0 else { return }"),
    ("original size forgotten when dropped into a zone before it fitted", P + "SnapEngine.swift",
     "            if let pending = pendingRestore, pending.id == id {", "            if let pending = pendingRestore, pending.id == id, pending.id == 0 {"),
    ("refused size: window left hanging off the display", "Sources/SnaplyCore/Geometry.swift",
     "        if x + size.width > bounds.maxX { x = bounds.maxX - size.width }", "        if x + size.width > bounds.maxX + 100000 { x = bounds.maxX - size.width }"),
    # Expected to survive: no test can tell whether macOS still honours a key.
    ("EXPECTED-SURVIVOR tiling key renamed", P + "SystemTiling.swift",
     "(\"EnableTilingByEdgeDrag\", ", "(\"EnableTilingByEdgeDragRenamed\", "),
]

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)

rows, bad = [], 0
if len(sys.argv) > 1:
    MUTANTS = [m for m in MUTANTS if sys.argv[1] in m[0]]
run(["swift", "build", "--build-tests"])
baseline = run(["swift", "test", "--skip-build", "--filter", "SnaplyAppTests"])
if baseline.returncode != 0:
    print("BASELINE FAILED: the suite does not pass without a planted bug, so the results would mean nothing.")
    print("\n".join(l for l in (baseline.stdout + baseline.stderr).splitlines() if "error: -[" in l))
    sys.exit(2)
print("BASELINE ok")
for name, path, old, new in MUTANTS:
    original = open(path).read()
    if original.count(old) != 1:
        rows.append((name, "NOT APPLIED (%d matches)" % original.count(old), "")); bad += 1; continue
    open(path, "w").write(original.replace(old, new))
    try:
        build = run(["swift", "build", "--build-tests"])
        if build.returncode != 0:
            rows.append((name, "DID NOT COMPILE", "")); bad += 1; continue
        test = run(["swift", "test", "--skip-build", "--filter", "SnaplyAppTests"])
        out = test.stdout + test.stderr
        failed = sorted({l.split("[SnaplyAppTests.")[1].split("]")[0] for l in out.splitlines() if "error: -[SnaplyAppTests." in l})
        expected_survivor = name.startswith("EXPECTED-SURVIVOR")
        if test.returncode != 0:
            rows.append((name, "caught", ", ".join(failed)))
            if expected_survivor: bad += 1
        else:
            rows.append((name, "SURVIVED", ""))
            if not expected_survivor: bad += 1
    finally:
        open(path, "w").write(original)

for name, verdict, tests in rows:
    print(f"MUTANT | {verdict:16} | {name} | {tests}")
print(f"SUMMARY caught={sum(1 for r in rows if r[1]=='caught')} total={len(rows)} unexpected={bad}")
sys.exit(1 if bad else 0)
