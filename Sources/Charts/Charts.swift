// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of Swift Charts that the renderer debugger's timeline names. A chart draws nothing here.
public import SwiftUI

public struct PlottableValue<Value> {
    public let label: String
    public let value: Value
    public static func value(_ label: String, _ value: Value) -> PlottableValue<Value> {
        PlottableValue(label: label, value: value)
    }
}

public enum AnnotationPosition: Sendable {
    case top
    case bottom
    case leading
    case trailing
    case center
    case overlay
}

public protocol ChartContent {}

public struct RuleMark: View, ChartContent {
    public let y: Double
    public init<P: BinaryFloatingPoint>(y: PlottableValue<P>) { self.y = Double(y.value) }
    public init(y: PlottableValue<Double>) { self.y = y.value }
    public var body: some View { EmptyView() }
    public func foregroundStyle<S>(_ style: S) -> RuleMark where S: ShapeStyle { self }
    public func lineStyle(_ style: StrokeStyle) -> RuleMark { self }
    public func annotation<Content: View>(
        position: AnnotationPosition = .top, alignment: Alignment = .center,
        @ViewBuilder content: () -> Content
    ) -> some View { EmptyView() }
}

public struct LineMark: View, ChartContent {
    public let x: Int
    public let y: Double
    public init<P: BinaryInteger>(x: PlottableValue<P>, y: PlottableValue<Double>) {
        self.x = Int(x.value)
        self.y = y.value
    }
    public var body: some View { EmptyView() }
}

public struct Chart<Content: View>: View {
    public init(@ViewBuilder content: () -> Content) {}
    public var body: some View { EmptyView() }
}

public struct ChartAxisVisibility: Sendable {
    public static let hidden = ChartAxisVisibility()
    public static let automatic = ChartAxisVisibility()
}

extension View {
    public func chartXAxis(_ visibility: ChartAxisVisibility) -> some View { self }
    public func chartYAxis(_ visibility: ChartAxisVisibility) -> some View { self }
    public func chartYScale<Domain: RangeExpression>(domain: Domain) -> some View { self }
}
