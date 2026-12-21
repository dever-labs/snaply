/// Whether Snaply can use the Accessibility API right now.
public enum AccessStatus: Equatable {
    case granted
    /// Not switched on under Privacy & Security > Accessibility.
    case notGranted
    /// macOS says the app is allowed, yet refuses its calls. Seen when the app
    /// was replaced or updated while it was running: the entry in the list
    /// belongs to the old copy.
    case stale

    /// - Parameters:
    ///   - listed: what macOS answers when asked whether the process is trusted.
    ///   - refused: a real call was turned down for lack of access.
    public init(listed: Bool, refused: Bool) {
        self = !listed ? .notGranted : (refused ? .stale : .granted)
    }
}
