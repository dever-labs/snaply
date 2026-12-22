import AppKit
import SnaplyCore

/// How actions and keys are named in the menu and in Settings.
enum ShortcutTitles {
    static func title(of action: ShortcutAction, layouts: [Layout]) -> String {
        switch action {
        case .zone(let id): return "Zone \(id)"
        case .next: return "Next Zone"
        case .previous: return "Previous Zone"
        case .nextDisplay: return "Next Display"
        case .previousDisplay: return "Previous Display"
        case .nextDesktop: return "Next Desktop (experimental)"
        case .previousDesktop: return "Previous Desktop (experimental)"
        case .nextLayout: return "Next Layout"
        case .layout(let id): return "Layout “\(layouts.first { $0.id == id }?.name ?? id)”"
        }
    }

    /// The character AppKit wants for a key in a menu, for the keys it can show.
    static func keyEquivalent(for keyCode: Int) -> String? {
        switch keyCode {
        case KeyCodes.leftArrow: return String(UnicodeScalar(NSLeftArrowFunctionKey)!)
        case KeyCodes.rightArrow: return String(UnicodeScalar(NSRightArrowFunctionKey)!)
        case KeyCodes.upArrow: return String(UnicodeScalar(NSUpArrowFunctionKey)!)
        case KeyCodes.downArrow: return String(UnicodeScalar(NSDownArrowFunctionKey)!)
        case 49: return " "
        default:
            let name = KeyCodes.name(of: keyCode)
            // Letters, digits and punctuation are their own key equivalent.
            return name.count == 1 && name.unicodeScalars.allSatisfy({ $0.isASCII }) ? name.lowercased() : nil
        }
    }
}
