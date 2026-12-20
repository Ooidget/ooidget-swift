import DeveloperToolsSupport

/// Declares a preview of a view.
@freestanding(declaration)
public macro Preview(
    _ name: String? = nil,
    @ContentBuilder body: @escaping @MainActor () -> any View
) = #externalMacro(module: "PreviewsMacros", type: "SwiftUIView")

/// Declares a preview of a view with traits.
@freestanding(declaration)
public macro Preview(
    _ name: String? = nil,
    traits: DeveloperToolsSupport.PreviewTrait<DeveloperToolsSupport.Preview.ViewTraits>,
    _ additionalTraits: DeveloperToolsSupport.PreviewTrait<DeveloperToolsSupport.Preview.ViewTraits>...,
    @ContentBuilder body: @escaping @MainActor () -> any View
) = #externalMacro(module: "PreviewsMacros", type: "SwiftUIView")

/// Declares a preview of a view for a collection of arguments.
@freestanding(declaration)
public macro Preview<T>(
    _ name: String? = nil,
    traits: DeveloperToolsSupport.PreviewTrait<DeveloperToolsSupport.Preview.ViewTraits>...,
    arguments: [T],
    @ContentBuilder body: @escaping @MainActor (T) -> any View
) = #externalMacro(module: "PreviewsMacros", type: "SwiftUIViewGroup_1")

/// A macro that makes a local value available to a preview.
@attached(peer)
public macro Previewable() = #externalMacro(module: "PreviewsMacros", type: "Previewable")

/// A macro that adds a key to the environment values.
@attached(accessor)
@attached(peer, names: prefixed(__Key_))
public macro Entry() = #externalMacro(module: "SwiftUIMacros", type: "EntryMacro")

/// A macro that adds animatable conformance to a type.
@attached(extension, conformances: Animatable)
@attached(member, names: named(animatableData))
public macro Animatable() = #externalMacro(module: "SwiftUIMacros", type: "AnimatableValuesMacro")

/// A macro that marks a stored property as ignored by the `Animatable` macro.
@attached(accessor, names: named(willSet))
public macro AnimatableIgnored() = #externalMacro(module: "SwiftUIMacros", type: "AnimatableIgnoredMacro")

/// The `State` macro forms. They are freestanding here so the `@State` property wrapper of the same name keeps
/// resolving to `State<Value>`.
@freestanding(declaration)
public macro State() = #externalMacro(module: "SwiftUIMacros", type: "StateMacro")

@freestanding(declaration)
public macro State<Value>(initialValue: Value) = #externalMacro(module: "SwiftUIMacros", type: "StateMacro")

@freestanding(declaration)
public macro State<Value>(wrappedValue: Value) = #externalMacro(module: "SwiftUIMacros", type: "StateMacro")
