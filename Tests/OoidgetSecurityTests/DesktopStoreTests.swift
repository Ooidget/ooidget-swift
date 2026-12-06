import Foundation
import Testing

@testable import OoidgetSecurity

/// libsecret itself, over a message bus made for the test (tools/with_private_bus.sh): first with nobody answering as
/// the secret service, then with a stand-in for it (tools/secret-test/service.py). Skipped anywhere else, so that no
/// run of the tests reaches the person's keyring.
private nonisolated let onPrivateBus = ProcessInfo.processInfo.environment["OOIDGET_PRIVATE_BUS"] == "1"

private func service(_ mode: String) throws -> Process {
    let script = URL(fileURLWithPath: #filePath).appendingPathComponent("../../../tools/secret-test/service.py")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["python3", "-I", script.standardized.path, mode]
    process.standardInput = FileHandle.nullDevice
    let ready = Pipe()
    process.standardOutput = ready
    try process.run()
    // (it says so once the name is its own)
    let said = ready.fileHandleForReading.availableData
    try #require(String(decoding: said, as: UTF8.self).hasPrefix("ready"))
    return process
}

private func stop(_ process: Process) {
    // (not `terminate`: a child of the test runner inherits its threads' blocked SIGTERM)
    kill(process.processIdentifier, SIGKILL)
    process.waitUntilExit()
}

private var item: [String: Any] {
    [kSecClass: kSecClassGenericPassword, kSecAttrService: "tests", kSecAttrAccount: "one"]
}
private func with(_ value: Data) -> NSDictionary {
    item.merging([kSecValueData: value, kSecAttrLabel: "a test's"]) { _, new in new } as NSDictionary
}
private func changed(_ value: Data) -> NSDictionary { [kSecValueData: value] }
private func read() -> (OSStatus, Data?) {
    var found: CFTypeRef?
    let status = SecItemCopyMatching(item as NSDictionary, &found)
    return (status, found as? Data)
}

private func everyCallSaysThereIsNoKeychain() {
    #expect(SecItemAdd(with(Data("a".utf8)), nil) == errSecNotAvailable)
    #expect(SecItemUpdate(item as NSDictionary, changed(Data("a".utf8))) == errSecNotAvailable)
    #expect(read().0 == errSecNotAvailable)
    #expect(SecItemDelete(item as NSDictionary) == errSecNotAvailable)
}

@Suite(.serialized, .enabled(if: onPrivateBus, "run by tools/with_private_bus.sh")) struct DesktopStoreTests {
    @Test(.timeLimit(.minutes(1))) func aSecretServiceKeepsItemsAndItsAbsenceIsSaid() throws {
        everyCallSaysThereIsNoKeychain()
        let running = try service("open")
        // (bytes that are not text, a zero among them)
        let secret = Data([0, 1, 255, 0, 42])
        do {
            defer { stop(running) }
            #expect(read().0 == errSecItemNotFound)
            #expect(SecItemAdd(with(secret), nil) == errSecSuccess)
            #expect(read() == (errSecSuccess, secret))
            #expect(SecItemAdd(with(secret), nil) == errSecDuplicateItem)
            #expect(SecItemUpdate(item as NSDictionary, changed(Data("second".utf8))) == errSecSuccess)
            #expect(read() == (errSecSuccess, Data("second".utf8)))
            #expect(SecItemUpdate(item as NSDictionary, changed(Data("third".utf8))) == errSecSuccess)
            let kept = try DesktopSecretStore().secret(SecretItemID(service: "tests", account: "one"))
            #expect(kept == Secret(value: Data("third".utf8), label: "a test's"))
            #expect(SecItemDelete(item as NSDictionary) == errSecSuccess)
            #expect(read().0 == errSecItemNotFound)
        }
        everyCallSaysThereIsNoKeychain()
    }

    /// A locked keyring whose prompt the person dismisses.
    @Test(.timeLimit(.minutes(1))) func aDismissedPromptNeverSaysSaved() throws {
        let running = try service("locked")
        defer { stop(running) }
        #expect(SecItemAdd(with(Data("a".utf8)), nil) != errSecSuccess)
        #expect(SecItemUpdate(item as NSDictionary, changed(Data("a".utf8))) != errSecSuccess)
        let status = read().0
        #expect(status != errSecSuccess && status != errSecItemNotFound)
        #expect(SecItemDelete(item as NSDictionary) != errSecSuccess)
    }
}
