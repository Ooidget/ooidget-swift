import CoreTransferable
import Foundation

/// Formatting definitions an app gives attributed text.
public enum AttributedTextFormatting {}
public struct _AttributedTextTransferRepresentation: TransferRepresentation { public init() {} }

/// A definition of formatting attributes for a scope of attributed text.
public protocol AttributedTextFormattingDefinition<Scope> {
    associatedtype Scope: AttributeScope
    associatedtype Body: AttributedTextFormattingDefinition where Body.Scope == Scope
    @AttributedTextFormatting.DefinitionBuilder<Scope> var body: Body { get }
}
extension AttributedTextFormattingDefinition {
    public func constrain(_ container: inout AttributeContainer) {}
    public func constrain(_ string: inout AttributedString) {}
    public typealias ValueConstraint = AttributedTextFormatting.ValueConstraint
}
extension Optional: AttributedTextFormattingDefinition where Wrapped: AttributedTextFormattingDefinition {
    public typealias Scope = Wrapped.Scope
    public var body: some AttributedTextFormattingDefinition<Wrapped.Scope> {
        if let wrapped = self {
            return AttributedTextFormatting.AnyDefinition<Wrapped.Scope>(wrapped)
        }
        return AttributedTextFormatting.AnyDefinition<Wrapped.Scope>(
            AttributedTextFormatting.EmptyDefinition<Wrapped.Scope>())
    }
}

/// A constraint on the values of one attribute.
public protocol AttributedTextValueConstraint: AttributedTextFormattingDefinition, Equatable, Hashable {
    associatedtype AttributeKey: AttributedStringKey where AttributeKey.Value: Sendable
    func constrain(_ container: inout Self.Attributes)
}
extension AttributedTextValueConstraint {
    public var body: Self { self }
    public typealias Attributes = AttributedTextFormatting.AttributeContainerProxy<Self.Scope, Self.AttributeKey>
}

extension AttributedTextFormatting {
    /// A transferable representation of an attributed string interpreted in an environment.
    public struct Transferable: CoreTransferable.Transferable, Sendable {
        let text: AttributedString
        public init(text: AttributedString, in environment: EnvironmentValues) {
            _ = environment
            self.text = text
        }
        public static var transferRepresentation: some CoreTransferable.TransferRepresentation {
            _AttributedTextTransferRepresentation()
        }
    }

    /// A type-erased formatting definition for a scope.
    public struct AnyDefinition<Scope: AttributeScope>: AttributedTextFormattingDefinition {
        public typealias Body = AnyDefinition<Scope>
        public init<T: AttributedTextFormattingDefinition>(_ definition: T) where T.Scope == Scope {}
        public var body: AnyDefinition<Scope> { self }
    }

    /// A definition that constrains no attributes.
    public struct EmptyDefinition<Scope: AttributeScope>: AttributedTextFormattingDefinition {
        public typealias Body = EmptyDefinition<Scope>
        public init() {}
        public var body: EmptyDefinition<Scope> { self }
    }

    /// A definition made of more than one definition.
    public struct TupleDefinition<Scope: AttributeScope, each Definition: AttributedTextFormattingDefinition>:
        AttributedTextFormattingDefinition
    {
        public typealias Body = TupleDefinition<Scope, repeat each Definition>
        let definitions: (repeat each Definition)
        public init(definition: repeat each Definition) { definitions = (repeat each definition) }
        public var body: TupleDefinition<Scope, repeat each Definition> { self }
    }

    /// Combines formatting definitions into a body.
    @resultBuilder public struct DefinitionBuilder<Scope> {
        public static func buildBlock<S: AttributeScope>() -> EmptyDefinition<S> { EmptyDefinition() }
        public static func buildBlock<T: AttributedTextFormattingDefinition>(_ definition: T) -> T {
            definition
        }
        public static func buildBlock<
            F: AttributedTextFormattingDefinition, each D: AttributedTextFormattingDefinition
        >(
            _ first: F, _ definition: repeat each D
        ) -> TupleDefinition<F.Scope, F, repeat each D> {
            TupleDefinition(definition: first, repeat each definition)
        }
        public static func buildExpression<T: AttributedTextFormattingDefinition>(_ definition: T) -> T
        where T.Scope == Scope {
            definition
        }
        public static func buildIf<T: AttributedTextFormattingDefinition>(_ definition: T?) -> T?
        where T.Scope == Scope {
            definition
        }
        public static func buildEither<T: AttributedTextFormattingDefinition, F: AttributedTextFormattingDefinition>(
            first: T
        ) -> _ConditionalContent<T, F> where Scope == T.Scope, T.Scope == F.Scope {
            _ConditionalContent(branch: .first(first))
        }
        public static func buildEither<T: AttributedTextFormattingDefinition, F: AttributedTextFormattingDefinition>(
            second: F
        ) -> _ConditionalContent<T, F> where Scope == T.Scope, T.Scope == F.Scope {
            _ConditionalContent(branch: .second(second))
        }
        public static func buildLimitedAvailability<T: AttributedTextFormattingDefinition>(_ definition: T)
            -> AnyDefinition<Scope> where T.Scope == Scope
        {
            AnyDefinition(definition)
        }
    }

