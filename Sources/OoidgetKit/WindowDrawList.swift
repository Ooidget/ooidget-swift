import COoidgetApp
import Foundation

/// A slot filled with a draw list (ooidget-swift's host/patches until it lands upstream), for an app that lays out and
/// draws its own window. The host's calls are looked up as the app runs: over the stock host everything else builds and
/// links unchanged.
public enum DrawListHost {
    private typealias SlotList =
        @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Int32
    private typealias SlotKeys = @convention(c) (OpaquePointer?, UnsafePointer<CChar>?) -> Int32
    private typealias Snapshot = @convention(c) (OpaquePointer?, Float, UnsafePointer<CChar>?) -> Int32
    private typealias LineWidth =
        @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, Float, Int32, Int32, UnsafePointer<CChar>?) -> Float

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        #if os(Windows)
            return nil
        #else
            return dlsym(dlopen(nil, RTLD_NOW), name).map { unsafeBitCast($0, to: T.self) }
        #endif
    }
    private static let slotList = symbol("oo_window_slot_draw_list", as: SlotList.self)
    private static let slotKeys = symbol("oo_window_slot_keys", as: SlotKeys.self)
    private static let snapshot = symbol("oo_window_snapshot_png", as: Snapshot.self)
    private static let lineWidth = symbol("oo_app_line_width", as: LineWidth.self)

    /// Whether the host this runs on has the draw list's calls.
    public static var isAvailable: Bool {
        slotList != nil && slotKeys != nil && snapshot != nil && lineWidth != nil
    }

    static func fill(_ window: OpaquePointer, _ slot: String, _ bytes: [UInt8]) -> Bool {
        guard let slotList else { return false }
        return bytes.withUnsafeBufferPointer { slotList(window, slot, $0.baseAddress, $0.count) != 0 }
    }
    static func keys(_ window: OpaquePointer, _ slot: String) -> Bool {
        slotKeys.map { $0(window, slot) != 0 } ?? false
    }
    static func write(_ window: OpaquePointer, _ path: String, _ scale: Double) -> Bool {
        snapshot.map { $0(window, Float(scale), path) != 0 } ?? false
    }
    static func width(
        _ app: OpaquePointer, _ text: String, _ family: String, _ size: Double, _ weight: Int, _ italic: Bool
    ) -> Double? {
        guard let lineWidth else { return nil }
        let width = lineWidth(app, family, Float(size), Int32(weight), italic ? 1 : 0, text)
        return width < 0 ? nil : Double(width)
    }
}

extension Window {
    /// The slot filled with a draw list (the host's DrawList.h), replacing what filled it; its input then comes to
    /// `onSlotInput`. UI thread. False when the window is closed, or the host refused or has no draw lists.
    @discardableResult public func setSlotDrawList(_ slot: String, _ bytes: [UInt8]) -> Bool {
        handle.map { DrawListHost.fill($0, slot, bytes) } ?? false
    }

    /// The slot that has the keys from the start, and whenever no press has given them to another.
    @discardableResult public func takeKeys(_ slot: String) -> Bool {
        handle.map { DrawListHost.keys($0, slot) } ?? false
    }

    /// The window's frame written as a PNG at `scale`, with no screen.
    public func writeSnapshot(to path: String, scale: Double) throws {
        guard let handle, DrawListHost.write(handle, path, scale) else { throw OoidgetError.last("snapshot \(path)") }
    }
}

extension Application {
    /// A line's width as a draw list draws it (shaped, in the face, weight and style); nil when it cannot be measured.
    public func lineWidth(_ text: String, family: String, size: Double, weight: Int, italic: Bool = false) -> Double? {
        DrawListHost.width(handle, text, family, size, weight, italic)
    }
}
