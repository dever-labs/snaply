/// Undo and redo for anything that can be compared: remembers earlier states,
/// newest last, up to a limit.
public struct EditHistory<State: Equatable> {
    private var undone: [State] = []
    private var past: [State] = []
    public let limit: Int

    public init(limit: Int = 100) {
        self.limit = limit
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !undone.isEmpty }

    /// Call after a change with the state from before it. A change that left
    /// everything as it was is not a step.
    public mutating func record(before: State, after: State) {
        guard before != after else { return }
        past.append(before)
        if past.count > limit { past.removeFirst(past.count - limit) }
        undone.removeAll()
    }

    /// The state to go back to, given the current one.
    public mutating func undo(from current: State) -> State? {
        guard let previous = past.popLast() else { return nil }
        undone.append(current)
        return previous
    }

    public mutating func redo(from current: State) -> State? {
        guard let next = undone.popLast() else { return nil }
        past.append(current)
        return next
    }
}
