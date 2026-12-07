// Sparkle's updater under its name: there is no updater on this system, so it never has an update to offer and
// answers that it cannot check (the app shows no "Check for Updates…" then).
public import Foundation

public protocol SPUUpdaterDelegate: AnyObject {}
public protocol SPUStandardUserDriverDelegate: AnyObject {}

@MainActor open class SPUUpdater: NSObject {
    open private(set) var canCheckForUpdates = false
    open var automaticallyChecksForUpdates = false
    open var automaticallyDownloadsUpdates = false
    open var updateCheckInterval: TimeInterval = 86_400
    open func checkForUpdates() {}
    open func start() throws {}
}

@MainActor open class SPUStandardUpdaterController: NSObject {
    open private(set) var updater = SPUUpdater()

    public init(
        startingUpdater: Bool, updaterDelegate: SPUUpdaterDelegate?, userDriverDelegate: SPUStandardUserDriverDelegate?
    ) {
        super.init()
    }
    open func checkForUpdates(_ sender: Any?) {}
}
