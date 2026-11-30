import Observation

/// One standing observation of the `@Observable` values a read touched, in place of the one before.
final class StateWatch: @unchecked Sendable {
    /// Read along with every value, so that changing it ends the observation made: Observation lets go of one only
    /// when something it read changes, and values that never do would pile them up.
    @Observable final class Turn { var count = 0 }
    private let turn = Turn()
    private var retiring = false

    /// `value()`; `changed` is called once, as the first `@Observable` value it read is about to change (on the thread
    /// changing it), unless another read came first.
    func read<Value>(_ value: () -> Value, changed: @escaping @Sendable () -> Void) -> Value {
        retiring = true
        turn.count += 1
        retiring = false
        return withObservationTracking {
            _ = turn.count
            return value()
        } onChange: { [weak self] in
            if self?.retiring == false { changed() }
        }
    }
}
