import Foundation
import OoidgetKit

/// The one app a test process shares - the host has one app a process -, made on first use with whatever the tests
/// keep with it (`Context`: its resources). A process keeps one of these.
public final class SharedApplication<Context>: @unchecked Sendable {
    private let lock = NSRecursiveLock()
    private let make: () throws -> (Application, Context)
    private var shared: (app: Application, context: Context)?
    private var isAlone = false

    public init(_ make: @escaping () throws -> (Application, Context)) { self.make = make }

    /// Runs `body` with the shared app, one caller at a time.
    public func with<T>(_ body: (Application, Context) throws -> T) throws -> T {
        try lock.withLock {
            precondition(!isAlone, "an app of a test's own is alive: use that one, not the shared one")
            if shared == nil { shared = try make() }
            return try body(shared!.app, shared!.context)
        }
    }

    /// Runs `body`, which makes and lets go of an app of its own, with the shared one let go of.
    public func alone<T>(_ body: () throws -> T) rethrows -> T {
        try lock.withLock {
            shared = nil  // (the native host can have only one live application)
            isAlone = true
            defer { isAlone = false }
            return try body()
        }
    }
}
