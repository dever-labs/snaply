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
    /// Shortcuts need ⌃, ⌥ or ⌘: with Shift alone they would swallow typing.
    static func isUsable(_ modifiers: [ModifierKey]) -> Bool {
        Shortcut.usable(modifiers)
    }

    /// Registers the default shortcuts for a modifier set: ⟨modifiers⟩+1…9,
    /// ←/→ and ↑/↓.
    @discardableResult
    func register(modifiers: [ModifierKey]) -> String? {
        guard HotkeyManager.isUsable(modifiers) else {
            unregisterAll()
            return "Shortcuts are off: choose at least ⌃, ⌥ or ⌘."
        }
        return register(Config(hotkeyModifiers: modifiers).resolvedShortcuts().bindings)
    }

    /// Registers exactly these shortcuts. Returns a message if any could not
    /// be claimed (usually because another app owns it).
    @discardableResult
    func register(_ bindings: [(action: ShortcutAction, shortcut: Shortcut)]) -> String? {
        unregisterAll()
        installHandlerIfNeeded()

        var failed: [String] = []
        for (index, binding) in bindings.enumerated() {
            var carbon: UInt32 = 0
            for modifier in binding.shortcut.modifiers {
                switch modifier {
                case .shift: carbon |= UInt32(shiftKey)
                case .control: carbon |= UInt32(controlKey)
                case .option: carbon |= UInt32(optionKey)
                case .command: carbon |= UInt32(cmdKey)
                }
            }
            var ref: EventHotKeyRef?
            let number = UInt32(index + 1)
            let id = EventHotKeyID(signature: HotkeyManager.signature, id: number)
            let status = RegisterEventHotKey(
                UInt32(binding.shortcut.keyCode), carbon, id, GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                registered.append(ref)
                actions[number] = binding.action
            } else {
                failed.append(binding.shortcut.displayName)
            }
        }
        return failed.isEmpty ? nil : "In use by another app: " + failed.joined(separator: ", ")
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
