import Foundation
import Synchronization
import Testing

@testable import OoidgetSecurity

/// A store of the test's own: nothing of the person's keyring is near it.
private final class FakeStore: SecretStore {
    struct State {
        var items: [SecretItemID: Secret] = [:]
        /// What every call fails with.
        var failure: OSStatus?
        /// A store that says yes and keeps nothing, and a removal likewise.
        var deaf = false
        /// A service that keeps a label in its own words.
        var rewritesLabels = false
    }
    let state = Mutex(State())

    private func read<T: Sendable>(_ body: (inout State) -> T) throws(SecretFailure) -> T {
        if let status = state.withLock({ $0.failure }) { throw SecretFailure(status: status) }
        return state.withLock { body(&$0) }
    }
    func secret(_ item: SecretItemID) throws(SecretFailure) -> Secret? { try read { $0.items[item] } }
    func store(_ secret: Secret, _ item: SecretItemID) throws(SecretFailure) {
        try read {
            var kept = secret
            if $0.rewritesLabels { kept.label = secret.label.uppercased() }
            if !$0.deaf { $0.items[item] = kept }
        }
    }
    func remove(_ item: SecretItemID) throws(SecretFailure) { try read { if !$0.deaf { $0.items[item] = nil } } }
}

private func query(_ account: String = "one", _ more: [String: Any] = [:]) -> CFDictionary {
    var query: [String: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "tests", kSecAttrAccount: account,
    ]
    query.merge(more) { _, new in new }
    return query as CFDictionary
}

private func read(_ keychain: Keychain, _ account: String = "one") -> (OSStatus, Data?) {
    var found: CFTypeRef?
    let status = keychain.copyMatching(query(account, [kSecReturnData: true]), &found)
    return (status, found as? Data)
}

@Suite struct KeychainTests {
    @Test func anItemIsAddedReadUpdatedAndDeleted() {
        let keychain = Keychain(store: FakeStore())
        #expect(read(keychain).0 == errSecItemNotFound)
        #expect(keychain.update(query(), [kSecValueData: Data("b".utf8)]) == errSecItemNotFound)
        #expect(keychain.add(query("one", [kSecValueData: Data("a".utf8)])) == errSecSuccess)
        #expect(keychain.add(query("one", [kSecValueData: Data("z".utf8)])) == errSecDuplicateItem)
        #expect(read(keychain) == (errSecSuccess, Data("a".utf8)))
        #expect(read(keychain, "two").0 == errSecItemNotFound)
        #expect(keychain.update(query(), [kSecValueData: Data("b".utf8)]) == errSecSuccess)
        #expect(read(keychain) == (errSecSuccess, Data("b".utf8)))
        // (a change of the label alone keeps the value)
        #expect(keychain.update(query(), [kSecAttrLabel: "renamed"]) == errSecSuccess)
        #expect(read(keychain) == (errSecSuccess, Data("b".utf8)))
        #expect(keychain.delete(query()) == errSecSuccess)
        #expect(keychain.delete(query()) == errSecItemNotFound)
    }

