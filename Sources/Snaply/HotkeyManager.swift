import AppKit
import Carbon.HIToolbox
import SnaplyCore

/// System-wide shortcuts through Carbon hot keys: they need no permission, never
/// see any other keystroke, and keep working when an event tap would be disabled.
final class HotkeyManager {
    var onAction: ((SnapAction) -> Void)?

    private var registered: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private var actions: [UInt32: SnapAction] = [:]

    private static let signature: OSType = 0x534E_5059  // 'SNPY'
    private static let digitKeyCodes: [Int: Int] = [
        1: kVK_ANSI_1, 2: kVK_ANSI_2, 3: kVK_ANSI_3, 4: kVK_ANSI_4, 5: kVK_ANSI_5,
        6: kVK_ANSI_6, 7: kVK_ANSI_7, 8: kVK_ANSI_8, 9: kVK_ANSI_9,
    ]

    /// Shortcuts need ⌃, ⌥ or ⌘: with Shift alone they would swallow typing.
    static func isUsable(_ modifiers: [ModifierKey]) -> Bool {
        modifiers.contains { $0 != .shift }
    }

    /// Registers ⟨modifiers⟩+1…9 and ⟨modifiers⟩+←/→. Returns a message if any
    /// shortcut could not be claimed (usually because another app owns it).
    @discardableResult
    func register(modifiers: [ModifierKey]) -> String? {
        unregisterAll()
        guard HotkeyManager.isUsable(modifiers) else {
            return "Shortcuts are off: choose at least ⌃, ⌥ or ⌘."
        }
        installHandlerIfNeeded()

        var carbon: UInt32 = 0
        for modifier in modifiers {
            switch modifier {
            case .shift: carbon |= UInt32(shiftKey)
            case .control: carbon |= UInt32(controlKey)
            case .option: carbon |= UInt32(optionKey)
            case .command: carbon |= UInt32(cmdKey)
            }
        }

        var bindings: [(id: UInt32, keyCode: Int, action: SnapAction, label: String)] = []
        for (digit, keyCode) in HotkeyManager.digitKeyCodes.sorted(by: { $0.key < $1.key }) {
            bindings.append((UInt32(digit), keyCode, .zone(digit), "\(digit)"))
        }
        bindings.append((100, kVK_RightArrow, .next, "→"))
        bindings.append((101, kVK_LeftArrow, .previous, "←"))

        var failed: [String] = []
        for binding in bindings {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: HotkeyManager.signature, id: binding.id)
            let status = RegisterEventHotKey(
                UInt32(binding.keyCode), carbon, id, GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                registered.append(ref)
                actions[binding.id] = binding.action
            } else {
                failed.append(binding.label)
            }
        }
        guard !failed.isEmpty else { return nil }
        let prefix = ModifierKey.symbols(for: modifiers)
        return "In use by another app: " + failed.map { prefix + $0 }.joined(separator: ", ")
    }

    func unregisterAll() {
        registered.forEach { UnregisterEventHotKey($0) }
        registered.removeAll()
        actions.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard status == noErr, id.signature == HotkeyManager.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                if let action = manager.actions[id.id] { manager.onAction?(action) }
                return noErr
            },
            1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}
