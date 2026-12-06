@_exported public import Foundation

// Security's generic-password calls, as source that keeps keys in the keychain makes them, over the desktop's secret
// service (SecretStore.swift). A call says success only once the service shows what it was asked for.

public typealias OSStatus = Int32
public typealias CFDictionary = NSDictionary
public typealias CFString = String
public typealias CFTypeRef = AnyObject

public let errSecSuccess: OSStatus = 0
public let errSecIO: OSStatus = -36
public let errSecParam: OSStatus = -50
public let errSecUserCanceled: OSStatus = -128
public let errSecNotAvailable: OSStatus = -25291
public let errSecAuthFailed: OSStatus = -25293
public let errSecDuplicateItem: OSStatus = -25299
public let errSecItemNotFound: OSStatus = -25300
public let errSecInteractionNotAllowed: OSStatus = -25308
public let errSecDecode: OSStatus = -26275

public let kSecClass = "class"
public let kSecClassGenericPassword = "genp"
public let kSecAttrService = "svce"
public let kSecAttrAccount = "acct"
public let kSecAttrLabel = "labl"
// (accepted and not acted on: the secret service says for itself when its items can be read)
public let kSecAttrAccessible = "pdmn"
public let kSecAttrAccessibleWhenUnlockedThisDeviceOnly = "akpu"
public let kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly = "cku"
public let kSecAttrSynchronizable = "sync"
public let kSecValueData = "v_Data"
public let kSecReturnData = "r_Data"
public let kSecMatchLimit = "m_Limit"
public let kSecMatchLimitOne = "m_LimitOne"

/// The four calls over a store.
struct Keychain: Sendable {
    let store: any SecretStore

    static var desktop: Keychain {
        #if canImport(CLibSecret)
            Keychain(store: DesktopSecretStore())
        #else
            Keychain(store: NoSecretStore())
        #endif
    }

    /// What a dictionary says of an attribute: nothing, a value of the type wanted, or something else (a value of
    /// another type, or text with a NUL in it, which the secret service would cut short): refused, not ignored.
    private enum Attribute<Value> {
        case absent
        case given(Value)
        case invalid
    }

    private static func attribute<Value>(_ key: String, _ dictionary: CFDictionary, as type: Value.Type) -> Attribute<
        Value
    > {
        guard let present = dictionary[key] else { return .absent }
        guard let value = present as? Value else { return .invalid }
        if let text = value as? String, text.utf8.contains(0) { return .invalid }
        return .given(value)
    }

    private static func item(_ query: CFDictionary) -> SecretItemID? {
        guard query[kSecClass] as? String == kSecClassGenericPassword,
            case .given(let service) = attribute(kSecAttrService, query, as: String.self),
            case .given(let account) = attribute(kSecAttrAccount, query, as: String.self)
        else { return nil }
        return SecretItemID(service: service, account: account)
    }

    private func status(_ query: CFDictionary, _ act: (SecretItemID) throws(SecretFailure) -> OSStatus) -> OSStatus {
        guard let item = Self.item(query) else { return errSecParam }
        do { return try act(item) } catch { return error.status }
    }

    /// Stored, then read back: a service that says yes and keeps nothing is a failure. Only the value is compared: a
    /// service may keep the label in its own words.
    private func keep(_ secret: Secret, _ item: SecretItemID) throws(SecretFailure) -> OSStatus {
        try store.store(secret, item)
        return try store.secret(item)?.value == secret.value ? errSecSuccess : errSecIO
    }

    /// What an update may name: the value and the label, which it changes, and what `add` accepts without acting on.
    /// Anything else, a move to another service or account among them, is refused rather than said done.
    private static let updatable: Set<String> = [
        kSecValueData, kSecAttrLabel, kSecAttrAccessible, kSecAttrSynchronizable,
    ]

    func add(_ attributes: CFDictionary) -> OSStatus {
        guard case .given(let value) = Self.attribute(kSecValueData, attributes, as: Data.self) else {
            return errSecParam
        }
        let label: String?
        switch Self.attribute(kSecAttrLabel, attributes, as: String.self) {
        case .invalid: return errSecParam
        case .absent: label = nil
        case .given(let text): label = text
        }
        return status(attributes) { item throws(SecretFailure) in
            guard try store.secret(item) == nil else { return errSecDuplicateItem }
            return try keep(Secret(value: value, label: label ?? item.service), item)
        }
    }

    func update(_ query: CFDictionary, _ attributes: CFDictionary) -> OSStatus {
        guard attributes.allKeys.allSatisfy({ ($0 as? String).map(Self.updatable.contains) == true }) else {
            return errSecParam
        }
        let value = Self.attribute(kSecValueData, attributes, as: Data.self)
        let label = Self.attribute(kSecAttrLabel, attributes, as: String.self)
        if case .invalid = value { return errSecParam }
        if case .invalid = label { return errSecParam }
        return status(query) { item throws(SecretFailure) in
            guard var secret = try store.secret(item) else { return errSecItemNotFound }
            if case .given(let data) = value { secret.value = data }
            if case .given(let text) = label { secret.label = text }
            return try keep(secret, item)
        }
    }

    func copyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
        status(query) { item throws(SecretFailure) in
            guard let secret = try store.secret(item) else { return errSecItemNotFound }
            result?.pointee = secret.value as NSData
            return errSecSuccess
        }
    }

    func delete(_ query: CFDictionary) -> OSStatus {
        status(query) { item throws(SecretFailure) in
            guard try store.secret(item) != nil else { return errSecItemNotFound }
            try store.remove(item)
            return try store.secret(item) == nil ? errSecSuccess : errSecIO
        }
    }
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    Keychain.desktop.add(attributes)
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemUpdate(_ query: CFDictionary, _ attributes: CFDictionary) -> OSStatus {
    Keychain.desktop.update(query, attributes)
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    Keychain.desktop.copyMatching(query, result)
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemDelete(_ query: CFDictionary) -> OSStatus { Keychain.desktop.delete(query) }

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecCopyErrorMessageString(_ status: OSStatus, _ reserved: UnsafeMutableRawPointer?) -> CFString? {
    switch status {
    case errSecSuccess: "No error."
    case errSecIO: "The keychain did not keep the change."
    case errSecParam: "A parameter was not valid."
    case errSecUserCanceled: "The request to unlock the keychain was dismissed."
    case errSecNotAvailable: "No keychain is available: this desktop has no secret service."
    case errSecItemNotFound: "The item could not be found."
    case errSecDuplicateItem: "The item already exists."
    case errSecInteractionNotAllowed: "The keychain is locked."
    default: "Error \(status)."
    }
}
