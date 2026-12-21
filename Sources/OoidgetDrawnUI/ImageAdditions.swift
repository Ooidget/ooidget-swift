import Foundation
import OoidgetAppKit

extension Image {
    /// Which way an image's pixels are turned.
    public enum Orientation: UInt8, CaseIterable, Equatable, Hashable, RawRepresentable, Sendable {
        case up = 0
        case down, left, right, upMirrored, downMirrored, leftMirrored, rightMirrored
    }
    public init(_ name: String, bundle: Bundle? = nil) { self.init(systemName: name) }
    public init(_ name: String, bundle: Bundle? = nil, label: Text) { self.init(systemName: name) }
    public init(decorative name: String, bundle: Bundle? = nil) { self.init(systemName: name) }
    public init(systemName: String, variableValue: Double?) { self.init(systemName: systemName) }
    public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil) { self.init(systemName: name) }
    public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil, label: Text) {
        self.init(systemName: name)
    }
    public init(
        size: CGSize, label: Text? = nil, opaque: Bool = false, colorMode: ColorRenderingMode = .nonLinear,
        renderer: @escaping @MainActor (inout GraphicsContext) -> Void
    ) {
        symbol = ""
        picture = nil
        isResizable = false
    }
    public func symbolColorRenderingMode(_ mode: SymbolColorRenderingMode?) -> Image { self }
    public func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> Image { self }
    public func symbolVariableValueMode(_ mode: SymbolVariableValueMode?) -> Image { self }
    nonisolated public static func == (a: Image, b: Image) -> Bool {
        a.symbol == b.symbol && a.picture?.size == b.picture?.size && a.isResizable == b.isResizable
    }
}
