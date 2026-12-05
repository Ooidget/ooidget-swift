@_exported public import Foundation
import Synchronization

// Security's generic-password calls, as source that keeps keys in the keychain makes them. There is no keychain behind
// them yet: items are kept in this process's memory and are gone when it ends, which is said on standard error when
// the first is added. Nothing is ever written to disk.

public typealias OSStatus = Int32
public typealias CFDictionary = NSDictionary
public typealias CFString = String
public typealias CFTypeRef = AnyObject

public let errSecSuccess: OSStatus = 0
public let errSecParam: OSStatus = -50
public let errSecUserCanceled: OSStatus = -128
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
public let kSecAttrAccessible = "pdmn"
public let kSecAttrAccessibleWhenUnlockedThisDeviceOnly = "akpu"
public let kSecAttrSynchronizable = "sync"
public let kSecValueData = "v_Data"
public let kSecReturnData = "r_Data"
public let kSecMatchLimit = "m_Limit"
public let kSecMatchLimitOne = "m_LimitOne"

private struct Key: Hashable {
    let service: String
    let account: String
    init?(_ query: CFDictionary) {
        guard query[kSecClass] as? String == kSecClassGenericPassword,
            let service = query[kSecAttrService] as? String, let account = query[kSecAttrAccount] as? String
        else { return nil }
        self.service = service
        self.account = account
    }
}

private struct Store {
    var items: [Key: Data] = [:]
    var warned = false

    mutating func warnOnce() {
        guard !warned else { return }
        warned = true
        FileHandle.standardError.write(
            Data("ooidget adapters: no keychain yet: keys are kept in memory and lost when the app ends\n".utf8))
    }
}
private let store = Mutex(Store())

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemAdd(_ attributes: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    guard let key = Key(attributes), let value = attributes[kSecValueData] as? Data else { return errSecParam }
    return store.withLock { store in
        guard store.items[key] == nil else { return errSecDuplicateItem }
        store.items[key] = value
        store.warnOnce()
        return errSecSuccess
    }
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemUpdate(_ query: CFDictionary, _ attributes: CFDictionary) -> OSStatus {
    guard let key = Key(query) else { return errSecParam }
    let value = attributes[kSecValueData] as? Data
    return store.withLock { store in
        guard store.items[key] != nil else { return errSecItemNotFound }
        if let value { store.items[key] = value }
        return errSecSuccess
    }
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemCopyMatching(_ query: CFDictionary, _ result: UnsafeMutablePointer<CFTypeRef?>?) -> OSStatus {
    guard let key = Key(query) else { return errSecParam }
    let found = store.withLock { store in
        // (asked for before anything was added: an app that remembers a key from an earlier run will not find it)
        store.warnOnce()
        return store.items[key]
    }
    guard let value = found else { return errSecItemNotFound }
    result?.pointee = value as NSData
    return errSecSuccess
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecItemDelete(_ query: CFDictionary) -> OSStatus {
    guard let key = Key(query) else { return errSecParam }
    return store.withLock { $0.items.removeValue(forKey: key) == nil ? errSecItemNotFound : errSecSuccess }
}

// (Apple's name)
// swift-format-ignore: AlwaysUseLowerCamelCase
public func SecCopyErrorMessageString(_ status: OSStatus, _ reserved: UnsafeMutableRawPointer?) -> CFString? {
    switch status {
    case errSecSuccess: "No error."
    case errSecParam: "A parameter was not valid."
    case errSecItemNotFound: "The item could not be found."
    case errSecDuplicateItem: "The item already exists."
    default: "Error \(status)."
    }
}
