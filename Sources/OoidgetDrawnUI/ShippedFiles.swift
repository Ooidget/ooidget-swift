import Foundation
import OoidgetAppKit

#if os(Linux)
    import Glibc
#endif

/// Files an app ships for this layer as its SwiftPM resources, so that a plain `swift build` leaves them where they are
/// found: in the program's own target's resource bundle, `<package>_<program>.bundle`, beside the program.
enum ShippedFiles {
    /// The program, by a way that asks `Bundle` nothing: `Bundle.main` reads `Info.plist` once, at first use.
    private static var program: URL? {
        #if os(Linux)
            let linked = try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/exe")
            return linked.map { URL(fileURLWithPath: $0) }
        #else
            Bundle.main.executableURL
        #endif
    }

    /// The path of `name` in the program's resource bundle, relative to the program's folder.
    static func path(of name: String, in folder: URL, program: String) -> String? {
        let bundles = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for bundle in bundles.sorted() where bundle.hasSuffix("_\(program).bundle") {
            let path = "\(bundle)/\(name)"
            if FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path) { return path }
        }
        return nil
    }

    static func url(of name: String) -> URL? {
        guard let program else { return nil }
        let folder = program.deletingLastPathComponent()
        return path(of: name, in: folder, program: program.lastPathComponent).map { folder.appendingPathComponent($0) }
    }

    /// What an app's `Info.plist`, shipped as `ooidget-app-Info.plist` (SwiftPM refuses a resource named `Info.plist`),
    /// says, added to what `Bundle.main` answers: the app's code asks it there, and so does `UTType`. Nothing is written:
    /// a file beside the program would speak for every program in that folder, and an installed app's folder is not its
    /// own. Called before the app's own code.
    @MainActor static func readInfoPlist() {
        guard let shipped = url(of: "ooidget-app-Info.plist") else { return }
        do {
            let all = try PropertyListSerialization.propertyList(from: Data(contentsOf: shipped), format: nil)
            guard let entries = all as? [String: Any] else {
                return _Desktop._report("\(shipped.path) is no dictionary")
            }
            addToMainBundle(entries)
        } catch {
            _Desktop._report("\(shipped.path): \(error)")
        }
    }

    /// `entries` in the main bundle's information, where it says nothing of their keys (an `Info.plist` beside the
    /// program wins). Foundation has no way to add to it off Apple's systems, so CoreFoundation's own dictionary of the
    /// bundle, which it keeps and `Bundle.main` reads, is added to. Apple's systems read a program's plist themselves.
    @MainActor static func addToMainBundle(_ entries: [String: Any]) {
        #if os(Linux)
            typealias MainBundle = @convention(c) () -> UnsafeRawPointer?
            typealias Information = @convention(c) (UnsafeRawPointer) -> UnsafeMutableRawPointer?
            typealias Add = @convention(c) (UnsafeMutableRawPointer, UnsafeRawPointer, UnsafeRawPointer) -> Void
            let loaded = dlopen(nil, RTLD_NOW)
            guard let mainBundle = dlsym(loaded, "CFBundleGetMainBundle"),
                let information = dlsym(loaded, "CFBundleGetInfoDictionary"),
                let add = dlsym(loaded, "CFDictionaryAddValue"),
                let bundle = unsafeBitCast(mainBundle, to: MainBundle.self)(),
                let dictionary = unsafeBitCast(information, to: Information.self)(bundle)
            else { return _Desktop._report("CoreFoundation gives no dictionary of the main bundle") }
            for (name, value) in entries {
                // (Foundation's objects are CoreFoundation's here; the dictionary retains them)
                let key = name as NSString
                let object = value as AnyObject
                withExtendedLifetime((key, object)) {
                    let (name, told) = (Unmanaged.passUnretained(key), Unmanaged.passUnretained(object))
                    unsafeBitCast(add, to: Add.self)(dictionary, name.toOpaque(), told.toOpaque())
                }
            }
        #endif
    }
}