    /// A proxy to an attribute container, constrained to one scope and attribute.
    @dynamicMemberLookup public struct AttributeContainerProxy<Scope, Attribute>: Sendable
    where Scope: AttributeScope, Attribute: AttributedStringKey, Attribute.Value: Sendable {
        var value: Attribute.Value?

        @dynamicMemberLookup public struct Scoped<Subscope: AttributeScope>: Sendable {
            let proxy: AttributeContainerProxy<Scope, Attribute>
            public subscript<K>(dynamicMember keyPath: KeyPath<Subscope, K>) -> K.Value?
            where
                K: AttributedStringKey,
                K.Value: Sendable
            {
                get { nil }
            }
            public subscript(dynamicMember keyPath: KeyPath<Subscope, Attribute>) -> Attribute.Value? {
                get { nil }
                set {}
            }
        }

        public subscript<K>(key: K.Type) -> K.Value? where K: AttributedStringKey, K.Value: Sendable {
            get { nil }
            set {}
        }
        public subscript<K>(dynamicMember keyPath: KeyPath<AttributeDynamicLookup, K>) -> K.Value?
        where K: AttributedStringKey, K.Value: Sendable {
            get { nil }
            set {}
        }
        public subscript<K>(dynamicMember keyPath: KeyPath<Scope, K>) -> K.Value?
        where
            K: AttributedStringKey,
            K.Value: Sendable
        {
            get { nil }
            set {}
        }
        public subscript(key: Attribute.Type) -> Attribute.Value? {
            get { value }
            set { value = newValue }
        }
        public subscript(dynamicMember keyPath: KeyPath<Scope, Attribute>) -> Attribute.Value? {
            get { value }
            set { value = newValue }
        }
        public subscript(dynamicMember keyPath: KeyPath<AttributeDynamicLookup, Attribute>) -> Attribute.Value? {
            get { value }
            set { value = newValue }
        }
        public subscript<S>(dynamicMember keyPath: KeyPath<Scope, S>) -> Scoped<S> where S: AttributeScope {
            get { Scoped(proxy: self) }
            set {}
        }
        public subscript<S>(dynamicMember keyPath: KeyPath<AttributeScopes, S.Type>) -> Scoped<S>
        where S: AttributeScope {
            get { Scoped(proxy: self) }
            set {}
        }
        public subscript<S>(scope: S.Type) -> Scoped<S> where S: AttributeScope {
            get { Scoped(proxy: self) }
            set {}
        }
    }

    /// A constraint that an attribute's value is one of a set, or the default.
    public struct ValueConstraint<Scope, AttributeKey>: AttributedTextValueConstraint, Equatable, Hashable
    where Scope: AttributeScope, AttributeKey: AttributedStringKey, AttributeKey.Value: Sendable {
        public typealias Body = ValueConstraint<Scope, AttributeKey>
        var values: [AttributeKey.Value?]
        var defaultValue: AttributeKey.Value?

        public init(
            for keyPath: KeyPath<Scope, AttributeKey>, values allowedValues: Set<AttributeKey.Value?>,
            default defaultValue: AttributeKey.Value?
        ) {
            values = Array(allowedValues)
            self.defaultValue = defaultValue
        }
        public init(
            for attribute: AttributeKey.Type, values allowedValues: Set<AttributeKey.Value?>,
            default defaultValue: AttributeKey.Value?
        ) {
            values = Array(allowedValues)
            self.defaultValue = defaultValue
        }
        public func constrain(_ container: inout Attributes) {
            _ = container
        }
        public static func == (a: ValueConstraint, b: ValueConstraint) -> Bool {
            a.values.count == b.values.count
                && String(describing: a.defaultValue) == String(describing: b.defaultValue)
                && String(describing: a.values) == String(describing: b.values)
        }
        public func hash(into hasher: inout Hasher) {
            hasher.combine(values.count)
            hasher.combine(String(describing: defaultValue))
            hasher.combine(String(describing: values))
        }
    }
}

extension _ConditionalContent: AttributedTextFormattingDefinition
where
    First: AttributedTextFormattingDefinition, Second: AttributedTextFormattingDefinition,
    First.Scope == Second.Scope
{
    public typealias Scope = First.Scope
    public typealias Body = _ConditionalContent<First, Second>
    public var body: _ConditionalContent<First, Second> { self }
}

extension AttributedString {
    public init(transferable: AttributedTextFormatting.Transferable, in environment: EnvironmentValues) throws {
        _ = environment
        self = transferable.text
    }
}