    @Test func anUpdateKeepsTheLabelItIsNotGivenAndRefusesWhatItWouldNotDo() throws {
        let store = FakeStore()
        let keychain = Keychain(store: store)
        let item = SecretItemID(service: "tests", account: "one")
        #expect(
            keychain.add(query("one", [kSecValueData: Data("a".utf8), kSecAttrLabel: "mine"])) == errSecSuccess)
        let change: [String: Any] = [
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly, kSecValueData: Data("b".utf8),
        ]
        #expect(keychain.update(query(), change as CFDictionary) == errSecSuccess)
        #expect(store.state.withLock { $0.items[item]?.label } == "mine")
        // (a rename to another account, and an attribute nothing here keeps)
        for change in [[kSecAttrAccount: "two"], [kSecAttrService: "other"], ["icmt": "a comment"]] {
            #expect(keychain.update(query(), change as CFDictionary) == errSecParam)
        }
        #expect(read(keychain) == (errSecSuccess, Data("b".utf8)))
    }

    @Test(arguments: [errSecNotAvailable, errSecInteractionNotAllowed, errSecUserCanceled, errSecIO])
    func aStoresFailureIsEveryCalls(_ status: OSStatus) {
        let store = FakeStore()
        store.state.withLock { $0.failure = status }
        let keychain = Keychain(store: store)
        #expect(keychain.add(query("one", [kSecValueData: Data("a".utf8)])) == status)
        #expect(keychain.update(query(), [kSecValueData: Data("a".utf8)]) == status)
        #expect(read(keychain).0 == status)
        #expect(keychain.delete(query()) == status)
    }

    @Test func nothingIsSaidDoneThatTheStoreDoesNotShow() {
        let store = FakeStore()
        let keychain = Keychain(store: store)
        store.state.withLock { $0.deaf = true }
        #expect(keychain.add(query("one", [kSecValueData: Data("a".utf8)])) == errSecIO)
        store.state.withLock {
            $0.items[SecretItemID(service: "tests", account: "one")] = Secret(value: Data("a".utf8), label: "")
        }
        #expect(keychain.update(query(), [kSecValueData: Data("b".utf8)]) == errSecIO)
        #expect(keychain.delete(query()) == errSecIO)
    }

    @Test func textWithANulOrAValueOfTheWrongTypeIsRefusedNotCutShortOrIgnored() {
        let store = FakeStore()
        let keychain = Keychain(store: store)
        let value = Data("a".utf8)
        #expect(
            keychain.add(
                [
                    kSecClass: kSecClassGenericPassword, kSecAttrService: "te\0sts", kSecAttrAccount: "one",
                    kSecValueData: value,
                ] as CFDictionary) == errSecParam)
        #expect(keychain.add(query("on\0e", [kSecValueData: value])) == errSecParam)
        #expect(keychain.add(query("one", [kSecValueData: value, kSecAttrLabel: "la\0bel"])) == errSecParam)
        #expect(keychain.add(query("one", [kSecValueData: value, kSecAttrLabel: 7])) == errSecParam)
        #expect(read(keychain).0 == errSecItemNotFound)
        #expect(keychain.add(query("one", [kSecValueData: value])) == errSecSuccess)
        // (a value that is a string, a label that is not one: present and wrong, not left as it was)
        #expect(keychain.update(query(), [kSecValueData: "b"]) == errSecParam)
        #expect(keychain.update(query(), [kSecAttrLabel: Data()]) == errSecParam)
        #expect(keychain.update(query(), [kSecAttrLabel: "la\0bel"]) == errSecParam)
        #expect(read(keychain) == (errSecSuccess, value))
    }

    @Test func aServiceThatKeepsTheLabelInItsOwnWordsHasKeptTheItem() {
        let store = FakeStore()
        store.state.withLock { $0.rewritesLabels = true }
        let keychain = Keychain(store: store)
        #expect(keychain.add(query("one", [kSecValueData: Data("a".utf8), kSecAttrLabel: "mine"])) == errSecSuccess)
        #expect(keychain.update(query(), [kSecAttrLabel: "yours"]) == errSecSuccess)
    }

    @Test func aQueryThatNamesNoGenericPasswordIsRefused() {
        let keychain = Keychain(store: FakeStore())
        #expect(keychain.delete([kSecAttrService: "tests"] as CFDictionary) == errSecParam)
        #expect(keychain.add(query()) == errSecParam)
    }

    @Test func withNoKeychainEveryCallSaysSo() {
        let keychain = Keychain(store: NoSecretStore())
        #expect(keychain.add(query("one", [kSecValueData: Data("a".utf8)])) == errSecNotAvailable)
        #expect(read(keychain).0 == errSecNotAvailable)
    }
}
