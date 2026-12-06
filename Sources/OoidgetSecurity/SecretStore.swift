import Foundation

#if canImport(CLibSecret)
    import CLibSecret
#endif

/// Where generic passwords are kept: each by its service and account. Every failure is said as an `OSStatus`; nothing
/// answers as done that was not.
protocol SecretStore: Sendable {
    /// Nil only when there is no such item.
    func secret(_ item: SecretItemID) throws(SecretFailure) -> Secret?
    func store(_ secret: Secret, _ item: SecretItemID) throws(SecretFailure)
    /// Removes the item if it is there.
    func remove(_ item: SecretItemID) throws(SecretFailure)
}

struct SecretItemID: Hashable, Sendable {
    let service: String
    let account: String
}

/// What an item holds, and the words the keyring shows it by.
struct Secret: Equatable, Sendable {
    var value: Data
    var label: String
}

struct SecretFailure: Error, Equatable {
    let status: OSStatus
}

#if canImport(CLibSecret)
    /// The desktop's secret service, through libsecret. A locked keyring may show the desktop's prompt, and the call
    /// waits for it, as the Mac's does.
    struct DesktopSecretStore: SecretStore {
        func secret(_ item: SecretItemID) throws(SecretFailure) -> Secret? {
            var found: OpaquePointer?
            var label: UnsafeMutablePointer<CChar>?
            var error: UnsafeMutablePointer<GError>?
            switch oo_secret_find(item.service, item.account, &found, &label, &error) {
            case OO_SECRET_FOUND:
                defer {
                    secret_value_unref(UnsafeMutableRawPointer(found!))
                    g_free(label)
                }
                var length: gsize = 0
                let value = secret_value_get(found, &length).map { Data(bytes: $0, count: Int(length)) }
                return Secret(value: value ?? Data(), label: label.map { String(cString: $0) } ?? "")
            case OO_SECRET_ABSENT: return nil
            case OO_SECRET_LOCKED: throw SecretFailure(status: errSecInteractionNotAllowed)
            default: throw failure(error)
            }
        }

        func store(_ secret: Secret, _ item: SecretItemID) throws(SecretFailure) {
            var error: UnsafeMutablePointer<GError>?
            let stored = secret.value.withUnsafeBytes { bytes in
                oo_secret_store(
                    item.service, item.account, secret.label, bytes.baseAddress ?? UnsafeRawPointer(bitPattern: 1)!,
                    gssize(bytes.count), &error)
            }
            if error != nil { throw failure(error) }
            if stored == 0 { throw SecretFailure(status: errSecUserCanceled) }
        }

        func remove(_ item: SecretItemID) throws(SecretFailure) {
            var error: UnsafeMutablePointer<GError>?
            oo_secret_clear(item.service, item.account, &error)
            if error != nil { throw failure(error) }
        }

        /// The error said on standard error (its words name no secret) and made a status; the error is freed.
        private func failure(_ error: UnsafeMutablePointer<GError>?) -> SecretFailure {
            guard let error else { return SecretFailure(status: errSecIO) }
            defer { g_error_free(error) }
            let said = error.pointee.message.map { String(cString: $0) } ?? "unknown error"
            FileHandle.standardError.write(Data("ooidget adapters: the keychain: \(said)\n".utf8))
            return SecretFailure(status: status(oo_secret_error_kind(error)))
        }

        private func status(_ kind: OoSecretError) -> OSStatus {
            switch kind {
            case OO_SECRET_NO_SERVICE: errSecNotAvailable
            case OO_SECRET_IS_LOCKED: errSecInteractionNotAllowed
            case OO_SECRET_CANCELLED: errSecUserCanceled
            default: errSecIO
            }
        }
    }
#endif

/// Where there is no keychain to talk to.
struct NoSecretStore: SecretStore {
    func secret(_ item: SecretItemID) throws(SecretFailure) -> Secret? {
        throw SecretFailure(status: errSecNotAvailable)
    }
    func store(_ secret: Secret, _ item: SecretItemID) throws(SecretFailure) {
        throw SecretFailure(status: errSecNotAvailable)
    }
    func remove(_ item: SecretItemID) throws(SecretFailure) { throw SecretFailure(status: errSecNotAvailable) }
}
